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
include { DEEPVARIANT            } from '../modules/local/deepvariant/main'
include { PBMM2_ALIGN            } from '../modules/local/pbmm2/align/main'
include { PARAPHASE              } from '../modules/local/paraphase/main'
include { MITORSAW               } from '../modules/local/mitorsaw/haplotype/main'
include { HIPHASE                } from '../modules/local/hiphase/main'
include { SAWFISH_DISCOVER        } from '../modules/local/sawfish/discover/main'
include { SAWFISH_CALL           } from '../modules/local/sawfish/call/main'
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
include { SAMTOOLS_MERGE         } from '../modules/local/samtools/merge/main'
include { MULTIQC                } from '../modules/nf-core/multiqc/main'
include { paramsSummaryMap       } from 'plugin/nf-schema'
include { paramsSummaryMultiqc   } from '../subworkflows/nf-core/utils_nfcore_pipeline'
include { methodsDescriptionText } from '../subworkflows/local/utils_nfcore_hifihumanwgs_pipeline'

/*
~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~
    SINGLETON WORKFLOW - 단일 샘플 분석
~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~
*/

workflow SINGLETON {

    take:
    ch_samplesheet // channel: samplesheet read in from --input
    main:

    // 버전 및 MultiQC 파일 초기화
    // nf-core 표준: Channel.topic() 패턴으로 versions 수집
    ch_versions = Channel.topic("versions")
    ch_multiqc_files = channel.empty()

    // Reference 파일 준비
    ch_fasta = channel.value(params.fasta)
    ch_fasta_fai = channel.value(params.fasta_fai)

    // Optional Modules용 Reference 파일들
    // Note: SV VCF는 SAWFISH_CALL에서 생성됨

    // METHBAT region TSV
    ch_methbat_regions = channel.value(file(params.methbat_regions, checkIfExists: true))

    // PHARMCAT positions VCF
    ch_pharmcat_positions = channel.value(file(params.pharmcat_positions_vcf, checkIfExists: true))
    ch_pharmcat_positions_index = channel.value(file(params.pharmcat_positions_vcf + '.csi', checkIfExists: true))

    //
    // MODULE: PBMM2_ALIGN (HiFi reads → aligned BAM)
    //
    PBMM2_ALIGN (
        ch_samplesheet,
        ch_fasta.collect(),
        ch_fasta_fai.collect(),
        params.genome
    )
    ch_versions.bind(PBMM2_ALIGN.out.versions)

    // BAM channel 정의
    // SAMTOOLS_INDEX 제거 - PBMM2_ALIGN이 이미 .bai 파일을 생성하므로 중복 제거
    // nf-core 표준: def 키워드 없이 Nextflow channel 변수 정의
    ch_aligned_bam = PBMM2_ALIGN.out.bam

    // BAM index 생성 (주석 처리: PBMM2_ALIGN이 이미 생성하므로 중복 제거)
    // SAMTOOLS_INDEX는 BAM index를 생성하지만, 성능 저하 원인이 될 수 있음
    /*
    SAMTOOLS_INDEX (
        ch_bam_for_index.map { meta, bam, bai -> [[id: meta.id], bam] }
    )
    ch_versions.bind(SAMTOOLS_INDEX.out.versions_samtools)
    */

    //
    // MODULE: SAMTOOLS_FLAGSTAT (BAM alignment 통계)
    //
    SAMTOOLS_FLAGSTAT (
        ch_aligned_bam
    )
    // nf-core/sarek 패턴: tuple에서 path만 추출
    ch_multiqc_files = ch_multiqc_files.mix(SAMTOOLS_FLAGSTAT.out.flagstat.map { meta, flagstat -> flagstat })
    ch_versions.bind(SAMTOOLS_FLAGSTAT.out.versions_samtools)

    //
    // MODULE: SAMTOOLS_STATS (BAM QC)
    //
    ch_samtools_stats_fasta = ch_fasta.map { fasta -> [[id: 'genome'], fasta] }
    SAMTOOLS_STATS (
        ch_aligned_bam,
        ch_samtools_stats_fasta
    )
    ch_multiqc_files = ch_multiqc_files.mix(SAMTOOLS_STATS.out.stats.map { meta, stats -> stats })
    ch_versions.bind(SAMTOOLS_STATS.out.versions_samtools)

    //
    // MODULE: MOSDEPTH (Sequencing depth 계산)
    // Note: mosdepth는 BED file이 필요하지만, optional입니다
    // Global depth만 계산하도록 빈 BED를 전달
    //
    // mosdepth tuple input: (meta, bam, bai, bed) + (meta2, fasta)
    // bed가 없는 경우 빈 BED 파일을 생성
    ch_mosdepth_bam_bed = ch_aligned_bam
        .map { meta, bam, bai ->
            // bed 파일이 없으면 빈 BED를 생성
            def bed_file = params.mosdepth_bed && file(params.mosdepth_bed).exists() ? file(params.mosdepth_bed) : file('/dev/null')
            [[id: meta.id], bam, bai, bed_file]
        }
    ch_mosdepth_fasta = ch_fasta.map { fasta -> [[id: 'genome'], fasta] }

    MOSDEPTH (
        ch_mosdepth_bam_bed,
        ch_mosdepth_fasta
    )
    // nf-core/sarek 패턴: tuple에서 path만 추출
    ch_multiqc_files = ch_multiqc_files.mix(MOSDEPTH.out.global_txt.map { meta, txt -> txt })
    ch_multiqc_files = ch_multiqc_files.mix(MOSDEPTH.out.summary_txt.map { meta, txt -> txt })
    ch_versions.bind(MOSDEPTH.out.versions_mosdepth)

    //
    // MODULE: DEEPVARIANT (Small variant calling)
    //
    DEEPVARIANT (
        ch_aligned_bam,
        ch_fasta.collect(),
        ch_fasta_fai.collect()
    )
    ch_versions.bind(DEEPVARIANT.out.versions)

    //
    // MODULE: PARAPHASE (Read-based phasing)
    // ParaPhase: BAM → Phased BAM + VCF
    // ch_aligned_bam 사용 (SAMTOOLS_INDEX 완료 후)
    //
    PARAPHASE (
        ch_aligned_bam,
        ch_fasta.collect(),
        ch_fasta_fai.collect()
    )
    ch_versions.bind(PARAPHASE.out.versions)

    //
    // MODULE: SAWFISH (Structural Variant calling)
    // Sawfish: DEEPVARIANT VCF를 MAF로 사용하여 SV 발견
    //
    if (!params.skip_sawfish) {
        SAWFISH_DISCOVER (
            ch_aligned_bam,
            ch_fasta.collect(),
            ch_fasta_fai.collect(),
            file(params.sawfish_exclude_bed, checkIfExists: true),
            file(params.sawfish_exclude_bed + ".tbi", checkIfExists: true),
            file(params.expected_male_bed, checkIfExists: true),
            file(params.expected_female_bed, checkIfExists: true),
            DEEPVARIANT.out.vcf
        )
        ch_versions.bind(SAWFISH_DISCOVER.out.versions)

        // TODO: SAWFISH_CALL port 0 closed 에러 조차 중
        // 임시 주석 처리하여 SAWFISH_DISCOVER만 테스트
        SAWFISH_CALL (
            ch_aligned_bam,
            SAWFISH_DISCOVER.out.discover_tar,
            ch_fasta.collect(),
            ch_fasta_fai.collect()
        )
        ch_versions.bind(SAWFISH_CALL.out.versions)
    } else {
        log.info "SAWFISH skipped (--skip_sawfish)"
    }

    //
    // MODULE: MITORSAW (Mitochondrial DNA Analysis)
    // --skip_mitorsaw flag로 비활성화 가능 (default: false = 활성화)
    // Input: Aligned BAM + Reference FASTA
    //
    if (!params.skip_mitorsaw) {
        MITORSAW (
            ch_aligned_bam,
            ch_fasta.collect(),
            ch_fasta_fai.collect()
        )
        ch_versions.bind(MITORSAW.out.versions)
    } else {
        log.info "MITORSAW skipped (--skip_mitorsaw)"
    }

    //
    // MODULE: HIPHASE (Haplotype phasing)
    // 중요: HIPHASE는 Small variant VCF + SV VCF를 사용
    // HiPhase input: (bam, bai, small_vcf_tuple, sv_vcf_tuple) + ref_fasta + ref_fasta_index
    ch_hiphase_bam = ch_aligned_bam
    ch_hiphase_small_vcf_tuple = DEEPVARIANT.out.vcf

    if (!params.skip_sawfish) {
        ch_hiphase_sv_vcf_tuple = SAWFISH_CALL.out.vcf
    } else {
        ch_hiphase_sv_vcf_tuple = channel.empty()
    }

    HIPHASE (
        ch_hiphase_bam,
        ch_hiphase_small_vcf_tuple,
        ch_hiphase_sv_vcf_tuple,
        ch_fasta.collect(),
        ch_fasta_fai.collect()
    )
    ch_versions.bind(HIPHASE.out.versions)

    //
    // MODULE: BCFTOOLS_STATS (VCF 통계)
    // nf-core/sarek 방식:
    // 1. 빈 리스트 전달 (선택적 입력 처리)
    // 2. .map으로 path만 추출 (MultiQC용)
    //
    BCFTOOLS_STATS (
        DEEPVARIANT.out.vcf.map { meta, vcf, tbi -> [meta, vcf, []] },
        channel.value([[:], []]),  // regions: 빈 리스트
        channel.value([[:], []]),  // targets: 빈 리스트
        channel.value([[:], []]),  // samples: 빈 리스트
        channel.value([[:], []]),  // exons: 빈 리스트
        channel.value([[:], []])   // fasta: 빈 리스트
    )
    // nf-core/sarek 패턴: tuple에서 path만 추출
    ch_multiqc_files = ch_multiqc_files.mix(BCFTOOLS_STATS.out.stats.map { meta, stats -> stats })
    ch_versions.bind(BCFTOOLS_STATS.out.versions_bcftools)

    //
    // MODULE: BCFTOOLS_ROH (Runs of Homozygosity)
    // --skip_roh flag로 비활성화 가능 (default: false = 활성화)
    // Input: HIPHASE phased small VCF + Reference FASTA
    //
    if (!params.skip_roh) {
        BCFTOOLS_ROH (
            HIPHASE.out.small_vcf,
            ch_fasta.collect(),
            ch_fasta_fai.collect(),
            params.roh_min_length ?: 100000,
            params.roh_min_qual ?: 20
        )
        ch_versions.bind(BCFTOOLS_ROH.out.versions)
        ch_multiqc_files = ch_multiqc_files.mix(BCFTOOLS_ROH.out.roh_bed.map { meta, bed -> bed })
    } else {
        log.info "BCFTOOLS_ROH skipped (--skip_roh)"
    }

    //
    // MODULE: FAIL READS PROCESSING (for TRGT enrichment)
    // --skip_fail_reads flag로 비활성화 가능 (default: true = 비활성화)
    // Process: bait_fail_reads → align_captured_fail_reads → subset_bam → merge with HIPHASE BAM
    // TRGT에 merged BAM 전달
    //

    // Channel for TRGT input BAM (HIPHASE BAM or merged with fail reads)
    def ch_trgt_bam
    def ch_fail_reads_merged_bam = channel.empty()

    if (params.skip_fail_reads) {
        // 명시적 skip: skip_fail_reads=true
        ch_trgt_bam = HIPHASE.out.bam
        log.info "FAIL_READS processing skipped (--skip_fail_reads)"
    } else if (params.fail_reads_bam) {
        // 실행: skip_fail_reads=false && fail_reads_bam 제공
        // Validate required parameters
        if (!params.fail_reads_bed) {
            error "fail_reads_bed is required when fail_reads_bam is provided"
        }
        if (!params.fail_reads_bait_fasta) {
            error "fail_reads_bait_fasta is required when fail_reads_bam is provided"
        }

        log.info "Processing fail reads for TRGT enrichment"

        // Create channel from fail_reads_bam parameter
        def ch_fail_reads_meta = [:]
        ch_fail_reads_meta['id'] = 'fail_reads'
        ch_fail_reads_bam_channel = channel.value([
            ch_fail_reads_meta,
            file(params.fail_reads_bam, checkIfExists: true),
            file(params.fail_reads_bam + ".bai", checkIfExists: true)
        ])

        // BAIT_FAIL_READS: Align fail reads to bait reference
        BAIT_FAIL_READS (
            ch_fail_reads_bam_channel.map { meta, bam, bai -> [meta, bam] },
            channel.value(file(params.fail_reads_bait_fasta, checkIfExists: true)),
            channel.value(file(params.fail_reads_bait_fasta + ".fai", checkIfExists: true))
        )
        ch_versions.bind(BAIT_FAIL_READS.out.versions)

        // ALIGN_CAPTURED_FAIL_READS: Re-align captured reads to actual reference
        ALIGN_CAPTURED_FAIL_READS (
            BAIT_FAIL_READS.out.aligned_bam,
            ch_fasta.collect(),
            ch_fasta_fai.collect()
        )
        ch_versions.bind(ALIGN_CAPTURED_FAIL_READS.out.versions)

        // SUBSET_BAM: Subset to BED regions
        SUBSET_BAM (
            ALIGN_CAPTURED_FAIL_READS.out.aligned_bam,
            channel.value(file(params.fail_reads_bed, checkIfExists: true)),
            ch_fasta_fai.collect()
        )
        ch_versions.bind(SUBSET_BAM.out.subset_bam)

        // SAMTOOLS_MERGE: Merge HIPHASE BAM with fail_reads BAM
        def ch_merge_meta = [:]
        ch_merge_meta['id'] = 'merged_hiphase_failreads'
        ch_merge_bams = HIPHASE.out.bam
            .mix(SUBSET_BAM.out.subset_bam)
            .map { meta, bam, bai -> bam }
            .collect()
            .map { bams ->
                [ch_merge_meta, bams]
            }

        SAMTOOLS_MERGE (
            ch_merge_bams,
            'merged_hiphase_failreads'
        )
        ch_versions.bind(SAMTOOLS_MERGE.out.merged_bam)

        // Use merged BAM for TRGT
        ch_trgt_bam = SAMTOOLS_MERGE.out.merged_bam
        ch_fail_reads_merged_bam = SAMTOOLS_MERGE.out.merged_bam
        log.info "Using merged HIPHASE + fail_reads BAM for TRGT"
    } else {
        // skip_fail_reads=false 인데 fail_reads_bam이 없는 경우
        ch_trgt_bam = HIPHASE.out.bam
        log.warn "FAIL_READS: skip_fail_reads is false, but fail_reads_bam not provided. Using HIPHASE BAM only."
    }

    //
    // MODULE: TRGT (Tandem repeat genotyping)
    // TRGT input: tuple(meta, bam, bai) + ref_fasta + ref_fasta_index + trgt_catalog + expected_male_bed + expected_female_bed
    // Uses merged BAM (HIPHASE + fail_reads) or HIPHASE BAM only
    //

    TRGT (
        ch_trgt_bam,
        ch_fasta.collect(),
        ch_fasta_fai.collect(),
        channel.value(file(params.trgt_catalog, checkIfExists: true)),
        channel.value(file(params.expected_male_bed, checkIfExists: true)),
        channel.value(file(params.expected_female_bed, checkIfExists: true))
    )
    ch_versions.bind(TRGT.out.versions)

    //
    // OPTIONAL MODULES (skip 파라미터에 따라 조건부 실행)
    //

    //
    // MODULE: PBSTARPHASE (Star-based phasing)
    // --skip_pbstarphase flag로 비활성화 가능 (default: false = 활성화)
    // Input: HIPHASE BAM + Small VCF + Small VCF index + SV VCF + SV VCF index
    //
    if (!params.skip_pbstarphase) {
        PBSTARPHASE (
            HIPHASE.out.bam,
            HIPHASE.out.small_vcf,
            HIPHASE.out.sv_vcf,
            ch_fasta.collect()
        )
        ch_versions.bind(PBSTARPHASE.out.versions)
    } else {
        log.info "PBSTARPHASE skipped (--skip_pbstarphase)"
    }

    //
    // MODULE: METHYLATION_PILEUP (CpG methylation scores 생성)
    // HiFi BAM의 MM/ML 태그에서 5mC methylation 정보 추출
    // Tool: aligned_bam_to_cpg_scores (pb-cpg-tools)
    // --skip_methbat flag로 비활성화 가능
    //
    if (!params.skip_methbat) {
        METHYLATION_PILEUP (
            HIPHASE.out.bam,
            ch_fasta.collect()
        )
        ch_versions.bind(METHYLATION_PILEUP.out.versions)
    }

    //
    // MODULE: METHBAT (Methylation analysis)
    // --skip_methbat flag로 비활성화 가능 (default: false = 활성화)
    // Input: CpG pileup BED.gz + index + Region TSV
    //
    if (!params.skip_methbat) {
        // METHYLATION_PILEUP 출력 tuple을 하나로 합치기
        // ch_methbat_regions는 단일 파일이므로 .combine()로 모든 sample에 적용
        def ch_methbat_input = METHYLATION_PILEUP.out.bed
            .join(METHYLATION_PILEUP.out.bed_index, by: 0)
            .combine(ch_methbat_regions)
            .map { meta, bed_gz, bed_gz_tbi, region_tsv -> [meta, bed_gz, bed_gz_tbi, region_tsv] }

        METHBAT (ch_methbat_input)
        ch_versions.bind(METHBAT.out.versions)
    } else {
        log.info "METHBAT skipped (--skip_methbat)"
    }

    //
    // MODULE: PHARMCAT (Pharmacogenomics analysis)
    // --skip_pharmcat flag로 비활성화 가능 (default: false = 활성화)
    // Input: HIPHASE BAM + VCF + PharmCAT positions VCF + PBSTARPHASE TSV
    // Note: PHARMCAT requires PBSTARPHASE TSV, so both should be skipped together
    //
    if (!params.skip_pharmcat && !params.skip_pbstarphase) {
        // PBSTARPHASE TSV에서 파일만 추출 (meta 제거)
        def ch_pbstarphase_tsv = PBSTARPHASE.out.tsv.map { meta, tsv -> tsv }

        PHARMCAT (
            HIPHASE.out.bam,
            HIPHASE.out.small_vcf,
            ch_fasta.collect(),
            ch_fasta_fai.collect(),
            ch_pharmcat_positions,
            ch_pharmcat_positions_index,
            ch_pbstarphase_tsv
        )
        ch_versions.bind(PHARMCAT.out.versions)
    } else if (params.skip_pbstarphase && !params.skip_pharmcat) {
        log.warn "PHARMCAT requires PBSTARPHASE (--skip_pharmcat cannot be used with --skip_pbstarphase)"
        log.info "PHARMCAT skipped (--skip_pbstarphase)"
    } else {
        log.info "PHARMCAT skipped (--skip_pharmcat)"
    }

    //
    // MODULE: TERTIARY ANALYSIS (Variant Filtering & Annotation)
    // --skip_tertiary flag로 비활성화 가능 (default: true = 비활성화)
    // Input: HIPHASE small VCF, sample metadata, lookup files
    //
    if (!params.skip_tertiary) {
        // Tertiary analysis resources
        ch_tertiary_gff = channel.value(file("/ess/dlstibm/home/minmin/project/HiFi-human-WGS-WDL__v3.2.0/resources/hifi-wdl-resources-v3.1.0/GRCh38/ensembl.GRCh38.101.reformatted.gff3.gz", checkIfExists: true))
        ch_tertiary_lof = channel.value(file("/ess/dlstibm/home/minmin/project/HiFi-human-WGS-WDL__v3.2.0/resources/hifi-wdl-resources-v3.1.0/slivar/lof.gnomadv4p1.lookup", checkIfExists: true))
        ch_tertiary_clinvar = channel.value(file("/ess/dlstibm/home/minmin/project/HiFi-human-WGS-WDL__v3.2.0/resources/hifi-wdl-resources-v3.1.0/slivar/clinvar_gene_desc.20250618T144412.txt", checkIfExists: true))
        ch_tertiary_js = channel.value(file("/ess/dlstibm/home/minmin/project/HiFi-human-WGS-WDL__v3.2.0/resources/hifi-wdl-resources-v3.1.0/slivar/slivar-functions.v0.2.8.js", checkIfExists: true))
        ch_tertiary_gnotate = channel.value([
            file("/ess/dlstibm/home/minmin/project/HiFi-human-WGS-WDL__v3.2.0/resources/hifi-wdl-resources-v3.1.0/GRCh38/slivar_gnotate/gnomad.hg38.v4.1.custom.v1.zip", checkIfExists: true),
            file("/ess/dlstibm/home/minmin/project/HiFi-human-WGS-WDL__v3.2.0/resources/hifi-wdl-resources-v3.1.0/GRCh38/slivar_gnotate/CoLoRSdb.GRCh38.v1.2.0.deepvariant.glnexus.zip", checkIfExists: true)
        ])

        // Create empty sample metadata for singleton (no pedigree)
        ch_sample_metadata = channel.value([["1", "sample1", "0", "0", "0", "0", "s1"]])

        // WRITE_PHRANK: Calculate Phrank scores
        WRITE_PHRANK (
            params.phenotypes ?: "HP:0000001"
        )
        ch_versions.bind(WRITE_PHRANK.out.versions)

        // SLIVAR_FILTER: Filter and annotate small variants
        SLIVAR_FILTER (
            HIPHASE.out.small_vcf,
            ch_sample_metadata,
            WRITE_PHRANK.out.phrank_lookup,
            ch_fasta.collect(),
            ch_fasta_fai.collect(),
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
        ch_versions.bind(SLIVAR_FILTER.out.versions)

        // SVPACK_FILTER: Filter and annotate structural variants
        // SVPACK는 SV VCF를 필터링하고 annotation 추가
        if (!params.skip_svpack && !params.skip_sawfish) {
            // SVpack population resources
            // Reference: WDL tertiary_map uses sv_pop_vcfs directory
            ch_svpack_pop1_vcf = channel.value(file("${params.genome_base}/sv_pop_vcfs/gnomad.v4.1.sv.sites.pass.vcf.gz", checkIfExists: true))
            ch_svpack_pop1_index = channel.value(file("${params.genome_base}/sv_pop_vcfs/gnomad.v4.1.sv.sites.pass.vcf.gz.tbi", checkIfExists: true))
            ch_svpack_pop2_vcf = channel.value(file("${params.genome_base}/sv_pop_vcfs/CoLoRSdb.GRCh38.v1.2.0.pbsv.jasmine.vcf.gz", checkIfExists: true))
            ch_svpack_pop2_index = channel.value(file("${params.genome_base}/sv_pop_vcfs/CoLoRSdb.GRCh38.v1.2.0.pbsv.jasmine.vcf.gz.tbi", checkIfExists: true))

            SVPACK_FILTER (
                SAWFISH_CALL.out.vcf,
                ch_sample_metadata,
                ch_tertiary_lof,
                ch_tertiary_clinvar,
                WRITE_PHRANK.out.phrank_lookup,
                ch_tertiary_gff,
                ch_svpack_pop1_vcf.collect(),
                ch_svpack_pop1_index.collect(),
                ch_svpack_pop2_vcf.collect(),
                ch_svpack_pop2_index.collect()
            )
            ch_versions.bind(SVPACK_FILTER.out.versions)
        } else if (params.skip_sawfish && !params.skip_svpack) {
            log.warn "SVPACK_FILTER requires SAWFISH_CALL (--skip_svpack cannot be used with --skip_sawfish)"
            log.info "SVPACK_FILTER skipped (--skip_sawfish)"
        } else {
            log.info "SVPACK_FILTER skipped (--skip_svpack)"
        }
    } else {
        log.info "TERTIARY ANALYSIS skipped (--skip_tertiary)"
    }

    //
    // Collate and save software versions
    //
    // workflow 버전 문자열 생성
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
            // process name에서 마지막 부분만 추출 (예: "NFCORE:HIFIHUMANWGS:SAMTOOLS_FLAGSTAT" → "SAMTOOLS_FLAGSTAT")
            def process_name = process[process.lastIndexOf(':')+1..-1]
            "  ${process_name}:\n    ${tool}: ${version}"
        }
        // workflow 버전 추가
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


    //
    // MODULE: MultiQC
    //
    ch_multiqc_config        = channel.fromPath(
        "$projectDir/assets/multiqc_config.yml", checkIfExists: true)
    ch_multiqc_custom_config = params.multiqc_config ?
        channel.fromPath(params.multiqc_config, checkIfExists: true) :
        channel.empty()
    ch_multiqc_logo          = params.multiqc_logo ?
        channel.fromPath(params.multiqc_logo, checkIfExists: true) :
        channel.empty()

    summary_params      = paramsSummaryMap(
        workflow, parameters_schema: "nextflow_schema.json")
    ch_workflow_summary = channel.value(paramsSummaryMultiqc(summary_params))
    ch_multiqc_files = ch_multiqc_files.mix(
        ch_workflow_summary.collectFile(name: 'workflow_summary_mqc.yaml'))
    ch_multiqc_custom_methods_description = params.multiqc_methods_description ?
        file(params.multiqc_methods_description, checkIfExists: true) :
        file("$projectDir/assets/methods_description_template.yml", checkIfExists: true)
    ch_methods_description                = channel.value(
        methodsDescriptionText(ch_multiqc_custom_methods_description))

    ch_multiqc_files = ch_multiqc_files.mix(ch_collated_versions)
    ch_multiqc_files = ch_multiqc_files.mix(
        ch_methods_description.collectFile(
            name: 'methods_description_mqc.yaml',
            sort: true
        )
    )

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
    aligned_bam    = PBMM2_ALIGN.out.bam
    small_vcf      = DEEPVARIANT.out.vcf
    gvcf           = DEEPVARIANT.out.gvcf
    paraphase_bam  = PARAPHASE.out.bam
    paraphase_vcf  = PARAPHASE.out.vcf
    hiphase_bam    = HIPHASE.out.bam
    hiphase_small_vcf = HIPHASE.out.small_vcf
    hiphase_sv_vcf    = HIPHASE.out.sv_vcf
    trgt_vcf       = TRGT.out.vcf
    // Sawfish outputs
    sv_vcf         = !params.skip_sawfish ? SAWFISH_CALL.out.vcf : channel.empty()
    // Mitorsaw outputs
    mitorsaw_vcf   = params.skip_mitorsaw ? channel.empty() : MITORSAW.out.vcf
    mitorsaw_stats = params.skip_mitorsaw ? channel.empty() : MITORSAW.out.hap_stats
    // Optional modules (skip 파라미터로 제어)
    pbstarphase_json = params.skip_pbstarphase ? channel.empty() : PBSTARPHASE.out.json
    pbstarphase_tsv  = params.skip_pbstarphase ? channel.empty() : PBSTARPHASE.out.tsv
    methbat_profile  = params.skip_methbat ? channel.empty() : METHBAT.out.profile
    pharmcat_report  = params.skip_pharmcat ? channel.empty() : PHARMCAT.out.report_html
    // Tertiary analysis outputs (skip_tertiary 파라미터로 제어)
    tertiary_filtered_vcf = params.skip_tertiary ? channel.empty() : SLIVAR_FILTER.out.filtered_vcf
    tertiary_compound_het_vcf = params.skip_tertiary ? channel.empty() : SLIVAR_FILTER.out.compound_het_vcf
    tertiary_filtered_tsv = params.skip_tertiary ? channel.empty() : SLIVAR_FILTER.out.filtered_tsv
    tertiary_compound_het_tsv = params.skip_tertiary ? channel.empty() : SLIVAR_FILTER.out.compound_het_tsv
    // SVPACK_FILTER outputs (skip_svpack 파라미터로 제어)
    svpack_filtered_vcf = params.skip_svpack || params.skip_tertiary || params.skip_sawfish ? channel.empty() : SVPACK_FILTER.out.filtered_vcf
    // BCFTOOLS_ROH outputs (skip_roh 파라미터로 제어)
    roh_out = params.skip_roh ? channel.empty() : BCFTOOLS_ROH.out.roh_out
    roh_bed = params.skip_roh ? channel.empty() : BCFTOOLS_ROH.out.roh_bed
    // Fail reads processing outputs (skip_fail_reads 파라미터로 제어)
    fail_reads_merged_bam = params.skip_fail_reads ? channel.empty() : ch_fail_reads_merged_bam

}

/*
~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~
    THE END
~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~
*/
