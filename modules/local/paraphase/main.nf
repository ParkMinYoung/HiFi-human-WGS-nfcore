process PARAPHASE {
    tag "$meta.id"
    label 'process_high'

    container "quay.io/pacbio/paraphase:3.4.0_build1"

    input:
    tuple val(meta), path(bam), path(bai)
    path ref_fasta
    path ref_fasta_index

    output:
    tuple val(meta), path("${meta.id}.paraphase.json"), emit: json
    tuple val(meta), path("${meta.id}.paraphase.bam"), path("${meta.id}.paraphase.bam.bai"), emit: bam
    tuple val(meta), path("${meta.id}.paraphase.vcf.gz"), path("${meta.id}.paraphase.vcf.gz.tbi"), emit: vcf
    path "versions.yml", emit: versions

    script:
    """
    paraphase \\
        --bam ${bam} \\
        --reference ${ref_fasta} \\
        --prefix ${meta.id} \\
        -o ${meta.id}.paraphase \\
        --threads ${task.cpus}

    # PARAPHASE creates output in a subdirectory, move files to expected locations
    mv ${meta.id}.paraphase/${meta.id}.paraphase.json ${meta.id}.paraphase.json
    mv ${meta.id}.paraphase/${meta.id}.paraphase.bam ${meta.id}.paraphase.bam
    # BAM index is created with .bam.bai extension
    if [ -f "${meta.id}.paraphase/${meta.id}.paraphase.bam.bai" ]; then
        mv ${meta.id}.paraphase/${meta.id}.paraphase.bam.bai ${meta.id}.paraphase.bam.bai
    else
        samtools index ${meta.id}.paraphase.bam
    fi

    # Concatenate individual gene VCFs into a single VCF for HIPHASE
    if [ -d "${meta.id}.paraphase/${meta.id}_paraphase_vcfs" ]; then
        # Compress, rename samples, and index individual VCFs, then merge
        mkdir -p tmp_vcfs
        for vcf in ${meta.id}.paraphase/${meta.id}_paraphase_vcfs/*.vcf; do
            vcfname=\$(basename "\$vcf")
            # Rename sample to ${meta.id} and compress
            bcftools annotate --set-id '+%CHROM:%POS:%REF:%ALT' -x INFO/INFO -Oz -o tmp_vcfs/\${vcfname}.gz "\$vcf"
            tabix -p vcf tmp_vcfs/\${vcfname}.gz
        done
        # Now merge the compressed VCFs
        bcftools merge --merge all --output-type z -o ${meta.id}.paraphase.vcf.gz tmp_vcfs/*.vcf.gz
        tabix -f ${meta.id}.paraphase.vcf.gz
        rm -rf tmp_vcfs
    else
        # Create empty VCF if no gene VCFs were generated
        echo -e "##fileformat=VCFv4.2\\n#CHROM\\tPOS\\tID\\tREF\\tALT\\tQUAL\\tFILTER\\tINFO\\tFORMAT\\t${meta.id}" | bgzip > ${meta.id}.paraphase.vcf.gz
        tabix -f ${meta.id}.paraphase.vcf.gz
    fi

    cat <<-END_VERSIONS > versions.yml
    "${task.process}":
        paraphase: \$(paraphase --version 2>&1 | grep -o 'paraphase [0-9.]*' | cut -d' ' -f2)
    END_VERSIONS
    """

    stub:
    """
    # Stub: 더미 파일 생성
    touch ${meta.id}.paraphase.json
    touch ${meta.id}.paraphase.bam
    touch ${meta.id}.paraphase.bam.bai
    touch ${meta.id}.paraphase.vcf.gz
    touch ${meta.id}.paraphase.vcf.gz.tbi

    cat <<-END_VERSIONS > versions.yml
    "${task.process}":
        paraphase: 3.4.0
    END_VERSIONS
    """
}
