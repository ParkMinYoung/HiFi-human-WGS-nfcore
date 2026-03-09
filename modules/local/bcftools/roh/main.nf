process BCFTOOLS_ROH {
    tag "$meta.id"
    label 'process_low'

    container "quay.io/biocontainers/bcftools:1.21--h8b25389_0"

    input:
    tuple val(meta), path(vcf), path(vcf_tbi)
    path ref_fasta
    path ref_fasta_index
    val min_length
    val min_qual

    output:
    tuple val(meta), path("${meta.id}.bcftools_roh.out"), emit: roh_out
    tuple val(meta), path("${meta.id}.bcftools_roh.bed"), emit: roh_bed
    path "versions.yml", emit: versions

    script:
    """
    set -euo pipefail

    bcftools --version

    # Run bcftools roh
    bcftools roh \\
        --threads ${task.cpus} \\
        --AF-dflt 0.4 \\
        ${vcf} \\
    > ${meta.id}.bcftools_roh.out

    # Convert roh output to BED file, filtering for length and quality
    # Use awk to filter and convert to BED format
    # roh.out format: [Region, Start, End, Length(kb), Quality, N_markers, ...]
    awk -v min_length=${min_length} -v min_qual=${min_qual} \\
        'BEGIN {OFS="\\t"}
         NR>1 {  # Skip header
             region = \$1
             start = \$2
             end = \$3
             length_kb = \$4
             quality = \$5

             # Filter by length and quality
             if (length_kb >= (min_length / 1000) && quality >= min_qual) {
                 # BED format: chrom, start (0-based), end, name, score, strand
                 name = region "_" start "_" end
                 printf "%s\\t%d\\t%d\\t%s\\t%.2f\\t+\\n", region, start, end, name, quality
             }
         }' ${meta.id}.bcftools_roh.out > ${meta.id}.bcftools_roh.bed

    cat <<-END_VERSIONS > versions.yml
    "${task.process}":
        bcftools: \$(bcftools --version 2>&1 | head -1 || echo "unknown")
    END_VERSIONS
    """
}
