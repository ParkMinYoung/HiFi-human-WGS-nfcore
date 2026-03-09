process SUBSET_BAM {
    tag "$meta.id"
    label 'process_medium'

    container "quay.io/biocontainers/samtools:1.21--hdfd2134af6859279409e2c72214a4aded1b1d87d769"

    input:
    tuple val(meta), path(bam), path(bai)
    path bed
    path ref_fasta_index

    output:
    tuple val(meta), path("${meta.id}.subset.bam"), path("${meta.id}.subset.bam.bai"), emit: subset_bam
    path "versions.yml", emit: versions

    script:
    """
    set -euo pipefail

    # Subset BAM to BED regions
    samtools view \\
        -b ${bed} \\
        -o ${meta.id}.subset.bam \\
        ${bam}

    # Index the subset BAM
    samtools index ${meta.id}.subset.bam

    cat <<-END_VERSIONS > versions.yml
    "${task.process}":
        samtools: \$(samtools --version 2>&1 | head -1 || echo "unknown")
    END_VERSIONS
    """
}
