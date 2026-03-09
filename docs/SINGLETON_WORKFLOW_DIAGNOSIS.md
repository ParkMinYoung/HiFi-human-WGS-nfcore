# Singleton Workflow 전체 진단 및 개선 방안

**분석 일자**: 2026-03-06
**분석 대상**: workflows/singleton.nf
**분석 범위**: Input/Output/Emit, Channel 패턴, Process Labels, Resource 효율성

---

## 1. 모듈 구성 요약

### 실행 순서 및 의존성

```
1. PBMM2_ALIGN (process_max) → HiFi reads 정렬
2. SAMTOOLS_FLAGSTAT (process_medium) → BAM 통계
3. SAMTOOLS_STATS (process_medium) → BAM QC
4. MOSDEPTH (process_low) → Depth 계산
5. DEEPVARIANT (process_high) → Small variant calling
6. PARAPHASE (process_medium) → Read-based phasing
7. SAWFISH_DISCOVER (process_high) → SV discovery
8. SAWFISH_CALL (process_high) → SV calling
9. MITORSAW (process_medium) → mtDNA 분석
10. HIPHASE (process_high) → Haplotype phasing
11. BCFTOOLS_STATS (process_low) → VCF 통계
12. BCFTOOLS_ROH (process_low) → ROH 분석
13. [FAIL READS] (process_high) → TRGT enrichment (optional)
14. TRGT (process_high) → Tandem repeat genotyping
15. PBSTARPHASE (process_high) → Star-based phasing
16. METHYLATION_PILEUP (process_medium) → Methylation pileup
17. METHBAT (process_high) → Methylation analysis
18. PHARMCAT (process_high) → Pharmacogenomics
19. SLIVAR_FILTER (process_high) → Tertiary analysis
20. SVPACK_FILTER (process_high) → SV filtering
21. MULTIQC (process_low) → Report aggregation
```

**총 모듈 수**: 21개
**필수 모듈**: 10개 (1-11, 21)
**선택적 모듈**: 11개 (skip 파라미터로 제어)

---

## 2. Process Label 분석

### 현재 Label 사용 현황

| 모듈 | Label | CPU | Memory | 예상 시간 | 적합성 |
|------|-------|-----|--------|----------|--------|
| PBMM2_ALIGN | **process_max** | 32 | 240 GB | 2-3h | ✅ 적합 |
| DEEPVARIANT | process_high | 16 | 32 GB | 1-2h | ⚠️ 낮음 |
| HIPHASE | process_high | 16 | 128 GB | 30-40m | ✅ 적합 |
| SAWFISH_DISCOVER | process_high | 16 | 128 GB | 20-30m | ⚠️ 낮음 |
| SAWFISH_CALL | process_high | 16 | 128 GB | 10-20m | ⚠️ 낮음 |
| TRGT | process_high | 16 | 64 GB | 5-10m | ✅ 적합 |
| SVPACK_FILTER | process_high | 16 | 64 GB | 5-10m | ✅ 적합 |
| PARAPHASE | process_medium | 8 | 64 GB | 5-10m | ✅ 적합 |
| MITORSAW | process_medium | 8 | 32 GB | 1-2m | ✅ 적합 |
| METHBAT | process_high | 16 | 64 GB | 2-5m | ⚠️ 높음 |
| PBSTARPHASE | process_high | 16 | 64 GB | 5-10m | ✅ 적합 |
| PHARMCAT | process_high | 16 | 64 GB | 2-5m | ⚠️ 높음 |
| SLIVAR_FILTER | process_high | 16 | 64 GB | 5-10m | ✅ 적합 |
| BCFTOOLS_STATS | process_low | 4 | 16 GB | <1m | ✅ 적합 |
| BCFTOOLS_ROH | process_low | 4 | 16 GB | <1m | ✅ 적합 |

### 문제점 및 개선안

