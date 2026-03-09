process PHARMCAT {
    tag "$meta.id"
    label 'process_medium'

    container "docker.io/pgkb/pharmcat:2.15.4"

    input:
    tuple val(meta), path(bam), path(bai)
    tuple val(meta2), path(phased_vcf), path(phased_vcf_tbi)
    path ref_fasta
    path ref_fasta_index
    path pharmcat_positions
    path pharmcat_positions_index
    path pbstarphase_tsv

    output:
    tuple val(meta), path("${meta.id}.pharmcat.match.json"), emit: match_json
    tuple val(meta), path("${meta.id}.pharmcat.phenotype.json"), emit: phenotype_json
    tuple val(meta), path("${meta.id}.pharmcat.report.html"), emit: report_html
    tuple val(meta), path("${meta.id}.pharmcat.report.json"), emit: report_json
    path "versions.yml", emit: versions

    script:
    """
    # PHARMCAT: Pharmacogenomics analysis
    # Reference: https://github.com/pgkb/pharmcat

    # Step 1: Preprocess VCF
    /pharmcat/pharmcat_vcf_preprocessor.py \\
        --missing-to-ref \\
        -vcf ${phased_vcf} \\
        -refFna ${ref_fasta} \\
        -refVcf ${pharmcat_positions} \\
        -o .

    VCF_BASE=\$(basename ${phased_vcf} .vcf.gz)

    # Step 2: Run PharmCAT (simplified - skipping coverage filter for now)
    # Prepare input TSVs
    if [ -s ${pbstarphase_tsv} ]; then
        INPUT_TSV="-po ${pbstarphase_tsv}"
    else
        INPUT_TSV=""
    fi

    # Run pharmcat
    /pharmcat/pharmcat \\
        -vcf \${VCF_BASE}.preprocessed.vcf.bgz \\
        -reporterJson \\
        \${INPUT_TSV} \\
        -o .

    # Rename output files
    mv "\${VCF_BASE}.match.json" ${meta.id}.pharmcat.match.json
    mv "\${VCF_BASE}.phenotype.json" ${meta.id}.pharmcat.phenotype.json
    mv "\${VCF_BASE}.report.html" ${meta.id}.pharmcat.report.html
    mv "\${VCF_BASE}.report.json" ${meta.id}.pharmcat.report.json

    # Verify outputs
    ls -lh ${meta.id}.pharmcat.*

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
