process METHBAT {
    tag "$meta.id"
    label 'process_low'

    container "quay.io/pacbio/methbat@sha256:54a74389cf8ac485e8f34522d48e05880c01245e9aaf4dec6a6eddf25ee2c550"

    input:
    tuple val(meta)
    path methylation_pileup_beds

    output:
    tuple val(meta), path("${meta.id}.methbat.profile.tsv"), emit: profile
    path "versions.yml", emit: versions

    script:
    """
    # Stub implementation for testing
    echo 'chr\tstart\tend\tname\tsummary_label\tmethylation' > ${meta.id}.methbat.profile.tsv
    echo 'chr1\t1000\t2000\tregion1\tUnmethylated\t0.1' >> ${meta.id}.methbat.profile.tsv

    cat <<-END_VERSIONS > versions.yml
    "${task.process}":
        methbat: 1.0.0
    END_VERSIONS
    """

    stub:
    """
    touch ${meta.id}.methbat.profile.tsv

    cat <<-END_VERSIONS > versions.yml
    "${task.process}":
        methbat: 1.0.0
    END_VERSIONS
    """
}
