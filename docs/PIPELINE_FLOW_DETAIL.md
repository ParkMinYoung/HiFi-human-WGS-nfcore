# Pipeline Flow Detail - PacBio HiFi Human WGS

## Overview

이 문서는 PacBio HiFi-human-WGS-WDL v3.2.0 파이프라인을 nf-core DSL2 기반으로 구현하기 위한 상세 워크플로우 설계입니다.

---

## Architecture

### Workflows

```
main.nf
├── SINGLETON_WORKFLOW  # 단일 샘플 분석
└── FAMILY_WORKFLOW     # 가족 기반 joint calling
```

### Subworkflows

```
subworkflows/
├── UPSTREAM         # Alignment, QC, Variant calling
├── DOWNSTREAM       # Phasing, TRGT, Methylation
├── JOINT_CALLING    # Family-based joint calling
└── TERTIARY         # Variant annotation
```

---

## SINGLETON_WORKFLOW

### Flow Diagram

```
SAMPLESHEET CSV
    ↓
PBMM2_ALIGN (HiFi reads → aligned BAM)
    ↓
    ├─→ SAMTOOLS_STATS (QC)
    ├─→ MOSDEPTH (Depth)
    ├─→ DEEPVARIANT (Small variant calling)
    │   ↓
    │   MAKE_EXAMPLES (8 shards × 8 tasks = 64 total)
    │   ↓
    │   CALL_VARIANTS
    │   ↓
    │   POSTPROCESS
    ↓
PARAPHASE (Read-based phasing)
    ↓
SAWFISH_DISCOVER (SV discovery using DEEPVARIANT VCF) [Optional]
    ↓
SAWFISH_CALL (SV calling & annotation) [Optional]
    ↓
HIPHASE (Haplotype phasing using Small VCF + SV VCF)
    ↓
TRGT (Tandem repeat genotyping)
    ↓
PBSTARPHASE (Star-based phasing) [Optional]
METHYLATION_PILEUP → METHBAT (Methylation) [Optional]
PHARMCAT (Pharmacogenomics) [Optional]
    ↓
MULTIQC (QC aggregation)
```

### Modules Details

#### PBMM2_ALIGN
- **Container**: `staphb/pbmm2:1.17.0`
- **Input**: tuple(meta, bam)
- **Output**: tuple(meta, aligned_bam, aligned_bai)
- **Resources**: 64 CPUs, 488 GB, 8h (process_max)

#### DEEPVARIANT_MAKE_EXAMPLES
- **Container**: `google/deepvariant:1.5.0`
- **Sharding**: 8 shards, 8 tasks per shard (64 total)
- **Input**: tuple(meta, bam, bai, ref_fasta, ref_fasta_index, shard_idx)
- **Output**: tuple(meta, examples, shard_idx)
- **Resources**: 24 CPUs, 128 GB, 4h (process_high)

#### DEEPVARIANT_CALL_VARIANTS
- **Container**: `google/deepvariant:1.5.0`
- **Input**: tuple(meta, examples_files_list)
- **Output**: tuple(meta, vcf, vcf_tbi)
- **Resources**: 64 CPUs, 488 GB, 4h (process_ultra)
- **Special**: writer_threads: 16

#### PARAPHASE
- **Container**: `quay.io/pacbio/paraphase:3.4.0`
- **Input**: tuple(meta, bam, bai, ref_fasta, ref_fasta_index)
- **Output**: tuple(meta, json, bam, bai, vcf, vcf_tbi)
- **Resources**: 24 CPUs, 128 GB, 4h (process_high)

#### SAWFISH_DISCOVER (Optional)
- **Container**: `quay.io/pacbio/sawfish@sha256:18ba096219fea38d6b32f5706fb794a05cc5d1d6cc16e2a09e3a13d62d8181d4`
- **Input**:
  ```groovy
  tuple val(meta), path(bam), path(bai)
  path ref_fasta, path ref_fasta_index
  path exclude_bed, path exclude_bed_index
  path expected_male_bed, path expected_female_bed
  tuple val(meta2), path(small_vcf), path(small_vcf_tbi)  # DEEPVARIANT VCF
  ```
- **Output**:
  ```groovy
  tuple val(meta), path("${meta.id}.discover.tar")
  path "versions.yml"
  ```
- **Resources**: 24 CPUs, 128 GB, 8h (process_high)
- **참고**: DEEPVARIANT small variant VCF를 MAF로 사용하여 SV 발견
- **Skip**: `--skip-sawfish`로 비활성화 가능

