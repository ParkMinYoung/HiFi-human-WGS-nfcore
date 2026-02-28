process GLNEXUS {
    tag "$meta.id"
    label 'process_very_high'

    container "quay.io/pacbio/glnexus:v1.4.3"

    input:
    tuple val(meta), path(gvcf_list)
    path ref_fasta
    path ref_fasta_index

    output:
    tuple val(meta), path("${meta.id}.joint.vcf.gz"), path("${meta.id}.joint.vcf.gz.tbi"), emit: vcf
    path "versions.yml", emit: versions

    script:
    """
    # Create config file
    cat > config.yml <<EOF
    config:
      background: /path/to/background/foreground/bg.tsv
      caller: FreeBayes
      glnexus_mem: ${task.memory.toGiga() as int}G
    subworkflows:
      jointgenotype:
        input_gvcf: ${gvcf_list}
        output_vcf: ${meta.id}.joint.vcf.gz
    EOF

    # Run GLnexus
    glnexus_cli \\
        --config config.yml \\
        --bed /path/to/regions.bed \\
        --ref ${ref_fasta} \\
        --output ${meta.id}.joint.vcf.gz

    # Index VCF
    tabix -f ${meta.id}.joint.vcf.gz

    cat <<-END_VERSIONS > versions.yml
    "${task.process}":
        glnexus: \$(glnexus_cli --version 2>&1 | grep -o 'glnexus [0-9.]*' | cut -d' ' -f2 || echo "unknown")
    END_VERSIONS
    """

    stub:
    """
    # Stub: 더미 파일 생성
    touch ${meta.id}.joint.vcf.gz
    touch ${meta.id}.joint.vcf.gz.tbi

    cat <<-END_VERSIONS > versions.yml
    "${task.process}":
        glnexus: latest
    END_VERSIONS
    """
}
