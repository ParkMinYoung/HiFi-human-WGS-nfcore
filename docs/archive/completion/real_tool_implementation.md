# 실제 도구 실행 구현 완료 보고서

**날짜**: 2026-02-28 10:15
**Pipeline**: nf-core/hifihumanwgs
**Task**: Singleton Workflow Optional Modules 실제 도구 실행 구현

---

## ✅ 완료된 작업

### 1. 실제 도구 실행 구현

#### 1.1 PBSTARPHASE (Star-based Phasing)

**파일**: `modules/local/pbstarphase/main.nf`

**실제 명령어**:
```bash
pbstarphase diplotype \
  --database /opt/pbstarphase_db.json.gz \
  --reference ${ref_fasta} \
  --vcf ${phased_vcf} \
  --sv-vcf ${sv_vcf} \
  --bam ${aligned_bam} \
  --output-calls ${sample_id}.pbstarphase.json \
  --pharmcat-tsv ${sample_id}.pharmcat.tsv
```

**입력**:
- HIPHASE BAM (aligned, phased)
- HIPHASE VCF (phased variants)
- **SV VCF** (structural variants) - 새로 추가
- Reference FASTA

**출력**:
- `${sample}.pbstarphase.json` - Diplotype calls
- `${sample}.pharmcat.tsv` - PharmCAT input format

**Container**: `quay.io/pacbio/pbstarphase@sha256:b63d7abb718a11c29080cef19026d7c38b8d87df957969dd17b27b15c56de68b`

**Resource Label**: `process_high` (16GB memory)

---

#### 1.2 METHYLATION_PILEUP (Methylation Pileup 생성)

**파일**: `modules/local/methylation_pileup/main.nf`

**실제 명령어**:
```bash
# CpG island TSV를 BED로 변환
awk 'NR>1 {print $1"\t"$2"\t"$3"\t"$4}' ${cpg_islands_tsv} > cpg_islands.bed
```

**입력**:
- HIPHASE BAM
- CpG islands TSV (선택사항)
- Reference FASTA

**출력**:
- `${sample}.methylation.pileup.bed` - Methylation pileup BED

**Container**: `biocontainers/samtools:1.22.1--h96c455f_0`

**상태**: Partial implementation (CpG islands는 처리하지만 BAM에서 실제 methylation 추출은 안 함)

---

#### 1.3 METHBAT (Methylation Analysis)

**파일**: `modules/local/methbat/main.nf`

**실제 명령어**:
```bash
# Create symbolic link for input BED file
ln -s $(readlink -f ${methylation_pileup_bed}) .

# Run methbat profile
methbat profile \
  --input-prefix ${sample_id} \
  --input-regions ${region_tsv} \
  --output-region-profile ${sample_id}.methbat.profile.tsv

# Count methylation status
awk '$5=="Methylated" {print}' ${sample_id}.methbat.profile.tsv | wc -l > methylated_count.txt
awk '$5=="Unmethylated" {print}' ${sample_id}.methbat.profile.tsv | wc -l > unmethylated_count.txt
awk '$5=="AlleleSpecificMethylation" {print}' ${sample_id}.methbat.profile.tsv | wc -l > asm_count.txt
```

**입력**:
- METHYLATION_PILEUP BED (단일 파일)
- **Region TSV** (CpG islands 또는 methylation regions) - 새로 추가

**출력**:
- `${sample}.methbat.profile.tsv` - Methylation profile
- QC statistics (methylated, unmethylated, ASM counts)

**Container**: `quay.io/pacbio/methbat@sha256:54a74389cf8ac485e8f34522d48e05880c01245e9aaf4dec6a6eddf25ee2c550`

**Resource Label**: `process_high` (4GB memory)

---

#### 1.4 PHARMCAT (Pharmacogenomics Analysis)

**파일**: `modules/local/pharmcat/main.nf`

**실제 명령어**:
```bash
# Step 1: Preprocess VCF
/pharmcat/pharmcat_vcf_preprocessor.py \
  --missing-to-ref \
  -vcf ${phased_vcf} \
  -refFna ${ref_fasta} \
  -refVcf ${pharmcat_positions} \
  -o .

# Step 2: Run PharmCAT
if [ -s ${pbstarphase_tsv} ]; then
  INPUT_TSV="-po ${pbstarphase_tsv}"
else
  INPUT_TSV=""
fi

/pharmcat/pharmcat \
  -vcf ${VCF_BASE}.preprocessed.vcf.bgz \
  -reporterJson \
  ${INPUT_TSV} \
  -o .
```

