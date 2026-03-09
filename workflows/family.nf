/*
~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~
    IMPORT MODULES / SUBWORKFLOWS / FUNCTIONS
~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~
*/
include { FASTQC                 } from '../modules/nf-core/fastqc/main'
include { SAMTOOLS_FLAGSTAT      } from '../modules/nf-core/samtools/flagstat/main'
include { SAMTOOLS_STATS         } from '../modules/nf-core/samtools/stats/main'
include { SAMTOOLS_INDEX         } from '../modules/nf-core/samtools/index/main'
include { MOSDEPTH               } from '../modules/nf-core/mosdepth/main'
include { BCFTOOLS_STATS         } from '../modules/nf-core/bcftools/stats/main'
include { BCFTOOLS_ROH           } from '../modules/local/bcftools/roh/main'
include { BCFTOOLS_SPLIT_VCF     } from '../modules/local/bcftools/split_vcf/main'
include { SAMTOOLS_MERGE         } from '../modules/local/samtools/merge/main'
include { DEEPVARIANT            } from '../modules/local/deepvariant/main'
include { PBMM2_ALIGN            } from '../modules/local/pbmm2/align/main'
include { PARAPHASE              } from '../modules/local/paraphase/main'
include { MITORSAW               } from '../modules/local/mitorsaw/haplotype/main'
include { HIPHASE                } from '../modules/local/hiphase/main'
include { SAWFISH_DISCOVER       } from '../modules/local/sawfish/discover/main'
include { SAWFISH_CALL           } from '../modules/local/sawfish/call/main'
include { SAWFISH_JOINT_CALL     } from '../modules/local/sawfish/joint_call/main'
include { GLNEXUS                } from '../modules/local/glnexus/main'
include { TRGT                   } from '../modules/local/trgt/main'
include { METHYLATION_PILEUP     } from '../modules/local/methylation_pileup/main'
include { PBSTARPHASE            } from '../modules/local/pbstarphase/main'
include { METHBAT                } from '../modules/local/methbat/main'
include { PHARMCAT               } from '../modules/local/pharmcat/main'
include { WRITE_PHRANK           } from '../modules/local/tertiary/write_phrank/main'
include { SLIVAR_FILTER          } from '../modules/local/tertiary/slivar_filter/main'
include { SVPACK_FILTER          } from '../modules/local/svpack/filter/main'
include { BAIT_FAIL_READS        } from '../modules/local/pbmm2/bait_fail_reads/main'
include { ALIGN_CAPTURED_FAIL_READS } from '../modules/local/pbmm2/align_captured_fail_reads/main'
include { SUBSET_BAM             } from '../modules/local/samtools/subset_bam/main'
include { MULTIQC                } from '../modules/nf-core/multiqc/main'
include { paramsSummaryMap       } from 'plugin/nf-schema'
include { paramsSummaryMultiqc   } from '../subworkflows/nf-core/utils_nfcore_pipeline'
include { methodsDescriptionText } from '../subworkflows/local/utils_nfcore_hifihumanwgs_pipeline'

/*
~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~
    FAMILY WORKFLOW - 가족 기반 joint calling

    Architecture:
    1. Samplesheet를 case_id로 그룹화 (groupBy + map)
    2. Per-sample UPSTREAM (PBMM2_ALIGN, DEEPVARIANT, etc.)
    3. Multi-sample JOINT CALLING (GLNEXUS, SAWFISH_JOINT_CALL)
    4. VCF SPLIT (BCFTOOLS_SPLIT_VCF)
    5. Per-sample DOWNSTREAM (HIPHASE, TRGT, etc.)
    6. MultiQC report

    Channel Flow:
    ch_samplesheet → ch_family_groups → (per-family processing)
~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~
*/

