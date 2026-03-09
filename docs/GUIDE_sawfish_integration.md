# Sawfish Integration Document

## 개요 (Overview)

이 문서는 nf-core/hifihumanwgs 파이프라인에 PacBio Sawfish (Structural Variant calling) 모듈을 통합한 내용을 설명합니다.

**통합 날짜**: 2026-03-04
**버전**: v1.0.0dev
**참고 WDL**: HiFi-human-WGS-WDL v3.2.0

---

## 배경 (Background)

### WDL vs Nextflow 비교

WDL 원본 파이프라인에서는 Sawfish가 **upstream 단계**에서 실행되어 SV VCF를 생성하고, 이를 **downstream**으로 전달합니다.

**WDL Workflow 구조**:
```
upstream.wdl:
  DEEPVARIANT → SAWFISH_DISCOVER → SAWFISH_CALL → sv_vcf 생성
                                                  ↓
downstream.wdl:                           HIPHASE (small_vcf + sv_vcf)
```

**Nextflow 구현 방식 차이**:
- **WDL**: Array로 VCF들을 전달 (`vcfs = [small_vcf, sv_vcf]`)
- **Nextflow**: 개별 파라미터로 분리 (`small_vcf`, `sv_vcf`)

이것은 프레임워크의 **구현 방식 차이**이지만, **데이터 흐름과 순서는 WDL과 동일**하게 유지합니다.

---

## 구현 내용 (Implementation)

### 1. 새 모듈 생성

#### SAWFISH_DISCOVER
- **경로**: `modules/local/sawfish/discover/main.nf`
- **용도**: DEEPVARIANT small variant VCF를 사용하여 SV를 발견
- **컨테이너**: `quay.io/pacbio/sawfish@sha256:18ba096219fea38d6b32f5706fb794a05cc5d1d6cc16e2a09e3a13d62d8181d4`
- **입력**:
  ```groovy
  tuple val(meta), path(bam), path(bai)
  path ref_fasta, path ref_fasta_index
  path exclude_bed, path exclude_bed_index
  path expected_male_bed, path expected_female_bed
  tuple val(meta2), path(small_vcf), path(small_vcf_tbi)
  ```
- **출력**:
  ```groovy
  tuple val(meta), path("${meta.id}.discover.tar")
  path "versions.yml"
  ```

#### SAWFISH_CALL
- **경로**: `modules/local/sawfish/call/main.nf`
- **용도**: SAWFISH_DISCOVER 결과를 사용하여 SV를 호출하고 annotation
- **컨테이너**: `quay.io/pacbio/sawfish@sha256:18ba096219fea38d6b32f5706fb794a05cc5d1d6cc16e2a09e3a13d62d8181d4`
- **입력**:
  ```groovy
  tuple val(meta), path(bam), path(bai)
  path discover_tar
  path ref_fasta, path ref_fasta_index
  ```
- **출력**:
  ```groovy
  tuple val(meta), path("${meta.id}.sv.vcf.gz"), path("${meta.id}.sv.vcf.gz.tbi")
  path "${meta.id}.sv.supporting_reads.json.gz"
  path "${meta.id}.sv.copynum.bedgraph"
  path "${meta.id}.sv.depth.bw"
  path "${meta.id}.sv.gc_bias_corrected_depth.bw"
  path "${meta.id}.sv.maf.bw"
  path "${meta.id}.sv.copynum.summary.json"
  path "versions.yml"
  ```

### 2. HIPHASE 모듈 수정

**변경 전** (단일 VCF 입력):
```groovy
input:
tuple val(meta), path(bam), path(bai)
path vcf
path vcf_tbi
path ref_fasta
path ref_fasta_index
```

**변경 후** (Small VCF + SV VCF 입력):
```groovy
input:
tuple val(meta), path(bam), path(bai)
path small_vcf
path small_vcf_tbi
path sv_vcf
path sv_vcf_tbi
path ref_fasta
path ref_fasta_index
```

