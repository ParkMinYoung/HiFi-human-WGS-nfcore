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
include { DEEPVARIANT            } from '../modules/local/deepvariant/main'
include { PBMM2_ALIGN            } from '../modules/local/pbmm2/align/main'
include { PARAPHASE              } from '../modules/local/paraphase/main'
include { HIPHASE                } from '../modules/local/hiphase/main'
include { TRGT                   } from '../modules/local/trgt/main'
include { METHYLATION_PILEUP     } from '../modules/local/methylation_pileup/main'
include { PBSTARPHASE            } from '../modules/local/pbstarphase/main'
include { METHBAT                } from '../modules/local/methbat/main'
include { PHARMCAT               } from '../modules/local/pharmcat/main'
include { MULTIQC                } from '../modules/nf-core/multiqc/main'
include { paramsSummaryMap       } from 'plugin/nf-schema'
include { paramsSummaryMultiqc   } from '../subworkflows/nf-core/utils_nfcore_pipeline'
include { methodsDescriptionText } from '../subworkflows/local/utils_nfcore_hifihumanwgs_pipeline'

/*
~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~
    RUN MAIN WORKFLOW - SINGLETON WORKFLOW
~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~
*/

workflow HIFIHUMANWGS {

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

    // BAM index 생성
    // BAM + BAI tuple 생성을 위한 map으로 의존성 강제
    SAMTOOLS_INDEX (
        PBMM2_ALIGN.out.bam.map { meta, bam, bai -> [[id: meta.id], bam] }
    )
    ch_versions.bind(SAMTOOLS_INDEX.out.versions_samtools)

    // Alignment 채널 - 모든 downstream process에서 사용
    def ch_aligned_bam = PBMM2_ALIGN.out.bam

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
    // MODULE: HIPHASE (Haplotype phasing)
    // 중요: HIPHASE는 DEEPVARIANT VCF를 사용 (PARAPHASE VCF가 아님)
    // HiPhase input: tuple(meta, bam, bai, vcf, vcf_tbi) + ref_fasta + ref_fasta_index
    // ch_aligned_bam 사용 (SAMTOOLS_INDEX 완료 후)
    //
    ch_hiphase_input = ch_aligned_bam
        .join(DEEPVARIANT.out.vcf, by: 0)
        .map { meta, bam, bai, vcf, tbi -> [meta, bam, bai, vcf, tbi] }

    HIPHASE (
        ch_hiphase_input,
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
    // MODULE: TRGT (Tandem repeat genotyping)
    // TRGT input: tuple(meta, bam, bai) + ref_fasta + ref_fasta_index + trgt_catalog + expected_male_bed + expected_female_bed
    // HIPHASE phased BAM 사용
    //
    TRGT (
        HIPHASE.out.bam,
        ch_fasta.collect(),
        ch_fasta_fai.collect(),
        channel.value(file(params.trgt_catalog, checkIfExists: false)),
        channel.value(file(params.expected_male_bed, checkIfExists: false)),
        channel.value(file(params.expected_female_bed, checkIfExists: false))
    )
    ch_versions.bind(TRGT.out.versions)

    //
    // OPTIONAL MODULES (skip 파라미터에 따라 조건부 실행)
    //

    //
    // MODULE: PBSTARPHASE (Star-based phasing)
    // --skip_pbstarphase flag로 비활성화 가능 (default: false = 활성화)
    // Input: HIPHASE BAM + VCF
    //
    if (!params.skip_pbstarphase) {
        PBSTARPHASE (
            HIPHASE.out.bam,
            HIPHASE.out.vcf.map { meta, vcf, tbi -> vcf },
            HIPHASE.out.vcf.map { meta, vcf, tbi -> tbi },
            ch_fasta.collect()
        )
        ch_versions.bind(PBSTARPHASE.out.versions)
    } else {
        log.info "PBSTARPHASE skipped (--skip_pbstarphase)"
    }

    //
    // MODULE: METHYLATION_PILEUP (Methylation pileup 생성)
    // HiFi BAM의 MM/ML 태그에서 methylation 정보 추출
    // CpG island region에 한정하여 분석
    // --skip_methbat flag로 비활성화 가능
    //
    if (!params.skip_methbat) {
        def ch_cpg_islands = params.methbat_cpg_islands ? file(params.methbat_cpg_islands) : file('/dev/null')

        METHYLATION_PILEUP (
            HIPHASE.out.bam,
            ch_cpg_islands,
            ch_fasta.collect()
        )
        ch_versions.bind(METHYLATION_PILEUP.out.versions)
    }

    //
    // MODULE: METHBAT (Methylation analysis)
    // --skip_methbat flag로 비활성화 가능 (default: false = 활성화)
    // Input: Methylation pileup BEDs
    //
    if (!params.skip_methbat) {
        METHBAT (
            HIPHASE.out.bam.map { meta, bam, bai -> tuple(meta) },
            METHYLATION_PILEUP.out.bed.map { meta, bed -> bed }
        )
        ch_versions.bind(METHBAT.out.versions)
    } else {
        log.info "METHBAT skipped (--skip_methbat)"
    }

    //
    // MODULE: PHARMCAT (Pharmacogenomics analysis)
    // --skip_pharmcat flag로 비활성화 가능 (default: false = 활성화)
    // Input: HIPHASE BAM + VCF
    //
    if (!params.skip_pharmcat) {
        def pharmcat_positions = params.pharmcat_positions_vcf ? file(params.pharmcat_positions_vcf) : file('/dev/null')

        PHARMCAT (
            HIPHASE.out.bam,
            HIPHASE.out.vcf.map { meta, vcf, tbi -> vcf },
            HIPHASE.out.vcf.map { meta, vcf, tbi -> tbi },
            ch_fasta.collect(),
            channel.value(pharmcat_positions)
        )
        ch_versions.bind(PHARMCAT.out.versions)
    } else {
        log.info "PHARMCAT skipped (--skip_pharmcat)"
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
    multiqc_report = MULTIQC.out.report.toList() // channel: /path/to/multiqc_report.html
    versions       = ch_collated_versions.toList() // channel: [ path(versions.yml) ]
    aligned_bam    = PBMM2_ALIGN.out.bam         // channel: [ meta, bam, bai ]
    small_vcf      = DEEPVARIANT.out.vcf         // channel: [ meta, vcf, tbi ]
    gvcf           = DEEPVARIANT.out.gvcf        // channel: [ meta, gvcf, tbi ]
    paraphase_bam  = PARAPHASE.out.bam           // channel: [ meta, bam, bai ]
    paraphase_vcf  = PARAPHASE.out.vcf           // channel: [ meta, vcf, tbi ]
    hiphase_bam    = HIPHASE.out.bam             // channel: [ meta, bam, bai ]
    hiphase_vcf    = HIPHASE.out.vcf             // channel: [ meta, vcf, tbi ]
    trgt_vcf       = TRGT.out.vcf                // channel: [ meta, vcf, tbi ]
    // Optional modules (skip 파라미터로 제어)
    pbstarphase_json = params.skip_pbstarphase ? channel.empty() : PBSTARPHASE.out.json
    pbstarphase_tsv  = params.skip_pbstarphase ? channel.empty() : PBSTARPHASE.out.tsv
    methbat_profile  = params.skip_methbat ? channel.empty() : METHBAT.out.profile
    pharmcat_report  = params.skip_pharmcat ? channel.empty() : PHARMCAT.out.report_html

}

/*
~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~
    THE END
~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~
*/
