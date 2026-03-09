# TODO - 미완료 작업 목록

**작성일**: 2026-03-04
**버전**: 1.0.0
**상태**: 진행중
**작성자**: Claude Sonnet

---

## 📋 목차

1. [긴급 작업](#긴급-작업)
2. [일반 개선 사항](#일반-개선-사항)
3. [향후 추가 기능](#향후-추가-기능)

---

## 개요

이 문서는 nf-core/hifihumanwgs 파이프라인의 미완료 작업과 개선 사항을 관리합니다. 각 항목은 우선순위, 복잡도, 상태를 포함합니다.

---

## 긴급 작업

### ~~1. SAWFISH_CALL 파일 경로 패턴 수정 ⚠️~~ ✅ 완료 (2026-03-04)

**완료 날짜**: 2026-03-04

**해결된 문제**:
- Channel connection 문제 해결
- SAWFISH_CALL이 정상적으로 시작됨 확인

**참고**: [CODE_LOG.md](CODE_LOG.md) - "2026-03-04: SAWFISH_CALL Channel 연결 문제 해결"

---

### ~~2. Resource Efficiency Improvements~~ ✅ 완료 (2026-03-06)

**완료 날짜**: 2026-03-06

**완료된 작업**:
- DEEPVARIANT: process_max_high (64 GB)
- PBMM2_ALIGN, TRGT: Container SHA 고정
- HIPHASE: Tuple input 최적화
- SAWFISH: process_sawfish (256 GB)
- METHBAT: process_medium下调
- BCFTOOLS_ROH: MultiQC 연결
- Fail reads output: emit 추가

**참고**: [CODE_LOG.md](CODE_LOG.md) - "2026-03-06: Singleton Workflow Resource Efficiency Improvements"

---

## 일반 개선 사항

### ~~2. Family Workflow 기본 구현~~ ✅ 완료 (2026-03-06)

**완료 날짜**: 2026-03-06

**완료된 작업**:
- ✅ GLNEXUS 모듈 생성 (`modules/local/glnexus/main.nf`)
- ✅ BCFTOOLS_SPLIT_VCF 모듈 생성 (`modules/local/bcftools/split_vcf/main.nf`)
- ✅ SAWFISH_JOINT_CALL 모듈 생성 (`modules/local/sawfish/joint_call/main.nf`)
- ✅ FAMILY workflow 기본 구조 구현
- ✅ Samplesheet case_id 처리 추가
- ✅ nextflow_schema.json에 glnexus_mem_gb 파라미터 추가
- ✅ conf/modules.config에 새 모듈 설정 추가
- ✅ Emit 추가 (per-sample outputs)

**참고**: [RESEARCH_family.md](RESEARCH_family.md) - Family Workflow 구현 계획

---

### 3. SAWFISH_DISCOVER Sex 결정 로직 개선

**우선순위**: 중간
**복잡도**: 중간
**상태**: 📝 계획 단계

**위치**: `modules/local/sawfish/discover/main.nf:24`

**현재 상태**:
```groovy
def sex = "FEMALE"  // 기본값 (모든 샘플에 적용)
def expected_bed = sex == "MALE" ? expected_male_bed : expected_female_bed
```

**WDL 원본**:
```wdl
sex = mosdepth.inferred_sex
```

**제안사항**:
1. MOSDEPTH output에서 inferred_sex 추출
2. samplesheet meta에 sex 정보 활용 (이미 존재: `meta.sex`)
3. `meta.sex == 1` → MALE, `meta.sex == 2` → FEMALE

**구현 아이디어**:
```groovy
// Option 1: meta.sex 사용 (권장)
def sex = meta.sex == 1 ? "MALE" : "FEMALE"

// Option 2: MOSDEPTH output 사용 (향후 구현)
// MOSDEPTH에 inferred_sex output 추가 필요
```

**참고**:
- TODO 주석 이미 존재 (line 23)
- 현재는 "FEMALE" 기본값으로 작동하므로 긴급하지 않음

---

### 4. MultiQC에 SAWFISH Output 연결

**우선순위**: 낮음
**복잡도**: 높음
**상태**: 📝 계획 단계

**위치**: `workflows/singleton.nf`

**현재 상태**: SAWFISH_CALL output이 MultiQC에 연결되지 않음

**SAWFISH_CALL Outputs** (MultiQC 추가 가능):
- `supporting_reads.json.gz` - JSON 형식, custom plot 가능
- `copynum.summary.json` - QC metric
- `maf.bw`, `depth.bw`, `gc_bias_corrected_depth_bw` - BigWig files
- `copynum.bedgraph` - BedGraph format

**제안사항**:
1. Phase 2: MultiQC custom plot 개발
2. SV calling 관련 QC metric 시각화
3. Supporting reads 분석 plot

**참고**:
- 긴급하지 않음 (우선순위 낮음)
- 향후 Phase 2에서 고려

---

### 5. BCFTOOLS_STATS에 SV VCF 추가

**위치**: `workflows/singleton.nf:208-218`

**현재 상태**:
```groovy
BCFTOOLS_STATS (
    DEEPVARIANT.out.vcf.map { meta, vcf, tbi -> [meta, vcf, []] },
    ...
)
```

**제안사항**:
```groovy
// SV VCF 통계 (선택적)
if (!params.skip_sawfish) {
    BCFTOOLS_STATS_SV (
        SAWFISH_CALL.out.vcf.map { meta, vcf, tbi -> [meta, vcf, []] },
        channel.value([[:], []]),  // regions
        channel.value([[:], []]),  // targets
        channel.value([[:], []]),  // samples
        channel.value([[:], []]),  // exons
        channel.value([[:], []])   // fasta
    )
    ch_multiqc_files = ch_multiqc_files.mix(BCFTOOLS_STATS_SV.out.stats.map { meta, stats -> stats })
}
```

**참고**:
- SV VCF 통계는 선택적 사항
- 긴급하지 않음

---

## 향후 추가 기능

### ~~5. Mitorsaw (Mitochondrial DNA Analysis)~~ ✅ 완료 (2026-03-05)

**완료 날짜**: 2026-03-05

**구현 완료**:
- ✅ `modules/local/mitorsaw/haplotype/main.nf` 생성
- ✅ Singleton workflow 통합 (PARAPHASE 이후)
- ✅ MultiQC output 추가

**참고**: [CODE_LOG.md](CODE_LOG.md)

---

### ~~6. Tertiary Analysis (Variant Filtering & Annotation)~~ ✅ 완료 (2026-03-06)

**완료 날짜**: 2026-03-06

**구현 완료**:
- ✅ 리소스 파일 준비 (sv_pop_vcfs 디렉토리)
- ✅ `modules/local/slivar/filter/main.nf` 생성
- ✅ `modules/local/svpack/filter/main.nf` 생성
- ✅ 파라미터 추가 (nextflow_schema.json)

**참고**: [CODE_LOG.md](CODE_LOG.md) - "2026-03-06: Fail Reads & SVpack Fixes"

---

### ~~7. Fail Reads 처리~~ ✅ 완료 (2026-03-06)

**완료 날짜**: 2026-03-06

**구현 완료**:
- ✅ `modules/local/pbmm2/bait_fail_reads/main.nf` 생성
- ✅ `modules/local/pbmm2/align_captured_fail_reads/main.nf` 생성
- ✅ `modules/local/samtools/subset_bam/main.nf` 생성
- ✅ `modules/local/samtools/merge/main.nf` 생성
- ✅ 파라미터 추가 (fail_reads_bam, fail_reads_bed, fail_reads_bait_fasta)
- ✅ TRGT input 업데이트 (fail reads 병합)

**참고**: [CODE_LOG.md](CODE_LOG.md) - "2026-03-06: Fail Reads & SVpack Fixes"

---

## Family Workflow 관련 작업

### 8. Family Joint Calling 실제 구현 ⏳

**우선순위**: 높음
**복잡도**: 높음
**상태**: 📝 계획 단계

**위치**: `workflows/family.nf`

**현재 상태**:
- GLNEXUS, SAWFISH_JOINT_CALL, BCFTOOLS_SPLIT_VCF 모듈 생성 완료
- FAMILY workflow 기본 구조 구현 완료
- 하지만 실제로는 single-sample VCF를 사용하여 HIPHASE 실행 (joint VCF 미사용)

**필요한 작업**:
1. Family 단위 gVCF/BAM/discover_tar 수집 로직 구현
2. GLNEXUS 실행 (multi-sample families만)
3. SAWFISH_JOINT_CALL 실행 (multi-sample families만)
4. BCFTOOLS_SPLIT_VCF로 per-sample 분리
5. HIPHASE에 split된 joint VCF 전달

**구현 아이디어**:
```groovy
// Family 단위 수집 (gvcf)
ch_family_gvcfs = DEEPVARIANT.out.gvcf
    .map { meta, gvcf, tbi -> [meta.family_id ?: 'singleton_' + meta.id, [meta, gvcf, tbi]] }
    .groupTuple()

// Multi-sample만 필터링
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

**참고**: [RESEARCH_family.md](RESEARCH_family.md)

---

### 9. BCFTOOLS_MERGE 추가 (Family) ⏳

**우선순위**: 중간
**복잡도**: 낮음
**상태**: 📝 계획 단계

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

---

### 10. Family Workflow 실제 데이터 테스트 ⏳

**우선순위**: 높음
**복잡도**: 중간
**상태**: 📝 계획 단계

**테스트 데이터**: `samplesheet_real_trio.csv`

**샘플 구성**:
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

**실행 명령어**:
```bash
nextflow run main.nf \
    --workflow family \
    --input samplesheet_real_trio.csv \
    --outdir results/family_test \
    -profile amdtb,docker
```

---

## 사용 가이드

### TODO 반영 요청 방법

```
사용자: "todo 반영해줘"
```

위 메시지를 입력하면 Claude는:
1. `docs/TODO.md` 읽기
2. 완료되지 않은 항목 중 가장 높은 우선순위 작업 선택
3. 해당 작업 수행
4. 상태 업데이트 (⏳ → ✅)
5. CODE_LOG.md에 기록

### 상태 표시

| 이모지 | 상태 | 의미 |
|--------|------|------|
| ⏳ | 대기 중 | 작업 대기 중 |
| 🔄 | 진행 중 | 현재 작업 중 |
| ✅ | 완료 | 작업 완료 |
| 📝 | 계획 단계 | 구현 계획 수립 |
| ⚠️ | 주의 | 주의 필요 |
| ❌ | 취소 | 취소됨 |

### 우선순위 표시

| 우선순위 | 의미 |
|----------|------|
| 높음 | 긴급, 조기 수정 필요 |
| 중간 | 일반 개선 사항 |
| 낮음 | 향후 고려 사항 |

---

## 문서 관리 규칙

이 문서는 다음 규칙을 따릅니다:

1. **네이밍**: `TODO.md` (핵심 문서)
2. **헤더**: 표준 헤더 형식 준수 (`docs/DOCUMENTATION_STRUCTURE.md` 참조)
3. **이모지**: 목차 사용 가이드 준수
4. **링크**: 관련 문서와 상호 링크
5. **버전**: 주요 변경 시 버전 업데이트

---

**작성자**: Claude Sonnet
**최종 수정**: 2026-03-04
**버전**: 1.0.0
