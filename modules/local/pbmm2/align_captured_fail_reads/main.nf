process ALIGN_CAPTURED_FAIL_READS {
    tag "$meta.id"
    label 'process_high'

    container "quay.io/pacbio/pbmm2@sha256:5b821c6ad5e6e4c2391623ee757bc15c69ad9b72dcf9fb12b94d8eefb9cd610"

    input:
    tuple val(meta), path(bam), path(bai)
    path ref_fasta
    path ref_fasta_index

    output:
    tuple val(meta), path("${meta.id}.captured.bam"), path("${meta.id}.captured.bam.bai"), emit: aligned_bam
    path "versions.yml", emit: versions

    script:
    """
    set -euo pipefail

    pbmm2 align \\
        --bam \\
        --ref ${ref_fasta} \\
        --output ${meta.id}.captured.bam \\
        --sort \\
        --num-threads ${task.cpus}

    # Index the aligned BAM
    samtools index ${meta.id}.captured.bam

    cat <<-END_VERSIONS > versions.yml
    "${task.process}":
        pbmm2: \$(pbmm2 --version 2>&1 | head -1 || echo "unknown")
        samtools: \$(samtools --version 2>&1 | head -1 || echo "unknown")
    END_VERSIONS
    """
}
