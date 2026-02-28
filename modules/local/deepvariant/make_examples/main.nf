process DEEPVARIANT_MAKE_EXAMPLES {
    tag "$meta.id - shard $shard_idx"
    label 'process_high'

    container "google/deepvariant:1.5.0"

    input:
    tuple val(meta), path(bam), path(bai)
    path ref_fasta
    path ref_fasta_index
    val shard_idx
    val task_start_index
    val task_end_index
    val total_shards

    output:
    tuple val(meta), path("examples.@${total_shards}.gz"), emit: examples
    path "versions.yml", emit: versions

    script:
    def n_cpus = Math.min(task.cpus, 8)
    """
    # Create task list for this shard
    task_list=\$(seq ${task_start_index} ${task_end_index})

    # Run make_examples with GNU parallel
    echo "Running DeepVariant make_examples for shard ${shard_idx}, tasks ${task_start_index}-${task_end_index}"

    parallel -j ${n_cpus} --line-number \\
        deepvariant \\
            --model_type=WGS \\
            --ref=${ref_fasta} \\
            --reads=${bam} \\
            --regions={1} \\
            --output_vcf=${meta.id}.tfrecord-{@}.gz \\
            --num_shards=${total_shards} \\
            --sample_name=${meta.id} \\
        ::: \${task_list}

    # Merge all examples in this shard
    zcat ${meta.id}.tfrecord-*.gz > ${meta.id}.shard_${shard_idx}.tfrecord-*
    gzip -c ${meta.id}.shard_${shard_idx}.tfrecord-* > examples.@${total_shards}.gz
    rm -f ${meta.id}.shard_${shard_idx}.tfrecord-*

    cat <<-END_VERSIONS > versions.yml
    "${task.process}":
        deepvariant: \$(deepvariant --version 2>&1 | grep -o '[0-9.]*' | head -1)
    END_VERSIONS
    """

    stub:
    """
    # Stub: 더미 파일 생성
    touch examples.@${total_shards}.gz

    cat <<-END_VERSIONS > versions.yml
    "${task.process}":
        deepvariant: 1.5.0
    END_VERSIONS
    """
}

workflow DEEPVARIANT_MAKE_EXAMPLES {
    take:
    bam_ch                  // tuple(meta, bam, bai)
    ref_fasta               // path(fasta)
    ref_fasta_index         // path(fai)
    num_shards              // val (e.g., 8)
    tasks_per_shard         // val (e.g., 8)

    main:
    // Create sharded input
    ch_sharded = Channel
        .from(0..(num_shards - 1))
        .map { shard_idx ->
            def task_start = shard_idx * tasks_per_shard
            def task_end = task_start + tasks_per_shard - 1
            tuple(shard_idx, task_start, task_end)
        }
        .combine(bam_ch)

    DEEPVARIANT_MAKE_EXAMPLES(ch_sharded, ref_fasta, ref_fasta_index, num_shards)

    emit:
    examples = DEEPVARIANT_MAKE_EXAMPLES.out.examples
    versions = DEEPVARIANT_MAKE_EXAMPLES.out.versions
}
