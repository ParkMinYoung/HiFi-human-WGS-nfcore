process SAMTOOLS_MERGE {
    tag "$meta.id"
    label 'process_high'

    container "quay.io/biocontainers/samtools:1.21--hdfd2134af6859279409e2c72214a4aded1b1d87d769"

    input:
    tuple val(meta), path(bams)
    val out_prefix

    output:
    tuple val(meta), path("${out_prefix}.bam"), path("${out_prefix}.bam.bai"), emit: merged_bam
    path "versions.yml", emit: versions

    script:
    """
    # Build input BAM list
    bam_list=$(printf '%s\n' ${bams} | tr ' ' '\n')

    # Merge BAMs
    samtools merge \\
        --threads ${task.cpus} \\
        ${out_prefix}.bam \\
        \${bam_list}

    # Index merged BAM
    samtools index ${out_prefix}.bam.bai

    cat <<-END_VERSIONS > versions.yml
    "${task.process}":
        samtools: \$(samtools --version 2>&1 | head -1 || echo "unknown")
    END_VERSIONS
    """
}