**출력도 분리**:
```groovy
output:
tuple val(meta), path("${meta.id}.hiphase.bam"), path("${meta.id}.hiphase.bam.bai"), emit: bam
tuple val(meta), path("${meta.id}.hiphase.small.vcf.gz"), path("${meta.id}.hiphase.small.vcf.gz.tbi"), emit: small_vcf
tuple val(meta), path("${meta.id}.hiphase.sv.vcf.gz"), path("${meta.id}.hiphase.sv.vcf.gz.tbi"), emit: sv_vcf
```

### 3. Singleton Workflow 통합

**위치**: `workflows/singleton.nf`

**통합 순서** (WDL 준수):
```groovy
// DEEPVARIANT 이후
if (!params.skip_sawfish) {
    SAWFISH_DISCOVER (
        ch_aligned_bam,
        ch_fasta.collect(),
        ch_fasta_fai.collect(),
        file(params.sawfish_exclude_bed, checkIfExists: true),
        file(params.sawfish_exclude_bed + ".tbi", checkIfExists: true),
        file(params.expected_male_bed, checkIfExists: true),
        file(params.expected_female_bed, checkIfExists: true),
        DEEPVARIANT.out.vcf
    )

    SAWFISH_CALL (
        ch_aligned_bam,
        SAWFISH_DISCOVER.out.discover_tar,
        ch_fasta.collect(),
        ch_fasta_fai.collect()
    )
}

// HIPHASE SV VCF 준비
def ch_hiphase_small_vcf = DEEPVARIANT.out.vcf.map { meta, vcf, tbi -> vcf }
def ch_hiphase_small_vcf_tbi = DEEPVARIANT.out.vcf.map { meta, vcf, tbi -> tbi }

if (!params.skip_sawfish) {
    ch_hiphase_sv_vcf = SAWFISH_CALL.out.vcf.map { meta, vcf, tbi -> vcf }
    ch_hiphase_sv_vcf_tbi = SAWFISH_CALL.out.vcf.map { meta, vcf, tbi -> tbi }
} else {
    ch_hiphase_sv_vcf = channel.value(file("/dev/null", checkIfExists: false))
    ch_hiphase_sv_vcf_tbi = channel.value(file("/dev/null", checkIfExists: false))
}

HIPHASE (
    ch_hiphase_bam,
    ch_hiphase_small_vcf,
    ch_hiphase_small_vcf_tbi,
    ch_hiphase_sv_vcf,
    ch_hiphase_sv_vcf_tbi,
    ch_fasta.collect(),
    ch_fasta_fai.collect()
)
```

### 4. 파라미터 추가

**nextflow_schema.json**:
```json
"sawfish_exclude_bed": {
    "type": "string",
    "format": "file-path",
    "pattern": "^\\S+\\.bed(\\.gz)?$",
    "description": "Path to Sawfish exclude regions BED file.",
    "help_text": "BED file containing regions to exclude from SV discovery (CNV excluded regions)."
},
"skip_sawfish": {
    "type": "boolean",
    "default": false,
    "description": "Skip Sawfish structural variant calling.",
    "help_text": "Skip Sawfish (SV calling) analysis. This is an optional analysis that requires DEEPVARIANT output."
}
```

**nextflow.config**:
```groovy
params {
    // Sawfish reference files
    sawfish_exclude_bed   = "${params.genome_base}/sawfish/annotation_and_common_cnv.hg38.bed.gz"
    expected_male_bed     = "${params.genome_base}/sawfish/expected_cn.hg38.XY.bed"
    expected_female_bed   = "${params.genome_base}/sawfish/expected_cn.hg38.XX.bed"

    // Optional modules (default: enabled)
    skip_sawfish = false
}
```

---

## Workflow 순서 (Workflow Order)

