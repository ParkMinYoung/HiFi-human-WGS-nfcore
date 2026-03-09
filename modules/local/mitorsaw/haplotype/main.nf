process MITORSAW {
    tag "$meta.id"
    label 'process_medium'

    container "quay.io/pacbio/mitorsaw@sha256:d0e47fb84e6e962f01a754d1052a24e550694646c0d4afb056c0e3fd7ace7a0d"

    input:
    tuple val(meta), path(bam), path(bai)
    path ref_fasta
    path ref_fasta_index

    output:
    tuple val(meta), path("${meta.id}.mitorsaw.vcf.gz"), path("${meta.id}.mitorsaw.vcf.gz.tbi"), emit: vcf
    path "${meta.id}.mitorsaw.json", emit: hap_stats
    path "versions.yml", emit: versions

    script:
    """
    mitorsaw --version

    mitorsaw haplotype \\
        --reference ${ref_fasta} \\
        --bam ${bam} \\
        --output-vcf ${meta.id}.mitorsaw.vcf.gz \\
        --output-hap-stats ${meta.id}.mitorsaw.json

    tabix -f ${meta.id}.mitorsaw.vcf.gz

    cat <<-END_VERSIONS > versions.yml
    "${task.process}":
        mitorsaw: \$(mitorsaw --version 2>&1 || echo "unknown")
    END_VERSIONS
    """

    stub:
    """
    touch ${meta.id}.mitorsaw.vcf.gz
    touch ${meta.id}.mitorsaw.vcf.gz.tbi
    touch ${meta.id}.mitorsaw.json

    cat <<-END_VERSIONS > versions.yml
    "${task.process}":
        mitorsaw: 1.0.0
    END_VERSIONS
    """
}
