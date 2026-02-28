process DEEPVARIANT_CALL_VARIANTS {
    tag "$meta.id"
    label 'process_ultra'

    container "google/deepvariant:1.5.0"

    input:
    tuple val(meta), path(examples_list)
    path ref_fasta
    path ref_fasta_index

    output:
    tuple val(meta), path("${meta.id}.vcf.gz"), path("${meta.id}.vcf.gz.tbi"), emit: vcf
    path "versions.yml", emit: versions

    script:
    def n_cpus = Math.min(task.cpus, 16)
    """
    # Merge all examples
    zcat ${examples_list} > ${meta.id}.merged.tfrecord

    # Call variants
    deepvariant \\
        --model_type=WGS \\
        --ref=${ref_fasta} \\
        --output_vcf=${meta.id}.vcf.gz \\
        --output_gvcf=${meta.id}.g.vcf.gz \\
        --sample_name=${meta.id} \\
        --reads=${meta.id}.merged.tfrecord \\
        --num_threads=${n_cpus} \\
        --writer_threads=16

    # Index VCF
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

workflow DEEPVARIANT_CALL_VARIANTS {
    take:
    examples_ch      // tuple(meta, examples_list)
    ref_fasta         // path(fasta)
    ref_fasta_index   // path(fai)

    main:
    DEEPVARIANT_CALL_VARIANTS(examples_ch, ref_fasta, ref_fasta_index)

    emit:
    vcf      = DEEPVARIANT_CALL_VARIANTS.out.vcf
    versions = DEEPVARIANT_CALL_VARIANTS.out.versions
}