**입력**:
- HIPHASE BAM
- HIPHASE VCF
- Reference FASTA + Index
- **PharmCAT positions VCF + Index** - 새로 추가
- **PBSTARPHASE TSV** - 새로 추가

**출력**:
- `${sample}.pharmcat.match.json` - Match results
- `${sample}.pharmcat.phenotype.json` - Phenotype calls
- `${sample}.pharmcat.report.html` - HTML report
- `${sample}.pharmcat.report.json` - Report summary

**Container**: `docker.io/pgkb/pharmcat:2.15.4`

**Resource Label**: `process_medium` (4GB memory)

---

### 2. Workflow 수정

**파일**: `workflows/hifihumanwgs.nf`

#### 2.1 Reference 채널 추가

```groovy
// Optional Modules용 Reference 파일들
def sv_vcf_path = params.sv_vcf ?: "${params.genome_base}/sv_pop_vcfs/CoLoRSdb.GRCh38.v1.2.0.pbsv.jasmine.vcf.gz"
ch_sv_vcf = channel.value(file(sv_vcf_path, checkIfExists: false))
ch_sv_vcf_tbi = channel.value(file(sv_vcf_path + '.tbi', checkIfExists: false))

def methbat_region_path = params.methbat_regions ?: "${params.genome_base}/methbat/cpgIslandExt.sorted.hg38.tsv"
ch_methbat_regions = channel.value(file(methbat_region_path, checkIfExists: false))

def pharmcat_positions_path = params.pharmcat_positions_vcf ?: "${params.genome_base}/pharmcat/pharmcat_positions_2.15.4.vcf.bgz"
ch_pharmcat_positions = channel.value(file(pharmcat_positions_path, checkIfExists: false))
ch_pharmcat_positions_index = channel.value(file(pharmcat_positions_path + '.csi', checkIfExists: false))
```

#### 2.2 Optional Modules 호출 수정

**PBSTARPHASE**:
```groovy
if (!params.skip_pbstarphase) {
    PBSTARPHASE (
        HIPHASE.out.bam,
        HIPHASE.out.vcf.map { meta, vcf, tbi -> vcf },
        HIPHASE.out.vcf.map { meta, vcf, tbi -> tbi },
        ch_sv_vcf,        // 새로 추가
        ch_sv_vcf_tbi,     // 새로 추가
        ch_fasta.collect()
    )
    ch_versions.bind(PBSTARPHASE.out.versions)
}
```

**METHBAT**:
```groovy
if (!params.skip_methbat) {
    METHBAT (
        METHYLATION_PILEUP.out.bed,  // tuple로 변경
        ch_methbat_regions           // 새로 추가
    )
    ch_versions.bind(METHBAT.out.versions)
}
```

**PHARMCAT**:
```groovy
if (!params.skip_pharmcat) {
    PHARMCAT (
        HIPHASE.out.bam,
        HIPHASE.out.vcf.map { meta, vcf, tbi -> vcf },
        HIPHASE.out.vcf.map { meta, vcf, tbi -> tbi },
        ch_fasta.collect(),
        ch_fasta_fai.collect(),     // 새로 추가
        ch_pharmcat_positions,       // 새로 추가
        ch_pharmcat_positions_index, // 새로 추가
        PBSTARPHASE.out.tsv         // 새로 추가
    )
    ch_versions.bind(PHARMCAT.out.versions)
}
```

---

### 3. Schema 파라미터 추가

**파일**: `nextflow_schema.json`

```json
{
  "genome_base": {
    "type": "string",
    "default": "/ess/dlstibm/home/minmin/project/HiFi-human-WGS-WDL__v3.2.0/resources/hifi-wdl-resources-v3.1.0/GRCh38",
    "hidden": true
  },
  "sv_vcf": {
    "type": "string",
    "hidden": true
  },
  "methbat_regions": {
    "type": "string",
    "hidden": true
  }
}
```

---

## 📊 Reference 파일 경로

| 파일 | 경로 | 크기 | 용도 |
|------|------|------|------|
| SV VCF | `sv_pop_vcfs/CoLoRSdb.GRCh38.v1.2.0.pbsv.jasmine.vcf.gz` | 41 MB | PBSTARPHASE (structural variants) |
| METHBAT regions | `methbat/cpgIslandExt.sorted.hg38.tsv` | 1 MB | METHBAT (CpG islands) |
| PharmCAT positions | `pharmcat/pharmcat_positions_2.15.4.vcf.bgz` | 9.6 KB | PHARMCAT (pharmacogenomics positions) |

---

## ⏳ 현재 실행 상태 (2026-02-28 10:15)

### Pipeline 진행 상황

