# Workflow Output 에러 해결 가이드

## 개요
Nextflow DSL2 workflow에서 "Missing workflow output parameter" 에러를 해결하기 위한 체계적인 접근 방법

---

## 🔍 에러 유형

### Type 1: Missing workflow output parameter

**에러 메시지**:
```
Missing workflow output parameter: <parameter_name>
 -- Check script 'workflows/<workflow>.nf' at line: <line>
```

**원인**:
- Nextflow는 **compile 시점**에 모든 workflow output을 검증
- Workflow emit 선언에서 누락된 output이 있음
- 또는 output이 null이 될 수 있는 표현식 사용

---

## ✅ 해결 절차

### Step 1: Workflow emit 선언 확인

**확인사항**:
```groovy
workflow MY_WORKFLOW {
    take:
    input_ch
    main:
    // Process calls
    emit:
    output1 = channel1  // ← 모든 output이 선언되어야 함
    output2 = channel2
}
```

**체크리스트**:
- [ ] 모든 필요한 output이 emit 섹션에 선언되었는가?
- [ ] Output 이름이 참조하는 이름과 정확히 일치하는가?
- [ ] Output이 null이 될 수 있는가?

### Step 2: 변수 초기화 확인

**올바른 초기화**:
```groovy
def output1 = channel.empty()  // ✅ 항상 channel 반환
```

**잘못된 초기화**:
```groovy
def output1 = null  // ❌ emit에서 null이 될 수 있음
```

**초기화 원칙**:
1. 항상 `channel.empty()`로 초기화
2. Process 실행 조건부로 값 할당
3. Emit에서 직접 변수 참조

### Step 3: 중첩 workflow 검증

**문제 상황**:
```groovy
workflow PARENT_WORKFLOW {
    main:
    CHILD_WORKFLOW(input)  // ← child의 모든 output이 필요한가?
    emit:
    parent_out = CHILD_WORKFLOW.out.child_out  // ⚠️ 검증 필요
}
```

**해결**:
- PARENT_WORKFLOW의 emit에서 CHILD의 모든 output을 forward하거나
- 불필요한 output은 `?: channel.empty()`로 처리

### Step 4: Nextflow 캐스 제거

**캐시 문제 증상**:
- 코드를 수정했는데도 여전히 같은 에러 발생
- 이전 성공 실행과 동일한 코드인데 실패

**해결**:
```bash
# 방법 1: 전체 캐시 제거
rm -rf .nextflow/*

# 방법 2: 특정 캐시 제거
rm -f .nextflow/cache/*/db/LOCK
```

---

## 🛠️ 디버깅 기법

### 기법 1: Git diff로 코드 변경 비교

```bash
# 현재 코드와 원본 비교
git diff workflows/hifihumanwgs.nf

# workflow 정의 추가/제거 확인
git diff workflows/hifihumanwgs.nf | grep "^-workflow\|^+workflow"
```

### 기법 2: Success 실행과 실패 실행 비교

```bash
# 성공한 실행 확인
nextflow log | grep "<run_name>"

# 성공한 실행의 파라미터 추출
nextflow log "<run_name>" -f command

# 동일 파라미터로 재실행
# 주의: 코드가 변경되었다면 결과가 다를 수 있음
```

### 기법 3: Workflow 구조 단순화

**문제**:
- 복잡한 workflow 계층 구조
- 여러 개의 중첩 workflow

**해결**:
- 기존 nf-core 템플릿 구조 유지
- 필요시 workflow 분리而不是 중첩

---

## 📋 사례 연구: Missing hiphase_summary 에러

### 상황
- **에러**: `Missing workflow output parameter: hiphase_summary`
- **위치**: Line 266 (FAMILY_WORKFLOW)
- **원인**: 새로 추가된 SINGLETON_WORKFLOW, FAMILY_WORKFLOW 정의

### 진단 과정
1. Emit 선언 확인 → 올바름 ✅
2. 변수 초기화 확인 → `channel.empty()` ✅
3. Git diff 확인 → **새로운 workflow 정의 발견** ⚠️
4. 원본 코드 복원 → **성공** ✅

### 해결
```bash
# 원본 코드 복원
git checkout workflows/hifihumanwgs.nf

# 성공한 실행의 outdir 사용하여 resume
nextflow run . \
  -profile amdtb,docker \
  --workflow singleton \
  --input tests/data/samplesheet_singleton_test.csv \
  ... \
  --outdir workspace/singleton/results_real_20260225_225430 \
  -resume
```

### 교훈
- ✅ Workflow 정의를 추가할 때는 기존 구조와 호환성 확인
- ✅ Nextflow edge 버전은 compile 시점 검증이 엄격함
- ✅ 성공한 실행의 work/outdir는 귀중한 리소스

---

## 🎯 예방 방법

### 1. 점진적 Workflow 개발
```groovy
// Step 1: 기존 workflow에서 직접 구현
workflow HIFIHUMANWGS {
    main:
    // 모든 process를 여기서 직접 호출
    emit:
    output1 = process1.out
}

// Step 2: 검증 후 subworkflow로 분리
workflow SUB_WORKFLOW {
    emit:
    output1 = process1.out
}

workflow HIFIHUMANWGS {
    main:
    SUB_WORKFLOW(input)
    emit:
    output1 = SUB_WORKFLOW.out.output1
}
```

### 2. Emit Safety 패턴
```groovy
// 항상 null-safe fallback 제공
emit:
versions = ch_versions
output1 = output1 ?: channel.empty()  // ✅ Elvis operator
output2 = output2 != null ? output2 : channel.empty()  // ✅ Ternary
```

### 3. Workflow Forwarding 명시화
```groovy
workflow PARENT {
    main:
    CHILD(input)
    emit:
    // 명시적으로 forward
    child_out1 = CHILD.out.out1 ?: channel.empty()
    child_out2 = CHILD.out.out2 ?: channel.empty()
}
```

---

## 📚 관련 문서

- **[REUSE_ERROR_HANDLING_GUIDE.md](REUSE_ERROR_HANDLING_GUIDE.md)**: 일반 에러 처리 3회 규칙
- **[REUSE_NEXTFLOW_LOG_USAGE.md](REUSE_NEXTFLOW_LOG_USAGE.md)**: nextflow log 사용법
- **[docs/PIPELINE_FLOW_DETAIL.md](PIPE_FLOW_DETAIL.md)**: Workflow 상세 흐름

---

**마지막 업데이트**: 2026-02-27
**버전**: 1.0.0
