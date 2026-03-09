process SVPACK_FILTER {
    tag "$meta.id"
    label 'process_high'

    container "quay.io/pacbio/svpack@sha256:628e9851e425ed8044a907d33de04043d1ef02d4d2b2667cf2e9a389bb011eba"

    input:
    tuple val(meta), path(sv_vcf), path(sv_vcf_tbi)
    val sample_metadata
    path lof_lookup
    path clinvar_lookup
    path phrank_lookup
    path gff
    path pop_sv_1
    path pop_sv_1_index
    path pop_sv_2
    path pop_sv_2_index

    output:
    tuple val(meta), path("${meta.id}.svpack.vcf.gz"), path("${meta.id}.svpack.vcf.gz.tbi"), emit: filtered_vcf
    path "versions.yml", emit: versions

    script:
    """
    set -euo pipefail

    # Write sample metadata to temp file (PED format)
    # sample_metadata format: [[family_id, sample_id, father_id, mother_id, sex, phenotype, custom_id]]
    # PED format: family_id sample_id father_id mother_id sex phenotype
    echo "${sample_metadata[0][0]}\\t${sample_metadata[0][1]}\\t${sample_metadata[0][2]}\\t${sample_metadata[0][3]}\\t${sample_metadata[0][4]}\\t${sample_metadata[0][5]}\\t${sample_metadata[0][6]}" > sample_metadata.txt

    # Extract affected samples (homozygous alternate) from sample metadata
    # PED format: family_id sample_id father_id mother_id sex phenotype
    # phenotype: 1=unaffected, 2=affected
    affected=\$(awk -F'\\t' '\$6 ~ /2/ { print \$2 }' sample_metadata.txt | paste -sd',')

    # Build svpack match pipeline (WDL equivalent: sep=' ' prefix('| svpack match -v - ', population_vcfs))
    # 각 population VCF마다 별도의 파이프라인 생성
    SVPACK_CMD="svpack filter --pass-only --min-svlen 50 ${sv_vcf}"

    if [ -n "${pop_sv_1}" ]; then
        SVPACK_CMD="\${SVPACK_CMD} | svpack match -v - ${pop_sv_1}"
    fi
    if [ -n "${pop_sv_2}" ]; then
        SVPACK_CMD="\${SVPACK_CMD} | svpack match -v - ${pop_sv_2}"
    fi

    # SVpack filtering pipeline (WDL reference: tertiary.wdl line 525-539)
    # 1. Filter PASS variants with min SV length 50bp
    # 2. Match against population VCFs (remove common SVs)
    # 3. Add consequence annotations from GFF
    # 4. Tag zygosity information
    eval \${SVPACK_CMD} \\
    | svpack consequence \\
        - \\
        <(zcat ${gff} 2>/dev/null || cat ${gff}) \\
    | svpack tagzygosity \\
        --samples "\${affected}" \\
        - \\
    > ${meta.id}.svpack.vcf

    # Compress and index
    bgzip ${meta.id}.svpack.vcf
    tabix --preset vcf ${meta.id}.svpack.vcf.gz

    cat <<-END_VERSIONS > versions.yml
    "${task.process}":
        svpack: \$(svpack --version 2>&1 | head -1 || echo "unknown")
        bgzip: \$(bgzip --version 2>&1 | head -1 || echo "unknown")
        tabix: \$(tabix --version 2>&1 | head -1 || echo "unknown")
    END_VERSIONS
    """
}