#### SAWFISH_CALL (Optional)
- **Container**: `quay.io/pacbio/sawfish@sha256:18ba096219fea38d6b32f5706fb794a05cc5d1d6cc16e2a09e3a13d62d8181d4`
- **Input**:
  ```groovy
  tuple val(meta), path(bam), path(bai)
  path discover_tar  # SAWFISH_DISCOVER 출력
  path ref_fasta, path ref_fasta_index
  ```
- **Output**:
  ```groovy
  tuple val(meta), path("${meta.id}.sv.vcf.gz"), path("${meta.id}.sv.vcf.gz.tbi"), emit: vcf
  path "${meta.id}.sv.supporting_reads.json.gz", emit: supporting_reads
  path "${meta.id}.sv.copynum.bedgraph", emit: copynum_bedgraph
  path "${meta.id}.sv.depth.bw", emit: depth_bw
  path "${meta.id}.sv.gc_bias_corrected_depth.bw", emit: gc_bias_corrected_depth_bw
  path "${meta.id}.sv.maf.bw", emit: maf_bw
  path "${meta.id}.sv.copynum.summary.json", emit: copynum_summary
  path "versions.yml", emit: versions
  ```
- **Resources**: 24 CPUs, 128 GB, 8h (process_high)
- **참고**: SV 호출 및 annotation (sawshark 사용)
- **Skip**: `--skip-sawfish`로 비활성화 가능

#### HIPHASE
- **Container**: `quay.io/pacbio/hiphase:1.6.0_build1`
- **Input**:
  ```groovy
  tuple val(meta), path(bam), path(bai)
  path small_vcf, path small_vcf_tbi  # DEEPVARIANT small variants
  path sv_vcf, path sv_vcf_tbi        # SAWFISH_CALL SV variants
  path ref_fasta, path ref_fasta_index
  ```
- **Output**:
  ```groovy
  tuple val(meta), path(hiphase.bam), path(hiphase.bam.bai), emit: bam
  tuple val(meta), path(hiphase.small.vcf.gz), path(hiphase.small.vcf.gz.tbi), emit: small_vcf
  tuple val(meta), path(hiphase.sv.vcf.gz), path(hiphase.sv.vcf.gz.tbi), emit: sv_vcf
  path "hiphase.stats.json", emit: stats
  path "hiphase.blocks.json", emit: blocks
  path "hiphase.summary.json", emit: summary
  ```
- **Resources**: 24 CPUs, 128 GB, 4h (process_high)
- **참고**: Small variant VCF + Structural variant VCF를 사용하여 haplotype phasing 수행

#### TRGT
- **Container**: `quay.io/pacbio/trgt:5.0.0`
- **Input**: tuple(meta, bam, bai, ref_fasta, ref_fasta_index, trgt_catalog)
- **Output**: tuple(meta, vcf, vcf_tbi, spanning_bam, spanning_bai)
- **Resources**: 16 CPUs, 64 GB, 4h (process_high)

---

## FAMILY_WORKFLOW

### Flow Diagram

```
SAMPLESHEET CSV (trio: father, mother, child)
    ↓
Per-sample UPSTREAM (same as SINGLETON)
    ↓
    ├─→ DEEPVARIANT (3 samples × 3 gVCFs)
    ↓
GLNEXUS (Joint calling)
    ↓
    Multi-sample joint VCF (3 samples in 1 file)
    ↓
BCFTOOLS_SPLIT_BY_SAMPLE
    ↓
    Per-sample VCFs (3 files)
    ↓
Per-sample DOWNSTREAM
    ↓
    ├─→ HIPHASE (3 samples)
    ├─→ TRGT (3 samples)
    └─→ PBSTARPHASE (Family-based phasing)
```

### FAMILY_WORKFLOW Specific Modules

#### GLNEXUS
- **Container**: `quay.io/pacbio/glnexus:latest`
- **Input**: tuple(meta, gvcf_list, ref_fasta, ref_fasta_index)
- **Output**: tuple(meta, joint_vcf, joint_vcf_tbi)
- **Resources**: 16 CPUs, 128 GB, 24h (process_very_high)

#### BCFTOOLS_SPLIT_BY_SAMPLE
- **Container**: `docker.io/biocontainers/bcftools:1.21--h8b25389_0`
- **Input**: tuple(meta, joint_vcf, joint_vcf_tbi, sample_ids_list)
- **Output**: tuple(meta, split_vcf, split_vcf_tbi)
- **Resources**: 8 CPUs, 32 GB, 2h (process_medium)
- **Function**: Multi-sample VCF → Per-sample VCFs