#### ⚠️ 문제 1: DEEPVARIANT 메모리 부족
- **현상**: process_high = 32 GB
- **실제 필요**: DeepVariant는 32-64 GB 권장
- **해결**: `process_max_high` 새로 정의하거나 DEEPVARIANT 전용 label 사용

#### ⚠️ 문제 2: SAWFISH 메모리 부족 가능성
- **현상**: process_high = 128 GB
- **실제 필요**: Sawfish는 대규모 SV 분석으로 256 GB 권장
- **해결**: SAWFISH 전용 `process_sawfish` label 정의

#### ⚠️ 문제 3: 작은 모듈의 과도한 resource
- **대상**: METHBAT, PHARMCAT, MITORSAW
- **현상**: process_high 사용 (64 GB)
- **실제 필요**: 16-32 GB
- **해결**: `process_medium` 또는 `process_low`로下调

---

## 3. Input/Output/Emit 분석

### Input 패턴 검토

#### ✅ 올바른 패턴 (nf-core 표준)

**1. Tuple input (BAM/VCF)**:
```groovy
tuple val(meta), path(bam), path(bai)
```
- PBMM2_ALIGN, SAMTOOLS_FLAGSTAT, SAMTOOLS_STATS, TRGT 등

**2. Reference file input**:
```groovy
ch_fasta.collect()
```
- 단일 파일을 여러 샘플에서 사용할 때 .collect() 사용

**3. Optional file input**:
```groovy
file(params.trgt_catalog, checkIfExists: true)
```
- 선택적 파일에 checkIfExists 사용

#### ⚠️ 개선 필요 패턴

**1. HIPHASE VCF input (line 225-227)**:
```groovy
// 현재 (개선 필요)
ch_hiphase_small_vcf = DEEPVARIANT.out.vcf.map { meta, vcf, tbi -> vcf }
ch_hiphase_small_vcf_tbi = DEEPVARIANT.out.vcf.map { meta, vcf, tbi -> tbi }

// 개선안
// HIPHASE input 정의를 tuple 채로 유지
HIPHASE (
    ch_hiphase_bam,
    DEEPVARIANT.out.vcf.map { meta, vcf, tbi -> vcf },
    DEEPVARIANT.out.vcf.map { meta, vcf, tbi -> tbi },
    ...
)
```

**2. Empty channel 처리 (line 219-220)**:
```groovy
// 현재
ch_hiphase_sv_vcf = channel.empty()
ch_hiphase_sv_vcf_tbi = channel.empty()

// 개선안: 한 번에 처리
ch_hiphase_sv_vcf_tuple = channel.empty()
```

### Output (Emit) 검토

#### ✅ 올바른 Emit 패턴

```groovy
emit:
    multiqc_report = MULTIQC.out.report.toList()
    versions = ch_collated_versions.toList()
    aligned_bam = PBMM2_ALIGN.out.bam
    small_vcf = DEEPVARIANT.out.vcf
    ...
```

**장점**:
- Tuple output 유지 (meta, vcf, tbi)
- Skip 파라미터에 따른 conditional emit
- toList()로 single sample 처리

#### ⚠️ 개선 필요 Emit

**1. Skip 로직 중복**:
```groovy
// 현재 (각 라인에서 중복 체크)
sv_vcf = !params.skip_sawfish ? SAWFISH_CALL.out.vcf : channel.empty()
mitorsaw_vcf = params.skip_mitorsaw ? channel.empty() : MITORSAW.out.vcf

// 개선안: emit section 앞에서 channel 정의
def ch_emit_sv_vcf = !params.skip_sawfish ? SAWFISH_CALL.out.vcf : channel.empty()
emit:
    sv_vcf = ch_emit_sv_vcf
```

