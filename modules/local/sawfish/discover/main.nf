process SAWFISH_DISCOVER {
    tag "$meta.id"
    label 'process_sawfish'

    container "quay.io/pacbio/sawfish@sha256:18ba096219fea38d6b32f5706fb794a05cc5d1d6cc16e2a09e3a13d62d8181d4"

    input:
    tuple val(meta), path(bam), path(bai)
    path ref_fasta
    path ref_fasta_index
    path exclude_bed
    path exclude_bed_index
    path expected_male_bed
    path expected_female_bed
    tuple val(meta2), path(small_vcf), path(small_vcf_tbi)

    output:
    tuple val(meta), path("${meta.id}.discover.tar"), emit: discover_tar
    path "versions.yml", emit: versions

    script:
    // Sex는 MOSDEPTH에서 추론한 값을 사용 (없으면 FEMALE 기본값)
    // TODO: MOSDEPTH output에서 inferred_sex를 받도록 개선 가능
    def sex = "FEMALE"  // 기본값 (향후 MOSDEPTH output에서 받을 수 있음)
    def expected_bed = sex == "MALE" ? expected_male_bed : expected_female_bed

    """
    sawfish --version

    sawfish discover \\
        --threads ${task.cpus} \\
        --disable-path-canonicalization \\
        --ref ${ref_fasta} \\
        --bam ${bam} \\
        --expected-cn ${expected_bed} \\
        --cnv-excluded-regions ${exclude_bed} \\
        --maf ${small_vcf} \\
        --output-dir ${meta.id}

    tar --create --file ${meta.id}.discover.tar ${meta.id}
    rm --recursive --force ${meta.id}

    cat <<-END_VERSIONS > versions.yml
    "${task.process}":
        sawfish: \$(sawfish --version | grep -o 'sawfish [0-9.]*' | cut -d' ' -f2 || echo "unknown")
    END_VERSIONS
    """

    stub:
    """
    touch ${meta.id}.discover.tar

    cat <<-END_VERSIONS > versions.yml
    "${task.process}":
        sawfish: 1.0.0
    END_VERSIONS
    """
}
