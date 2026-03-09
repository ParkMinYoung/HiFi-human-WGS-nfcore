# Family Workflow 구현 계획

## 문서 정보

- **작성일**: 2026-03-06
- **버전**: 1.0.0
- **목적**: nf-core/hifihumanwgs 파이프라인에 Family-based joint calling workflow 구현
- **성격**: 구현 계획서 및 진단 문서

---

## 목차

1. [개요](#개요)
2. [계획 원칙](#계획-원칙)
3. [WDL Family Workflow 분석](#wdl-family-workflow-분석)
4. [Nextflow vs WDL 상세 비교](#nextflow-vs-wdl-상세-비교)
5. [모듈별 구현 계획](#모듈별-구현-계획)
6. [Workflow 구조](#workflow-구조)
7. [진단 결과](#진단-결과)
8. [구현 상태](#구현-상태)
9. [TODO](#todo)
10. [참고 자료](#참고-자료)

---

## 개요

### 배경

PacBio HiFi Human WGS 파이프라인의 WDL 구현(v3.2.0)에는 Family-based joint calling workflow가 포함되어 있습니다. Nextflow 구현에서도 이 기능을 제공해야 합니다.

### Family Workflow란?

Family workflow는 관련된 샘플들 (예: trio - child, father, mother)을 함께 분석하여 **joint calling**을 수행합니다.

**장점**:
- **향상된 variant calling**: 가족 정보를 활용하여 정확도 향상
- **De novo mutation detection**: 부모에게 없는 자녀의 돌연변이 발견
- **Recessive variant identification**: 양쪽 부모에게서 각각 헤테로인 돌연변이 발견
- **Phasing improvement**: 가족 기반 phasing으로 정확도 향상

### 현재 상태

- ✅ **Singleton workflow**: 완전히 구현됨
- ✅ **Family workflow (Nextflow)**: 기본 구조 완성
- ⏳ **Joint calling modules**: GLNEXUS, SAWFISH_JOINT_CALL, BCFTOOLS_SPLIT_VCF 생성
- ⏳ **Family workflow 통합**: 진행 중

---

## 계획 원칙

### 1. WDL 참조 원칙

> **"WDL family.wdl을 참조하여 동등한 기능을 구현한다"**

- WDL workflow 구조 분석
- 동일한 입력/출력 형식 유지
- 동일한 실행 순서 준수

### 2. Module 재사용 원칙

> **"Singleton 모듈을 최대한 재사용한다"**

- PBMM2_ALIGN, DEEPVARIANT, HIPHASE 등 singleton 모듈 그대로 사용
- Joint calling 전용 모듈만 추가 (GLNEXUS, SAWFISH_JOINT_CALL, BCFTOOLS_SPLIT_VCF)

### 3. Samplesheet 형식 통일

> **"Singleton과 Family가 동일한 samplesheet 형식을 사용한다"**

```csv
sample,bam,sex,phenotype,paternal_id,maternal_id,case_id
PG240009,/path/to/child.bam,1,2,KPP-BLD-240082,KPP-BLD-240114,HG002_Trio
KPP-BLD-240082,/path/to/father.bam,1,1,0,0,HG002_Trio
KPP-BLD-240114,/path/to/mother.bam,2,1,0,0,HG002_Trio
```

- `case_id`: Family 그룹 식별자
- `paternal_id`, `maternal_id`: 부모 샘플 ID (0 = 없음)
- `sex`: 0=unknown, 1=male, 2=female
- `phenotype`: 0=unknown, 1=unaffected, 2=affected

---

## WDL Family Workflow 분석

### Workflow 구조 (WDL)

```wdl
workflow humanwgs_family {
    input:
        Family family  # struct with samples, relationships
        ...

    # 1. Per-sample UPSTREAM (scatter)
    scatter (sample in family.samples) {
        call Upstream.upstream { ... }
    }

    # 2. JOINT CALLING (multi-sample)
    if (!single_sample) {
        call Joint.joint { ... }
    }

    # 3. Per-sample DOWNSTREAM (scatter)
    scatter (sample_index in range(length(family.samples))) {
        call Downstream.downstream { ... }
    }

    # 4. JOINT VCF MERGE (optional)
    if (!single_sample) {
        call Bcftools.bcftools_merge { ... }
    }

    # 5. TERTIARY ANALYSIS (family-based)
    if (defined(tertiary_map_file)) {
        call TertiaryAnalysis.tertiary_analysis { ... }
    }
}
```

### Joint Workflow (WDL)

```wdl
workflow joint {
    input:
        Array[File] gvcfs
        Array[File] discover_tars
        Array[File] aligned_bams
        ...

    # Small variants: GLnexus
    call Glnexus.glnexus {
        input:
            gvcfs = gvcfs
            ...
    }

    # Structural variants: Sawfish joint-call
    call Sawfish.sawfish_call {
        input:
            sample_ids = sample_ids,
            discover_tars = discover_tars,
            aligned_bams = aligned_bams
            ...
    }

    # Split by sample
    call Bcftools.split_vcf_by_sample as split_glnexus { ... }
    call Bcftools.split_vcf_by_sample as split_sawfish { ... }
}
```

---

## Nextflow vs WDL 상세 비교

### 1. Architecture 차이

| 특성 | Nextflow | WDL |
|------|----------|-----|
| 구조 | 단일 workflow 파일 | 서브워크플로우 분리 (upstream, joint, downstream, tertiary) |
| Family grouping | `groupTuple()` operator | Family struct |
| Scatter/Rotate | `map`, `flatMap`, operator chain | `scatter`, if/else |
| Multi-sample 처리 | Channel operators | Array inputs |

### 2. Module 포함 비교

| 모듈 | Singleton | Family (WDL) | Family (Nextflow) | 상태 |
|------|-----------|---------------|-------------------|------|
| PBMM2_ALIGN | ✅ | ✅ | ✅ | 재사용 |
| DEEPVARIANT (gVCF) | ✅ | ✅ | ✅ | 재사용 |
| PARAPHASE | ✅ | ✅ | ✅ | 재사용 |
| SAWFISH_DISCOVER | ✅ | ✅ | ✅ | 재사용 |
| SAWFISH_CALL | ✅ | ❌ | ✅ | 재사용 (single-sample) |
| **SAWFISH_JOINT_CALL** | ❌ | ✅ | ✅ | **신규** |
| **GLNEXUS** | ❌ | ✅ | ✅ | **신규** |
| **BCFTOOLS_SPLIT_VCF** | ❌ | ✅ | ✅ | **신규** |
| MITORSAW | ✅ | ✅ | ✅ | 재사용 |
| HIPHASE | ✅ | ✅ | ✅ | 재사용 (joint VCF 사용) |
| TRGT | ✅ | ✅ | ✅ | 재사용 |
| PBSTARPHASE | ✅ | ✅ | ✅ | 재사용 |
| METHBAT | ✅ | ✅ | ✅ | 재사용 |
| PHARMCAT | ✅ | ✅ | ✅ | 재사용 |
| BCFTOOLS_MERGE | ❌ | ✅ | ⏳ | 추가 필요 |
| TERTIARY | ✅ | ✅ | ✅ | 재사용 (family-based) |

---

## 모듈별 구현 계획

### 1. GLNEXUS (Small Variant Joint Calling)

#### 1.1 기능

- **목적**: Multi-sample gVCF → Joint small variant VCF
- **입력**: gVCF 리스트, Reference FASTA
- **출력**: Joint VCF, Index

#### 1.2 WDL 참조

```wdl
call Glnexus.glnexus {
    input:
        cohort_id = family_id + ".joint",
        gvcfs = gvcfs,
        gvcf_indices = gvcf_indices,
        ref_name = ref_map["name"],
        mem_gb = glnexus_mem_gb
}
```

#### 1.3 Nextflow 모듈

**모듈 경로**: `modules/local/glnexus/main.nf`

**입력/출력**:
```groovy
input:
tuple val(meta), path(gvcfs), path(gvcf_indices)
path ref_fasta
path ref_fasta_index

output:
tuple val(meta), path("*.joint.small_variants.vcf.gz"), path("*.tbi")
path "versions.yml"
```

**Container**: `quay.io/pacbio/glnexus@sha256:ce6fecf59dddc6089a8100b31c29c1e6ed50a0cf123da9f2bc589ee4b0c69c8e`

**Label**: `process_very_high`

#### 1.4 Config 설정 (DeepVariant_unfiltered + required_dp)

```yaml
config:
  - method: DeepVariant_unfiltered
    filter: "AC > 0"
    exclude_jmx: true
    mode: gvcf-gvcf
    required_dp: 1
```

---

### 2. SAWFISH_JOINT_CALL (SV Joint Calling)

#### 2.1 기능

- **목적**: Multi-sample discover tar → Joint SV VCF
- **입력**: Discover tar 리스트, BAM 리스트, Sample IDs
- **출력**: Joint SV VCF, Supporting reads

#### 2.2 WDL 참조

```wdl
call Sawfish.sawfish_call {
    input:
        sample_ids = sample_ids,
        discover_tars = discover_tars,
        aligned_bams = aligned_bams,
        aligned_bam_indices = aligned_bam_indices,
        ...
}
```

#### 2.3 Nextflow 모듈

**모듈 경로**: `modules/local/sawfish/joint_call/main.nf`

**입력/출력**:
```groovy
input:
tuple val(meta), path(discover_tars)
tuple val(meta2), path(bams), path(bais)
val sample_ids
path ref_fasta
path ref_fasta_index

output:
tuple val(meta), path("*.joint.structural_variants.vcf.gz"), path("*.tbi")
path "*.joint.sv.supporting_reads.json.gz"
path "versions.yml"
```

**Container**: `quay.io/pacbio/sawfish@sha256:18ba096219fea38d6b32f5706fb794a05cc5d1d6cc16e2a09e3a13d62d8181d4`

**Label**: `process_sawfish`

---

### 3. BCFTOOLS_SPLIT_VCF (Joint → Per-sample)

#### 3.1 기능

- **목적**: Multi-sample VCF → Per-sample VCF
- **입력**: Joint VCF, Sample IDs
- **출력**: Per-sample VCF (각각)

#### 3.2 WDL 참조

```wdl
call Bcftools.split_vcf_by_sample {
    input:
        sample_ids = sample_ids,
        vcf = glnexus.vcf,
        vcf_index = glnexus.vcf_index,
        ...
}
```

#### 3.3 Nextflow 모듈

**모듈 경로**: `modules/local/bcftools/split_vcf/main.nf`

**입력/출력**:
```groovy
input:
tuple val(meta), path(joint_vcf), path(joint_vcf_tbi)
val sample_ids

output:
tuple val(sample_id), path("*.joint.vcf.gz"), path("*.tbi")
path "versions.yml"
```

**Container**: `quay.io/biocontainers/bcftools:1.21--h8b25389_0`

**Label**: `process_low`

---

### 4. BCFTOOLS_MERGE (Per-sample → Joint)

#### 4.1 기능

- **목적**: Per-sample phased VCF → Joint phased VCF
- **입력**: Per-sample VCF 리스트
- **출력**: Merged joint VCF

#### 4.2 WDL 참조

```wdl
call Bcftools.bcftools_merge as merge_small_variant_vcfs {
    input:
        vcfs = downstream.phased_small_variant_vcf,
        vcf_indices = downstream.phased_small_variant_vcf_index,
        out_prefix = "~{family.family_id}.joint.small_variants.phased"
}
```

#### 4.3 Nextflow 모듈

**모듈 경로**: `modules/local/samtools/merge/main.nf` (기존 모듈 재사용)

**입력/출력**:
```groovy
input:
tuple val(prefix), path(vcfs)

output:
tuple val(prefix), path("*.vcf.gz"), path("*.tbi")
```

---

## Workflow 구조

### Family Workflow Data Flow

```
SAMPLESHEET CSV
    ↓
[case_id로 groupTuple]
    ↓
┌─────────────────────────────────────────────────────────────┐
│ PER-SAMPLE UPSTREAM (Singleton과 동일)                       │
├─────────────────────────────────────────────────────────────┤
│  PBMM2_ALIGN → DEEPVARIANT (gVCF output)                    │
│  SAMTOOLS_FLAGSTAT, SAMTOOLS_STATS, MOSDEPTH                │
│  PARAPHASE                                                   │
│  SAWFISH_DISCOVER (discover tarball)                        │
│  MITORSAW                                                    │
└─────────────────────────────────────────────────────────────┘
    ↓
┌─────────────────────────────────────────────────────────────┐
│ JOINT CALLING (Family 단위)                                  │
├─────────────────────────────────────────────────────────────┤
│  [Small Variants]                                           │
│    DEEPVARIANT gVCF → GLNEXUS → joint.small_variants.vcf.gz │
│                                                                  │
│  [Structural Variants]                                          │
│    SAWFISH_DISCOVER tar → SAWFISH_JOINT_CALL                  │
│    → joint.structural_variants.vcf.gz                        │
│                                                                  │
│  [Split]                                                         │
│    BCFTOOLS_SPLIT_VCF → per-sample joint VCFs                  │
└─────────────────────────────────────────────────────────────┘
    ↓
┌─────────────────────────────────────────────────────────────┐
│ PER-SAMPLE DOWNSTREAM (Singleton과 유사)                     │
├─────────────────────────────────────────────────────────────┤
│  HIPHASE (joint VCF 사용)                                     │
│  TRGT                                                          │
│  PBSTARPHASE                                                   │
│  METHBAT, PHARMCAT                                            │
│  TERTIARY (family-based filtering)                             │
└─────────────────────────────────────────────────────────────┘
    ↓
┌─────────────────────────────────────────────────────────────┐
│ JOINT MERGE (Optional)                                        │
├─────────────────────────────────────────────────────────────┤
│  BCFTOOLS_MERGE (per-sample phased VCF → joint phased VCF)    │
└─────────────────────────────────────────────────────────────┘
    ↓
MULTIQC
```

### Channel Flow (Nextflow)

```groovy
// 1. Samplesheet → Family Groups
ch_family_groups = ch_samplesheet
    .groupTuple(by: { meta, bam -> meta.case_id })

// 2. Per-sample UPSTREAM (flatten 후 처리)
ch_flat_samples = ch_family_groups
    .flatMap { family_id, entries -> ... }

// 3. Family 단위 gVCF/BAM 수집
ch_family_gvcfs = DEEPVARIANT.out.gvcf
    .map { meta, gvcf, tbi -> [meta.family_id, [meta, gvcf, tbi]] }
    .groupTuple()

// 4. GLNEXUS (multi-sample만)
GLNEXUS (ch_multi_sample_families)

// 5. SPLIT → HIPHASE
BCFTOOLS_SPLIT_VCF (GLNEXUS.out.vcf, sample_ids)
HIPHASE (ch_aligned_bam, split_vcfs, ...)
```

---

## 진단 결과

### 1. 주요 문제점 해결 완료

| 문제 | 원인 | 해결 |
|------|------|------|
| **Channel Scope 문제** | map closure 내부에서 `ch_versions.bind()` | workflow 상단에서 operator chain 후 bind |
| **Input 타입 불일치 (GLNEXUS)** | `path(gvcf_list)`인데 list 전달 | `tuple val(meta), path(gvcfs), path(gvcf_indices)`로 변경 |
| **Input 타입 불일치 (SAWFISH_JOINT_CALL)** | `path(discover_tar_list)`인데 list 전달 | `tuple val(meta), path(discover_tars)`로 변경 |
| **Input 타입 불일치 (BCFTOOLS_SPLIT_VCF)** | `val(family_id)` 사용 | `tuple val(meta), ...`로 변경 |
| **Emit 누락** | 결과를 emit하지 않음 | per-sample output 추가 |

### 2. 진단 항목

| 항목 | 상태 | 비고 |
|------|------|------|
| **Module Input/Output 정합성** | ✅ 확인 | 모든 모듈이 tuple(val(meta), ...) 형태 사용 |
| **Channel Operator 체인** | ✅ 구현 | groupTuple → map → flatMap 패턴 사용 |
| **Multi-sample 처리** | ⏳ TODO | 현재는 single-sample VCF 사용 (joint VCF로 업데이트 필요) |
| **Emit 완성성** | ✅ 추가 | per-sample output emit 완료 |
| **Config 설정** | ✅ 완료 | GLNEXUS, BCFTOOLS_SPLIT_VCF, SAWFISH_JOINT_CALL 추가 |

---

## 구현 상태

### 완료된 작업

| 작업 | 상태 | 완료일 |
|------|------|--------|
| GLNEXUS 모듈 생성 | ✅ | 2026-03-06 |
| BCFTOOLS_SPLIT_VCF 모듈 생성 | ✅ | 2026-03-06 |
| SAWFISH_JOINT_CALL 모듈 생성 | ✅ | 2026-03-06 |
| FAMILY workflow 기본 구조 | ✅ | 2026-03-06 |
| nextflow_schema.json 업데이트 | ✅ | 2026-03-06 |
| conf/modules.config 업데이트 | ✅ | 2026-03-06 |
| samplesheet case_id 처리 | ✅ | 2026-03-06 |

### 진행 중/TODO 작업

| 작업 | 상태 | 우선순위 |
|------|------|----------|
| **Joint Calling 실제 구현** | ⏳ TODO | 높음 |
| └─ GLNEXUS 실행을 위한 gVCF 수집 및 staging | ⏳ TODO | 높음 |
| └─ SAWFISH_JOINT_CALL 실행을 위한 BAM/tar 수집 | ⏳ TODO | 높음 |
| └─ Split된 joint VCF를 HIPHASE에 전달 | ⏳ TODO | 높음 |
| **BCFTOOLS_MERGE 추가** | ⏳ TODO | 중간 |
| **MultiQC with joint outputs** | ⏳ TODO | 낮음 |
| **실제 데이터 테스트 (Trio)** | ⏳ TODO | 높음 |

---

## TODO

### 1. Joint Calling 실제 구현 (높음)

**현재 상황**:
- FAMILY workflow는 현재 single-sample VCF를 사용하여 HIPHASE를 실행
- GLNEXUS, SAWFISH_JOINT_CALL 모듈이 생성되었으나 실제로 연결되지 않음

**필요한 작업**:
1. Family 단위 gVCF/BAM/discover_tar 수집 로직 구현
2. GLNEXUS 실행 (multi-sample families만)
3. SAWFISH_JOINT_CALL 실행 (multi-sample families만)
4. BCFTOOLS_SPLIT_VCF로 per-sample 분리
5. HIPHASE에 split된 joint VCF 전달

**구현 아이디어**:
```groovy
// Family 단위 수집
ch_multi_sample_families = ch_family_gvcfs
    .filter { family_id, gvcfs -> gvcfs.size() > 1 }

// GLNEXUS 실행
GLNEXUS (
    ch_multi_sample_families.map { family_id, entries ->
        def gvcfs = entries.collect { meta, gvcf, tbi -> gvcf }
        [[id: family_id], gvcfs]
    },
    ch_ref_fasta.collect(),
    ch_ref_fasta_fai.collect()
)
```

### 2. BCFTOOLS_MERGE 추가 (중간)

**목적**: Per-sample phased VCF → Joint phased VCF

**WDL 참조**:
```wdl
bcftools_merge as merge_small_variant_vcfs {
    input:
        vcfs = downstream.phased_small_variant_vcf,
        out_prefix = "~{family.family_id}.joint.small_variants.phased"
}
```

**구현 위치**: `workflows/family.nf`

### 3. 실제 데이터 테스트 (높음)

**테스트 데이터**: `samplesheet_real_trio.csv`

**샘플**:
- Child: PG240009 (male, affected)
- Father: KPP-BLD-240082 (male, unaffected)
- Mother: KPP-BLD-240114 (female, unaffected)

**검증 항목**:
1. Per-sample upstream 정상 동작
2. GLNEXUS joint calling 성공
3. SAWFISH_JOINT_CALL 성공
4. Split된 VCF 정상 생성
5. HIPHASE joint VCF 사용 가능
6. Tertiary family-based filtering 동작

### 4. SAWFISH_DISCOVER Sex 결정 로직 개선 (중간)

**위치**: `modules/local/sawfish/discover/main.nf`

**현재**: `def sex = "FEMALE"` (기본값)

**제안**: `meta.sex` 사용
```groovy
def sex = meta.sex == 1 ? "MALE" : meta.sex == 2 ? "FEMALE" : "FEMALE"
```

---

## 참고 자료

### WDL 참고 파일

| 파일 | 경로 | 설명 |
|------|------|------|
| Family workflow | `/ess/.../workflows/family.wdl` | Family-based joint calling |
| Joint workflow | `/ess/.../workflows/joint/joint.wdl` | Joint calling 서브워크플로우 |
| GLnexus task | `/ess/.../wdl-common/wdl/tasks/glnexus.wdl` | GLnexus 태스크 정의 |
| Sawfish task | `/ess/.../wdl-common/wdl/tasks/sawfish.wdl` | Sawfish 태스크 정의 |
| Bcftools task | `/ess/.../wdl-common/wdl/tasks/bcftools.wdl` | Bcftools 태스크 정의 |

### Nextflow 파일

| 파일 | 경로 | 설명 |
|------|------|------|
| Family workflow | `workflows/family.nf` | Family workflow 구현 |
| Singleton workflow | `workflows/singleton.nf` | Singleton workflow (참고용) |
| Schema | `nextflow_schema.json` | 파라미터 정의 |
| Config | `conf/modules.config` | 모듈별 설정 |
| Run script | `scripts/run.family.sh` | Family 실행 스크립트 |

### 컨테이너 이미지

| 모듈 | 컨테이너 | SHA256 |
|------|----------|--------|
| GLNEXUS | `quay.io/pacbio/glnexus` | `ce6fecf59dddc6089a8100b31c29c1e6ed50a0cf123da9f2bc589ee4b0c69c8e` |
| SAWFISH | `quay.io/pacbio/sawfish` | `18ba096219fea38d6b32f5706fb794a05cc5d1d6cc16e2a09e3a13d62d8181d4` |
| BCFTOOLS | `quay.io/biocontainers/bcftools` | `1.21--h8b25389_0` |

### 문서 참고

- `docs/RESEARCH_singleton.md`: Singleton workflow 구현 경험
- `docs/GUIDE_workflow_development.md`: Workflow 개발 가이드
- `docs/GUIDE_module_integration.md`: 모듈 통합 가이드
- `docs/GUIDE_testing.md`: 테스트 절차

---

## 부록

### A. Samplesheet 예제

**Trio (자녀 + 부모)**:
```csv
sample,bam,sex,phenotype,paternal_id,maternal_id,case_id
PG240009,/path/to/child.bam,1,2,KPP-BLD-240082,KPP-BLD-240114,HG002_Trio
KPP-BLD-240082,/path/to/father.bam,1,1,0,0,HG002_Trio
KPP-BLD-240114,/path/to/mother.bam,2,1,0,0,HG002_Trio
```

**Duo (자녀 + 부모 1명)**:
```csv
sample,bam,sex,phenotype,paternal_id,maternal_id,case_id
PG240009,/path/to/child.bam,1,2,KPP-BLD-240082,0,DUO_001
KPP-BLD-240082,/path/to/father.bam,1,1,0,0,DUO_001
```

**Singleton (case_id 없음)**:
```csv
sample,bam,sex,phenotype,paternal_id,maternal_id,case_id
SAMPLE001,/path/to/sample.bam,1,2,0,0,
```

### B. 실행 예제

```bash
# Family workflow 실행
nextflow run main.nf \
    --workflow family \
    --input samplesheet_real_trio.csv \
    --outdir results/family \
    -profile amdtb,docker
```

---

**작성자**: Claude Opus
**최종 수정**: 2026-03-06
**버전**: 1.0.0
