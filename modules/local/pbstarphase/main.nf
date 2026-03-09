process PBSTARPHASE {
    tag "$meta.id"
    label 'process_high'

    container "quay.io/pacbio/pbstarphase@sha256:b63d7abb718a11c29080cef19026d7c38b8d87df957969dd17b27b15c56de68b"

    input:
    tuple val(meta), path(bam), path(bai)
    tuple val(meta2), path(phased_vcf), path(phased_vcf_tbi)
    tuple val(meta3), path(sv_vcf), path(sv_vcf_tbi)
    path ref_fasta

    output:
    tuple val(meta), path("${meta.id}.pbstarphase.json"), emit: json
    tuple val(meta), path("${meta.id}.pharmcat.tsv"), emit: tsv
    path "versions.yml", emit: versions

    script:
    """
    # PBSTARPHASE: Star-based phasing for HLA typing
    # Reference: https://github.com/pacbio/pbstarphase
    # WDL reference: Always provides both small variant and SV VCFs

    pbstarphase --version

    pbstarphase diplotype \\
        --database /opt/pbstarphase_db.json.gz \\
        --reference ${ref_fasta} \\
        --vcf ${phased_vcf} \\
        --sv-vcf ${sv_vcf} \\
        --bam ${bam} \\
        --output-calls ${meta.id}.pbstarphase.json \\
        --pharmcat-tsv ${meta.id}.pharmcat.tsv

    cat <<-END_VERSIONS > versions.yml
    "${task.process}":
        pbstarphase: \$(pbstarphase --version 2>&1 | awk '{print \$2}')
    END_VERSIONS
    """

    stub:
    """
    touch ${meta.id}.pbstarphase.json
    touch ${meta.id}.pharmcat.tsv

    cat <<-END_VERSIONS > versions.yml
    "${task.process}":
        pbstarphase: 1.0.0
    END_VERSIONS
    """
}
