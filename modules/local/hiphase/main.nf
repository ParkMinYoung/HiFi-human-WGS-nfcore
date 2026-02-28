process HIPHASE {
    tag "$meta.id"
    label 'process_high'

    container "quay.io/pacbio/hiphase:1.6.0_build1"

    input:
    tuple val(meta), path(bam), path(bai), path(vcf), path(vcf_tbi)
    path ref_fasta
    path ref_fasta_index

    output:
    tuple val(meta), path("${meta.id}.hiphase.bam"), path("${meta.id}.hiphase.bam.bai"), emit: bam
    tuple val(meta), path("${meta.id}.hiphase.vcf.gz"), path("${meta.id}.hiphase.vcf.gz.tbi"), emit: vcf
    path "${meta.id}.hiphase.stats.json", emit: stats
    path "${meta.id}.hiphase.blocks.json", emit: blocks
    path "${meta.id}.hiphase.summary.json", emit: summary
    path "versions.yml", emit: versions

    script:
    """
    hiphase \\
        --sample-name ${meta.id} \\
        --bam ${bam} \\
        --vcf ${vcf} \\
        --reference ${ref_fasta} \\
        --output-bam ${meta.id}.hiphase.bam \\
        --output-vcf ${meta.id}.hiphase.vcf.gz \\
        --stats-file ${meta.id}.hiphase.stats.json \\
        --blocks-file ${meta.id}.hiphase.blocks.json \\
        --summary-file ${meta.id}.hiphase.summary.json

    samtools index ${meta.id}.hiphase.bam
    tabix -f ${meta.id}.hiphase.vcf.gz

    cat <<-END_VERSIONS > versions.yml
    "${task.process}":
        hiphase: \$(hiphase --version 2>&1 | grep -o 'hiphase [0-9.]*' | cut -d' ' -f2)
    END_VERSIONS
    """

    stub:
    """
    # Stub: 더미 파일 생성
    touch ${meta.id}.hiphase.bam
    touch ${meta.id}.hiphase.bam.bai
    touch ${meta.id}.hiphase.vcf.gz
    touch ${meta.id}.hiphase.vcf.gz.tbi
    touch ${meta.id}.hiphase.stats.json
    touch ${meta.id}.hiphase.blocks.json
    touch ${meta.id}.hiphase.summary.json

    cat <<-END_VERSIONS > versions.yml
    "${task.process}":
        hiphase: 1.5.0
    END_VERSIONS
    """
}