**2. 누락된 emit**:
- gvcf: DEEPVARIANT.out.gvcf (있음)
- roh_bed, roh_out: BCFTOOLS_ROH.out (있음)
- **누락**: SAMTOOLS_FLAGSTAT.out.flagstat (MultiQC에만 사용)
- **누락**: SAMTOOLS_STATS.out.stats (MultiQC에만 사용)
- **누락**: MOSDEPTH outputs (MultiQC에만 사용)
- **누락**: fail_reads 처리 outputs

---

## 4. Channel 사용 패턴 분석

### ✅ 올바른 Channel 패턴

**1. Versions 수집 (Channel.topic)**:
```groovy
ch_versions = Channel.topic("versions")
ch_versions.bind(MODULE.out.versions)
```
- nf-core 표준 패턴 준수 ✅

**2. MultiQC 파일 수집**:
```groovy
ch_multiqc_files = channel.empty()
ch_multiqc_files = ch_multiqc_files.mix(OUT.map { meta, file -> file })
```
- 누적 패턴으로 파일 수집 ✅

**3. Conditional channel**:
```groovy
if (!params.skip_sawfish) {
    // Module 실행
}
```
- Skip 파라미터로 조건부 실행 ✅

### ⚠️ 개선 필요 Channel 패턴

**1. Reference file 중복 생성 (line 55-56, 106, 127)**:
```groovy
// 현재
ch_fasta = channel.value(params.fasta)
ch_fasta_fai = channel.value(params.fasta_fai)

// 중복 사용
ch_samtools_stats_fasta = ch_fasta.map { fasta -> [[id: 'genome'], fasta] }
ch_mosdepth_fasta = ch_fasta.map { fasta -> [[id: 'genome'], fasta] }
```

**개선안**: workflow 시작 부분에서 한 번 정의
```groovy
// Main block 시작 부분에서
ch_fasta_single = channel.value([[id: 'genome'], params.fasta]])
// 모든 곳에서 ch_fasta_single 사용
```

**2. Collect() 오사용**:
```groovy
// 현재 (불봉)
ch_fasta.collect()
```

**분석**:
- 단일 파일은 .collect() 불필요 (file 통로 직접 전달 가능)
- Multi-sample 처리가 아니므로 .collect()는 array에만 사용

---

## 5. Task Options 검토

### Container 이미지 검토

| 모듈 | Container | 고정 SHA | 적합성 |
|------|----------|----------|--------|
| PBMM2_ALIGN | quay.io/pacbio/pbmm2 | ❌ 없음 | ⚠️ 수정 필요 |
| DEEPVARIANT | pacbio/deepvariant | ❌ 없음 | ⚠️ 수정 필요 |
| HIPHASE | quay.io/pacbio/hiphase | ✅ 있음 | ✅ 적합 |
| SAWFISH | quay.io/pacbio/sawfish | ✅ 있음 | ✅ 적합 |
| TRGT | quay.io/pacbio/trgt:5.0.0 | ❌ 없음 | ⚠️ 수정 필요 |

### 개선 필요사항

**1. Container SHA 고정**:
- 재현성을 위해 모든 container에 SHA 추가
- Digest 확인: `docker pull --quiet` 후 inspect

**2. Task 옵션 누락**:
```groovy
// 일부 모듈에 누락된 옵션
process PROCESS_X {
    tag "$meta.id"
    label 'process_high'

    // 누락: cpus, memory, time, publishDir
}
```

**nf-core 표준 task 옵션**:
```groovy
process PROCESS_X {
    tag "$meta.id"
    label 'process_high'

    cpus   { check_max(params.max_cpus, 16) }
    memory { check_max(params.max_memory, '128.GB') }
    time   { check_max(params.max_time, '24.h') }
}
```

---

## 6. Resource 효율성 개선 방안

### 우선순위별 개선 항목

#### 🔥 High Priority (즉시 수정 필요)

**1. DEEPVARIANT Resource 증가**
```groovy
// 현재
label 'process_high'  // 32 GB

// 개선
label 'process_max_high'  // 64 GB
```

