  TIMESTAMP=$(date +%Y%m%d_%H%M%S)

  nextflow run . \
    -profile amdtb,docker \
    --input samplesheet_real_trio.csv \
    --genome GRCh38 \
    --outdir workspace/family/results_real_${TIMESTAMP} \
    --workflow family \
    -resume

