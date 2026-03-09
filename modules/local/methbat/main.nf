process METHBAT {
    tag "$meta.id"
    label 'process_medium'

    container "quay.io/pacbio/methbat@sha256:54a74389cf8ac485e8f34522d48e05880c01245e9aaf4dec6a6eddf25ee2c550"

    input:
    tuple val(meta), path(methylation_bed_gz), path(methylation_bed_gz_tbi), path(region_tsv)

    output:
    tuple val(meta), path("${meta.id}.methbat.profile.tsv"), emit: profile
    path "versions.yml", emit: versions

    script:
    """
    # METHBAT: Methylation analysis
    # Reference: https://github.com/pacbio/methbat

    methbat --version

    # Input: {prefix}.cpg_pileup.combined.bed.gz (bgzip 압축된 BED 파일)
    # methbat는 압축되지 않은 combined.bed 파일을 기대하므로 압축 해제 필요

    # bed.gz 파일 압축 해제 (실제 decompression)
    BED_FILE=\$(basename ${methylation_bed_gz} .gz)
    gunzip -c ${methylation_bed_gz} > \${BED_FILE}

    # Run methbat profile
    # Note: input-prefix에서 .cpg_pileup 부분 제거 필요
    # WDL: sample.cpg_pileup → methbat는 "sample"만 사용
    INPUT_PREFIX="\${BED_FILE%.combined.bed}"

    methbat profile \\
        --input-prefix \${INPUT_PREFIX} \\
        --input-regions ${region_tsv} \\
        --output-region-profile ${meta.id}.methbat.profile.tsv

    # Count methylation status (for QC)
    awk '\$5=="Methylated" {print}' ${meta.id}.methbat.profile.tsv | wc -l > methylated_count.txt
    awk '\$5=="Unmethylated" {print}' ${meta.id}.methbat.profile.tsv | wc -l > unmethylated_count.txt
    awk '\$5=="AlleleSpecificMethylation" {print}' ${meta.id}.methbat.profile.tsv | wc -l > asm_count.txt

    echo "Methylated: \$(cat methylated_count.txt)"
    echo "Unmethylated: \$(cat unmethylated_count.txt)"
    echo "ASM: \$(cat asm_count.txt)"

    cat <<-END_VERSIONS > versions.yml
    "${task.process}":
        methbat: \$(methbat --version 2>&1 | awk '{print \$2}')
    END_VERSIONS
    """

    stub:
    """
    touch ${meta.id}.methbat.profile.tsv

    cat <<-END_VERSIONS > versions.yml
    "${task.process}":
        methbat: 1.0.0
    END_VERSIONS
    """
}
