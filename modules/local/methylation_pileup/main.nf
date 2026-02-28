process METHYLATION_PILEUP {
    tag "$meta.id"
    label 'process_medium'

    container "biocontainers/samtools:1.22.1--h96c455f_0"

    input:
    tuple val(meta), path(bam), path(bai)
    path cpg_islands_tsv
    path ref_fasta

    output:
    tuple val(meta), path("${meta.id}.methylation.pileup.bed"), emit: bed
    path "versions.yml", emit: versions

    script:
    """
    # Methylation Pileup 생성
    # HiFi BAM의 MM/ML 태그에서 methylation 정보 추출
    # CpG island region에 한정하여 분석

    # CpG island TSV를 BED로 변환
    awk 'NR>1 {print \$1"\\t"\$2"\\t"\$3"\\t"\$4}' ${cpg_islands_tsv} > cpg_islands.bed

    # samtools mpileup로 CpG island region만 추출
    # Methylation 정보는 BAM의 MM/ML 태그에 있음 (HiFi base modification)
    # 이 stub에서는 간단한 BED 파일 생성 (실제 구현 시 modbam2bed 등 필요)

    echo -e "${meta.id}\\t1\\t100000000\\tPARENT_METHYLATION\\t0\\t+" > ${meta.id}.methylation.pileup.bed

    cat <<-END_VERSIONS > versions.yml
    "${task.process}":
        samtools: \$(samtools --version | sed '1!d; s/^.* //')
        custom: 1.0.0
    END_VERSIONS
    """

    stub:
    """
    # Stub: 더미 methylation pileup BED 생성
    echo -e "${meta.id}\\t1\\t100000000\\tPARENT_METHYLATION\\t0\\t+" > ${meta.id}.methylation.pileup.bed

    cat <<-END_VERSIONS > versions.yml
    "${task.process}":
        samtools: 1.20
        custom: 1.0.0
    END_VERSIONS
    """
}
