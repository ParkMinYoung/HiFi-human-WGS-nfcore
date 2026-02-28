# Singleton Workflow QC 모듈 추가 완료 보고서

**작성일**: 2026-02-27
**버전**: 1.0.0
**상태**: 완료

---

## 요약

Singleton Workflow에 다음 QC 모듈들을 성공적으로 추가했습니다:

1. **PBMM2_ALIGN 이후**:
   - `samtools/flagstat`: BAM alignment 통계
   - `mosdepth`: sequencing depth 계산
   - `samtools/stats`: BAM QC (이미 설치됨, 연결 완료)

2. **DEEPVARIANT 이후**:
   - `bcftools/stats`: VCF 통계 (이미 설치됨, 연결 완료)

---

## 구현 내용

### 1. 설치된 nf-core 모듈

```bash
# 새로 설치된 모듈
nf-core modules install samtools/flagstat  # 완료
nf-core modules install mosdepth            # 완료

# 이미 설치된 모듈
samtools/stats    # 이미 있음
bcftools/stats    # 이미 있음
```

### 2. Workflow 구조

```
SAMPLESHEET CSV
    ↓
PBMM2_ALIGN (HiFi reads → aligned BAM)
    ↓
SAMTOOLS_INDEX (BAM indexing)
    ↓
    ├─→ SAMTOOLS_FLAGSTAT (BAM alignment 통계)
    ├─→ SAMTOOLS_STATS (BAM QC)
    └─→ MOSDEPTH (Sequencing depth)
    ↓
DEEPVARIANT (Small variant calling)
    ↓
    └─→ BCFTOOLS_STATS (VCF 통계)
    ↓
MULTIQC (QC aggregation)
```

### 3. Module I/O 연결

#### SAMTOOLS_FLAGSTAT
```groovy
Input:  tuple(meta, bam, bai)
Output: tuple(meta, "*.flagstat")
MultiQC: emit:flagstat → ch_multiqc_files
```

#### SAMTOOLS_STATS
```groovy
Input:  tuple(meta, bam, bai) + tuple(meta2, fasta)
Output: tuple(meta, "*.stats")
MultiQC: emit:stats → ch_multiqc_files
```

#### MOSDEPTH
```groovy
Input:  tuple(meta, bam, bai, bed) + tuple(meta2, fasta)
Output:
  - emit:global_txt → ch_multiqc_files
  - emit:summary_txt → ch_multiqc_files
  - emit:regions_txt (optional)
```

#### BCFTOOLS_STATS
```groovy
Input:  tuple(meta, vcf, tbi) + tuple(meta2, regions) + ... + tuple(meta6, fasta)
Output: tuple(meta, "*stats.txt")
MultiQC: emit:stats → ch_multiqc_files
```

---

## 설정 파일 수정

### 1. `conf/modules.config`

```groovy
// QC 모듈 설정 추가
withName: 'SAMTOOLS_FLAGSTAT' {
    ext.prefix = { "${meta.id}.flagstat" }
    publishDir = [
        path: { "${params.outdir}/qc/flagstat" },
        mode: params.publish_dir_mode,
        saveAs: { filename -> filename.equals('versions.yml') ? null : filename }
    ]
}

withName: 'SAMTOOLS_STATS' {
    ext.prefix = { "${meta.id}.stats" }
    publishDir = [
        path: { "${params.outdir}/qc/samtools_stats" },
        mode: params.publish_dir_mode,
        saveAs: { filename -> filename.equals('versions.yml') ? null : filename }
    ]
}

withName: 'MOSDEPTH' {
    ext.prefix = { "${meta.id}" }
    ext.args = { params.mosdepth_bed ? "--by ${params.mosdepth_bed}" : '' }
    publishDir = [
        path: { "${params.outdir}/qc/mosdepth" },
        mode: params.publish_dir_mode,
        saveAs: { filename -> filename.equals('versions.yml') ? null : filename }
    ]
}

withName: 'BCFTOOLS_STATS' {
    ext.prefix = { "${meta.id}.bcftools_stats" }
    publishDir = [
        path: { "${params.outdir}/qc/bcftools_stats" },
        mode: params.publish_dir_mode,
        saveAs: { filename -> filename.equals('versions.yml') ? null : filename }
    ]
}
```

