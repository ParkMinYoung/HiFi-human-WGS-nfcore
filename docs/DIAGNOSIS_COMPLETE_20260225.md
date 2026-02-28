# 작업 완료 보고서

날짜: 2026-02-25 21:30
Pipeline: nf-core/hifihumanwgs

---

## ✅ 작업 1: Cache Lock 제거

**상태**: 완료

**작업 내용**:
- `.nextflow/cache/*/db/LOCK` 파일 2개 제거
- Lock 파일 크기: 0 bytes (빈 파일)
- 생성일: 2026-02-25 19:42, 19:46

**명령어**:
```bash
rm -f .nextflow/cache/*/db/LOCK
```

**결과**: ✅ 성공
- 이제 `-resume` 사용 시 문제 없음

---

## ✅ 작업 2: nf-core Lint 검증

**상태**: 완료

**명령어**:
```bash
NXF_OFFLINE=true nf-core pipelines lint
```

**결과 요약**:
- ✅ **247 Tests Passed**
- ❌ **13 Tests Failed**
- ⚠️ **44 Test Warnings**

### Failed Tests (13개)

#### 1. Schema Parameters (7개)
nextflow_schema.json에 누락된 파라미터:
- `base_dir`
- `slivar_common_biallelic`
- `sv_population_vcf`
- `gff`
- `clinvar_lookup`
- `lof_lookup`
- `phrank_lookup`

**해결 방법**: nextflow_schema.json에 파라미터 정의 추가

#### 2. Merge Markers (3개)
테스트 데이터에 git conflict markers 존재:
- `results_real_test/pbmm2/KPP-BLD-240082.aligned.bam`
- Markers: `>>>>>>>`, `<<<<<<<`

**해결 방법**: 테스트 데이터 재생성 또는 제거

#### 3. Modules Config (3개)
conf/modules.config에 정의되었지만 프로세스가 존재하지 않음:
- `PBSTARPHASE`
- `METHBAT`
- `PHARMCAT`

**해결 방법**: conf/modules.config에서 해당 설정 제거

### Warnings (44개)

대부분 TODO 문자열:
- README.md TODO: 16개
- nextflow.config TODO: 4개
- usage.md, output.md TODO: 2개
- 기타 문서 TODO: 22개

**해결 방법**: 문서 작성 (선택사항)

---

## ✅ 작업 3: 테스트 데이터 정리

**상태**: 완료

**작업 내용**:
```bash
mkdir -p results/archive
mv results/strategy_a_* results/stub_test results/singleton_v* results/archive/
```

**이동된 디렉토리** (7개):
- `strategy_a_clean`
- `strategy_a_final`
- `strategy_a_success`
- `strategy_a_test`
- `stub_test`
- `singleton_v5`
- `singleton_v6`

**결과**: ✅ 성공
- results/ 디렉토리 정리 완료
- archive/ 하위에 보관

---

## 현재 results/ 디렉토리 상태

```
results/
├── archive/           # 오래된 테스트 결과 (7개)
├── docker_test/       # Docker 테스트
├── final_v4/          # 최종 결과 v4
├── process_max_test/  # process_max 테스트
├── singleton_final/   # Singleton 최종
├── singularity_bind_test/  # Singularity 테스트
└── test_pbmm2_*       # PBMM2 테스트 (2개)
```

---

## 권장 후속 작업

### 1. Schema Issues 해결 (필수)

**nextflow_schema.json에 누락된 파라미터 추가**:

```bash
# nextflow_schema.json에 추가
{
  "base_dir": {
    "type": "string",
    "description": "Base directory for the pipeline",
    "hidden": true
  },
  "slivar_common_biallelic": {
    "type": "string",
    "description": "Common biallelic sites for Slivar",
    "format": "file-path"
  },
  "sv_population_vcf": {
    "type": "string",
    "description": "Population VCF for SV annotation",
    "format": "file-path"
  },
  "gff": {
    "type": "string",
    "description": "GFF3 annotation file",
    "format": "file-path"
  },
  "clinvar_lookup": {
    "type": "string",
    "description": "ClinVar lookup file",
    "format": "file-path"
  },
  "lof_lookup": {
    "type": "string",
    "description": "Loss-of-function lookup file",
    "format": "file-path"
  },
  "phrank_lookup": {
    "type": "string",
    "description": "Phrank lookup file",
    "format": "file-path"
  }
}
```

### 2. Modules Config 수정 (필수)

**conf/modules.config에서 사용하지 않는 프로세스 설정 제거**:

```groovy
// 제거 (프로세스가 존재하지 않음)
withName: 'PBSTARPHASE' { ... }
withName: 'METHBAT' { ... }
withName: 'PHARMCAT' { ... }
```

### 3. Git Conflict Markers 제거 (선택)

```bash
# 문제 있는 테스트 데이터 제거
rm -f results_real_test/pbmm2/KPP-BLD-240082.aligned.bam
rm -f results_real_test/pbmm2/KPP-BLD-240082.aligned.bam.bai
```

### 4. 문서 TODO 해결 (선택)

- README.md 작성
- usage.md 작성
- output.md 작성

---

## 최종 상태

### ✅ 완료된 작업
1. Cache lock 제거
2. nf-core lint 실행 및 로그 저장
3. 테스트 데이터 정리

### ⏳ 대기 중인 작업
- Schema 파라미터 추가 (lint 실패 해결)
- Modules config 수정 (lint 실패 해결)
- TODO 문서 작성 (lint 경고 해결)

### 🎯 다음 실행 명령어

```bash
# Lint 수정 후 재검증
nf-core pipelines lint

# 파이프라인 실행 (cache 사용)
nextflow run . \
  -profile amdtb,docker \
  --input tests/data/samplesheet_singleton_test.csv \
  --genome GRCh38 \
  --ref_fasta /path/to/GRCh38.fa \
  --ref_fasta_index /path/to/GRCh38.fa.fai \
  --ref_dict /path/to/GRCh38.dict \
  --trgt_catalog /path/to/trgt.bed.gz \
  --outdir results/test_clean \
  -resume
```

---

**작성자**: Claude (Nextflow Diagnostics)
**승인자**: Minyoung Park
**상태**: 작업 1, 2, 3 완료 ✅