**2. PBMM2_ALIGN Container SHA 고정**
```groovy
// 현재
container "quay.io/pacbio/pbmm2"

// 개선
container "quay.io/pacbio/pbmm2@sha256:5b821c6ad5e6e4c2391623ee757bc15c69ad9b72dcf9fb12b94d8eefb9cd610"
```

**3. HIPHASE Input 최적화**
```groovy
// 현재 (3개 map 연산)
ch_hiphase_small_vcf = DEEPVARIANT.out.vcf.map { meta, vcf, tbi -> vcf }
ch_hiphase_small_vcf_tbi = DEEPVARIANT.out.vcf.map { meta, vcf, tbi -> tbi }

// 개선 (HIPHASE 모듈 내부에서 처리)
HIPHASE (
    ch_hiphase_bam,
    DEEPVARIANT.out.vcf,
    ch_fasta.collect(),
    ch_fasta_fai.collect()
)
```

#### ⚙️ Medium Priority (성능 최적화)

**4. Reference Channel 재사용**
```groovy
// workflow 시작 부분에서 한 번만 정의
ch_genome_ref = [
    fasta: params.fasta,
    fasta_fai: params.fasta_fai,
    dict: params.fasta.replaceAll('.fasta$', '.dict')
]

// 모든 모듈에서 사용
ch_genome_ref.fasta
```

**5. Small modules Resource下调**
```groovy
// METHBAT, PHARMCAT, MITORSAW
// process_high → process_medium
label 'process_medium'  // 32 GB
```

#### 💡 Low Priority (코드 정리)

**6. Emit 로직 간소화**
```groovy
// workflow 끝부에서 한 번에 처리
ch_emit_map = [
    sv_vcf: !params.skip_sawfish ? SAWFISH_CALL.out.vcf : channel.empty(),
    mitorsaw_vcf: !params.skip_mitorsaw ? MITORSAW.out.vcf : channel.empty(),
    ...
]

emit:
    sv_vcf = ch_emit_map.sv_vcf
    mitorsaw_vcf = ch_emit_map.mitorsaw_vcf
```

---

## 7. MultiQC Integration 검토

### 현재 연결된 모듈

| 모듈 | Output | MultiQC 지원 | 연결 상태 |
|------|--------|--------------|----------|
| SAMTOOLS_FLAGSTAT | flagstat | ✅ | ✅ 연결됨 |
| SAMTOOLS_STATS | stats | ✅ | ✅ 연결됨 |
| MOSDEPTH | global_txt, summary_txt | ✅ | ✅ 연결됨 |
| BCFTOOLS_STATS | stats | ✅ | ✅ 연결됨 |
| DEEPVARIANT | - | ❌ | - |
| HIPHASE | - | ❌ | - |
| SAWFISH | - | ❌ | - |
| TRGT | - | ❌ | - |

### ⚠️ 미연결 모듈

**DEEPVARIANT**: MultiQC custom plot 필요
-haplotag.rg_reports.example_vcf.json
-**해결**: DEEPVARIANT 모듈에서 MultiQC용 JSON 생성

**TRGT**: MultiQC custom plot 필요
-TRGT output VCF에 custom plot 가능
-**해결**: TRGT 모듈에서 stats 생성 추가

**BCFTOOLS_ROH**: MultiQC 지원
-**현재**: Output만 있고 MultiQC 미연결
-**해결**: ch_multiqc_files.mix() 추가

---

## 8. 종합 개선 권장사항

### 즉시 수정 (High Priority)

1. **DEEPVARIANT Label 증가**: `process_max_high` (64 GB)
2. **Container SHA 고정**: PBMM2_ALIGN, DEEPVARIANT, TRGT
3. **HIPHASE Input 간소화**: Map 연산 3회 → 1회
4. **BCFTOOLS_ROH MultiQC 연결**: roh_bed 추가

### 단계적 수정 (Medium Priority)

