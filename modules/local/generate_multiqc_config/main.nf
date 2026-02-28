/*
 * Generates MultiQC custom content TSV files
 * Parses HIPHASE, PARAPHASE, TRGT outputs and creates TSV files for MultiQC
 */

process GENERATE_MULTIQC_CONFIG {
    tag "$meta.id"
    label 'process_low'

    container "staphb/samtools:1.21"

    input:
    tuple val(meta), path(hiphase_summary), path(paraphase_json), path(trgt_vcf)

    output:
    path "*_mqc.tsv", emit: custom_qc

    script:
    """
    #!/bin/bash
    set -e

    SAMPLE_ID="${meta.id}"

    echo "========================================="
    echo "Generating MultiQC Custom Content TSV Files"
    echo "========================================="
    echo "Sample: \${SAMPLE_ID}"
    echo ""

    # Parse HIPHASE summary (TSV format)
    TOTAL_HET=\$(awk -F'\\t' 'NR>1 && \$4!="" {sum+=\$4} END {print sum}' "${hiphase_summary}")
    TOTAL_PHASED=\$(awk -F'\\t' 'NR>1 && \$5!="" {sum+=\$5} END {print sum}' "${hiphase_summary}")
    TOTAL_UNPHASED=\$(awk -F'\\t' 'NR>1 && \$6!="" {sum+=\$6} END {print sum}' "${hiphase_summary}")

    if [ -n "\${TOTAL_HET}" ] && [ "\${TOTAL_HET}" -gt 0 ]; then
        PHASING_RATE=\$(awk "BEGIN {printf \"%.2f\", (\${TOTAL_PHASED}/\${TOTAL_HET})*100}")
    else
        PHASING_RATE="N/A"
    fi

    TOTAL_BLOCKS=\$(awk -F'\\t' 'NR>1 && \$7!="" {sum+=\$7} END {print sum}' "${hiphase_summary}")

    echo "✓ HIPHASE 통계:"
    echo "  Total Het: \${TOTAL_HET}"
    echo "  Total Phased: \${TOTAL_PHASED}"
    echo "  Phasing Rate: \${PHASING_RATE}%"
    echo "  Total Blocks: \${TOTAL_BLOCKS}"

    # Create HiPhase TSV file
    cat > "\${SAMPLE_ID}_hiphase_mqc.tsv" << EOF
# mqc_id: hiphase_summary
# mqc_title: HiPhase Phasing Summary
# mqc_section: HiPhase Phasing
# plot_type: generalstats
Sample	Total_Heterozygous	Total_Phased	Total_Unphased	Phasing_Rate_Percent	Total_Blocks
\${SAMPLE_ID}	\${TOTAL_HET}	\${TOTAL_PHASED}	\${TOTAL_UNPHASED}	\${PHASING_RATE}	\${TOTAL_BLOCKS}
EOF

    # Parse PARAPHASE JSON
    TOTAL_GENES=\$(python3 -c "
import json
try:
    with open('${paraphase_json}', 'r') as f:
        data = json.load(f)
    count = sum(1 for v in data.values() if v.get('total_cn') is not None)
    print(count)
except:
    print(0)
" 2>/dev/null || echo "0")

    CN2_GENES=\$(python3 -c "
import json
try:
    with open('${paraphase_json}', 'r') as f:
        data = json.load(f)
    count = sum(1 for v in data.values() if v.get('total_cn') == 2)
    print(count)
except:
    print(0)
" 2>/dev/null || echo "0")

    CN_GT2_GENES=\$(python3 -c "
import json
try:
    with open('${paraphase_json}', 'r') as f:
        data = json.load(f)
    count = sum(1 for v in data.values() if v.get('total_cn') is not None and v.get('total_cn') > 2)
    print(count)
except:
    print(0)
" 2>/dev/null || echo "0")

    AVG_SITES=\$(python3 -c "
import json
try:
    with open('${paraphase_json}', 'r') as f:
        data = json.load(f)
    sites = [len(v.get('sites_for_phasing', [])) for v in data.values() if v.get('total_cn') is not None]
    if sites:
        print(f'{sum(sites)/len(sites):.1f}')
    else:
        print('N/A')
except:
    print('N/A')
" 2>/dev/null || echo "N/A")

    echo "✓ PARAPHASE 통계:"
    echo "  Total Genes: \${TOTAL_GENES}"
    echo "  CN=2 Genes: \${CN2_GENES}"
    echo "  CN>2 Genes: \${CN_GT2_GENES}"
    echo "  Avg Sites/Gene: \${AVG_SITES}"

    # Create ParaPhase TSV file
    cat > "\${SAMPLE_ID}_paraphase_mqc.tsv" << EOF
# mqc_id: paraphase_summary
# mqc_title: ParaPhase Gene-level Phasing
# mqc_section: ParaPhase Gene Phasing
# plot_type: generalstats
Sample	Total_Genes_Phased	Genes_CN2_Diploid	Genes_CN_GT2_Duplications	Avg_Sites_Per_Gene
\${SAMPLE_ID}	\${TOTAL_GENES}	\${CN2_GENES}	\${CN_GT2_GENES}	\${AVG_SITES}
EOF

    # Parse TRGT VCF
    TOTAL_LOCI=\$(zcat "${trgt_vcf}" 2>/dev/null | grep -v "^#" | wc -l)
    NUM_CHROM=\$(zcat "${trgt_vcf}" 2>/dev/null | grep -v "^#" | cut -f1 | sort -u | wc -l)

    echo "✓ TRGT 통계:"
    echo "  Total Loci: \${TOTAL_LOCI}"
    echo "  Chromosomes: \${NUM_CHROM}"

    # Create TRGT TSV file
    cat > "\${SAMPLE_ID}_trgt_mqc.tsv" << EOF
# mqc_id: trgt_summary
# mqc_title: TRGT Tandem Repeat Genotyping
# mqc_section: TRGT Tandem Repeats
# plot_type: generalstats
Sample	Total_Loci	Chromosomes_Covered
\${SAMPLE_ID}	\${TOTAL_LOCI}	\${NUM_CHROM}
EOF

    echo ""
    echo "✅ MultiQC custom TSV files generated:"
    echo "  - \${SAMPLE_ID}_hiphase_mqc.tsv"
    echo "  - \${SAMPLE_ID}_paraphase_mqc.tsv"
    echo "  - \${SAMPLE_ID}_trgt_mqc.tsv"
    echo ""

    # Create versions.yml
    cat <<-END_VERSIONS > versions.yml
    "\${task.process}":
        python3: \$( python3 --version 2>&1 | sed 's/Python //g' )
        bash: \$( bash --version | head -1 )
    END_VERSIONS
    """

    stub:
    """
    # Create stub TSV files
    SAMPLE_ID="\${meta.id}"
    touch "\${SAMPLE_ID}_hiphase_mqc.tsv"
    touch "\${SAMPLE_ID}_paraphase_mqc.tsv"
    touch "\${SAMPLE_ID}_trgt_mqc.tsv"
    """
}
