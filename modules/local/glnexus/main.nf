process GLNEXUS {
    tag "$meta.id"
    label 'process_very_high'

    container "quay.io/pacbio/glnexus@sha256:ce6fecf59dddc6089a8100b31c29c1e6ed50a0cf123da9f2bc589ee4b0c69c8e"

    input:
    tuple val(meta), path(gvcfs), path(gvcf_indices)
    path ref_fasta
    path ref_fasta_index

    output:
    tuple val(meta), path("${meta.id}.joint.small_variants.vcf.gz"), path("${meta.id}.joint.small_variants.vcf.gz.tbi"), emit: vcf
    path "versions.yml", emit: versions

    script:
    def glnexus_mem = params.glnexus_mem_gb ?: 60

    """
    # gVCF 목록 파일 생성
    for gvcf in ${gvcfs}; do
        echo "\$gvcf" >> gvcf_list.txt
    done
    sort gvcf_list.txt > gvcf_list_sorted.txt

    # GLnexus config 생성 (DeepVariant_unfiltered + required_dp)
    cat > config.yml <<EOF
config:
  - method: DeepVariant_unfiltered
    filter: "AC > 0"
    exclude_jmx: true
    mode: gvcf-gvcf
    split_to_multi:
    - range: "[chr1, chrY]"
  - method: DeepVariant_unfiltered
    filter: "AC == 0"
    exclude_jmx: true
    mode: gvcf-gvcf
  - method: DeepVariant_unfiltered
    filter: "AC > 0"
    exclude_jmx: true
    mode: gvcf-gvcf
  - method: DeepVariant_unfiltered
    filter: "AC == 0"
    exclude_jmx: true
    mode: gvcf-gvcf
    required_dp: 1
EOF

    # GLnexus 실행
    glnexus_cli \\
        --config config.yml \\
        --dir intermediate \\
        --mem ${glnexus_mem}G \\
        --threads ${task.cpus} \\
        --output ${meta.id}.joint.small_variants.vcf.gz \\
        gvcf_list_sorted.txt

    # 인덱스 생성
    tabix -f ${meta.id}.joint.small_variants.vcf.gz

    cat <<-END_VERSIONS > versions.yml
    "${task.process}":
        glnexus: \$(glnexus_cli --version 2>&1 || echo "unknown")
    END_VERSIONS
    """

    stub:
    """
    touch ${meta.id}.joint.small_variants.vcf.gz
    touch ${meta.id}.joint.small_variants.vcf.gz.tbi

    cat <<-END_VERSIONS > versions.yml
    "${task.process}":
        glnexus: 1.4.3
    END_VERSIONS
    """
}