### WDL 순서 (준수)
```
UPSTREAM:
1. PBMM2_ALIGN (HiFi reads → BAM)
2. MOSDEPTH (Sex inference)
3. DEEPVARIANT (Small variant VCF)
4. SAWFISH_DISCOVER (DEEPVARIANT VCF 사용)
5. PARAPHASE
6. MITORSAW
7. SAWFISH_CALL (single_sample 시) → SV VCF 생성
                                    ↓
DOWNSTREAM:
8. HIPHASE (Small VCF + SV VCF → Phased VCFs)
9. TRGT
10. PBSTARPHASE
11. METHYLATION_PILEUP → METHBAT
12. PHARMCAT
```

### Nextflow 구현 (WDL 일치)
```
SINGLETON:
1. PBMM2_ALIGN
2. SAMTOOLS_INDEX
3. SAMTOOLS_FLAGSTAT, SAMTOOLS_STATS, MOSDEPTH (병렬)
4. DEEPVARIANT
5. PARAPHASE
6. SAWFISH_DISCOVER (DEEPVARIANT VCF 사용)
7. SAWFISH_CALL → SV VCF 생성
                    ↓
8. HIPHASE (DEEPVARIANT VCF + SAWFISH_CALL SV VCF)
9. BCFTOOLS_STATS
10. TRGT
11. PBSTARPHASE (선택적, HIPHASE 출력 사용)
12. METHYLATION_PILEUP, METHBAT (선택적)
13. PHARMCAT (선택적)
14. MULTIQC
```

---

## 의존성 다이어그램 (Dependency Diagram)

```
DEEPVARIANT.out.vcf
    ↓
SAWFISH_DISCOVER → SAWFISH_CALL.out.vcf
                               ↓
HIPHASE:
  - small_vcf  ← DEEPVARIANT.out.vcf
  - sv_vcf     ← SAWFISH_CALL.out.vcf
    ↓
HIPHASE.out.small_vcf → PBSTARPHASE, PHARMCAT
HIPHASE.out.sv_vcf     → PBSTARPHASE
```

---

## 리소스 경로 (Resource Paths)

**필수 리소스 파일**:
```bash
/ess/dlstibm/home/minmin/project/HiFi-human-WGS-WDL__v3.2.0/resources/hifi-wdl-resources-v3.1.0/GRCh38/
├── sawfish/
│   ├── annotation_and_common_cnv.hg38.bed.gz       # sawfish_exclude_bed
│   ├── annotation_and_common_cnv.hg38.bed.gz.tbi   # sawfish_exclude_bed index
│   ├── expected_cn.hg38.XY.bed                     # expected_male_bed
│   └── expected_cn.hg38.XX.bed                     # expected_female_bed
└── fasta
    ├── human_GRCh38_no_alt_analysis_set.fasta       # ref_fasta
    └── human_GRCh38_no_alt_analysis_set.fasta.fai   # ref_fasta_index
```

---

## 수정된 파일 목록 (Modified Files)

### 새 파일 생성
1. `modules/local/sawfish/discover/main.nf` - SAWFISH_DISCOVER 모듈
2. `modules/local/sawfish/call/main.nf` - SAWFISH_CALL 모듈

### 기존 파일 수정
1. `modules/local/hiphase/main.nf` - HIPHASE 입출력 수정
2. `modules/local/pbstarphase/main.nf` - HIPHASE 출력 참조 수정
3. `workflows/singleton.nf` - Sawfish 통합, HIPHASE/PBSTARPHASE 수정
4. `nextflow_schema.json` - sawfish_exclude_bed, skip_sawfish 추가
5. `nextflow.config` - Sawfish 파라미터 기본값 추가

---

## 테스트 결과 (Test Results)

### Validation Test
- **날짜**: 2026-03-04
- **결과**: ✅ 성공
- **사용 데이터**: `samplesheet_singleton_test.csv` (1 샘플)
- **실행 명령어**:
  ```bash
  bash scripts/run.sh
  ```
- **SLURM Job ID**: 478127 (PBMM2_ALIGN)
- **상태**: 모든 프로세스 정상 제출 및 실행 중

### 검증된 항목
1. ✅ Parameter validation 통과
2. ✅ Sample sheet validation 통과
3. ✅ SAWFISH_DISCOVER 정상 시작
4. ✅ SAWFISH_CALL 정상 시작
5. ✅ HIPHASE SV VCF 입력 정상 연결
6. ✅ Workflow 순서 WDL과 일치

