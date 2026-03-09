# Real Data Test 실행 가이드

## 개요
실제 WGS 데이터를 사용한 nf-core 파이프라인 테스트 수행 방법

---

## 🎯 목적

실제 HiFi sequencing 데이터를 사용하여 파이프라인의 end-to-end 실행을 검증하고, 결과 파일의 정합성을 확인합니다.

---

## 📋 사전 준비

### 1. 데이터 준비

**실제 BAM 파일 요구사항**:
- HiFi reads BAM (PacBio aligned)
- 크기: ~3-4 GB per sample
- BAM @RG SM 태그 포함 (sample ID)

**BAM 헤더 확인**:
```bash
samtools view -H <bam_file> | grep "@RG"
```

**출력 예시**:
```
@RG     ID:KPP-BLD-240082  PL: PacBio   SM:KPP-BLD-240082
```

### 2. Reference 파일 준비

**필수 reference 파일**:
```bash
# GRCh38 예시
REF_BASE="/path/to/resources/hifi-wdl-resources-v3.1.0/GRCh38"

# 필수 파일
- human_GRCh38_no_alt_analysis_set.fasta
- human_GRCh38_no_alt_analysis_set.fasta.fai
- human_GRCh38_no_alt_analysis_set.dict
- trgt/adotto_strchive_20250827.hg38.bed.gz

# 선택 파일
- exclude_regions.hg38.bed.gz
- expected_cn.XY.bed
- expected_cn.XX.bed
```

### 3. Samplesheet 작성

**형식**:
```csv
sample,bam,sex,phenotype,paternal_id,maternal_id,case_id
KPP-BLD-240082,/path/to/sample.bam,1,2,0,0,singleton
```

**필드 설명**:
- `sample`: Sample ID (VCF sample ID와 일치해야 함)
- `bam`: BAM 파일 절대 경로
- `sex`: 1=male, 2=female
- `phenotype`: 1=control, 2=case
- `paternal_id`, `maternal_id`: 0 if unknown
- `case_id`: family grouping용 (singleton/family_id)

---

## 🚀 실행 절차

### Option 1: 신규 실행 (Fresh Run)

**실행 스크립트**:
```bash
#!/bin/bash
set -euo pipefail

PIPELINE_DIR="/path/to/nf-core-hifihumanwgs"
REF_BASE="/path/to/resources/GRCh38"
TIMESTAMP=$(date +%Y%m%d_%H%M%S)
OUTDIR="workspace/singleton/results_real_${TIMESTAMP}"

cd "${PIPELINE_DIR}"

# Lock 파일 제거
rm -f .nextflow/cache/*/db/LOCK

# 실행
nextflow run . \
  -profile amdtb,docker \
  --workflow singleton \
  --input tests/data/samplesheet_singleton_test.csv \
  --genome GRCh38 \
  --ref_fasta ${REF_BASE}/human_GRCh38_no_alt_analysis_set.fasta \
  --ref_fasta_index ${REF_BASE}/human_GRCh38_no_alt_analysis_set.fasta.fai \
  --ref_dict ${REF_BASE}/human_GRCh38_no_alt_analysis_set.dict \
  --trgt_catalog ${REF_BASE}/trgt/adotto_strchive_20250827.hg38.bed.gz \
  --sawfish_exclude_bed ${REF_BASE}/exclude_regions.hg38.bed.gz \
  --expected_male_bed ${REF_BASE}/expected_cn.XY.bed \
  --expected_female_bed ${REF_BASE}/expected_cn.XX.bed \
  --outdir ${OUTDIR}
```

### Option 2: 이전 실행 재개 (Resume)

**장점**:
- 완료된 process는 건너뜀
- 실패한 지점부터 재개
- 시간 절약

**실행 방법**:
```bash
# 동일 outdir 사용
nextflow run . \
  -profile amdtb,docker \
  --workflow singleton \
  ... (동일 파라미터) ... \
  --outdir <이전_outdir> \
  -resume
```

### Option 3: 성공한 실행 복제

**단계**:
1. 성공한 실행의 파라미터 추출
```bash
nextflow log | grep "<successful_run_name>"
```

2. 파라미터 복사하여 재실행
```bash
nextflow log "<run_name>" -f command
```

---

## 📊 실행 결과 확인

### 1. 결과 디렉토리 구조

