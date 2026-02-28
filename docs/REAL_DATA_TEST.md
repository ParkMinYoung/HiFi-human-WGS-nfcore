# Real Data Test Guide

**Purpose**: 실제 HiFi 데이터를 사용한 파이프라인 전체 실행 및 결과 검증

---

## 📋 목차

1. [테스트 준비](#1-테스트-준비)
2. [실행 절차](#2-실행-절차)
3. [모니터링](#3-모니터링)
4. [결과 검증](#4-결과-검증)
5. [문제 해결](#5-문제-해결)
6. [체크리스트](#6-체크리스트)

---

## 1. 테스트 준비

### 1.1 입력 데이터 준비

#### Samplesheet CSV 작성

**파일 위치**: `tests/data/samplesheet_real_test.csv`

**필수 컬럼**:
```csv
sample,bam,sex,phenotype,paternal_id,maternal_id,case_id
KPP-BLD-240082,/path/to/sample.hifi_reads.bam,1,2,0,0,singleton
```

**컬럼 설명**:
| 컬럼 | 설명 | 예시 |
|------|------|------|
| `sample` | Sample ID (BAM @RG SM 태그와 일치) | `KPP-BLD-240082` |
| `bam` | HiFi BAM 파일 절대 경로 | `/path/to/sample.hifi_reads.bam` |
| `sex` | 성별 (1=남성, 2=여성) | `1` |
| `phenotype` | 표현형 | `2` |
| `paternal_id` | 아버지 ID (없으면 0) | `0` |
| `maternal_id` | 어머니 ID (없으면 0) | `0` |
| `case_id` | 케이스 ID | `singleton` |

#### Sample ID 일치 검증 (중요!)

**⚠️ 필수**: BAM @RG SM == VCF sample == Samplesheet sample_id

```bash
# 1. BAM SM 태그 확인
samtools view -H /path/to/sample.hifi_reads.bam | grep "@RG" | sed 's/.*SM:\([^\t]*\).*/\1/'

# 2. Samplesheet sample_id 확인
cut -d',' -f1 tests/data/samplesheet_real_test.csv

# 3. 일치 여부 확인
# 두 값이 정확히 일치해야 함!
```

**불일되지 않을 경우**:
```bash
# BAM SM 태그가 다른 경우
# Samplesheet sample_id를 BAM SM 태그에 맞춤 수정
```

### 1.2 Reference 데이터 준비

#### 필수 Reference 파일

```bash
# Reference base 경로 설정
REF_BASE="/ess/dlstibm/home/minmin/project/HiFi-human-WGS-WDL__v3.2.0/resources/hifi-wdl-resources-v3.1.0/GRCh38"
```

**개별 파일 확인**:

```bash
# 필수 파일
ls -lh ${REF_BASE}/human_GRCh38_no_alt_analysis_set.fasta
ls -lh ${REF_BASE}/human_GRCh38_no_alt_analysis_set.fasta.fai

# TRGT catalog
ls -lh ${REF_BASE}/adotto_strchive_20250827.hg38.bed.gz

# Sawfish exclusion BED
ls -lh ${REF_BASE}/exclude_regions.hg38.bed.gz

# Expected copy number BEDs (선택)
ls -lh ${REF_BASE}/expected_cn.XY.bed
ls -lh ${REF_BASE}/expected_cn.XX.bed
```

### 1.3 시스템 리소스 확인

```bash
# 디스크 공간 (최소 100GB 여유 공간)
df -h

# 메모리 (최소 128GB)
free -h

# GPU 가용 여부 (DeepVariant GPU 사용 시)
nvidia-smi
```

---

## 2. 실행 절차

### 2.1 실행 명령어 작성


#### 개별 파일 지정 형식

> **Note**: outdir 형식은 [DIRECTORY_STRUCTURE.md](DIRECTORY_STRUCTURE.md)를 참고하세요 (표준: `workspace/<workflow>/results_<run_type>/`) 

```bash
nextflow run . \
  -profile amdtb,docker \
  --workflow singleton \
  --input tests/data/samplesheet_real_test.csv \
  --genome GRCh38 \
  --ref_fasta ${REF_BASE}/human_GRCh38_no_alt_analysis_set.fasta \
  --ref_fasta_index ${REF_BASE}/human_GRCh38_no_alt_analysis_set.fasta.fai \
  --trgt_catalog ${REF_BASE}/adotto_strchive_20250827.hg38.bed.gz \
  --sawfish_exclude_bed ${REF_BASE}/exclude_regions.hg38.bed.gz \
  --expected_male_bed ${REF_BASE}/expected_cn.XY.bed \
  --expected_female_bed ${REF_BASE}/expected_cn.XX.bed \
  --outdir workspace/singleton/results_real__$(date +%Y%m%d_%H%M%S) \
  -resume
```

### 2.2 실행 시작

```bash
# 백그라운드 실행 (로그아웃되게)
nohup nextflow run . \
  -profile amdtb,docker \
  --workflow singleton \
  --input tests/data/samplesheet_real_test.csv \
  --genome GRCh38 \
  ...
  -resume \
  > logs/realdata_$(date +%Y%m%d_%H%M%S).log 2>&1 &

# 실행 중 로그 확인
tail -f logs/realdata_*.log
```

---

## 3. 모니터링

### 3.1 Nextflow Log 확인

#### 실시간 로그 모니터링

```bash
# 방법 1: Nextflow 로그 실시간 확인
tail -f .nextflow.log

# 방법 2: 에러만 필터링
tail -f .nextflow.log | grep -E "ERROR|WARN|completed"
```

#### 실행 상태 요약

```bash
# 현재 실행 상태
nextflow log
```

**출력 예시**:
```
Timestamp       Name                     Status   Exit
2026-02-25 22:45 ecstatic_becquerel   OK       0
2026-02-25 20:30 cranky_caravaggio     OK       0
2026-02-25 18:15 prickly_ritchie       ERROR    1
```

### 3.2 SLURM Job 모니터링

#### 내 Job 확인

```bash
# 대기 중인 Job 확인
squeue -u $(whoami)

# Job 상세 정보
squeue -u $(whoami) -o "%.10i %.9P %.20j %.8T %.10M %.6D %R"

# 실시간 모니터링 (5초 갱신)
watch -n 5 'squeue -u $(whoami)'
```

#### 완료된 Job 정보 확인

```bash
# Job ID로 상세 정보 조회
sacct -j <job_id> --format=JobID,JobName,State,ExitCode,Elapsed,AllocCPUS,AllocGRES,NodeList

# 예시
sacct -j 455557 --format=JobID,JobName,State,ExitCode,Elapsed,AllocCPUS,AllocGRES,NodeList
```

### 3.3 Run별 상세 정보 조회

#### 성공한 Run의 상세 정보

```bash
# 1. 성공한 run_name 찾기
nextflow log

# 2. 상세 정보 조회
nextflow log "run_name" -f hash,name,exit,status,container,module,native_id,realtime,workdir
```

**출력 필드 설명**:
| 필드 | 설명 | 예시 |
|------|------|------|
| `hash` | Run 고유 해시 | `a1b2c3d4-e5f6-7890-...` |
| `name` | Run 이름 | `ecstatic_becquerel` |
| `exit` | 종료 코드 (0=성공) | `0` |
| `status` | 상태 | `complete` / `cached` / `failed` |
| `container` | 컨테이너 이미지 | `staphb/pbmm2:1.17.0` |
| `module` | 실행된 프로세스 | `PBMM2_ALIGN` |
| `native_id` | SLURM Job ID | `455557` |
| `realtime` | 실행 시간 | `45m30s` (45분30초) |
| `workdir` | 작업 디렉토리 | `/path/to/work/01/2345` |

---

## 4. 결과 검증

### 4.1 종료 상태 확인

```bash
# 최종 실행 상태 확인
nextflow log | tail -10

# 기대: "OK", "complete", exit 0
```

**성공 지표**:
- ✅ Exit code: `0`
- ✅ Status: `complete` 또는 `OK`
- ✅ 에러 메시지 없음

### 4.2 주요 출력 파일 확인

#### 결과 디렉토리 구조

```bash
# 결과 디렉토리 확인
ls -lh workspace/singleton/results_real/
```

**예상 구조**:
```
workspace/singleton/results_real/
├── pbmm2_align/              # PBMM2_ALIGN outputs
│   ├── KPP-BLD-240082.bam
│   └── KPP-BLD-240082.bam.bai
├── deepvariant/              # DEEPVARIANT outputs
│   ├── KPP-BLD-240082.deepvariant.vcf.gz
│   ├── KPP-BLD-240082.deepvariant.vcf.gz.tbi
│   ├── KPP-BLD-240082.deepvariant.g.vcf.gz
│   └── KPP-BLD-240082.deepvariant.g.vcf.gz.tbi
├── hiphase/                   # HIPHASE outputs
│   ├── KPP-BLD-240082.hiphase.bam
│   ├── KPP-BLD-240082.hiphase.bam.bai
│   ├── KPP-BLD-240082.hiphase.vcf.gz
│   └── KPP-BLD-240082.hiphase.vcf.gz.tbi
├── paraphase/                 # PARAPHASE outputs
│   ├── KPP-BLD-240082.paraphase.bam
│   └── KPP-BLD-240082.paraphase.vcf.gz
├── trgt/                      # TRGT outputs
│   ├── KPP-BLD-240082.trgt.vcf.gz
│   └── KPP-BLD-240082.trgt.vcf.gz.tbi
├── multiqc/                   # MULTIQC outputs
│   ├── multiqc_report.html
│   ├── multiqc_data/
│   └── multiqc_plots/
└── pipeline_info/             # Pipeline info
    ├── software_versions.yml
    ├── params.json
    └── execution_report.html
```

#### 주요 파일 검증

```bash
# 1. BAM 파일 존재 확인
find results/ -name "*.bam" -o -name "*.bam.bai"

# 2. VCF 파일 존재 확인
find results/ -name "*.vcf.gz" -o -name "*.vcf.gz.tbi"

# 3. MultiQC 리포트 확인
ls -lh workspace/singleton/results_real/multiqc/multiqc_report.html
```

### 4.3 QC 메트릭 확인

#### MultiQC 리포트 열기

```bash
# 리포트 열기
xdg-open workspace/singleton/results_real/multiqc/multiqc_report.html

# 또는 Firefox
firefox workspace/singleton/results_real/multiqc/multiqc_report.html
```

#### Custom Content 확인

MultiQC HTML에서 다음 섹션 확인:

1. **HiPhase Phasing** (General Stats Table)
   - `custom_content-Phased`: 총 phased 수
   - `custom_content-Phasing_Percent`: Phasing rate (%)
   - 목표: Phasing rate > 90%

2. **ParaPhase Genes** (General Stats Table)
   - `custom_content-Genes`: 총 genes phased
   - `custom_content-CN2`: Diploid genes count

3. **TRGT Repeats** (General Stats Table)
   - `custom_content-Loci`: 총 tandem repeat loci

#### Software Versions 확인

```bash
# 버전 정보 확인
cat workspace/singleton/results_real/pipeline_info/nf_core_hifihumanwgs_software_mqc_versions.yml
```

---

## 5. 문제 해결

### 5.1 일반적인 에러

#### 에러 1: Sample ID Mismatch

**증상**:
```
ERROR: Sample 'sample1' not found in VCF
```

**원인**:
- BAM @RG SM 태그 ≠ Samplesheet sample_id
- VCF sample ID ≠ Samplesheet sample_id

**해결**:
```bash
# 1. BAM SM 태그 확인
samtools view -H input.bam | grep "@RG" | sed 's/.*SM:\([^\t]*\).*/\1/'

# 2. VCF sample ID 확인
zcat output.vcf.gz | grep "^#CHROM" | cut -f10-

# 3. Samplesheet 수정 (일치시킴)
vim samplesheet.csv
```

---

#### 에러 2: Out of Memory (OOM)

**증상**:
```
sbatch: error: Memory specification can not be satisfied
sbatch: error: Batch job submission failed
Exit code: 247
```

**원인**: 프로세스가 필요한 메모리가 노드의 가용 메모리보다 큼

**해결 옵션**:

```bash
# 옵션 1: Resource label 변경
# conf/base.config에서 process_max 메모리 감소
process_max {
    memory = '256.GB'  # 488.GB → 256.GB
}

# 옵션 2: 다른 노드 사용
# nextflow.config에서 queue 설정
process {
    queue = 'highmem'  # 고메모리 노드
}

# 옵션 3: Sharding 사용 (DeepVariant)
# DeepVariant shard 개수 감소
num_deepvariant_shards = 4  # 8 → 4
```

---

#### 에러 3: 디스크 공간 부족

**증상**:
```
ERROR: No space left on device
```

**해결**:
```bash
# 1. 디스크 사용량 확인
df -h

# 2. Work 디렉토리 정리 (이전 실행 결과)
rm -rf work/* results/old_run_*/

# 3. Cache 제거 후 재실행
rm -rf .nextflow/cache/
nextflow run . ... -resume  # 캐시 없이 새로 실행

# 4. 또는 새로운 outputdir 지정
--outdir /path/to/larger/disk/
```

---

#### 에러 4: Container Image Not Found

**증상**:
```
ERROR: Unable to find image 'quay.io/pacbio/tool:version'
ERROR: unauthorized: access to the requested resource is not authorized
```

**해결**:
```bash
# 1. Registry prefix 확인
# quay.io/ → docker.io/ 필요 시 변경

# 2. Image 존재 여부 확인
docker pull quay.io/pacbio/tool:version
docker pull docker.io/pacbio/tool:version

# 3. Singularity cache 확인 (singularity 사용 시)
singularity pull docker://quay.io/pacbio/tool:version
```

---

### 5.2 프로세스별 문제

#### PBMM2_ALIGN 문제

**메모리 부족**:
- 할당: 488 GB (process_max)
- 필요: 데이터 크기에 따라 다름
- 해결: `process_max` 메모리 조정

**시간 초과**:
- 30GB HiFi BAM: ~1-2시간 예상
- 해결: `time` 파라미터 조정

---

#### DEEPVARIANT 문제

**GPU vs CPU**:
- GPU: 빠름 (~30분), GPU 필요
- CPU: 느림 (~4시간), 메모리 많이 필요
- 해결: `deepvariant_cpu` vs `deepvariant_gpu` 선택

**Sharding**:
- 8 shards × 8 parallel = 64 tasks
- 각 shard에서 OOM 발생 시
- 해결: `num_deepvariant_shards` 감소

---

#### HIPHASE 문제

**Sample ID mismatch**:
- DEEPVARIANT VCF sample ID ≠ BAM SM
- 해결: Sample ID 일치시키기

**메모리 부족**:
- 128 GB 부족 시
- 해결: `process_high` 메모리 증가

---

#### TRGT 문제

**Catalog file not found**:
- `--trgt_catalog` 경로 확인
- 해결: 올바른 경로 지정

**Expected bed files**:
- `--expected_male_bed`, `--expected_female_bed`
- 해결: ref_map TSV 사용 또는 개별 지정

---

## 6. 체크리스트

### 6.1 실행 전 확인

- [ ] **Input 데이터**:
  - [ ] Samplesheet CSV 작성 완료
  - [ ] BAM 파일 존재 확인: `ls -lh <bam_path>`
  - [ ] BAM @RG SM 태그 확인: `samtools view -H <bam> | grep "@RG"`
  - [ ] Sample ID 일치 검증 (BAM SM == Samplesheet sample_id)

- [ ] **Reference 데이터**:
  - [ ] Reference FASTA: `ls -lh <ref.fasta>`
  - [ ] Reference FAI: `ls -lh <ref.fasta.fai>`
  - [ ] TRGT catalog: `ls -lh <trgt.bed.gz>`
  - [ ] Expected BED files (optional)

- [ ] **시스템 리소스**:
  - [ ] 디스크 공간: 최소 100GB 여유 (`df -h`)
  - [ ] 메모리: 최소 128GB (`free -h`)
  - [ ] Lock 파일 제거: `rm -f .nextflow/cache/*/db/LOCK`

### 6.2 실행 중 모니터링

- [ ] **초기 5분**:
  - [ ] PBMM2_ALIGN Job 제출됨
  - [ ] 에러 없이 시작됨 확인

- [ ] **중간 30분**:
  - [ ] DEEPVARIANT 실행 중
  - [ ] 메모리 사용량 정상
  - [ ] Cache 활용 확인 (`-resume` 효과)

- [ ] **1시간 후**:
  - [ ] HIPHASE, PARAPHASE, TRGT 실행됨
  - [ ] 모든 프로세스 정상 진행

### 6.3 실행 후 검증

- [ ] **종료 상태**:
  ```bash
  nextflow log | tail -5
  # 기대: Status "OK", Exit 0
  ```

- [ ] **주요 출력 파일**:
  - [ ] PBMM2 BAM: `find results/ -name "*.bam"`
  - [ ] DEEPVARIANT VCF: `find results/ -name "*deepvariant.vcf.gz"`
  - [ ] HIPHASE BAM: `find results/ -name "*hiphase.bam"`
  - [ ] TRGT VCF: `find results/ -name "*trgt.vcf.gz"`

- [ ] **MultiQC 리포트**:
  - [ ] HTML 생성됨: `ls -lh results/*/multiqc/multiqc_report.html`
  - [ ] Custom content 포함됨:
    - [ ] HiPhase metrics
    - [ ] ParaPhase metrics
    - [ ] TRGT metrics

- [ ] **QC 기준 충족**:
  - [ ] Alignment rate > 95%
  - [ ] Phasing rate > 90%
  - [ ] Total variants > 100만 개

---

## 7. 실행 예시

### 7.1 완전 실행 예시 (개별 파일 지정)

```bash
#!/bin/bash
# 실제 데이터 테스트 스크립트
# 파일: scripts/run_realdata_test.sh

set -euo pipefail

# 경로 설정
PIPELINE_DIR="/ess/dlstibm/home/minmin/project/HiFi-human-WGS-WDL__v3.2.0/nf-core-hifihumanwgs/nf-core-hifihumanwgs"
REF_BASE="/ess/dlstibm/home/minmin/project/HiFi-human-WGS-WDL__v3.2.0/resources/hifi-wdl-resources-v3.1.0/GRCh38"
SAMPLESHEET="tests/data/samplesheet_real_test.csv"
OUTDIR="workspace/singleton/results_real_$(date +%Y%m%d_%H%M%S)"

cd "${PIPELINE_DIR}"

echo "=== Real Data Test Started at $(date) ==="
echo "Samplesheet: ${SAMPLESHEET}"
echo "Output: ${OUTDIR}"

# Lock 파일 제거
rm -f .nextflow/cache/*/db/LOCK

# 파이프라인 실행
nextflow run . \
  -profile amdtb,docker \
  --workflow singleton \
  --input ${SAMPLESHEET} \
  --genome GRCh38 \
  --ref_fasta ${REF_BASE}/human_GRCh38_no_alt_analysis_set.fasta \
  --ref_fasta_index ${REF_BASE}/human_GRCh38_no_alt_analysis_set.fasta.fai \
  --trgt_catalog ${REF_BASE}/adotto_strchive_20250827.hg38.bed.gz \
  --sawfish_exclude_bed ${REF_BASE}/exclude_regions.hg38.bed.gz \
  --expected_male_bed ${REF_BASE}/expected_cn.XY.bed \
  --expected_female_bed ${REF_BASE}/expected_cn.XX.bed \
  --outdir ${OUTDIR} \
  -resume \
  | tee logs/realdata_$(date +%Y%m%d_%H%M%S).log

echo "=== Real Data Test Completed at $(date) ==="
echo "Results: ${OUTDIR}"

# 결과 확인
echo ""
echo "=== Output Files ==="
find ${OUTDIR} -name "*.bam" -o -name "*.vcf.gz" | head -20
```

### 7.2 Sample ID 검증 스크립트

```bash
#!/bin/bash
# Sample ID 일치 검증 스크립트
# 파일: scripts/verify_sample_ids.sh

SAMPLESHEET=$1
BAM_FILE=$2

echo "=== Sample ID Verification ==="

# BAM SM 태그 추출
BAM_SM=$(samtools view -H "${BAM_FILE}" | grep "@RG" | sed 's/.*SM:\([^\t]*\).*/\1/')
echo "BAM @RG SM: ${BAM_SM}"

# Samplesheet sample_id
SAMPLE_ID=$(head -n 2 "${SAMPLESHEET}" | tail -n 1 | cut -d',' -f1)
echo "Samplesheet sample_id: ${SAMPLE_ID}"

# 일치 여부 확인
if [ "${BAM_SM}" == "${SAMPLE_ID}" ]; then
    echo "✅ Sample ID MATCH"
    exit 0
else
    echo "❌ Sample ID MISMATCH"
    echo "BAM @RG SM: ${BAM_SM}"
    echo "Samplesheet: ${SAMPLE_ID}"
    exit 1
fi
```

---

## 8. 참고 자료

### 8.1 관련 문서

- **Pipeline Usage**: `docs/usage.md`
- **Output Format**: `docs/output.md`
- **Code Change Log**: `docs/CODE_LOG.md`
- **Directory Structure**: `docs/DIRECTORY_STRUCTURE.md`

### 8.2 유용한 명령어

```bash
# Nextflow 로그
nextflow log                           # 전체 실행 목록
nextflow log "run_name"                # 특정 run 정보
nextflow log -f hash,name,exit,...      # 필드 지정 출력

# SLURM Job 정보
squeue -u $(whoami)                    # 내 Job 목록
sacct -j <job_id>                       # Job 상세 정보
sinfo                                  # 노드 정보

# 파일 검색
find results/ -name "*.bam"              # BAM 파일 찾기
find results/ -name "*.vcf.gz"           # VCF 파일 찾기

# BAM/VCF 검증
samtools view -H file.bam | grep "@RG"  # BAM 헤더 확인
zcat file.vcf.gz | grep "^#CHROM"      # VCF 헤더 확인
```

---

**마지막 업데이트**: 2026-02-26
**버전**: 1.0
**작성자**: Minyoung Park