### 2. `nextflow_schema.json`

```json
"mosdepth_bed": {
    "type": "string",
    "format": "file-path",
    "pattern": "^\\S+\\.bed(\\.gz)?$",
    "description": "Path to MOSDEPTH target regions BED file (optional).",
    "help_text": "BED file for targeted depth analysis with mosdepth. If not provided, whole-genome depth will be calculated.",
    "fa_icon": "fas fa-file-alt"
}
```

### 3. MultiQC Custom Content

다음 파일들이 생성되었습니다:

```
assets/multiqc_config/
├── samtools_flagstat_mqc.yaml  # Samtools flagstat custom content
├── mosdepth_mqc.yaml            # Mosdepth coverage custom content
└── bcftools_stats_mqc.yaml      # BCFtools stats custom content
```

**YAML with embedded data 방식 사용**:
- `data: |` 섹션에 실제 데이터 파싱 규칙 포함
- MultiQC가 자동으로 QC 결과 파일을 파싱하여 시각화

---

## 리소스 설정

### Label 별 리소스

| Module | Label | CPUs | Memory | Time |
|--------|-------|------|--------|------|
| PBMM2_ALIGN | process_max | 64 | 488 GB | 480h |
| SAMTOOLS_FLAGSTAT | process_single | 1 | 6 GB | 4h |
| SAMTOOLS_STATS | process_single | 1 | 6 GB | 4h |
| SAMTOOLS_INDEX | process_low | 2 | 12 GB | 4h |
| MOSDEPTH | process_medium | 6 | 36 GB | 8h |
| DEEPVARIANT | process_high | 12 | 72 GB | 16h |
| BCFTOOLS_STATS | process_single | 1 | 6 GB | 4h |

---

## 실행 예제

### 기본 실행

```bash
nextflow run main.nf \
  -profile test,docker \
  --input samplesheet_singleton_test.csv \
  --fasta /path/to/GRCh38.fa \
  --fasta_fai /path/to/GRCh38.fa.fai \
  --outdir results \
  -resume
```

### MOSDEPTH with BED file

```bash
nextflow run main.nf \
  -profile amdtb,docker \
  --input samplesheet_singleton_test.csv \
  --fasta /path/to/GRCh38.fa \
  --fasta_fai /path/to/GRCh38.fa.fai \
  --mosdepth_bed /path/to/target_regions.bed.gz \
  --outdir results \
  -resume
```

---

## 출력 디렉토리 구조

```
results/
├── alignment/
│   ├── sample1.aligned.bam
│   └── sample1.aligned.bam.bai
├── deepvariant/
│   ├── sample1.deepvariant.vcf.gz
│   ├── sample1.deepvariant.vcf.gz.tbi
│   ├── sample1.deepvariant.g.vcf.gz
│   └── sample1.deepvariant.g.vcf.gz.tbi
├── qc/
│   ├── flagstat/
│   │   └── sample1.flagstat
│   ├── samtools_stats/
│   │   └── sample1.stats
│   ├── mosdepth/
│   │   ├── sample1.global.dist.txt
│   │   ├── sample1.summary.txt
│   │   └── sample1.region.dist.txt (if BED provided)
│   └── bcftools_stats/
│       └── sample1.bcftools_stats.txt
└── multiqc/
    └── multiqc_report.html
```

---

## 검증 결과

### 1. Preview 실행 성공

