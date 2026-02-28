process BCFTOOLS_SPLIT_BY_SAMPLE {
    tag "$meta.id"
    label 'process_medium'

    container "docker.io/biocontainers/bcftools:1.21--h8b25389_0"

    input:
    tuple val(meta), path(joint_vcf), path(joint_vcf_tbi)
    path sample_ids_list  // 텍스트 파일 (샘플 ID 목록)

    output:
    tuple val(meta), path("*.split.vcf.gz"), path("*.split.vcf.gz.tbi"), emit: split_vcfs
    path "versions.yml", emit: versions

    script:
    def vcf_basename = joint_vcf.baseName.replaceAll(/\.vcf$/, '')
    """
    # 각 샘플별로 VCF 분리
    while read sample_id; do
        bcftools view \\
            --samples "\${sample_id}" \\
            --exclude-uncalled \\
            --output-type z \\
            --output "\${sample_id}.${vcf_basename}.split.vcf.gz" \\
            ${joint_vcf}

        bcftools index --tbi "\${sample_id}.${vcf_basename}.split.vcf.gz"
    done < ${sample_ids_list}

    cat <<-END_VERSIONS > versions.yml
    "${task.process}":
        bcftools: \$(bcftools --version 2>&1 | head -n1 | sed 's/^.*bcftools //; s/ .*\$//')
    END_VERSIONS
    """

    stub:
    """
    # Stub: 더미 파일 생성
    touch sample1.split.vcf.gz
    touch sample1.split.vcf.gz.tbi

    cat <<-END_VERSIONS > versions.yml
    "${task.process}":
        bcftools: 1.21
    END_VERSIONS
    """
}
