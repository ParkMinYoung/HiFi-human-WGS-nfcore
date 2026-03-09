process METHYLATION_PILEUP {
    tag "$meta.id"
    label 'process_high'

    container "quay.io/pacbio/pb-cpg-tools@sha256:afd5468a423fe089f1437d525fdc19c704296f723958739a6fe226caa01fba1c"

    input:
    tuple val(meta), path(bam), path(bai)
    path ref_fasta

    output:
    tuple val(meta), path("${meta.id}.cpg_pileup.combined.bed.gz"), emit: bed
    tuple val(meta), path("${meta.id}.cpg_pileup.combined.bed.gz.tbi"), emit: bed_index
    path "versions.yml", emit: versions

    script:
    """
    # METHYLATION_PILEUP: CpG methylation scores from aligned reads
    # Reference: PacBio pb-cpg-tools
    # Tool: aligned_bam_to_cpg_scores 3.0.0
    #
    # HiFi BAM의 MM/ML 태그에서 5mC methylation 정보 추출
    # Output: BED.gz + tabix index (methbat 호환 형식)

    aligned_bam_to_cpg_scores --version

    # aligned_bam_to_cpg_scores 실행
    # --threads: 병렬 처리
    # --bam: HIPHASE phased BAM (HP 태그 포함)
    # --ref: reference FASTA
    # --output-prefix: 출력 파일 접두사
    # --min-mapq: 최소 mapping quality (default: 1)
    # --min-coverage: 최소 coverage (default: 4)

    aligned_bam_to_cpg_scores \\
        --threads ${task.cpus} \\
        --bam ${bam} \\
        --ref ${ref_fasta} \\
        --output-prefix ${meta.id}.cpg_pileup \\
        --min-mapq 1 \\
        --min-coverage 4

    # 출력 파일 확인
    # aligned_bam_to_cpg_scores는 다음 파일들을 생성:
    # - {prefix}.combined.bed.gz (모든 read의 methylation)
    # - {prefix}.hap1.bed.gz (HP tag=1인 read)
    # - {prefix}.hap2.bed.gz (HP tag=2인 read)
    # - bigWig 파일들 (선택적)

    ls -lh ${meta.id}.cpg_pileup.*

    # combined.bed.gz가 생성되었는지 확인
    if [ ! -f "${meta.id}.cpg_pileup.combined.bed.gz" ]; then
        echo "ERROR: aligned_bam_to_cpg_scores did not generate expected output"
        exit 1
    fi

    cat <<-END_VERSIONS > versions.yml
    "${task.process}":
        aligned_bam_to_cpg_scores: \$(aligned_bam_to_cpg_scores --version 2>&1 | head -1)
    END_VERSIONS
    """

    stub:
    """
    # Stub: 더미 methylation pileup BED.gz 생성
    # 실제 형식: chr, start, end, methylation_score, coverage

    # Header
    echo "#chr\tstart\tend\tmethylation\tcoverage" > ${meta.id}.cpg_pileup.combined.bed

    # Sample data (실제 데이터는 아님)
    for chr in {1..22} X Y; do
        for pos in \$(seq 1000000 1000000 10000000); do
            end=\$((pos + 100))
            score=\$((RANDOM % 100))
            cov=\$((RANDOM % 20 + 5))
            echo -e "chr\${chr}\t\${pos}\t\${end}\t\${score}\t\${cov}" >> ${meta.id}.cpg_pileup.combined.bed
        done
    done

    # bgzip 압축
    bgzip -c ${meta.id}.cpg_pileup.combined.bed > ${meta.id}.cpg_pileup.combined.bed.gz

    # tabix index
    tabix -p bed ${meta.id}.cpg_pileup.combined.bed.gz

    cat <<-END_VERSIONS > versions.yml
    "${task.process}":
        aligned_bam_to_cpg_scores: 3.0.0
    END_VERSIONS
    """
}
