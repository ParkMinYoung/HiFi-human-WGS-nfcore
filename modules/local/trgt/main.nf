process TRGT {
    tag "$meta.id"
    label 'process_high'

    container "quay.io/pacbio/trgt@sha256:be0ed7c173d221bd84e360b2b056e2abbecadd07ed86ffd4883a5cecca7a1e57"

    input:
    tuple val(meta), path(bam), path(bai)
    path ref_fasta
    path ref_fasta_index
    path trgt_catalog
    path expected_male_bed
    path expected_female_bed

    output:
    tuple val(meta), path("${meta.id}.trgt.sorted.vcf.gz"), path("${meta.id}.trgt.sorted.vcf.gz.tbi"), emit: vcf
    tuple val(meta), path("${meta.id}.trgt.spanning.sorted.bam"), path("${meta.id}.trgt.spanning.sorted.bam.bai"), emit: spanning_bam
    path "versions.yml", emit: versions

    script:
    def karyotype = meta.sex == "MALE" ? "XY" : "XX"
    def max_depth = 50
    def min_read_quality = 0.98
    def samtools_sort_threads = 8
    """
    trgt genotype \\
        --threads ${task.cpus} \\
        --karyotype ${karyotype} \\
        --genome ${ref_fasta} \\
        --repeats ${trgt_catalog} \\
        --reads ${bam} \\
        --max-depth ${max_depth} \\
        --min-read-quality=${min_read_quality} \\
        --output-prefix ${meta.id}.trgt

    bcftools sort \\
        --output-type z \\
        --output ${meta.id}.trgt.sorted.vcf.gz \\
        ${meta.id}.trgt.vcf.gz

    bcftools index \\
        --threads ${Math.max(1, task.cpus - 1)} \\
        --tbi \\
        ${meta.id}.trgt.sorted.vcf.gz

    samtools sort \\
        --threads ${samtools_sort_threads} \\
        -m 800M \\
        -o ${meta.id}.trgt.spanning.sorted.bam \\
        ${meta.id}.trgt.spanning.bam

    samtools index \\
        ${task.cpus > 1 ? "--threads " + Math.max(1, task.cpus - 1) : ""} \\
        ${meta.id}.trgt.spanning.sorted.bam

    cat <<-END_VERSIONS > versions.yml
    "${task.process}":
        trgt: \$(trgt --version 2>&1 | grep -o 'trgt [0-9.]*' | cut -d' ' -f2 || echo "unknown")
    END_VERSIONS
    """

    stub:
    """
    # Stub: 더미 파일 생성
    touch ${meta.id}.trgt.sorted.vcf.gz
    touch ${meta.id}.trgt.sorted.vcf.gz.tbi
    touch ${meta.id}.trgt.spanning.sorted.bam
    touch ${meta.id}.trgt.spanning.sorted.bam.bai
    touch ${meta.id}.trgt.dropouts.txt

    cat <<-END_VERSIONS > versions.yml
    "${task.process}":
        trgt: 5.0.0
    END_VERSIONS
    """
}
