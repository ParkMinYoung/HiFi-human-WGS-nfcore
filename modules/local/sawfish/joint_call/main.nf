process SAWFISH_JOINT_CALL {
    tag "$meta.id"
    label 'process_sawfish'

    container "quay.io/pacbio/sawfish@sha256:18ba096219fea38d6b32f5706fb794a05cc5d1d6cc16e2a09e3a13d62d8181d4"

    input:
    tuple val(meta), path(discover_tars)
    tuple val(meta2), path(bams), path(bais)
    val sample_ids
    path ref_fasta
    path ref_fasta_index

    output:
    tuple val(meta), path("${meta.id}.joint.structural_variants.vcf.gz"), path("${meta.id}.joint.structural_variants.vcf.gz.tbi"), emit: vcf
    path "${meta.id}.joint.sv.supporting_reads.json.gz", emit: supporting_reads
    path "versions.yml", emit: versions

    script:
    """
    # Unpack all discover tar outputs
    for tar_file in ${discover_tars}; do
        tar --extract --file "\$tar_file"
    done

    sawfish --version

    # Multi-sample joint-call
    # Sample ID 리스트 생성
    sample_list=${sample_ids.join(',')}

    sawfish joint-call \\
        --threads ${task.cpus} \\
        --report-supporting-reads \\
        --sample "\$sample_list" \\
        --output-dir ${meta.id}.sv_out

    # sawshark annotation
    sawshark \\
        --threads ${task.cpus} \\
        --vcf ${meta.id}.sv_out/genotyped.sv.vcf.gz \\
    | bcftools view \\
        --output-type z \\
        --output ${meta.id}.joint.structural_variants.vcf.gz

    bcftools index --tbi ${meta.id}.joint.structural_variants.vcf.gz

    # Move output files
    mv ${meta.id}.sv_out/supporting_reads.json.gz ${meta.id}.joint.sv.supporting_reads.json.gz

    rm --recursive --force ${meta.id}.sv_out

    cat <<-END_VERSIONS > versions.yml
    "${task.process}":
        sawfish: \$(sawfish --version 2>&1 | head -1 || echo "unknown")
        sawshark: \$(sawshark --version 2>&1 || echo "unknown")
    END_VERSIONS
    """

    stub:
    """
    touch ${meta.id}.joint.structural_variants.vcf.gz
    touch ${meta.id}.joint.structural_variants.vcf.gz.tbi
    touch ${meta.id}.joint.sv.supporting_reads.json.gz

    cat <<-END_VERSIONS > versions.yml
    "${task.process}":
        sawfish: 1.0.0
        sawshark: 1.0.0
    END_VERSIONS
    """
}