#### PBSTARPHASE
- **Container**: `quay.io/pacbio/pbstarphase:latest`
- **Input**: tuple(meta, ref_fasta, ref_fasta_index, pbstarphase_bam, pbstarphase_json)
- **Output**: tuple(meta, phased_vcf, phased_vcf_tbi)
- **Resources**: 16 CPUs, 64 GB, 8h (process_high)

---

## Channel Flow

### SINGLETON Channel Types

```groovy
// Input
samples_ch: channel
    .fromPath(samplesheet)
    .splitCsv(header:true)
    .map { row -> tuple(row.sample, row.bam, row.sex) }

// PBMM2_ALIGN
ch_input: tuple(val(meta), path(bam))
ch_output: tuple(val(meta), path("*.bam"), path("*.bai"))

// DEEPVARIANT (sharded)
ch_sharded: channel
    .from(0..7)  // 8 shards
    .combine(samples_ch)
    .map { meta, bam, shard_idx ->
        def task_start = shard_idx * 8
        def task_end = task_start + 7
        tuple(meta, bam, shard_idx, task_start, task_end)
    }

// HIPHASE
ch_hiphase: tuple(val(meta), path(bam), path(bai), path(vcf), path(vcf_tbi))
```

### FAMILY Channel Types

```groovy
// Per-sample UPSTREAM
ch_upstream: tuple(val(meta), path(bam))

// GLNEXUS (grouped by family)
ch_gvcf_grouped: channel
    .map { meta, gvcf -> tuple(meta.case_id, gvcf) }
    .groupTuple(by: 0)
    .map { case_id, gvcfs -> tuple([id: case_id], gvcfs.flatten()) }

// BCFTOOLS_SPLIT (multi-sample → per-sample)
ch_split: channel
    .from(glnexus_joint_vcf)
    .splitCsv(header:true)  // sample_ids_list
    .map { sample_id ->
        tuple([id: sample_id], "${sample_id}.vcf.gz", "${sample_id}.vcf.gz.tbi")
    }
```

---

## Emit Names

### UPSTREAM Subworkflow

```groovy
emit:
    aligned_bam      // tuple(meta, bam, bai)
    samtools_stats   // tuple(meta, stats)
    mosdepth_region  // tuple(meta, region_bed)
    mosdepth_global  // tuple(meta, global_dist)
    gvcf             // tuple(meta, gvcf, gvcf_tbi)
    small_vcf        // tuple(meta, vcf, vcf_tbi)
    paraphase_json   // tuple(meta, json)
    paraphase_bam    // tuple(meta, bam, bai)
    paraphase_vcf    // tuple(meta, vcf, vcf_tbi)
    sv_discover_tar  // tuple(meta, tar)
    mitorsaw_vcf     // tuple(meta, vcf, vcf_tbi)
```

### DOWNSTREAM Subworkflow

```groovy
emit:
    hiphase_bam      // tuple(meta, bam, bai)
    hiphase_vcf      // tuple(meta, vcf, vcf_tbi)
    hiphase_stats    // tuple(meta, stats)
    trgt_vcf         // tuple(meta, vcf, vcf_tbi)
    trgt_bam         // tuple(meta, bam, bai)
    methbat_bam      // tuple(meta, bam, bai) [optional]
    pharmcat_report  // tuple(meta, report) [optional]
    pbstarphase_vcf  // tuple(meta, vcf, vcf_tbi) [family only]
```

### JOINT_CALLING Subworkflow

```groovy
emit:
    joint_vcf        // tuple(meta, vcf, vcf_tbi) - multi-sample
    split_vcf        // tuple(sample_id, vcf, vcf_tbi) - per-sample
    sv_joint_vcf     // tuple(meta, vcf, vcf_tbi) - multi-sample SV
```

---

## Reference Files

### Required

```bash
# FASTA
--fasta /path/to/GRCh38.fa
--fasta_fai /path/to/GRCh38.fa.fai

# TRGT catalog
--trgt_catalog /path/to/adotto_strchive_20250827.hg38.bed.gz

# Sawfish
--sawfish_exclude_bed /path/to/exclude_regions.hg38.bed.gz
--expected_male_bed /path/to/expected_cn.XY.bed
--expected_female_bed /path/to/expected_cn.XX.bed
```

