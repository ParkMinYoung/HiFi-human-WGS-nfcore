process SAWFISH_CALL {
    tag "$meta.id"
    label 'process_sawfish'

    container "quay.io/pacbio/sawfish@sha256:18ba096219fea38d6b32f5706fb794a05cc5d1d6cc16e2a09e3a13d62d8181d4"

    input:
    tuple val(meta), path(bam), path(bai)
    tuple val(meta2), path(discover_tar)
    path ref_fasta
    path ref_fasta_index

    output:
    tuple val(meta), path("${meta.id}.sv.vcf.gz"), path("${meta.id}.sv.vcf.gz.tbi"), emit: vcf
    path "${meta.id}.sv.supporting_reads.json.gz", emit: supporting_reads
    path "${meta.id}.sv.copynum.bedgraph", emit: copynum_bedgraph
    path "${meta.id}.sv.depth.bw", emit: depth_bw
    path "${meta.id}.sv.gc_bias_corrected_depth.bw", emit: gc_bias_corrected_depth_bw
    path "${meta.id}.sv.maf.bw", emit: maf_bw
    path "${meta.id}.sv.copynum.summary.json", emit: copynum_summary
    path "versions.yml", emit: versions

    script:
    """
    # Unpack discover output
    tar --extract --file ${discover_tar}

    sawfish --version

    sawfish joint-call \\
        --threads ${task.cpus} \\
        --report-supporting-reads \\
        --sample ${meta.id} \\
        --output-dir ${meta.id}.sv_out

    # sawshark annotation
    sawshark \\
        --threads ${task.cpus} \\
        --vcf ${meta.id}.sv_out/genotyped.sv.vcf.gz \\
    | bcftools view \\
        --output-type z \\
        --output ${meta.id}.sv.vcf.gz

    bcftools index --tbi ${meta.id}.sv.vcf.gz

    # Move output files
    mv ${meta.id}.sv_out/supporting_reads.json.gz ${meta.id}.sv.supporting_reads.json.gz
    mv ${meta.id}.sv_out/samples/sample????_${meta.id}/copynum.bedgraph ${meta.id}.sv.copynum.bedgraph
    mv ${meta.id}.sv_out/samples/sample????_${meta.id}/depth.bw ${meta.id}.sv.depth.bw
    mv ${meta.id}.sv_out/samples/sample????_${meta.id}/gc_bias_corrected_depth.bw ${meta.id}.sv.gc_bias_corrected_depth.bw
    mv ${meta.id}.sv_out/samples/sample????_${meta.id}/maf.bw ${meta.id}.sv.maf.bw
    mv ${meta.id}.sv_out/samples/sample????_${meta.id}/copynum.summary.json ${meta.id}.sv.copynum.summary.json

    rm --recursive --force ${meta.id} ${meta.id}.sv_out

    cat <<-END_VERSIONS > versions.yml
    "${task.process}":
        sawfish: \$(sawfish --version 2>&1 | head -1 || echo "unknown")
        sawshark: \$(sawshark --version 2>&1 || echo "unknown")
    END_VERSIONS
    """

    stub:
    """
    touch ${meta.id}.sv.vcf.gz
    touch ${meta.id}.sv.vcf.gz.tbi
    touch ${meta.id}.sv.supporting_reads.json.gz
    touch ${meta.id}.sv.copynum.bedgraph
    touch ${meta.id}.sv.depth.bw
    touch ${meta.id}.sv.gc_bias_corrected_depth.bw
    touch ${meta.id}.sv.maf.bw
    touch ${meta.id}.sv.copynum.summary.json

    cat <<-END_VERSIONS > versions.yml
    "${task.process}":
        sawfish: 1.0.0
        sawshark: 1.0.0
    END_VERSIONS
    """
}
