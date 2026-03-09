# Singleton Workflow 미포함 모듈 추가 계획

## 문서 정보

- **작성일**: 2026-03-04
- **버전**: 1.1.0
- **목적**: WDL singleton에 포함되어 있으나 Nextflow singleton에 미포함된 모듈 추가를 위한 계획서
- **성격**: 이 문서는 계획서이며, 구현 시 상세한 절차는 `docs/GUIDE_*.md` 문서를 참고

---

## 목차

1. [개요](#개요)
2. [계획 원칙](#계획-원칙)
3. [미포함 모듈 분석](#미포함-모듈-분석)
4. [WDL vs Nextflow 상세 비교](#wdl-vs-nextflow-상세-비교)
5. [모듈별 구현 계획](#모듈별-구현-계획)
6. [실행 순서 및 의존성](#실행-순서-및-의존성)
7. [구현 우선순위](#구현-우선순위)
8. [검증 계획](#검증-계획)
9. [참고 자료](#참고-자료)

---

## 개요

### 배경

PacBio HiFi Human WGS 파이프라인의 WDL 구현(v3.2.0)과 Nextflow 구현 간의 기능 격차를 분석하고, Nextflow singleton workflow에 미포함된 모듈들을 추가하기 위한 계획을 수립합니다.

### 현재 상태

- ✅ **Singleton workflow (Nextflow)**: 기본 모듈 구현 완료
- ✅ **WDL cross-check**: 차이점 분석 완료
- ⏳ **미포함 모듈**: 추가 구현 필요

### 계획 범위

이 계획서는 다음 모듈의 추가를 다룹니다:
1. **Sawfish** (Structural Variant Calling)
2. **Mitorsaw** (Mitochondrial DNA Analysis)
3. **Tertiary Analysis** (Variant Filtering & Annotation)
4. **Fail Reads 처리** (선택적)

---

## 계획 원칙

### 1. 기존 코드 보호 원칙

> **"이미 테스트된 task의 코드는 변경하지 않는다"**

- ✅ **보호 대상**: 이미 작동이 확인된 기존 process 코드
- ✅ **허용 변경**: 새로운 process 추가, workflow flow 수정 (기존 process output 사용)
- ❌ **금지 변경**: 기존 process의 script, input/output 구조 수정
- ⚠️ **예외**: 사용자와 협의 후 변경이 불가피한 경우

### 2. 실행 표준화 원칙

> **"nextflow run 실행은 반드시 scripts/run.sh를 사용한다"**

- `scripts/run.sh`: 사용자가 작성한 표준 실행 스크립트
- 목적: AI 실수 방지, 일관된 실행 환경 보장

### 3. 문서 참고 원칙

> **"docs/*.md는 기존 시행착오 및 경험에 대한 교훈집이다"**

구현 시 상세한 절차는 다음 문서를 참고합니다:
- `docs/GUIDE_code_modification_sop.md`: 코드 수정 표준 절차
- `docs/GUIDE_error_handling.md`: 에러 처리 (3회 규칙)
- `docs/GUIDE_workflow_debug.md`: 워크플로우 디버깅
- `docs/GUIDE_module_integration.md`: 모듈 통합 가이드
- `docs/GUIDE_testing.md`: 테스트 절차
- `docs/GUIDE_lint_testing.md`: Lint 테스트

### 4. 3회 규칙 (Golden Rule)

> **"동일 에러가 3회 반복되면 사용자에게 상황을 설명하고 확인 받는다"**

절차:
1. 1-2회: 일반적인 디버깅 및 수정
2. 3회: 접근법 중단, 원인 분석, 대안 전략 제시
3. 사용자 승인 후 새 전략으로 진행

---

## 미포함 모듈 분석

### 미포함 모듈 목록

| 모듈 | WDL 태스크 | 우선순위 | 복잡도 | 상태 | 컨테이너 |
|------|-----------|----------|--------|------|----------|
| **Sawfish (SV calling)** | sawfish_discover, sawfish_call | 높음 | 높음 | ✅ 완료 (2026-03-05) | `quay.io/pacbio/sawfish@sha256:18ba0962...` |
| **Mitorsaw (mtDNA)** | mitorsaw haplotype | 중간 | 낮음 | ⏳ 진행 예정 | `quay.io/pacbio/mitorsaw@sha256:d0e47fb...` |
| **Tertiary Analysis** | slivar, svpack | 낮음 | 매우 높음 | 📋 향후 고려 | `quay.io/pacbio/slivar@sha256:f71a27f...` |
| **Fail Reads 처리** | bait_fail_reads, subset_bam | 낮음 | 중간 | 📋 선택적 | pbmm2, samtools |

### 간략 설명

#### 1. Sawfish (Structural Variant Calling)
- **목적**: 구조적 변이(SV) 발견 및 호출
- **입력**: Aligned BAM, Small variant VCF (MAF로 사용), Exclude BED, Expected CN BED
- **출력**: SV VCF, Supporting reads, Copy number bedgraph, Depth bigWig

#### 2. Mitorsaw (Mitochondrial DNA Analysis)
- **목적**: 미토콘드리아 게놈 변이 및 haplotype 분석
- **입력**: Aligned BAM, Reference FASTA
- **출력**: mtDNA VCF, Haplotype stats JSON

#### 3. Tertiary Analysis
- **목적**: Variant 필터링, annotation, compound heterozygous 검출
- **입력**: Phased VCF, SV VCF, GFF annotation, Lookup 테이블
- **출력**: Filtered VCF/TSV, Compound het VCF/TSV

#### 4. Fail Reads 처리
- **목적**: 실패 reads 재정렬 및 TRGT 분석에 포함
- **입력**: Fail reads BAM, Bait FASTA, BED regions
- **출력**: Aligned fail reads BAM

---

## WDL vs Nextflow 상세 비교

### 1. 모듈 포함 여부 비교

| 모듈 | Nextflow | WDL | 비고 |
|------|----------|-----|------|
| **PBMM2_ALIGN** | ✅ v1.17.0 | ✅ pbmm2_align_wgs | 동일 기능 |
| **DEEPVARIANT** | ✅ v1.9.0 | ✅ v1.5.0 | 버전 차이 |
| **PARAPHASE** | ✅ | ✅ | 동일 |
| **HIPHASE** | ✅ | ✅ | 동일 |
| **TRGT** | ✅ | ✅ | 동일 |
| **MOSDEPTH** | ✅ | ✅ | 동일 |
| **METHYLATION_PILEUP** | ✅ cpg_pileup | ✅ cpg_pileup | 동일 기능 |
| **METHBAT** | ✅ | ✅ | 동일 |
| **PBSTARPHASE** | ✅ (선택적) | ✅ pbstarphase_diplotype | 동일 |
| **PHARMCAT** | ✅ (선택적) | ✅ | 동일 |
| **SAMTOOLS_FLAGSTAT** | ✅ | ❌ | Nextflow 전용 |
| **SAMTOOLS_STATS** | ✅ | ✅ bam_stats | 유사 기능 |
| **SAMTOOLS_INDEX** | ✅ | ✅ | 동일 |
| **BCFTOOLS_STATS** | ✅ | ✅ bcftools_stats_roh | 동일 |
| **FASTQC** | ✅ | ❌ | Nextflow 전용 (사용 안 함) |
| **MULTIQC** | ✅ | ❌ | Nextflow 전용 |
| **Sawfish (SV calling)** | ❌ | ✅ sawfish_discover/call | **추가 필요** |
| **Mitorsaw (mtDNA)** | ❌ | ✅ | **추가 필요** |
| **Tertiary Analysis** | ❌ | ✅ slivar/svpack | **추가 필요** |
| **Fail Reads 처리** | ❌ | ✅ | **추가 필요 (선택적)** |

### 2. 아키텍처 차이

| 특성 | Nextflow | WDL |
|------|----------|-----|
| 구조 | 단일 파일 (singleton.nf) | 서브워크플로우 분리 (upstream, downstream, tertiary) |
| QC 리포팅 | MultiQC 자동 통합 | 개별 stats 파일 + consolidate_stats |
| 실행 엔진 | Nextflow | Cromwell/miniwdl |
| 클라우드 지원 | 제한적 | GCP, Azure, AWS-HealthOmics 지원 |
| GPU 지원 | DeepVariant에서 지원 | DeepVariant에서 지원 |

---

## 모듈별 구현 계획

### 1. Sawfish (Structural Variant Calling)

#### 1.1 WDL 구현 분석

**sawfish_discover** (`upstream.wdl`):
- 입력: aligned BAM, small variant VCF (MAF), exclude BED, expected CN BED
- 출력: discover tarball

**sawfish_call** (`upstream.wdl`):
- 입력: discover tarball, aligned BAM
- 출력: SV VCF, supporting reads, copy number files

#### 1.2 Nextflow 모듈 계획

**모듈 경로**:
- `modules/local/sawfish/discover/main.nf`
- `modules/local/sawfish/call/main.nf`

**필요 파라미터**:
```json
{
  "sawfish_exclude_bed": "Path to Sawfish exclude regions BED file",
  "skip_sawfish": "Skip Sawfish structural variant calling (default: false)"
}
```

#### 1.3 Singleton Workflow 통합

```groovy
// DEEPVARIANT 이후에 추가
if (!params.skip_sawfish) {
    SAWFISH_DISCOVER (
        ch_aligned_bam,
        ch_fasta.collect(),
        ch_fasta_fai.collect(),
        file(params.sawfish_exclude_bed),
        DEEPVARIANT.out.vcf
    )

    SAWFISH_CALL (
        ch_aligned_bam,
        SAWFISH_DISCOVER.out.discover_tar,
        ch_fasta.collect(),
        ch_fasta_fai.collect()
    )
}
```

#### 1.4 HIPHASE/PBSTARPHASE 연동

**문제**: WDL HIPHASE는 Small variant + SV VCF를 모두 입력받음
- 현재 Nextflow HIPHASE는 Small variant만 입력
- PBSTARPHASE는 SV VCF를 사용

**해결 옵션** (사용자 확인 필요):
- 옵션 A: HIPHASE input에 SV VCF 추가 (HIPHASE process 수정 필요)
- 옵션 B: PBSTARPHASE에서 SV VCF를 직접 입력 (HIPHASE 수정 없음)

---

### 2. Mitorsaw (Mitochondrial DNA Analysis)

#### 2.1 WDL 구현 분석

```wdl
call Mitorsaw.mitorsaw {
  input:
    aligned_bam = aligned_bam_data,
    ref_fasta = ref_map["fasta"],
    ref_index = ref_map["fasta_index"],
    out_prefix = "~{sample_id}.~{ref_map['name']}",
}
// 출력: vcf, vcf_index, hap_stats
```

#### 2.2 Nextflow 모듈 계획

**모듈 경로**: `modules/local/mitorsaw/haplotype/main.nf`

**필요 파라미터**:
```json
{
  "skip_mitorsaw": "Skip Mitorsaw mtDNA analysis (default: false)"
}
```

#### 2.3 Singleton Workflow 통합

```groovy
// PARAPHASE 이후, HIPHASE 이전에 추가
if (!params.skip_mitorsaw) {
    MITORSAW (
        ch_aligned_bam,
        ch_fasta.collect(),
        ch_fasta_fai.collect()
    )
}
```

---

### 3. Tertiary Analysis (Variant Filtering & Annotation)

#### 3.1 WDL 구현 분석

Tertiary analysis는 다음 태스크로 구성:
- **slivar_small_variant**: Small variant 필터링 및 annotation
- **svpack_filter_annotated**: SV 필터링 및 annotation
- **slivar_svpack_tsv**: SV TSV 변환

#### 3.2 추가 필요 리소스

```bash
/resources/hifi-wdl-resources-v3.1.0/GRCh38/
├── annotation/
│   └── ensembl.GRCh38.101.reformatted.gff3.gz
└── slivar_gnotate/
    ├── gnomad.genome.r3.1.sites.af.only.vcf.gz
    ├── clinvar.lookup.tsv
    ├── lof.lookup.tsv
    └── phrank.lookup.tsv
```

#### 3.3 Nextflow 모듈 계획

**모듈 경로**:
- `modules/local/slivar/filter/main.nf`
- `modules/local/svpack/filter/main.nf`

**필요 파라미터**:
```json
{
  "tertiary_map_file": "Path to tertiary analysis map file",
  "skip_tertiary": "Skip tertiary analysis (default: true)"
}
```

---

### 4. Fail Reads 처리

#### 4.1 WDL 구현 분석

Fail reads 처리는 다음 단계로 구성:
1. **bait_fail_reads**: Fail reads를 bait reference에 정렬
2. **align_captured_fail_reads**: Captured reads를 실제 reference에 재정렬
3. **subset_bam**: BED 영역으로 subset
4. **merge_hifi_fail_bams**: HiFi BAM과 병합하여 TRGT에 입력

#### 4.2 Nextflow 모듈 계획

**모듈 경로**:
- `modules/local/pbmm2/bait_fail_reads/main.nf`
- `modules/local/pbmm2/align_captured_fail/main.nf`
- `modules/local/samtools/subset_bam/main.nf`

**필요 파라미터**:
```json
{
  "fail_reads": "Path to fail reads BAM (optional)",
  "fail_reads_bed": "Path to fail reads BED regions",
  "fail_reads_bait_fasta": "Path to bait reference FASTA"
}
```

---

## 실행 순서 및 의존성

### Singleton Workflow 업데이트 실행 순서

```
1. PBMM2_ALIGN (HiFi reads → aligned BAM)
2. SAMTOOLS_INDEX
3. SAMTOOLS_FLAGSTAT, SAMTOOLS_STATS, MOSDEPTH (병렬)
4. DEEPVARIANT (Small variant calling)
5. PARAPHASE (Read-based phasing)
6. [NEW] SAWFISH_DISCOVER (DEEPVARIANT VCF를 MAF로 사용)
7. [NEW] SAWFISH_CALL (SAWFISH_DISCOVER tar 사용)
8. [NEW] MITORSAW (mtDNA 분석)
9. HIPHASE (Haplotype phasing)
10. TRGT (Tandem repeat genotyping)
11. PBSTARPHASE (선택적, HIPHASE + SAWFISH_CALL SV VCF 사용)
12. METHYLATION_PILEUP, METHBAT (선택적)
13. PHARMCAT (선택적)
14. [NEW] SLIVAR_FILTER (선택적, HIPHASE VCF 사용)
15. BCFTOOLS_STATS
16. MULTIQC
```

### 의존성 다이어그램

```
DEEPVARIANT.vcf
      ↓
SAWFISH_DISCOVER → SAWFISH_CALL → SV VCF
                                      ↓
PARAPHASE → HIPHASE → PBSTARPHASE (SV VCF 사용)
                ↓
          SLIVAR_FILTER (선택적)
                ↓
              MULTIQC
```

---

## 구현 우선순위

### Phase 1: Sawfish (높은 우선순위) ✅ 완료

**완료일**: 2026-03-05

**구현 내용**:
1. ✅ SAWFISH_DISCOVER 모듈 생성
2. ✅ SAWFISH_CALL 모듈 생성
3. ✅ 파라미터 추가 (`skip_sawfish`, `sawfish_exclude_bed`)
4. ✅ Singleton workflow 통합
5. ✅ HIPHASE 다중 VCF 입출력 수정
6. ✅ PBSTARPHASE SV VCF index 추가
7. ✅ 전체 파이프라인 성공 검증

**검증 결과**:
```
Pipeline completed successfully (15/15 tasks)
- SAWFISH_DISCOVER: 1 of 1 ✔
- SAWFISH_CALL: 1 of 1 ✔
- HIPHASE: 1 of 1 ✔
- PBSTARPHASE: 1 of 1 ✔
```

**로그**: `log/run/singleton/20260305_130154.txt`
**상세 내용**: `docs/CODE_LOG.md` (2026-03-05)

### Phase 2: Mitorsaw (중간 우선순위) ✅ 완료 (2026-03-05)

**구현 완료 항목**:
- [x] MITORSAW 모듈 생성 (`modules/local/mitorsaw/haplotype/main.nf`)
- [x] 파라미터 추가 (`skip_mitorsaw`)
- [x] Singleton workflow 통합 (PARAPHASE 이후, HIPHASE 이전)
- [x] Output emit 추가

**모듈 경로**: `modules/local/mitorsaw/haplotype/main.nf`

**Container**: `quay.io/pacbio/mitorsaw@sha256:d0e47fb84e6e962f01a754d1052a24e550694646c0d4afb056c0e3fd7ace7a0d`

**입력/출력**:
```groovy
input:
tuple val(meta), path(bam), path(bai)
path ref_fasta
path ref_fasta_index

output:
tuple val(meta), path("*.mitorsaw.vcf.gz"), path("*.tbi")
path "*.mitorsaw.json"  // hap_stats
```

**명령어**:
```bash
mitorsaw haplotype \
    --reference ${ref_fasta} \
    --bam ${bam} \
    --output-vcf ${meta.id}.mitorsaw.vcf.gz \
    --output-hap-stats ${meta.id}.mitorsaw.json
```

**실제 난이도**: 낮음
**실제 시간**: 1시간

### Phase 3: Fail Reads 처리 (낮은 우선순위) ⏳ 진행 예정

**이유**: 일반적인 사용 사례에서는 자주 필요하지 않음

1. FAIL_READS 관련 모듈 생성
2. 파라미터 추가
3. TRGT input 업데이트

### Phase 4: Tertiary Analysis ✅ 완료 (2026-03-05)

**구현 완료 항목**:
- [x] WRITE_PHRANK 모듈 생성 (`modules/local/tertiary/write_phrank/main.nf`)
- [x] SLIVAR_FILTER 모듈 생성 (`modules/local/tertiary/slivar_filter/main.nf`)
- [x] 파라미터 추가 (skip_tertiary, phenotypes, tertiary_max_af 등 7개)
- [x] Singleton workflow 통합 (PHARMCAT 이후)
- [x] Resource files mapping
- [x] Sample metadata 처리

**모듈 경로**:
- `modules/local/tertiary/write_phrank/main.nf`
- `modules/local/tertiary/slivar_filter/main.nf`

**Container**:
- WRITE_PHRANK: `quay.io/pacbio/wgs_tertiary@sha256:41059703...`
- SLIVAR_FILTER: `quay.io/pacbio/slivar@sha256:f71a27f...`

**주요 특징**:
- Variant filtering & annotation
- Compound heterozygous detection
- Phrank phenotype scoring
- gnomAD AF filtering
- CSQ annotation via bcftools

**검토 문서**: `docs/TERTIARY_ANALYSIS_REVIEW.md`
**상세 내용**: `docs/CODE_LOG.md` (2026-03-05)

**실제 난이도**: 높음
**실제 시간**: 3-4시간

---

## 검증 계획

### 1. 단위 테스트

```bash
# 각 모듈 개별 테스트 (stub 모드)
nextflow run modules/local/sawfish/discover/ -stub
nextflow run modules/local/sawfish/call/ -stub
nextflow run modules/local/mitorsaw/haplotype/ -stub
```

### 2. 통합 테스트

```bash
# Sawfish 포함 전체 테스트
bash scripts/run.sh
```

### 3. 출력물 확인

```bash
# Sawfish 출력 확인
ls results/sv/
# expected: *.sv.vcf.gz, *.sv.vcf.gz.tbi, *.sv.supporting_reads.json.gz

# Mitorsaw 출력 확인
ls results/mitorsaw/
# expected: *.mitorsaw.vcf.gz, *.mitorsaw.json
```

### 4. WDL 결과와 비교

```bash
# SV VCF 비교
bcftools isec --compress --prefix=sv_comparison \
    wdl_output/sv.vcf.gz \
    nextflow_output/sv/SAMPLE1.sv.vcf.gz
```

---

## 참고 자료

### WDL 참고 파일

| 파일 | 경로 | 설명 |
|------|------|------|
| Sawfish task | `/ess/.../wdl-common/wdl/tasks/sawfish.wdl` | SV calling 태스크 정의 |
| Mitorsaw task | `/ess/.../wdl-common/wdl/tasks/mitorsaw.wdl` | mtDNA 분석 태스크 정의 |
| Tertiary workflow | `/ess/.../workflows/tertiary/tertiary.wdl` | Variant 필터링 워크플로우 |
| Upstream workflow | `/ess/.../workflows/upstream/upstream.wdl` | 상위 워크플로우 |
| Downstream workflow | `/ess/.../workflows/downstream/downstream.wdl` | 하위 워크플로우 |

### Nextflow 파일

| 파일 | 경로 | 설명 |
|------|------|------|
| Singleton workflow | `workflows/singleton.nf` | 단일 샘플 워크플로우 |
| Schema | `nextflow_schema.json` | 파라미터 정의 |
| Config | `nextflow.config` | 실행 설정 |
| Run script | `scripts/run.sh` | 표준 실행 스크립트 |

### Resource 경로

```
/ess/dlstibm/home/minmin/project/HiFi-human-WGS-WDL__v3.2.0/resources/hifi-wdl-resources-v3.1.0/GRCh38/
├── human_GRCh38_no_alt_analysis_set.fasta
├── trgt/
│   └── adotto_strchive_20250827.hg38.bed.gz
├── sawfish/
│   ├── exclude_regions.hg38.bed.gz
│   ├── expected_cn.hg38.XY.bed
│   └── expected_cn.hg38.XX.bed
├── methbat/
│   └── cpgIslandExt.sorted.hg38.tsv
├── pharmcat/
│   └── pharmcat_positions_2.15.4.vcf.bgz
└── annotation/
    └── ensembl.GRCh38.101.reformatted.gff3.gz
```

### 문서 참고

**구현 시 상세 절차는 다음 문서를 참고**:
- `docs/GUIDE_code_modification_sop.md`: 코드 수정 표준 절차
- `docs/GUIDE_error_handling.md`: 에러 처리 (3회 규칙)
- `docs/GUIDE_workflow_debug.md`: 워크플로우 디버깅
- `docs/GUIDE_module_integration.md`: 모듈 통합 가이드
- `docs/GUIDE_testing.md`: 테스트 절차
- `docs/GUIDE_lint_testing.md`: Lint 테스트

### 컨테이너 이미지

| 모듈 | 컨테이너 | SHA256 |
|------|----------|--------|
| Sawfish | `quay.io/pacbio/sawfish` | `18ba096219fea38d6b32f5706fb794a05cc5d1d6cc16e2a09e3a13d62d8181d4` |
| Mitorsaw | `quay.io/pacbio/mitorsaw` | `d0e47fb84e6e962f01a754d1052a24e550694646c0d4afb056c0e3fd7ace7a0d` |
| Slivar | `quay.io/pacbio/slivar` | `f71a27f756e2d69ec30949cbea97c54abbafde757562a98ef965f21a28aa8eaa` |

---

## 부록

### A. HIPHASE/PBSTARPHASE 연결 문제

**현재 상황**:
- WDL HIPHASE는 Small variant + SV VCF를 모두 입력받아 phased VCF 2개를 출력
- 현재 Nextflow HIPHASE는 Small variant만 입력
- PBSTARPHASE는 SV VCF를 optional로 입력받음

**해결 옵션**:
1. **HIPHASE 수정**: SV VCF 입력 추가 (HIPHASE process script 수정 필요)
2. **PBSTARPHASE 직접 연결**: SAWFISH_CALL → PBSTARPHASE (HIPHASE 수정 없음)

**사용자 확인 필요**: 어느 옵션으로 진행할까요?

---

**문서 끝**
