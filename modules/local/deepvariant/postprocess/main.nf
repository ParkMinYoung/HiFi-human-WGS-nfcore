process DEEPVARIANT_POSTPROCESS {
    tag "$meta.id"
    label 'process_medium'

    container "google/deepvariant:1.5.0"

    input:
    tuple val(meta), path(gvcf), path(gvcf_tbi)

    output:
    tuple val(meta), path("${meta.id}.vcf.gz"), path("${meta.id}.vcf.gz.tbi"), emit: vcf
    path "versions.yml", emit: versions

    script:
    """
    # Run postprocessing to filter and format VCF
    bcftools view \\
        --exclude-uncalled \\
        --min-ac 1 \\
        --output-type z \\
        --output ${meta.id}.vcf.gz \\
        ${gvcf}

    tabix -f ${meta.id}.vcf.gz

    cat <<-END_VERSIONS > versions.yml
    "${task.process}":
        deepvariant: \$(deepvariant --version 2>&1 | grep -o '[0-9.]*' | head -1)
    END_VERSIONS
    """

    stub:
    """
    # Stub: 더미 파일 생성
    touch ${meta.id}.vcf.gz
    touch ${meta.id}.vcf.gz.tbi

    cat <<-END_VERSIONS > versions.yml
    "${task.process}":
        deepvariant: 1.5.0
    END_VERSIONS
    """
}

workflow DEEPVARIANT_POSTPROCESS {
    take:
    gvcf_ch    // tuple(meta, gvcf, gvcf_tbi)

    main:
    DEEPVARIANT_POSTPROCESS(gvcf_ch)

    emit:
    vcf      = DEEPVARIANT_POSTPROCESS.out.vcf
    versions = DEEPVARIANT_POSTPROCESS.out.versions
}
