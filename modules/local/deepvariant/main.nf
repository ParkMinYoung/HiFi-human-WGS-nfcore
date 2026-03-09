process DEEPVARIANT {
    tag "$meta.id"
    label 'process_max_high'

    container "docker.io/google/deepvariant:1.9.0"

    input:
    tuple val(meta), path(bam), path(bai)
    path ref_fasta
    path ref_fasta_index

    output:
    tuple val(meta), path("${meta.id}.deepvariant.vcf.gz"), path("${meta.id}.deepvariant.vcf.gz.tbi"), emit: vcf
    tuple val(meta), path("${meta.id}.deepvariant.g.vcf.gz"), path("${meta.id}.deepvariant.g.vcf.gz.tbi"), emit: gvcf
    path "versions.yml", emit: versions

    script:
    """
    /opt/deepvariant/bin/run_deepvariant \\
        --model_type=WGS \\
        --ref=${ref_fasta} \\
        --reads=${bam} \\
        --output_vcf=${meta.id}.deepvariant.vcf.gz \\
        --output_gvcf=${meta.id}.deepvariant.g.vcf.gz \\
        --num_shards=${task.cpus} \\
        --intermediate_results_dir=tmp

    tabix -f ${meta.id}.deepvariant.vcf.gz
    tabix -f ${meta.id}.deepvariant.g.vcf.gz

    cat <<-END_VERSIONS > versions.yml
    "${task.process}":
        deepvariant: 1.9.0
    END_VERSIONS
    """

    stub:
    """
    # Stub: 더미 파일 생성
    touch ${meta.id}.deepvariant.vcf.gz
    touch ${meta.id}.deepvariant.vcf.gz.tbi
    touch ${meta.id}.deepvariant.g.vcf.gz
    touch ${meta.id}.deepvariant.g.vcf.gz.tbi

    cat <<-END_VERSIONS > versions.yml
    "${task.process}":
        deepvariant: 1.9.0
    END_VERSIONS
    """
}
