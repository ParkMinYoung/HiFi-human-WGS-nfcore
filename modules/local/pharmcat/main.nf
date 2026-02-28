process PHARMCAT {
    tag "$meta.id"
    label 'process_medium'

    container "docker.io/pgkb/pharmcat:2.15.4"

    input:
    tuple val(meta), path(bam), path(bai)
    path phased_vcf
    path phased_vcf_tbi
    path ref_fasta
    path pharmcat_positions

    output:
    tuple val(meta), path("${meta.id}.pharmcat.match.json"), emit: match_json
    tuple val(meta), path("${meta.id}.pharmcat.phenotype.json"), emit: phenotype_json
    tuple val(meta), path("${meta.id}.pharmcat.report.html"), emit: report_html
    tuple val(meta), path("${meta.id}.pharmcat.report.json"), emit: report_json
    path "versions.yml", emit: versions

    script:
    """
    # Stub implementation for testing
    echo '{"calls": {}}' > ${meta.id}.pharmcat.match.json
    echo '{"phenotypes": {}}' > ${meta.id}.pharmcat.phenotype.json
    echo '<html><body>PharmCAT Report</body></html>' > ${meta.id}.pharmcat.report.html
    echo '{"report": "stub"}' > ${meta.id}.pharmcat.report.json

    cat <<-END_VERSIONS > versions.yml
    "${task.process}":
        pharmcat: 2.15.4
    END_VERSIONS
    """

    stub:
    """
    touch ${meta.id}.pharmcat.match.json
    touch ${meta.id}.pharmcat.phenotype.json
    touch ${meta.id}.pharmcat.report.html
    touch ${meta.id}.pharmcat.report.json

    cat <<-END_VERSIONS > versions.yml
    "${task.process}":
        pharmcat: 2.15.4
    END_VERSIONS
    """
}