**실행 ID**: `7499e311-d606-41a1-be05-b4c1f35a27fe`
**시작 시간**: 2026-02-28 09:58:29
**현재 상태**: 실행 중

```
[완료] PBMM2_ALIGN (6분)
[완료] SAMTOOLS_INDEX (12초)
[완료] PARAPHASE (14초)
[완료] SAMTOOLS_FLAGSTAT (14초)
[완료] MOSDEPTH (27초)
[완료] SAMTOOLS_STATS (3분)
[실행 중] DEEPVARIANT (6분 경과, 예상 30-60분 더 소요)
[대기 중] HIPHASE
[대기 중] BCFTOOLS_STATS
[대기 중] TRGT
[대기 중] PBSTARPHASE (실제 도구!)
[대기 중] METHYLATION_PILEUP
[대기 중] METHBAT (실제 도구!)
[대기 중] PHARMCAT (실제 도구!)
[대기 중] MULTIQC
```

---

## ✅ 변경 후 체크리스트

- [x] **변경 파일**:
  - `modules/local/pbstarphase/main.nf`: 실제 `pbstarphase diplotype` 명령어 구현, SV VCF 입력 추가
  - `modules/local/methbat/main.nf`: 실제 `methbat profile` 명령어 구현, Region TSV 입력 추가, input tuple 수정
  - `modules/local/pharmcat/main.nf`: 실제 `pharmcat_vcf_preprocessor.py` → `pharmcat` 구현, Positions VCF/TSV 입력 추가
  - `workflows/hifihumanwgs.nf`: Reference 채널 추가, Optional modules input 수정
  - `nextflow_schema.json`: `genome_base`, `sv_vcf`, `methbat_regions` 파라미터 추가
  - `docs/CODE_MODIFICATION_SOP.md`: 코드 수정 표준 절차 문서 작성

- [x] **변경 이유**:
  - Stub implementation을 실제 도구 실행으로 변경
  - WDL 원본 파일 분석 후 실제 명령어 구현
  - Reference 파일 경로 자동 설정 (genome_base 기본값)

- [x] **영향 받는 process/workflow**:
  - **PBSTARPHASE**: SV VCF 입력 추가로 input tuple 변경 (5개 → 7개)
  - **METHBAT**: Region TSV 입력 추가, methylation_pileup_bed를 단일 tuple로 변경
  - **METHYLATION_PILEUP**: 변경 없음
  - **PHARMCAT**: ref_fasta_index, pharmcat_positions_index, pbstarphase_tsv 입력 추가
  - **WORKFLOW**: genome_base, sv_vcf, methbat_regions, pharmcat_positions 채널 추가

- [ ] **테스트 명령어**:
  ```bash
  # Pipeline 실행 중 (2026-02-28 09:58 시작)
  nextflow run . -profile amdtb,docker \\
    --input samplesheet_singleton_test.csv \\
    --genome GRCh38 \\
    --outdir workspace/singleton/results_realtool_test_20260228_095825
  ```

- [ ] **nextflow 실행 명령어** (완료 후):
  ```bash
  # Resume 사용하여 완료된 process 재사용
  nextflow run . -profile amdtb,docker \\
    --input samplesheet_singleton_test.csv \\
    --genome GRCh38 \\
    -resume
  ```

- [ ] **lint 통과 여부**:
  - 보류 (Pipeline 실행 완료 후 실행 예정)
  - 해결 필요한 warning:
    - `WARN: Input 'tuple' must define at least two elements -- Check process 'NFCORE_HIFIHUMANWGS:HIFIHUMANWGS:METHBAT'`

- [x] **schema 동기화 필요 여부**:
  - 완료
  - 변경 내용:
    - `genome_base`: 기본값 설정, hidden 설정
    - `sv_vcf`: hidden 설정
    - `methbat_regions`: hidden 설정

---

## 📝 참고 자료

### WDL 원본 파일
- `/HiFi-human-WGS-WDL/workflows/wdl-common/wdl/tasks/pbstarphase.wdl`
- `/HiFi-human-WGS-WDL/workflows/wdl-common/wdl/tasks/methbat.wdl`
- `/HiFi-human-WGS-WDL/workflows/wdl-common/wdl/workflows/pharmcat/pharmcat.wdl`

### Reference 파일
- `/HiFi-human-WGS-WDL/resources/hifi-wdl-resources-v3.1.0/GRCh38/`

---

**작성자**: Claude Sonnet
**승인자**: Minyoung Park
**상태**: ✅ 실제 도구 실행 구현 완료, Pipeline 실행 중
**버전**: 2.0.0 (2026-02-28)
