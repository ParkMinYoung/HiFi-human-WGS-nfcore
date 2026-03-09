process SLIVAR_FILTER {
    tag "$meta.id"
    label 'process_high'

    container "quay.io/pacbio/slivar@sha256:f71a27f756e2d69ec30949cbea97c54abbafde757562a98ef965f21a28aa8eaa"

    input:
    tuple val(meta), path(vcf), path(vcf_tbi)
    val sample_metadata
    path phrank_lookup
    path ref_fasta
    path ref_fasta_index
    path gff
    path lof_lookup
    path clinvar_lookup
    path slivar_js
    path gnotate_zips
    val slivar_max_af
    val slivar_max_nhomalt
    val slivar_max_ac
    val slivar_min_gq

    output:
    tuple val(meta), path("${meta.id}.slivar.norm.vcf.gz"), path("${meta.id}.slivar.norm.vcf.gz.tbi"), emit: filtered_vcf
    tuple val(meta), path("${meta.id}.slivar.compound_het.vcf.gz"), path("${meta.id}.slivar.compound_het.vcf.gz.tbi"), emit: compound_het_vcf
    tuple val(meta), path("${meta.id}.slivar.filtered.tsv"), emit: filtered_tsv
    tuple val(meta), path("${meta.id}.slivar.compound_het.tsv"), emit: compound_het_tsv
    path "versions.yml", emit: versions

    script:
    """
    # Slivar variant filtering and annotation
    # Reference: https://github.com/brentp/slivar

    # Create AF, nhomalt, AC expressions
    AF_EXPR="INFO.gnomad_af <= ${slivar_max_af}"
    NHOMALT_EXPR="INFO.gnomad_nhomalt <= ${slivar_max_nhomalt}"
    AC_EXPR="INFO.gnomad_ac <= ${slivar_max_ac}"

    # Combine expressions
    EXPR="\${AF_EXPR} && \${NHOMALT_EXPR} && \${AC_EXPR}"

    # Step 1: slivar expr (filter variants with gnotate)
    # Build --gnotate options for each zip file
    GNOTATE_OPTS=""
    for zip in ${gnotate_zips}; do
        GNOTATE_OPTS="\$GNOTATE_OPTS --gnotate \$zip"
    done

    slivar expr \\
        --vcf ${vcf} \\
        --info "\${EXPR}" \\
        --pass-only \\
        --js ${slivar_js} \\
        \${GNOTATE_OPTS} \\
        -o slivar.filtered.vcf.gz

    # Step 3: bcftools csq (CSQ annotation)
    bcftools csq \\
        --local-csq \\
        --ncsq 40 \\
        --gff-annot ${gff} \\
        --fasta-ref ${ref_fasta} \\
        --output-type z \\
        --output ${meta.id}.slivar.norm.vcf.gz \\
        slivar.filtered.vcf.gz

    # Index normalized VCF
    bcftools index --tbi ${meta.id}.slivar.norm.vcf.gz

    # Create PED file from sample_metadata for singleton
    # PED format: family_id sample_id father_id mother_id sex phenotype
    echo -e "1\\t${meta.id}\\t0\\t0\\t0\\t0" > samples.ped

    # Step 4: Slivar compound heterozygous detection
    slivar compound-hets \\
        --vcf ${meta.id}.slivar.norm.vcf.gz \\
        --ped samples.ped \\
        --allow-non-trios \\
    | bcftools view \\
        --output-type z \\
        --output ${meta.id}.slivar.compound_het.vcf.gz

    # Index compound het VCF
    bcftools index --tbi ${meta.id}.slivar.compound_het.vcf.gz

    # Step 5: Create TSV from filtered VCF using bcftools
    bcftools query \\
        -f '%CHROM\\t%POS\\t%REF\\t%ALT\\t%QUAL\\t%FILTER\\t%INFO/BCSQ\\t%INFO/gnomad_af\\t%INFO/gnomad_nhomalt\\t%INFO/gnomad_ac\\n' \\
        -o ${meta.id}.slivar.filtered.tsv \\
        ${meta.id}.slivar.norm.vcf.gz

    # Step 6: Slivar TSV (compound hets)
    slivar tsv \\
        --ped samples.ped \\
        --sample-field slivar_comphet \\
        --out ${meta.id}.slivar.compound_het.tsv \\
        ${meta.id}.slivar.compound_het.vcf.gz

    cat <<-END_VERSIONS > versions.yml
    "${task.process}":
        slivar: \$(slivar expr 2>&1 | grep -o 'slivar version: [0-9.]+' | cut -d' ' -f3 || echo "unknown")
        bcftools: \$(bcftools --version 2>&1 | head -1 || echo "unknown")
    END_VERSIONS
    """
}