```bash
nextflow run main.nf \
  -profile test,docker \
  --outdir /tmp/test_output \
  --input samplesheet_singleton_test.csv \
  -preview

# 결과:
# [-        ] NFC…S:HIFIHUMANWGS:PBMM2_ALIGN -
# [-        ] NFC…IFIHUMANWGS:SAMTOOLS_INDEX -
# [-        ] NFC…HUMANWGS:SAMTOOLS_FLAGSTAT -
# [-        ] NFC…IFIHUMANWGS:SAMTOOLS_STATS -
# [-        ] NFC…NWGS:HIFIHUMANWGS:MOSDEPTH -
# [-        ] NFC…S:HIFIHUMANWGS:DEEPVARIANT -
# [-        ] NFC…IFIHUMANWGS:BCFTOOLS_STATS -
# [-        ] NFC…ANWGS:HIFIHUMANWGS:MULTIQC -
# -[nf-core/hifihumanwgs] Pipeline completed successfully-
```

### 2. 모든 Module 연결 확인

- ✅ PBMM2_ALIGN → SAMTOOLS_FLAGSTAT
- ✅ PBMM2_ALIGN → SAMTOOLS_STATS
- ✅ PBMM2_ALIGN → MOSDEPTH
- ✅ DEEPVARIANT → BCFTOOLS_STATS
- ✅ All QC outputs → MULTIQC

### 3. Emit 확인

```groovy
emit:
    multiqc_report = MULTIQC.out.report.toList()
    versions       = ch_versions
    aligned_bam    = PBMM2_ALIGN.out.bam
    small_vcf      = DEEPVARIANT.out.vcf
    gvcf           = DEEPVARIANT.out.gvcf
```

---

## 주요 기술적 결정

### 1. MOSDEPTH Input 처리

**문제**: MOSDEPTH는 BED file을 optional parameter로 받지만, nf-core module은 tuple input으로 기대

**해결**:
```groovy
ch_mosdepth_bam_bed = PBMM2_ALIGN.out.bam
    .map { meta, bam, bai ->
        def bed_file = params.mosdepth_bed ? file(params.mosdepth_bed) : false
        [[id: meta.id], bam, bai, bed_file]
    }
```

### 2. BCFTOOLS_STATS Optional Inputs

**문제**: BCFTOOLS_STATS는 6개의 tuple input을 받지만, 대부분 optional

**해결**:
```groovy
ch_bcftools_regions = channel.empty()
ch_bcftools_targets = channel.empty()
ch_bcftools_samples = channel.empty()
ch_bcftools_exons = channel.empty()
ch_bcftools_fasta = ch_fasta.map { fasta -> [[id: 'genome'], fasta] }
```

### 3. MultiQC Custom Content

**결정**: YAML with embedded data 방식 사용
- 장점: 별도의 파이썬 스크립트 불필요
- 장점: MultiQC가 자동으로 데이터 파싱
- 장점: Git-friendly (텍스트 기반)

---

## 다음 단계

### 1. 실제 데이터 테스트

```bash
# 작은 실제 데이터로 테스트
nextflow run main.nf \
  -profile amdtb,docker \
  --input samplesheet_real_singleton.csv \
  --fasta /path/to/GRCh38.fa \
  --fasta_fai /path/to/GRCh38.fa.fai \
  --outdir ./tmp/results \
  -work-dir ./tmp/work \
  -resume
```

### 2. MultiQC Custom Content 파싱 확인

실제 QC 결과 파일이 생성된 후 MultiQC가 제대로 파싱하는지 확인 필요

### 3. Family Workflow 확장

Singleton Workflow가 완료되면 Family Workflow (joint calling) 구현

---

## 관련 파일

### 수정된 파일
- `workflows/hifihumanwgs.nf` - Singleton Workflow 구현
- `conf/modules.config` - QC 모듈 설정 추가
- `nextflow_schema.json` - mosdepth_bed 파라미터 추가

### 새로 생성된 파일
- `assets/multiqc_config/samtools_flagstat_mqc.yaml`
- `assets/multiqc_config/mosdepth_mqc.yaml`
- `assets/multiqc_config/bcftools_stats_mqc.yaml`

### 참고 문서
- `docs/PIPELINE_FLOW_DETAIL.md` - 전체 파이프라인 설계
- `docs/SINGLETON_QC_COMPLETE.md` - 본 문서

---

**완료일**: 2026-02-27
**다음 리뷰**: 실제 데이터 테스트 후