```
results_real_<timestamp>/
├── pbmm2/                    # Alignment
│   ├── *.aligned.bam
│   └── *.aligned.bam.bai
├── deepvariant/              # Small variant calling
│   ├── *.deepvariant.vcf.gz
│   └── *.deepvariant.g.vcf.gz
├── paraphase/                # Read-based phasing
│   ├── *.paraphase.bam
│   ├── *.paraphase.json
│   └── *.paraphase.vcf.gz
├── hiphase/                  # Haplotype phasing
│   ├── *.hiphase.bam
│   ├── *.hiphase.summary.json  ⭐
│   └── *.hiphase.vcf.gz
├── trgt/                     # Tandem repeat genotyping
│   ├── *.trgt.sorted.vcf.gz
│   └── *.trgt.spanning.sorted.bam
├── multiqc/                  # QC report
│   └── multiqc_report.html
└── pipeline_info/           # Execution reports
```

### 2. 핵심 결과 파일 확인

**HIPHASE Summary**:
```bash
cat hiphase/*.hiphase.summary.json | head -5
```

**출력 예시**:
```
sample_name  chromosome  num_variants  num_phased  num_blocks
SAMPLE001   chr1        207768       67890       2967
```

**VCF 파일 존재 확인**:
```bash
# DeepVariant VCF
ls -lh deepvariant/*.vcf.gz

# HIPHASE VCF
ls -lh hiphase/*.vcf.gz

# TRGT VCF
ls -lh trgt/*.vcf.gz
```

### 3. MultiQC Report 확인

```bash
# Browser에서 열기
firefox multiqc/multiqc_report.html
```

---

## ⚠️ 일반적인 문제 및 해결

### 문제 1: Sample ID Mismatch

**에러**:
```
Sample name "SAMPLE001" was not found in VCF
```

**원인**: Samplesheet sample_id ≠ BAM @RG SM tag ≠ VCF sample ID

**해결**:
```bash
# BAM SM 태그 확인
samtools view -H sample.bam | grep "@RG" | grep -o "SM:[^\\t]*"

# VCF sample ID 확인
zcat file.vcf.gz | grep "^#CHROM"

# Samplesheet 수정
sample,BAM,...  # ← VCF sample ID와 일치하도록 수정
```

### 문제 2: Reference 파일 경로

**에러**:
```
ERROR: --fasta is required!
```

**해결**:
```bash
# 정확한 경로 확인
ls -lh ${REF_BASE}/human_GRCh38_no_alt_analysis_set.fasta*

# nextflow_schema.json 확인
# --fasta (not --ref_fasta)
```

### 문제 3: Missing workflow output

**에러**:
```
Missing workflow output parameter: hiphase_summary
```

**해결**:
- **[REUSE_WORKFLOW_OUTPUT_DEBUG.md](REUSE_WORKFLOW_OUTPUT_DEBUG.md)** 참조
- Git diff로 코드 변경 확인
- 성공한 실행의 outdir 사용하여 resume

---

## 📈 실행 시간 예측

**Single sample (~3.4GB BAM)**:
- PBMM2 alignment: 30-40분 (64 threads)
- DeepVariant: 1-2시간 (24 threads × 8 shards)
- ParaPhase: 10-15분
- HiPhase: 30-40분
- TRGT: 20-30분
- **총 예상 시간**: 3-4시간

**팁**: `-resume` 사용으로 중단 후 재개 가능

---

## 🎯 성공 기준

### 필수 결과 파일
- [x] PBMM2 aligned BAM + index
- [x] DeepVariant VCF + index
- [x] HIPHASE BAM + VCF + summary.json
- [x] PARAPHASE BAM + JSON + VCF
- [x] TRGT VCF + spanning BAM
- [x] MultiQC report

### 품질 확인
- HIPHASE summary.json: num_phased > 0
- VCF 파일: records > 0
- MultiQC: 모든 샘플에 대한 QC 통계 존재

---

## 📚 관련 문서

- **[REAL_DATA_TEST.md](REAL_DATA_TEST.md)**: 프로젝트별 real data test 기록
- **[DIRECTORY_STRUCTURE.md](DIRECTORY_STRUCTURE.md)**: 결과 디렉토리 표준
- **[REUSE_WORKFLOW_OUTPUT_DEBUG.md](REUSE_WORKFLOW_OUTPUT_DEBUG.md)**: Workflow output 에러 해결
- **[PIPELINE_FLOW_DETAIL.md](PIPELINE_FLOW_DETAIL.md)**: Pipeline 상세 흐름

---

## 명령어 작명 제안

### 실행 스크립트
```bash
# 신규 실행
run_singleton_realdata_fresh.sh
run_singleton_test_fresh.sh

# Resume 실행
run_singleton_resume.sh
run_singleton_realdata_resume.sh

# 성공한 실행 복제
replicate_successful_run.sh
clone_cranky_caravaggio.sh
```

### 문서 명명
```bash
# 가이드
docs/guide/real_data_test.md
docs/howto/test_with_real_data.md

# 템플릿
templates/run_singleton_realdata.sh.template
```

---

**마지막 업데이트**: 2026-02-27
**버전**: 1.0.0
