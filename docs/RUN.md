# Pipeline 실행 가이드

**작성일**: 2026-02-27
**버전**: 1.0.0
**Workflow**: Singleton HiFi Human WGS

---

## 개요

본 문서는 nf-core HiFi Human WGS 파이프라인을 실행하는 방법에 대한 가이드입니다.

---

## 1. 실행 전 준비

### 1.1 필수 파일 확인

```bash
# Samplesheet 파일
ls -lh samplesheet_singleton_test.csv

# Reference 파일 (nextflow.config에 설정됨)
# - FASTA: /.../GRCh38/human_GRCh38_no_alt_analysis_set.fasta
# - TRGT catalog: /.../GRCh38/trgt/adotto_strchive_20250827.hg38.bed.gz
# - Expected CN BEDs: /.../GRCh38/expected_cn.{XY,XX}.bed
# - Methbat CpG islands: /.../GRCh38/methbat/cpgIslandExt.sorted.hg38.tsv
```

### 1.2 Samplesheet 형식

- singleton test input file : 
   - /ess/dlstibm/home/minmin/project/HiFi-human-WGS-WDL__v3.2.0/nf-core-hifihumanwgs/nf-core-hifihumanwgs/samplesheet_singleton_test.csv 
   - /ess/dlstibm/home/minmin/project/HiFi-human-WGS-WDL__v3.2.0/nf-core-hifihumanwgs/nf-core-hifihumanwgs/tests/data/samplesheet_singleton_test.csv
- family test input file : 
   - samplesheet_real_trio.csv

```csv
sample,bam,sex,phenotype,paternal_id,maternal_id,case_id
KPP-BLD-240082,/ess/dlstibm/Analysis/2025.KCDCP_KimBongjo_WGS_1/KPP-BLD-240082/m84065_250918_011545.hifi_reads.bam,1,2,0,0,singleton_test_1
```

**필드**:
- samplesheet.csv 는 7 컬럼 구성
- sample : 샘플의 id(samtools view -H 에서 RG 상 SM tag 에서 추출)
- family : 해당 family id
- sex : 0(unknown),1(male),2(female)
- phenotype : 0(unknown),2(affected),1(unaffected)
- paternal_id : 해당 family 에서 father id
- maternal_id : 해당 family 에서 mother id
- case_id : 해당 family 를 나타내는 문자 : HG002_Trio

---

## 2. 기본 실행 명령어

### 2.1 최소한의 실행 명령어 (권장)

```bash
# Timestamp 자동 생성
TIMESTAMP=$(date +%Y%m%d_%H%M%S)

# 실행
nextflow run . \
  -profile amdtb,docker \
  --input samplesheet_singleton_test.csv \
  --genome GRCh38 \
  --outdir workspace/singleton/results_real_${TIMESTAMP}
```

**설명**:
- `-profile amdtb,docker`: SLURM executor + Docker containers 사용
- `--input`: Samplesheet 파일 경로
- `--genome GRCh38`: Reference genome (nextflow.config에서 모든 경로 자동 설정)
- `--outdir`: 결과 출력 디렉토리 (필수 파라미터)

### 2.2 모든 파라미터를 명시한 실행 명령어

```bash
TIMESTAMP=$(date +%Y%m%d_%H%M%S)

nextflow run . \
  -profile amdtb,docker \
  --input samplesheet_singleton_test.csv \
  --genome GRCh38 \
  --fasta /ess/dlstibm/home/minmin/project/HiFi-human-WGS-WDL__v3.2.0/resources/hifi-wdl-resources-v3.1.0/GRCh38/human_GRCh38_no_alt_analysis_set.fasta \
  --fasta_fai /ess/dlstibm/home/minmin/project/HiFi-human-WGS-WDL__v3.2.0/resources/hifi-wdl-resources-v3.1.0/GRCh38/human_GRCh38_no_alt_analysis_set.fasta.fai \
  --trgt_catalog /ess/dlstibm/home/minmin/project/HiFi-human-WGS-WDL__v3.2.0/resources/hifi-wdl-resources-v3.1.0/GRCh38/trgt/adotto_strchive_20250827.hg38.bed.gz \
  --expected_male_bed /ess/dlstibm/home/minmin/project/HiFi-human-WGS-WDL__v3.2.0/resources/hifi-wdl-resources-v3.1.0/GRCh38/expected_cn.XY.bed \
  --expected_female_bed /ess/dlstibm/home/minmin/project/HiFi-human-WGS-WDL__v3.2.0/resources/hifi-wdl-resources-v3.1.0/GRCh38/expected_cn.XX.bed \
  --methbat_cpg_islands /ess/dlstibm/home/minmin/project/HiFi-human-WGS-WDL__v3.2.0/resources/hifi-wdl-resources-v3.1.0/GRCh38/methbat/cpgIslandExt.sorted.hg38.tsv \
  --outdir workspace/singleton/results_real_${TIMESTAMP}
```

**참고**: `--genome GRCh38`만 지정하면 나머지는 `nextflow.config`에서 자동 설정됩니다.

---

