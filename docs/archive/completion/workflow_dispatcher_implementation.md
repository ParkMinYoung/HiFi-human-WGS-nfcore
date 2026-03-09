# Workflow Dispatcher 구현 완료 보고서

**작성일**: 2026-03-04
**버전**: 1.0.0
**상태**: 완료
**작성자**: Claude Sonnet

---

## 📋 목차

1. [개요](#개요)
2. [구현 내용](#구현-내용)
3. [코드 품질 개선](#코드-품질-개선)
4. [파이프라인 실행 결과](#파이프라인-실행-결과)
5. [문제 해결](#문제-해결)
6. [교훈](#교훈)

---

## 개요

### 목표

nf-core/hifihumanwgs 파이프라인에 Singleton/Family workflow dispatcher를 구현하여, `--workflow` 파라미터로 workflow 타입을 선택할 수 있게 함.

### 배경

- 기존: 단일 workflow (hifihumanwgs.nf)만 존재
- 문제: Singleton과 Family workflow를 구분할 필요성
- 해결: Workflow dispatcher 패턴 적용

---

## 구현 내용

### 1. 디렉토리 구조 변경

**Before**:
```
workflows/
└── hifihumanwgs.nf    # 단일 workflow
```

**After**:
```
workflows/
├── hifihumanwgs.nf    # Dispatcher (workflow 분기)
├── singleton.nf       # Singleton workflow ✅
└── family.nf          # Family workflow (TODO placeholder)
```

### 2. 파일 변경 사항

#### nextflow.config
```groovy
// Workflow type (singleton or family)
workflow = 'singleton'  // default

// Genome build name (for PBMM2_ALIGN)
genome = 'GRCh38'

// SV VCF (optional, for PBSTARPHASE)
sv_vcf = null
```

#### nextflow.schema.json
```json
"workflow": {
    "type": "string",
    "description": "Workflow type to run.",
    "default": "singleton",
    "enum": ["singleton", "family"],
    "fa_icon": "fas fa-project-diagram",
    "help_text": "Specify the workflow type: 'singleton' for single sample analysis (default), or 'family' for family-based joint calling (TODO: not yet implemented)."
}
```

#### workflows/singleton.nf
- 기존 `hifihumanwgs.nf`의 내용을 그대로 복사
- workflow 이름: `HIFIHUMANWGS` → `SINGLETON`
- 15개 프로세스 포함 (완성된 상태)

#### workflows/family.nf
```groovy
workflow FAMILY {
    take:
    ch_samplesheet

    main:
    error "Family workflow is not yet implemented. Please use --workflow singleton for now."

    emit:
    multiqc_report = channel.empty()
    versions       = channel.empty()
}
```

#### workflows/hifihumanwgs.nf (dispatcher)
```groovy
workflow HIFIHUMANWGS {
    take:
    ch_samplesheet

    main:

    // Workflow type에 따라 분기
    if (params.workflow == 'family') {
        FAMILY(ch_samplesheet)
    } else {
        SINGLETON(ch_samplesheet)
    }

    emit:
    multiqc_report = params.workflow == 'family'
        ? FAMILY.out.multiqc_report
        : SINGLETON.out.multiqc_report
    versions       = params.workflow == 'family'
        ? FAMILY.out.versions
        : SINGLETON.out.versions
}
```

---

## 코드 품질 개선

### 문제점 발견

1. **파라미터 중복**: `base_dir` vs `genome_base`
2. **하드코딩된 경로**: 10개 전체 경로 하드코딩
3. **Fallback 경로 중복**: Workflow와 Config에서 중복 정의
4. **불필요한 checkIfExists: false**: 필수 파일인데 false 설정

### 수정 내용

#### 1. nextflow.config

**삭제**:
```groovy
base_dir = '/ess/.../GRCh38'  // 중복 삭제
```

**변경**:
```groovy
// 수정 전
fasta = '/ess/dlstibm/home/minmin/project/HiFi-human-WGS-WDL__v3.2.0/resources/hifi-wdl-resources-v3.1.0/GRCh38/human_GRCh38_no_alt_analysis_set.fasta'

// 수정 후
fasta = "${params.genome_base}/human_GRCh38_no_alt_analysis_set.fasta"
```

**적용 파일** (모두 genome_base 기반으로 변경):
- fasta, fasta_fai
- trgt_catalog, sawfish_exclude_bed
- expected_male_bed, expected_female_bed
- methbat_regions, pharmcat_positions_vcf

#### 2. workflows/singleton.nf

**pharmcat_positions fallback 제거**:
```groovy
// 수정 전
def pharmcat_positions_path = params.pharmcat_positions_vcf ?: "${params.genome_base}/pharmcat/..."

// 수정 후
ch_pharmcat_positions = channel.value(file(params.pharmcat_positions_vcf, checkIfExists: true))
```

**checkIfExists: true로 변경** (TRGT):
```groovy
// 수정 전
channel.value(file(params.trgt_catalog, checkIfExists: false))

// 수정 후
channel.value(file(params.trgt_catalog, checkIfExists: true))
```

### 품질 개선 효과

| 항목 | Before | After |
|------|--------|-------|
| 파라미터 중복 | 2개 | 1개 (genome_base) |
| 하드코딩된 경로 | 10개 | 0개 |
| Config 크기 | 306 라인 | 297 라인 (-9) |

---

## 파이프라인 실행 결과

### 실행 정보

- **날짜**: 2026-03-03
- **Workflow**: Singleton (default)
- **입력**: samplesheet_singleton_test.csv
- **출력**: workspace/singleton/results_real_20260303_164922

### 실행 통계

```
총 프로세스: 15개
성공: 15개 (100%)
실패: 0개
캐시: 0개 (work cleanup 후 재실행)

리소스 사용:
- 최대 동시 실행: 6개 프로세스
- 최대 CPU: 64 cores
- 최대 메모리: 488 GB
- 실행 시간: 약 3시간 10분 (16:49 ~ 20:00)

출력 크기: 8.3 GB
```

### 완료된 프로세스 순서

| 순서 | 프로세스 | 시간 | 설명 |
|------|----------|------|------|
| 1 | PBMM2_ALIGN | 16:55-16:56 | Alignment (1분) |
| 2 | SAMTOOLS_INDEX | 16:56 | BAM 인덱싱 |
| 3 | SAMTOOLS_FLAGSTAT | 16:56 | Alignment 통계 |
| 4 | SAMTOOLS_STATS | 16:59 | BAM QC |
| 5 | MOSDEPTH | 16:56 | Sequencing depth |
| 6 | DEEPVARIANT | 16:55-18:55 | Small variant calling (2시간) |
| 7 | PARAPHASE | 16:56 | Read-based phasing |
| 8 | HIPHASE | 19:24-19:58 | Haplotype phasing (34분) |
| 9 | BCFTOOLS_STATS | 19:58 | VCF 통계 |
| 10 | METHYLATION_PILEUP | 19:58-19:59 | CpG methylation scores |
| 11 | TRGT | 19:58-20:00 | Tandem repeat genotyping (1분) |
| 12 | PBSTARPHASE | 19:58-19:59 | Star-based phasing |
| 13 | METHBAT | 19:59 | Methylation analysis |
| 14 | PHARMCAT | 19:59 | Pharmacogenomics analysis |
| 15 | MULTIQC | 20:00 | QC aggregation |

### 출력 파일

```
workspace/singleton/results_real_20260303_164922/
├── alignment/
│   ├── KPP-BLD-240082.aligned.bam (3.6 GB)
│   └── KPP-BLD-240082.aligned.bam.bai (2.5 MB)
├── deepvariant/
│   ├── KPP-BLD-240082.deepvariant.g.vcf.gz (493 MB)
│   ├── KPP-BLD-240082.deepvariant.vcf.gz (33 MB)
│   └── 인덱스 파일
├── methbat/
│   └── KPP-BLD-240082.methbat.profile.tsv (2.7 MB)
├── multiqc/
│   └── multiqc_report.html
├── pharmcat/
│   └── KPP-BLD-240082.pharmcat.report.html
└── pipeline_info/
    ├── execution_report_*.html
    ├── execution_timeline_*.html
    └── pipeline_dag_*.html
```

---

## 문제 해결

### 발생한 에러 및 해결

#### 1. pharmcat_positions_vcf validation 에러

**에러**:
```
* --pharmcat_positions_vcf: "...vcf.bgz" does not match regular expression [^\S+\.vcf(\.gz)?$]
```

**원인**: Schema pattern이 `.vcf.gz`만 허용, `.vcf.bgz`는 미지원

**해결**:
```json
// 수정 전
"pattern": "^\\S+\\.vcf(\\.gz)?$"

// 수정 후
"pattern": "^\\S+\\.vcf(\\.gz|\\.bgz)?$"
```

#### 2. expected_bed 파일 경로 에러

**에러**:
```
ERROR ~ No such file or directory: .../expected_cn.XY.bed
```

**원인**: 실제 파일이 `sawfish/` 하위 디렉토리에 존재

**해결**:
```groovy
// 수정 전
expected_male_bed = "${params.genome_base}/expected_cn.XY.bed"

// 수정 후
expected_male_bed = "${params.genome_base}/sawfish/expected_cn.hg38.XY.bed"
```

#### 3. genome_build 파라미터 undefined

**에러**:
```
WARN: The following invalid input values have been detected:
* --genome_build: GRCh38
```

**원인**: 새로운 파라미터 추가로 인한 불일치

**해결**: `genome_build` → `genome`으로 변경 (기존 scripts/run.sh의 `--genome` 파라미터 사용)

---

## 교훈

### 1. 기존 코드 보존 원칙

**문제**: 기존에 잘 작동하던 코드를 불필요하게 수정함
- `genome_build`라는 새 변수 추가
- 기존 `--genome` 파라미터와 불일치 발생

**해결**: 기존 작동 코드 최대로 보존, 최소 변경으로 목적 달성

**원칙**:
- ✅ 기존 작동 코드 보존 최우선
- ✅ 새 변수 추가 금지 (필시 검토 후 반드시 필요한 경우만)
- ✅ 형태만 변경 (workflow dispatcher)일 때는 최소 변경

### 2. docs/*.md 참고 원칙

**문제**: 문제 발생 시 즉각적인 코드 수정으로 인한 추가 에러

**해결**: 문제 발생 시 다음 문서 우선 참고
- `docs/PIPELINE_FLOW_DETAIL.md`: 전체 구조 파악
- `docs/GUIDE_cache_invalidation.md`: Cache 관련 사항

**원칙**:
1. 문제 발생 → docs/*.md 먼저 확인
2. 전체 그림 이해 후 수정
3. 기존 패턴 준수

### 3. 경로 변수 일관성

**문제**: 여러 곳에 같은 경로가 다르게 정의됨

**해결**: `${params.genome_base}/...` 패턴으로 통일

**원칙**:
- ✅ 중복 경로 변수 삭제 (base_dir 삭제)
- ✅ 변수 기반 경로 설정 (${params.genome_base}/...)
- ✅ Config에 모든 경로 정의, Workflow는 참조만

### 4. 파일명 규칙 준수

**문제**: Schema pattern이 실제 파일 확장자와 불일치

**해결**: 실제 파일 `.vcf.bgz` 지원하도록 pattern 수정

**원칙**:
- ✅ Schema pattern은 실제 파일과 일치해야 함
- ✅ 파일 존재 확인 후 경로 수정

---

## 향후 작업

### Family Workflow 구현 가이드

**필요한 modules**:
1. GLNEXUS: gVCF joint calling
2. BCFTOOLS_SPLIT_BY_SAMPLE: Multi-sample VCF → Per-sample VCFs
3. PBSTARPHASE: Family-based phasing

**Flow**:
```
SAMPLESHEET (trio)
    ↓
Per-sample UPSTREAM (same as SINGLETON)
    ├─→ DEEPVARIANT (gVCF output)
    ↓
GLNEXUS (joint calling)
    ↓
Multi-sample joint VCF
    ↓
BCFTOOLS_SPLIT_BY_SAMPLE
    ↓
Per-sample VCFs
    ↓
Per-sample DOWNSTREAM
    ├─→ HIPHASE, TRGT
    └─→ PBSTARPHASE (family-based)
    ↓
MULTIQC
```

**참고**: `docs/PIPELINE_FLOW_DETAIL.md`

---

## 참고자료

- `docs/PIPELINE_FLOW_DETAIL.md`: 파이프라인 상세 플로우
- `docs/GUIDE_cache_invalidation.md`: Cache 무효화 방지 가이드
- `CODE_LOG.md`: 전체 코드 변경 로그
- `scripts/run.sh`: 표준 실행 스크립트

---

**작성자**: Claude Sonnet
**최종 수정**: 2026-03-04
**버전**: 1.0.0