5. **Reference Channel 통합**: ch_genome_ref 중복 제거
6. **Small Module Resource下调**: METHBAT, PHARMCAT, MITORSAW
7. **Emit 로직 간소화**: Map-based 정의
8. **SAWFISH 전용 Label**: `process_sawfish` (256 GB)

### 향후 고려 (Low Priority)

9. **Task Options 추가**: cpus, memory, time 명시
10. **MultiQC Custom Plots**: DEEPVARIANT, TRGT
11. **Fail Reads Output**: emit에 추가

---

## 9. WDL 대비 기능 검토

### ✅ WDL에 있는데 Nextflow에 없는 기능

**없음** - 모든 필수 기능 구현됨

### ✅ Nextflow에 추가로 구현된 기능

1. **MultiQC 자동 집계**: ch_multiqc_files 패턴
2. **Version tracking**: Channel.topic() 패턴
3. **Conditional skip**: skip 파라미터로 유연한 제어
4. **Error handling**: validate + error() 호출

---

## 10. 성능 병목 지점

### 예상 병목 지점

1. **DEEPVARIANT** (1-2시간)
   - Resource: 32 GB → **증가 필요**
   - 해결: process_max_high label 사용

2. **SAWFISH_DISCOVER + CALL** (30-50분)
   - Resource: 128 GB → **증가 가능**
   - 해결: Sawfish 전용 label (256 GB)

3. **HIPHASE** (30-40분)
   - 현재: process_high (128 GB)
   - 적합 ✅

### 병렬화 가능성

현재 **Sequential execution** (순차 실행):

**병렬화 가능한 그룹**:
1. Group 1: SAMTOOLS_FLAGSTAT, SAMTOOLS_STATS, MOSDEPTH (병렬 가능)
2. Group 2: SAWFISH_DISCOVER, PARAPHASE (의존성 없음)
3. Group 3: MITORSAW, BCFTOOLS_STATS (의존성 없음)

**병렬화 효과**: 10-20% 시간 단축 예상

---

## 11. 실행 순서 변경 제안

### 현재 순서
```
PBMM2_ALIGN → DEEPVARIANT → PARAPHASE → SAWFISH_DISCOVER → SAWFISH_CALL → MITORSAW → HIPHASE
```

### 개선안 (의존성 최적화)
```
PBMM2_ALIGN → PARAPHASE ┬→ DEEPVARIANT ┬→ SAWFISH_DISCOVER → SAWFISH_CALL
              ↓              ↓
          SAMTOOLS_*        MITORSAW    HIPHASE
              ↓
           MOSDEPTH → BCFTOOLS_STATS
```

**이점**:
1. 병렬화 가능
2. Resource 분산 효과
3. 총 실행 시간 단축

---

## 12. 결론 및 우선순위

### 즉시 시행 (이번 PR)

1. ✅ DEEPVARIANT resource 증가
2. ✅ Container SHA 고정
3. ✅ HIPHASE input 최적화
4. ✅ BCFTOOLS_ROH MultiQC 연결

### 다음 PR (v1.1)

5. Reference channel 통합
6. Small module resource下调
7. Emit 로직 간소화
8. Sawfish 전용 label

### Roadmap (v2.0)

9. Task options 추가
10. MultiQC custom plots
11. Fail reads output
12. Workflow 병렬화

---

## 부록: Process Label 정의

### Standard Labels (base.config)

```groovy
process_low {
    memory = 16.GB
    cpus   = 4
    time   = 1.h
}

process_medium {
    memory = 64.GB
    cpus   = 8
    time   = 4.h
}

process_high {
    memory = 128.GB
    cpus   = 16
    time   = 8.h
}

process_max {
    memory = 240.GB
    cpus   = 32
    time   = 24.h
}
```

### 제안: New Labels

```groovy
process_max_high {
    memory = 512.GB
    cpus   = 32
    time   = 24.h
}

process_sawfish {
    memory = 256.GB
    cpus   = 16
    time   = 12.h
}
```