## 3. 자동화된 실행 (스크립트 사용)

### 3.1 표준 실행 방식 (권장)

```bash
# Singleton workflow 실행
./scripts/run_pipeline.sh singleton real \
  --input samplesheet_singleton_test.csv

# 결과는 workspace/singleton/results_real_TIMESTAMP/ 에 저장
```

**장점**:
- Timestamp가 자동으로 생성됨
- 결과가 표준화된 위치에 저장
- 로그 자동 저장

### 3.2 스크립트 없이 직접 실행 (outdir 명시)

```bash
# Timestamp 생성
TIMESTAMP=$(date +%Y%m%d_%H%M%S)

# 실행
nextflow run . \
  -profile amdtb,docker \
  --input samplesheet_singleton_test.csv \
  --genome GRCh38 \
  --outdir workspace/singleton/results_real_${TIMESTAMP}
```

**참고**: DIRECTORY_STRUCTURE.md의 표준 경로를 따릅니다.

---

## 4. 실행 결과 확인

### 4.1 결과 디렉토리 구조

```
workspace/singleton/results_real_20260227_230000/
├── pbmm2_align/
│   └── KPP-BLD-240082.aligned.bam
├── deepvariant/
│   └── KPP-BLD-240082.deepvariant.vcf.gz
├── paraphase/
│   ├── KPP-BLD-240082.paraphase.bam
│   └── KPP-BLD-240082.paraphase.vcf.gz
├── hiphase/
│   ├── KPP-BLD-240082.hiphase.bam
│   └── KPP-BLD-240082.hiphase.vcf.gz
├── trgt/
│   └── KPP-BLD-240082.trgt.sorted.vcf.gz
├── pbstarphase/
│   └── KPP-BLD-240082.pbstarphase.json
├── methbat/
│   └── KPP-BLD-240082.methbat.profile.json
├── pharmcat/
│   └── KPP-BLD-240082.pharmcat.report.html
├── multiqc/
│   └── multiqc_report.html
└── pipeline_info/
    └── nf_core_hifihumanwgs_software_mqc_versions.yml
```

### 4.2 주요 결과 파일

| 파일 | 설명 |
|------|------|
| `*.aligned.bam` | PBMM2 alignment 결과 (HiFi reads) |
| `*.deepvariant.vcf.gz` | Small variants (SNVs/Indels) |
| `*.hiphase.vcf.gz` | Phased variants (DEEPVARIANT + HiPhase) |
| `*.trgt.sorted.vcf.gz` | Tandem repeat genotyping |
| `multiqc_report.html` | QC 요약 보고서 |

---

## 5. 파이프라인 재시작 (-resume)

### 5.1 -resume 사용 (중요!)

```bash
# Timestamp 생성 (첫 실행 시)
TIMESTAMP=$(date +%Y%m%d_%H%M%S)

# 항상 -resume 사용 (재시작 시)
nextflow run . \
  -profile amdtb,docker \
  --input samplesheet_singleton_test.csv \
  --genome GRCh38 \
  --outdir workspace/singleton/results_real_${TIMESTAMP} \
  -resume
```

**-resume 장점**:
- ✅ 완료된 작업은 건너뜀 (cache hit)
- ✅ 실패한 작업만 재실행
- ✅ 시간과 컴퓨팅 리소스 절약

### 5.2 Work directory 보존 (필수!)

```bash
# ✅ 올바른 cleanup (프로세스만 중단)
scancel -u $(whoami)
pkill -9 -f "nextflow run"

# ❌ 잘못된 cleanup (work 삭제)
# rm -rf work/  # 절대 금지!
```

**중요**: `work/` 디렉토리가 보존되어야 `-resume`이 작동합니다.

자세한 내용은 `docs/REUSE_CLEANUP_RESUME.md` 참고.

---

## 6. Optional 모듈 제어

### 6.1 Skip 파라미터

```bash
# PHARMCAT만 비활성화
TIMESTAMP=$(date +%Y%m%d_%H%M%S)
nextflow run . \
  -profile amdtb,docker \
  --input samplesheet_singleton_test.csv \
  --genome GRCh38 \
  --outdir workspace/singleton/results_real_${TIMESTAMP} \
  --skip_pharmcat \
  -resume

# METHBAT만 비활성화
TIMESTAMP=$(date +%Y%m%d_%H%M%S)
nextflow run . \
  -profile amdtb,docker \
  --input samplesheet_singleton_test.csv \
  --genome GRCh38 \
  --outdir workspace/singleton/results_real_${TIMESTAMP} \
  --skip_methbat \
  -resume

# PBSTARPHASE만 비활성화
TIMESTAMP=$(date +%Y%m%d_%H%M%S)
nextflow run . \
  -profile amdtb,docker \
  --input samplesheet_singleton_test.csv \
  --genome GRCh38 \
  --outdir workspace/singleton/results_real_${TIMESTAMP} \
  --skip_pbstarphase \
  -resume
```

### 6.2 Skip 파라미터 목록