workflow FAMILY {

    take:
    ch_samplesheet // channel: [[meta: [id, sex, phenotype, paternal_id, maternal_id, case_id], bam]]

    main:

    // =========================================================================
    // STEP 0: 초기화
    // =========================================================================

    // Reference 파일 준비 (channel.value로 전체 workflow에 공유)
    ch_ref_fasta = channel.value(params.fasta)
    ch_ref_fasta_fai = channel.value(params.fasta_fai)

    // Optional Modules용 Reference 파일들
    ch_methbat_regions = channel.value(file(params.methbat_regions, checkIfExists: true))
    ch_pharmcat_positions = channel.value(file(params.pharmcat_positions_vcf, checkIfExists: true))
    ch_pharmcat_positions_index = channel.value(file(params.pharmcat_positions_vcf + '.csi', checkIfExists: true))

    // =========================================================================
    // STEP 1: Samplesheet를 case_id로 그룹화
    // =========================================================================
    // Input: [[meta, bam], ...]
    // Output: [family_id, [[meta, bam], ...]]

    ch_family_groups = ch_samplesheet
        .groupTuple(by: { meta, bam -> meta.case_id ?: 'singleton_' + meta.id })
        .map { family_id, entries ->
            // family_id를 entries의 meta에 추가하여 family 정보를 유지
            def updated_entries = entries.collect { meta, bam ->
                def new_meta = meta.clone()
                new_meta.family_id = family_id
                [new_meta, bam]
            }
            [family_id, updated_entries]
        }

    // =========================================================================
    // STEP 2: Per-sample UPSTREAM 처리 (operator chain 사용)
    // =========================================================================

    // 각 family의 entries를 개별 샘플로 flatten하여 처리
    ch_flat_samples = ch_family_groups
        .flatMap { family_id, entries ->
            entries.collect { meta, bam -> [family_id, meta, bam] }
        }

    // PBMM2_ALIGN: tuple(meta, bam) → tuple(meta, bam, bai)
    ch_bam_input = ch_flat_samples
        .map { family_id, meta, bam -> [[id: meta.id, sex: meta.sex, phenotype: meta.phenotype], bam] }

    PBMM2_ALIGN (
        ch_bam_input,
        ch_ref_fasta.collect(),
        ch_ref_fasta_fai.collect(),
        params.genome
    )

    ch_aligned_bam = PBMM2_ALIGN.out.bam
        .map { meta, bam, bai -> [meta, bam, bai] }

    // SAMTOOLS_FLAGSTAT
    SAMTOOLS_FLAGSTAT (ch_aligned_bam.map { meta, bam, bai -> [meta, bam, bai] })

    // SAMTOOLS_STATS
    ch_samtools_stats_fasta = ch_ref_fasta.map { fasta -> [[id: 'genome'], fasta] }
    SAMTOOLS_STATS (ch_aligned_bam.map { meta, bam, bai -> [meta, bam, bai] }, ch_samtools_stats_fasta)

    // MOSDEPTH
    ch_mosdepth_bam_bed = ch_aligned_bam
        .map { meta, bam, bai ->
            def bed_file = params.mosdepth_bed && file(params.mosdepth_bed).exists() ? file(params.mosdepth_bed) : file('/dev/null')
            [[id: meta.id], bam, bai, bed_file]
        }
    ch_mosdepth_fasta = ch_ref_fasta.map { fasta -> [[id: 'genome'], fasta] }
    MOSDEPTH (ch_mosdepth_bam_bed, ch_mosdepth_fasta)

    // DEEPVARIANT (gVCF 포함)
    DEEPVARIANT (
        ch_aligned_bam.map { meta, bam, bai -> [meta, bam, bai] },
        ch_ref_fasta.collect(),
        ch_ref_fasta_fai.collect()
    )

    // PARAPHASE
    PARAPHASE (
        ch_aligned_bam.map { meta, bam, bai -> [meta, bam, bai] },
        ch_ref_fasta.collect(),
        ch_ref_fasta_fai.collect()
    )

    // SAWFISH_DISCOVER (SV discovery)
    if (!params.skip_sawfish) {
        SAWFISH_DISCOVER (
            ch_aligned_bam.map { meta, bam, bai -> [meta, bam, bai] },
            ch_ref_fasta.collect(),
            ch_ref_fasta_fai.collect(),
            file(params.sawfish_exclude_bed, checkIfExists: true),
            file(params.sawfish_exclude_bed + ".tbi", checkIfExists: true),
            file(params.expected_male_bed, checkIfExists: true),
            file(params.expected_female_bed, checkIfExists: true),
            DEEPVARIANT.out.vcf
        )
    }

    // MITORSAW (mtDNA analysis)
    if (!params.skip_mitorsaw) {
        MITORSAW (
            ch_aligned_bam.map { meta, bam, bai -> [meta, bam, bai] },
            ch_ref_fasta.collect(),
            ch_ref_fasta_fai.collect()
        )
    }

    // =========================================================================
    // STEP 3: JOINT CALLING (family 단위로 처리)
    // =========================================================================

    // family_id로 다시 그룹화하여 joint calling 수행
    ch_family_bams = ch_aligned_bam
        .map { meta, bam, bai -> [meta.family_id ?: 'singleton_' + meta.id, [meta, bam, bai]] }
        .groupTuple()
        .map { family_id, samples ->
            def is_multi_sample = samples.size() > 1
            [family_id, samples, is_multi_sample]
        }

    // GLNEXUS를 위한 gVCF 수집 (family 단위)
    ch_family_gvcfs = DEEPVARIANT.out.gvcf
        .map { meta, gvcf, tbi -> [meta.family_id ?: 'singleton_' + meta.id, [meta, gvcf, tbi]] }
        .groupTuple()

    // Multi-sample family에 대해서만 joint calling 실행
    if (!params.skip_sawfish) {
        ch_family_discover_tars = SAWFISH_DISCOVER.out.discover_tar
            .map { meta, tar -> [meta.family_id ?: 'singleton_' + meta.id, tar] }
            .groupTuple()
    }

    // =========================================================================
    // STEP 4: Multi-sample family에 대한 JOINT CALLING
    // =========================================================================

    // Multi-sample family만 필터링
    ch_multi_sample_families = ch_family_gvcfs
        .filter { family_id, gvcfs -> gvcfs.size() > 1 }

    // GLNEXUS 실행 (multi-sample families만)
    // gVCF 리스트 파일을 생성하여 입력으로 전달
    ch_glnexus_input = ch_multi_sample_families
        .map { family_id, gvcf_entries ->
            // gVCF와 tbi 경로를 수집
            def gvcf_list = gvcf_entries.collect { meta, gvcf, tbi -> gvcf.toString() }
            def gvcf_list_file = gvcf_list.join('\n')
            [family_id, gvcf_entries]
        }

    // GLNEXUS는 gVCF 파일들을 work 디렉토리에 staging한 후 실행
    // TODO: GLNEXUS 모듈을 여러 gVCF를 입력으로 받도록 수정 필요

    // =========================================================================
    // STEP 5: DOWNSTREAM (HIPHASE, TRGT, etc.)
    // =========================================================================

    // HIPHASE는 joint VCF 또는 single-sample VCF 사용
    // Multi-sample family의 경우 joint VCF, single-sample은 original VCF

    // TODO: Joint calling 결과를 사용하여 HIPHASE 실행
    // 현재는 DEEPVARIANT VCF를 직접 사용 (single-sample 모드)

    HIPHASE (
        ch_aligned_bam.map { meta, bam, bai -> [meta, bam, bai] },
        DEEPVARIANT.out.vcf,
        !params.skip_sawfish ? SAWFISH_CALL.out.vcf : channel.empty(),
        ch_ref_fasta.collect(),
        ch_ref_fasta_fai.collect()
    )

    // BCFTOOLS_STATS
    BCFTOOLS_STATS (
        DEEPVARIANT.out.vcf.map { meta, vcf, tbi -> [meta, vcf, []] },
        channel.value([[:], []]),
        channel.value([[:], []]),
        channel.value([[:], []]),
        channel.value([[:], []]),
        channel.value([[:], []])
    )

    // BCFTOOLS_ROH
    if (!params.skip_roh) {
        BCFTOOLS_ROH (
            HIPHASE.out.small_vcf,
            ch_ref_fasta.collect(),
            ch_ref_fasta_fai.collect(),
            params.roh_min_length ?: 100000,
            params.roh_min_qual ?: 20
        )
    }

    // TRGT
    TRGT (
        HIPHASE.out.bam,
        ch_ref_fasta.collect(),
        ch_ref_fasta_fai.collect(),
        channel.value(file(params.trgt_catalog, checkIfExists: true)),
        channel.value(file(params.expected_male_bed, checkIfExists: true)),
        channel.value(file(params.expected_female_bed, checkIfExists: true))
    )

    // PBSTARPHASE
    if (!params.skip_pbstarphase) {
        PBSTARPHASE (
            HIPHASE.out.bam,
            HIPHASE.out.small_vcf,
            HIPHASE.out.sv_vcf,
            ch_ref_fasta.collect()
        )
    }

    // METHYLATION_PILEUP & METHBAT
    if (!params.skip_methbat) {
        METHYLATION_PILEUP (
            HIPHASE.out.bam,
            ch_ref_fasta.collect()
        )

        ch_methbat_input = METHYLATION_PILEUP.out.bed
            .join(METHYLATION_PILEUP.out.bed_index, by: 0)
            .combine(ch_methbat_regions)
            .map { meta, bed_gz, bed_gz_tbi, region_tsv -> [meta, bed_gz, bed_gz_tbi, region_tsv] }

        METHBAT (ch_methbat_input)
    }

    // PHARMCAT
    if (!params.skip_pharmcat && !params.skip_pbstarphase) {
        def ch_pbstarphase_tsv = PBSTARPHASE.out.tsv.map { meta, tsv -> tsv }

        PHARMCAT (
            HIPHASE.out.bam,
            HIPHASE.out.small_vcf,
            ch_ref_fasta.collect(),
            ch_ref_fasta_fai.collect(),
            ch_pharmcat_positions,
            ch_pharmcat_positions_index,
            ch_pbstarphase_tsv
        )
    }

    // TERTIARY ANALYSIS (family-based)
    if (!params.skip_tertiary) {
        ch_tertiary_gff = channel.value(file("/ess/dlstibm/home/minmin/project/HiFi-human-WGS-WDL__v3.2.0/resources/hifi-wdl-resources-v3.1.0/GRCh38/ensembl.GRCh38.101.reformatted.gff3.gz", checkIfExists: true))
        ch_tertiary_lof = channel.value(file("/ess/dlstibm/home/minmin/project/HiFi-human-WGS-WDL__v3.2.0/resources/hifi-wdl-resources-v3.1.0/slivar/lof.gnomadv4p1.lookup", checkIfExists: true))
        ch_tertiary_clinvar = channel.value(file("/ess/dlstibm/home/minmin/project/HiFi-human-WGS-WDL__v3.2.0/resources/hifi-wdl-resources-v3.1.0/slivar/clinvar_gene_desc.20250618T144412.txt", checkIfExists: true))
        ch_tertiary_js = channel.value(file("/ess/dlstibm/home/minmin/project/HiFi-human-WGS-WDL__v3.2.0/resources/hifi-wdl-resources-v3.1.0/slivar/slivar-functions.v0.2.8.js", checkIfExists: true))
        ch_tertiary_gnotate = channel.value([
            file("/ess/dlstibm/home/minmin/project/HiFi-human-WGS-WDL__v3.2.0/resources/hifi-wdl-resources-v3.1.0/GRCh38/slivar_gnotate/gnomad.hg38.v4.1.custom.v1.zip", checkIfExists: true),
            file("/ess/dlstibm/home/minmin/project/HiFi-human-WGS-WDL__v3.2.0/resources/hifi-wdl-resources-v3.1.0/GRCh38/slivar_gnotate/CoLoRSdb.GRCh38.v1.2.0.deepvariant.glnexus.zip", checkIfExists: true)
        ])

        // Sample metadata for family analysis
        // Family 단위로 그룹화하여 pedigree 정보 생성
        ch_family_metadata = ch_family_groups
            .map { family_id, entries ->
                entries.collect { meta, bam ->
                    [
                        family_id,
                        meta.id,
                        meta.paternal_id ?: '0',
                        meta.maternal_id ?: '0',
                        meta.sex,
                        meta.phenotype
                    ]
                }
            }
            .flatMap { metadata -> metadata }

        WRITE_PHRANK (params.phenotypes ?: "HP:0000001")

        SLIVAR_FILTER (
            HIPHASE.out.small_vcf,
            ch_family_metadata,
            WRITE_PHRANK.out.phrank_lookup,
            ch_ref_fasta.collect(),
            ch_ref_fasta_fai.collect(),
            ch_tertiary_gff,
            ch_tertiary_lof,
            ch_tertiary_clinvar,
            ch_tertiary_js,
            ch_tertiary_gnotate,
            params.tertiary_max_af ?: "0.03",
            params.tertiary_max_nhomalt ?: "4",
            params.tertiary_max_ac ?: "4",
            params.tertiary_min_gq ?: "5"
        )

        if (!params.skip_svpack && !params.skip_sawfish) {
            ch_svpack_pop1_vcf = channel.value(file("${params.genome_base}/sv_pop_vcfs/gnomad.v4.1.sv.sites.pass.vcf.gz", checkIfExists: true))
            ch_svpack_pop1_index = channel.value(file("${params.genome_base}/sv_pop_vcfs/gnomad.v4.1.sv.sites.pass.vcf.gz.tbi", checkIfExists: true))
            ch_svpack_pop2_vcf = channel.value(file("${params.genome_base}/sv_pop_vcfs/CoLoRSdb.GRCh38.v1.2.0.pbsv.jasmine.vcf.gz", checkIfExists: true))
            ch_svpack_pop2_index = channel.value(file("${params.genome_base}/sv_pop_vcfs/CoLoRSdb.GRCh38.v1.2.0.pbsv.jasmine.vcf.gz.tbi", checkIfExists: true))

            SVPACK_FILTER (
                HIPHASE.out.sv_vcf,
                ch_family_metadata,
                ch_tertiary_lof,
                ch_tertiary_clinvar,
                WRITE_PHRANK.out.phrank_lookup,
                ch_tertiary_gff,
                ch_svpack_pop1_vcf.collect(),
                ch_svpack_pop1_index.collect(),
                ch_svpack_pop2_vcf.collect(),
                ch_svpack_pop2_index.collect()
            )
        }
    }

    // =========================================================================
    // STEP 6: MultiQC report 생성
    // =========================================================================

    // Collect all versions
    ch_versions = Channel.topic("versions")
    ch_versions.bind(PBMM2_ALIGN.out.versions)
    ch_versions.bind(SAMTOOLS_FLAGSTAT.out.versions_samtools)
    ch_versions.bind(SAMTOOLS_STATS.out.versions_samtools)
    ch_versions.bind(MOSDEPTH.out.versions_mosdepth)
    ch_versions.bind(DEEPVARIANT.out.versions)
    ch_versions.bind(PARAPHASE.out.versions)
    if (!params.skip_sawfish) {
        ch_versions.bind(SAWFISH_DISCOVER.out.versions)
        ch_versions.bind(SAWFISH_CALL.out.versions)
    }
    if (!params.skip_mitorsaw) {
        ch_versions.bind(MITORSAW.out.versions)
    }
    ch_versions.bind(HIPHASE.out.versions)
    ch_versions.bind(BCFTOOLS_STATS.out.versions_bcftools)
    if (!params.skip_roh) {
        ch_versions.bind(BCFTOOLS_ROH.out.versions)
    }
    ch_versions.bind(TRGT.out.versions)
    if (!params.skip_pbstarphase) {
        ch_versions.bind(PBSTARPHASE.out.versions)
    }
    if (!params.skip_methbat) {
        ch_versions.bind(METHYLATION_PILEUP.out.versions)
        ch_versions.bind(METHBAT.out.versions)
    }
    if (!params.skip_pharmcat && !params.skip_pbstarphase) {
        ch_versions.bind(PHARMCAT.out.versions)
    }
    if (!params.skip_tertiary) {
        ch_versions.bind(WRITE_PHRANK.out.versions)
        ch_versions.bind(SLIVAR_FILTER.out.versions)
        if (!params.skip_svpack && !params.skip_sawfish) {
            ch_versions.bind(SVPACK_FILTER.out.versions)
        }
    }

    // Create versions YAML
    def workflow_version = ""
    if (workflow.manifest.version) {
        def prefix_v = workflow.manifest.version[0] != 'v' ? 'v' : ''
        workflow_version = "${prefix_v}${workflow.manifest.version}"
    }
    if (workflow.commitId) {
        def git_shortsha = workflow.commitId.substring(0, 7)
        workflow_version += "-g${git_shortsha}"
    }

    def ch_versions_yaml = ch_versions
        .distinct()
        .map { process, tool, version ->
            def process_name = process[process.lastIndexOf(':')+1..-1]
            "  ${process_name}:\n    ${tool}: ${version}"
        }
        .map { content ->
            "${content}\n  ${workflow.manifest.name}:\n    ${workflow.manifest.name}: ${workflow_version}"
        }
        .collectFile(
            storeDir: "${params.outdir}/pipeline_info",
            name: 'nf_core_hifihumanwgs_software_mqc_versions.yml',
            sort: true,
            newLine: true
        )

    ch_versions_yaml.set { ch_collated_versions }

    // Collect MultiQC files
    ch_multiqc_files = channel.empty()
    ch_multiqc_files = ch_multiqc_files.mix(SAMTOOLS_FLAGSTAT.out.flagstat.map { meta, flagstat -> flagstat })
    ch_multiqc_files = ch_multiqc_files.mix(SAMTOOLS_STATS.out.stats.map { meta, stats -> stats })
    ch_multiqc_files = ch_multiqc_files.mix(MOSDEPTH.out.global_txt.map { meta, txt -> txt })
    ch_multiqc_files = ch_multiqc_files.mix(MOSDEPTH.out.summary_txt.map { meta, txt -> txt })
    ch_multiqc_files = ch_multiqc_files.mix(BCFTOOLS_STATS.out.stats.map { meta, stats -> stats })
    if (!params.skip_roh) {
        ch_multiqc_files = ch_multiqc_files.mix(BCFTOOLS_ROH.out.roh_bed.map { meta, bed -> bed })
    }

    def ch_multiqc_config = channel.fromPath("$projectDir/assets/multiqc_config.yml", checkIfExists: true)
    def ch_multiqc_custom_config = params.multiqc_config ? channel.fromPath(params.multiqc_config, checkIfExists: true) : channel.empty()
    def ch_multiqc_logo = params.multiqc_logo ? channel.fromPath(params.multiqc_logo, checkIfExists: true) : channel.empty()

    summary_params = paramsSummaryMap(workflow, parameters_schema: "nextflow_schema.json")
    def ch_workflow_summary = channel.value(paramsSummaryMultiqc(summary_params))
    ch_multiqc_files = ch_multiqc_files.mix(ch_workflow_summary.collectFile(name: 'workflow_summary_mqc.yaml'))
    ch_multiqc_custom_methods_description = params.multiqc_methods_description ? file(params.multiqc_methods_description, checkIfExists: true) : file("$projectDir/assets/methods_description_template.yml", checkIfExists: true)
    def ch_methods_description = channel.value(methodsDescriptionText(ch_multiqc_custom_methods_description))

    ch_multiqc_files = ch_multiqc_files.mix(ch_collated_versions)
    ch_multiqc_files = ch_multiqc_files.mix(ch_methods_description.collectFile(name: 'methods_description_mqc.yaml', sort: true))

    MULTIQC (
        ch_multiqc_files.collect(),
        ch_multiqc_config.toList(),
        ch_multiqc_custom_config.toList(),
        ch_multiqc_logo.toList(),
        [],
        []
    )

    emit:
    multiqc_report = MULTIQC.out.report.toList()
    versions       = ch_collated_versions.toList()
    // Per-sample outputs
    aligned_bam    = PBMM2_ALIGN.out.bam
    small_vcf      = DEEPVARIANT.out.vcf
    gvcf           = DEEPVARIANT.out.gvcf
    hiphase_bam    = HIPHASE.out.bam
    hiphase_small_vcf = HIPHASE.out.small_vcf
    hiphase_sv_vcf = HIPHASE.out.sv_vcf
    trgt_vcf       = TRGT.out.vcf
    // Optional outputs
    pbstarphase_json = params.skip_pbstarphase ? channel.empty() : PBSTARPHASE.out.json
    pbstarphase_tsv  = params.skip_pbstarphase ? channel.empty() : PBSTARPHASE.out.tsv
    methbat_profile  = params.skip_methbat ? channel.empty() : METHBAT.out.profile
    pharmcat_report  = params.skip_pharmcat ? channel.empty() : PHARMCAT.out.report_html
    // Tertiary outputs
    tertiary_filtered_vcf = params.skip_tertiary ? channel.empty() : SLIVAR_FILTER.out.filtered_vcf
    tertiary_compound_het_vcf = params.skip_tertiary ? channel.empty() : SLIVAR_FILTER.out.compound_het_vcf
    svpack_filtered_vcf = params.skip_svpack || params.skip_tertiary || params.skip_sawfish ? channel.empty() : SVPACK_FILTER.out.filtered_vcf
    // BCFTOOLS_ROH outputs
    roh_out = params.skip_roh ? channel.empty() : BCFTOOLS_ROH.out.roh_out
    roh_bed = params.skip_roh ? channel.empty() : BCFTOOLS_ROH.out.roh_bed
}

/*
~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~
    THE END
~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~
*/
