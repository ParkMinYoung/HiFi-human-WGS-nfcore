process BCFTOOLS_SPLIT_VCF {
    tag "$meta.id"
    label 'process_low'

    container "quay.io/biocontainers/bcftools:1.21--h8b25389_0"

    input:
    tuple val(meta), path(joint_vcf), path(joint_vcf_tbi)
    val sample_ids

    output:
    tuple val(meta), path("*.joint.vcf.gz"), path("*.joint.vcf.gz.tbi"), emit: split_vcf
    path "versions.yml", emit: versions

    script:
    """
    # Joint VCF를 per-sample로 분리
    for sample_id in ${sample_ids.join(' ')}; do
        bcftools view \\
            --samples "\$sample_id" \\
            --output-type z \\
            --output "\${sample_id}.${meta.id}.joint.vcf.gz" \\
            "${joint_vcf}"

        # 인덱스 생성
        tabix -f "\${sample_id}.${meta.id}.joint.vcf.gz"
    done

    cat <<-END_VERSIONS > versions.yml
    "${task.process}":
        bcftools: \$(bcftools --version 2>&1 | head -1 || echo "unknown")
    END_VERSIONS
    """

    stub:
    """
    for sample_id in ${sample_ids.join(' ')}; do
        touch "\${sample_id}.${meta.id}.joint.vcf.gz"
        touch "\${sample_id}.${meta.id}.joint.vcf.gz.tbi"
    done

    cat <<-END_VERSIONS > versions.yml
    "${task.process}":
        bcftools: 1.21
    END_VERSIONS
    """
}