| 파라미터 | 기본값 | 설명 |
|----------|--------|------|
| `--skip_pbstarphase` | `false` | Star-based phasing 비활성화 |
| `--skip_methbat` | `false` | Methylation analysis 비활성화 |
| `--skip_pharmcat` | `false` | Pharmacogenomics 비활성화 |

---

## 7. 실행 모니터링

### 7.1 실시간 모니터링

```bash
# SLURM jobs 상태
watch -n 10 'squeue -u $(whoami)'

# Nextflow 로그 실시간 확인
tail -f .nextflow.log

# 완료된 process 수
grep "completed process" .nextflow.log | wc -l

# 에러 확인
grep "ERROR" .nextflow.log
```

### 7.2 Work directory 크기 확인

```bash
# Work directory 크기
du -sh work/

# Process 디렉토리 수
find work/ -type d -mindepth 1 | wc -l
```

---

## 8. 실행 프로필

### 8.1 사용 가능한 프로필

```bash
# AMDTB cluster (SLURM + Docker)
-profile amdtb,docker

# Local execution (Docker)
-profile docker

# Test profile (stub run)
-profile test,docker
```

### 8.2 프로필 설정 위치

```bash
# conf/base.config: 기본 설정
# conf/amdtb.config: SLURM executor 설정
# nextflow.config: 파라미터 기본값
```

---

## 9. Troubleshooting

### 9.1 "File does not exist" 에러

**원인**: Reference 파일 경로 오류

**해결**:
```bash
# nextflow.config의 경로 확인
grep "trgt_catalog\|fasta\|expected_" nextflow.config

# 파일 존재 확인
ls -lh /path/to/reference/file
```

### 9.2 "Unauthorized" container 에러

**원인**: Docker image를 pull할 수 없음

**해결**:
```bash
# 수동으로 image pull 확인
docker pull biocontainers/samtools:1.22.1--h96c455f_0
docker pull quay.io/pacbio/pbmm2:1.12.0
docker pull pgkb/pharmcat:2.15.4
```

### 9.3 "Exit code 125" 에러

**원인**: Container 실행 실패

**해결**:
```bash
# Work directory의 에러 로그 확인
cat work/<hash>/.command.err

# Container image 확인
grep "container " modules/local/<module>/main.nf
```

### 9.4 "pipeline failed with errors"

**원인**: 하나 이상의 process 실패

**해결**:
```bash
# 실패한 process 확인
grep "terminated with an error" .nextflow.log

# 해당 work directory의 에러 로그 확인
cat work/<hash>/.command.err

# -resume으로 수정 후 재시작
# 수정 → nextflow run ... -resume
```

---

## 10. 실행 완료 후 확인

### 10.1 성공 여부 확인

```bash
# 성공: "Pipeline completed successfully" 메시지
grep "completed successfully" .nextflow.log

# 실패: "Pipeline completed with errors" 메시지
grep "completed with errors" .nextflow.log
```

### 10.2 결과 파일 확인

```bash
# MultiQC 보고서 (모든 QC 요약)
ls -lh workspace/singleton/results_real_*/multiqc/

# 주요 출력 파일
find workspace/singleton/results_real_* -name "*.vcf.gz" -o -name "*.bam"
```

### 10.3 로그 저장

```bash
# 실행 로그 저장
./scripts/save_logs.sh singleton run

# 최신 로그 확인
cat log/run/singleton/latest.txt
```

---

## 11. 자주 사용하는 명령어

### 11.1 전체 실행 (표준)

```bash
TIMESTAMP=$(date +%Y%m%d_%H%M%S)
nextflow run . \
  -profile amdtb,docker \
  --input samplesheet_singleton_test.csv \
  --genome GRCh38 \
  --outdir workspace/singleton/results_real_${TIMESTAMP}
```

### 11.2 재시작 (-resume)

```bash
TIMESTAMP=$(date +%Y%m%d_%H%M%S)
nextflow run . \
  -profile amdtb,docker \
  --input samplesheet_singleton_test.csv \
  --genome GRCh38 \
  --outdir workspace/singleton/results_real_${TIMESTAMP} \
  -resume
```

### 11.3 Optional 모듈 skip

```bash
TIMESTAMP=$(date +%Y%m%d_%H%M%S)
nextflow run . \
  -profile amdtb,docker \
  --input samplesheet_singleton_test.csv \
  --genome GRCh38 \
  --outdir workspace/singleton/results_real_${TIMESTAMP} \
  --skip_pharmcat \
  -resume
```

---

## 12. 참고 문서

- **디렉토리 구조**: `docs/DIRECTORY_STRUCTURE.md`
- **Cleanup/Resume**: `docs/REUSE_CLEANUP_RESUME.md`
- **HiFi 모듈 통합**: `docs/REUSE_HIFI_MODULES_INTEGRATION.md`
- **Optional 모듈**: `docs/REUSE_OPTIONAL_MODULES_PATTERN.md`
- **nf-core 문서**: https://nf-co.re/docs
- **Nextflow 문서**: https://www.nextflow.io/docs/latest/

---

**작성자**: Claude Sonnet
**최종 수정**: 2026-02-27
**버전**: 1.0.0
