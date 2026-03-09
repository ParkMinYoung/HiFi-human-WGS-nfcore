# 코드 수정 표준 절차 (SOP)

**목적**: Pipeline 재실행 방지, 시간 낭비 최소화

---

## ✅ 새로운 Process 추가 시 절차

### Step 1: Module 작성 (Workflow 수정 없이)

```bash
# 1. Module만 작성
modules/local/newprocess/main.nf

# 2. Schema 파라미터 추가
nextflow_schema.json 수정
```

### Step 2: Workflow에 추가 (Downstream 우선)

```groovy
// ✅ 좋은 예: Downstream에 추가
workflow HIFIHUMANWGS {
    // Core modules (변경 없음)
    PBMM2_ALIGN (...)
    DEEPVARIANT (...)
    HIPHASE (...)

    // New module (downstream)
    if (!params.skip_newprocess) {
        NEWPROCESS (
            HIPHASE.out.bam,    // 기존 output만 사용
            HIPHASE.out.vcn,
        )
    }
}
```

### Step 3: 테스트

```bash
# 1. Test profile로 빠른 테스트
nextflow run . -profile test,docker \\
    --input tests/data/samplesheet.csv \\
    --genome GRCh38

# 2. -resume으로 실제 데이터 테스트 (중요!)
nextflow run . -profile amdtb,docker \\
    --input samplesheet.csv \\
    --genome GRCh38 \\
    -resume
```

### Step 4: Lint (어느 정도 완성 후)

```bash
# 코드가 어느 정도 안정화된 후 lint 실행
nextflow lint .
```

---

## ❌ 피해야 할 실수

### 실수 1: -resume 누락

```bash
# ❌ 나쁨
nextflow run . -profile amdtb,docker --input samplesheet.csv

# ✅ 좋음
nextflow run . -profile amdtb,docker --input samplesheet.csv -resume
```

### 실수 2: Upstream input 추가

```groovy
// ❌ Upstream을 변경하면 HIPHASE도 다시 실행!
PBSTARPHASE (
    HIPHASE.out.bam,
    ch_sv_vcn,        // 새로운 input
)
```

### 실수 3: 기존 process 수정

```groovy
// ❌ HIPHASE output을 변경하면 모든 downstream이 다시 실행
// HIPHASE.out.vcn → HIPHASE.out.new_vcn
```

---

## 🔧 Troubleshooting

### 문제: Cache miss로 다시 실행

**확인:**
```bash
# Work directory 확인
ls -la work/*/   # timestamp 확인

# Nextflow log 확인
grep "Cached process" .nextflow.log
```

**해결:**
1. Schema에 기본값 추가
2. -resume 사용
3. 불필요한 input 제거

### 문제: Lock file 에러

**확인:**
```bash
lsof .nextflow/cache/*/db/LOCK
```

**해결:**
```bash
rm -f .nextflow/cache/*/db/LOCK
```

### 문제: Tuple 경고

**확인:**
```
WARN: Input `tuple` must define at least two elements
```

**해결:**
```groovy
// ❌ 틀림
tuple val(meta), path(single_file)

// ✅ 맞음
tuple val(meta), path(bam), path(bai)
```

---

## 📊 영향 분석 체크리스트

코드 수정 전 반드시 확인:

- [ ] **이 수정이 어떤 process에 영향을 주는가?**
  - [ ] Downstream만 영향? → ✅ 안전
  - [ ] Upstream도 영향? → ⚠️ 위험
  - [ ] Core modules 영향? → ❌ 매우 위험

- [ ] **-resume을 사용할 것인가?**
  - [ ] 예: Schema에 기본값 있는지 확인
  - [ ] 아니오: 전체 재실행 시간 고려

- [ ] **Lint 통과 여부**
  - [ ] `nextflow lint .` 실행
  - [ ] 에러 해결 후 다시 진행

- [ ] **테스트 순서**
  - [ ] 1. Test profile (빠른 테스트)
  - [ ] 2. -resume으로 실제 데이터
  - [ ] 3. 어느 정도 완성 후 Lint

---

## 🎯 Best Practice

### 1. 점진적 추가

```
Week 1: Core modules 완료 (HIPHASE까지)
Week 2: Optional module 1개 추가 → Test → Resume
Week 3: Optional module 1개 추가 → Test → Resume
Week 4: 전체 안정화 후 Lint
```

### 2. 테스트 우선 순서

```
1. Test profile: 빠른 문법 검증 (minutes)
2. Resume: 실제 데이터 테스트 (hours, 완료된 process 재사용)
3. Lint: 전체 코드 검증 (완성 후, 단일 실행)
```

### 3. Stub-run 사용 지양

```
❌ Stub-run 문제점:
- 실제 도구 실행 검증 불가
- Container pull 에러 미발견
- Runtime 에러 미발견

✅ Test profile 사용:
- 빠른 문법 검증
- 실제 process 실행 흐름 확인
```

### 2. Branch 전략

```bash
# Main branch: 안정된 버전
git checkout main

# Feature branch: 개발용
git checkout -b feature/pbstarphase

# 완료 후 PR 생성
git pull-request feature/pbstarphase → main
```

### 3. Rollback 준비

```bash
# 문제 발생 시 즉시 rollback
git checkout main
nextflow run . -profile amdtb,docker -resume
```

---

**작성일**: 2026-02-28
**버전**: 1.0.0
**작성자**: Claude Sonnet
