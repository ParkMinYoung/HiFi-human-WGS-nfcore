process WRITE_PHRANK {
    tag "$phenotypes"
    label 'process_low'

    container "quay.io/pacbio/wgs_tertiary@sha256:410597030e0c85cf16eb27a877d260e7e2824747f5e8b05566a1aaa729d71136"

    input:
    val phenotypes

    output:
    path "phrank.tsv", emit: phrank_lookup
    path "versions.yml", emit: versions

    script:
    """
    # Clean up phenotypes string
    PHENOTYPES="${phenotypes}"
    PHENOTYPES="\${PHENOTYPES// /}"   # Remove spaces
    PHENOTYPES="\${PHENOTYPES//;/,}"  # Replace semicolons with commas

    # HPO data files are in container at /opt/data/hpo/
    calculate_phrank.py \\
        "/opt/data/hpo/hpoTerms.txt" \\
        "/opt/data/hpo/hpoDag.txt" \\
        "/opt/data/hpo/ensembl.hpoPhenotype.tsv" \\
        "/opt/data/genes/ensembl.hgncSymbol.tsv" \\
        "\${PHENOTYPES}" \\
        phrank.tsv

    cat <<-END_VERSIONS > versions.yml
    "${task.process}":
        calculate_phrank: \$(calculate_phrank.py --version 2>&1 || echo "unknown")
    END_VERSIONS
    """

    stub:
    """
    # Stub: create dummy phrank file
    echo -e "GENE1\t1\\nGENE2\t2" > phrank.tsv

    cat <<-END_VERSIONS > versions.yml
    "${task.process}":
        calculate_phrank: 1.0.0
    END_VERSIONS
    """
}