### Optional

```bash
# Methylation
--methbat_cpg_islands /path/to/cpg_islands.bed.gz

# Pharmacogenomics
--pharmcat_positions_vcf /path/to/pharmcat_positions.vcf.gz

# Annotation
--gff /path/to/annotation.gff3.gz
--clinvar_lookup /path/to/clinvar.lookup.tsv
--lof_lookup /path/to/lof.lookup.tsv
--phrank_lookup /path/to/phrank.lookup.tsv

# SV population
--sv_population_vcf /path/to/sv_populations.vcf.gz

# Slivar
--slivar_common_biallelic /path/to/common_biallelic.vcf.gz
```

---

## Execution Order

### SINGLETON

```
1. PBMM2_ALIGN (parallel, all samples)
2. SAMTOOLS_STATS (parallel)
3. MOSDEPTH (parallel)
4. DEEPVARIANT_MAKE_EXAMPLES (parallel, 8 shards × N samples)
5. DEEPVARIANT_CALL_VARIANTS (serial, per-sample)
6. DEEPVARIANT_POSTPROCESS (parallel)
7. PARAPHASE (parallel)
8. HIPHASE (parallel)
9. TRGT (parallel)
10. METHBAT (parallel, optional)
11. PHARMCAT (parallel, optional)
12. MULTIQC (serial, 1 job)
```

### FAMILY

```
1-11. Per-sample UPSTREAM (same as SINGLETON)
12. GLNEXUS (serial, per-family)
13. BCFTOOLS_SPLIT_BY_SAMPLE (parallel)
14. HIPHASE (parallel, per-sample)
15. TRGT (parallel, per-sample)
16. PBSTARPHASE (serial, per-family)
17. MULTIQC (serial, 1 job)
```

---

## Sample Sheet Format

### SINGLETON

```csv
sample,bam,sex,phenotype,paternal_id,maternal_id,case_id
SAMPLE1,/path/to/sample1.hifi_reads.bam,1,2,0,0,singleton_1
```

### FAMILY (Trio)

```csv
sample,bam,sex,phenotype,paternal_id,maternal_id,case_id
CHILD,/path/to/child.hifi_reads.bam,2,1,FATHER_ID,MOTHER_ID,family_1
FATHER,/path/to/father.hifi_reads.bam,1,2,0,0,family_1
MOTHER,/path/to/mother.hifi_reads.bam,2,1,0,0,family_1
```

**Fields**:
- `sample`: Unique sample ID (must match BAM @RG SM tag and VCF sample ID)
- `bam`: Path to HiFi reads BAM file
- `sex`: 1=male, 2=female, 0=unknown
- `phenotype`: 1=affected, 2=unaffected, 0=unknown
- `paternal_id`: Father's sample ID (0 if not applicable)
- `maternal_id`: Mother's sample ID (0 if not applicable)
- `case_id`: Family/group ID for joint calling

---

## Critical Rules

### Sample ID Management ⭐⭐⭐

**Rule**: VCF sample ID = BAM @RG SM = Samplesheet sample_id

**Verification**:
```bash
# Check BAM @RG SM tag
samtools view -H file.bam | grep "@RG"

# Check VCF header
zcat file.vcf.gz | grep "^#CHROM"

# Check samplesheet
cat samplesheet.csv | head -1
```

**Failure to follow this rule**:
- HIPHASE error: "Sample not found in VCF"
- Channel mismatch
- Data loss

---

## WDL Reference Mapping

| WDL Task | Nextflow Module | Notes |
|----------|----------------|-------|
| `pbmm2_align` | PBMM2_ALIGN | Custom module |
| `samtools_stats` | SAMTOOLS_STATS | nf-core standard |
| `mosdepth` | MOSDEPTH | nf-core standard |
| `deepvariant` | DEEPVARIANT_MAKE_EXAMPLES + CALL_VARIANTS + POSTPROCESS | Custom sharding |
| `paraphase` | PARAPHASE | Custom module |
| `hiphase` | HIPHASE | Custom module |
| `trgt` | TRGT | Custom module |
| `glnexus` | GLNEXUS | Custom module |
| `split_vcf_by_sample` | BCFTOOLS_SPLIT_BY_SAMPLE | Custom module |
| `pbstarphase` | PBSTARPHASE | Custom module |

---

**Last Updated**: 2026-02-24
**Version**: 1.0.0
**Status**: Ready for implementation