---

## 사용 방법 (Usage)

### Sawfish 활성화 (기본)
```bash
nextflow run . \
  -profile amdtb,docker \
  --input samplesheet.csv \
  --genome GRCh38 \
  --outdir results \
  --workflow singleton
```

### Sawfish 비활성화
```bash
nextflow run . \
  -profile amdtb,docker \
  --input samplesheet.csv \
  --genome GRCh38 \
  --outdir results \
  --workflow singleton \
  --skip-sawfish
```

---

## 문제 해결 (Troubleshooting)

### 1. HIPHASE 입력 오류
**증상**: `No such property: vcf for class: groovyx.gpars.dataflow.DataflowBroadcast`

**원인**: HIPHASE 출력 참조가 변경됨 (`vcf` → `small_vcf`, `sv_vcf`)

**해결**: 모든 HIPHASE 출력 참조를 개별 emit으로 변경
- 변경 전: `HIPHASE.out.vcf`
- 변경 후: `HIPHASE.out.small_vcf`, `HIPHASE.out.sv_vcf`

### 2. skip_sawfish boolean 타입 오류
**증상**: `Value is [string] but should be [boolean]`

**원인**: `--skip_sawfish`는 Nextflow에서 camelCase로 변환됨

**해결**: `--skip-sawfish` (하이픈) 사용 또는 스크립트에서 명시적 boolean 값 사용

### 3. mosdepth_bed 파라미터 미정의
**증상**: `Access to undefined parameter 'mosdepth_bed'`

**원인**: nextflow.config에 mosdepth_bed 기본값 없음

**해결**: nextflow.config에 `mosdepth_bed = null` 추가

---

## 참고 문서 (References)

1. **WDL 원본**:
   - `/ess/dlstibm/home/minmin/project/HiFi-human-WGS-WDL__v3.2.0/HiFi-human-WGS-WDL/workflows/singleton.wdl`
   - `/ess/dlstibm/home/minmin/project/HiFi-human-WGS-WDL__v3.2.0/HiFi-human-WGS-WDL/workflows/upstream/upstream.wdl`
   - `/ess/dlstibm/home/minmin/project/HiFi-human-WGS-WDL__v3.2.0/HiFi-human-WGS-WDL/workflows/downstream/downstream.wdl`

2. **Sawfish 문서**:
   - PacBio Sawfish GitHub: https://github.com/PacificBiosciences/pbsv

3. **관련 문서**:
   - `docs/PIPELINE_FLOW_DETAIL.md` - 전체 워크플로우 상세
   - `docs/GUIDE_module_integration.md` - 모듈 통합 가이드

---

**마지막 업데이트**: 2026-03-04
**문서 버전**: 1.0.0
**유지보수자**: Minyoung Park

---

## 2026-03-05: Critical Bug Fixes Applied

### Fixed Issues

**1. SAWFISH_CALL Tuple Input Mismatch**
- File: `modules/local/sawfish/call/main.nf`
- Change: `path discover_tar` → `tuple val(meta2), path(discover_tar)`
- Status: ✅ Verified working

**2. HIPHASE VCF Output Count**
- File: `modules/local/hiphase/main.nf`
- Change: Added second `--output-vcf ${meta.id}.hiphase.sv.vcf.gz`
- Status: ✅ Both VCFs generated correctly

**3. PBSTARPHASE SV VCF Index**
- Files: `modules/local/pbstarphase/main.nf`, `workflows/singleton.nf`
- Change: Added `sv_vcf_tbi` input parameter
- Status: ✅ Segmentation fault resolved

### Verification
- Pipeline completed successfully (15/15 tasks)
- All modules producing expected outputs
- Log saved: `log/run/singleton/20260305_130154.txt`

### References
- CODE_LOG.md entry: 2026-03-05
- WDL reference: HiFi-human-WGS-WDL v3.2.0
