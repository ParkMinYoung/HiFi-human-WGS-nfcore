process PBMM2_ALIGN {
    tag "$meta.id"
    label 'process_max'

    container "quay.io/pacbio/pbmm2@sha256:5f3f4d1f5dbea5cd4c388ee26b2fecbbb7dbcef449343633e039dca3d3725859"

    input:
    tuple val(meta), path(bam)
    path ref_fasta
    path ref_fasta_index
    val ref_name

    output:
    tuple val(meta), path("${meta.id}.aligned.bam"), path("${meta.id}.aligned.bam.bai"), emit: bam
    path "versions.yml", emit: versions

    script:
    """
    pbmm2 align \\
        --num-threads ${task.cpus} \\
        --sort-memory 4G \\
        --preset HIFI \\
        --sample ${meta.id} \\
        --log-level INFO \\
        --sort \\
        ${ref_fasta} \\
        ${bam} \\
        ${meta.id}.aligned.bam

    cat <<-END_VERSIONS > versions.yml
    "${task.process}":
        pbmm2: \$(pbmm2 --version 2>&1 | grep -o 'pbmm2 [0-9.]*' | cut -d' ' -f2 || echo "unknown")
    END_VERSIONS
    """

    stub:
    """
    # Stub: 더미 파일 생성 (빠른 테스트용)
    touch ${meta.id}.aligned.bam
    touch ${meta.id}.aligned.bam.bai

    cat <<-END_VERSIONS > versions.yml
    "${task.process}":
        pbmm2: 1.17.0
    END_VERSIONS
    """
}
