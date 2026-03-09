# Tuple 경고 Troubleshooting 가이드

**작성일**: 2026-02-27
**버전**: 1.0.0
**대상**: nf-core HiFi Human WGS Pipeline

---

## 개요

Nextflow DSL2에서 tuple input/output을 사용할 때 발생하는 "Input `tuple` must define at least two elements" 경고에 대한 진단 및 해결 방법입니다.

---

## 1. 문제 증상

### 경고 메시지

```
WARN: Input `tuple` must define at least two elements -- Check process `NFCORE_HIFIHUMANWGS:HIFIHUMANWGS:METHBAT`
```

### 특징

- **경고만 발생**: 파이프라인은 계속 실행됨
- **실제 에러 아님**: Process가 정상적으로 실행될 수 있음
- **캐시 문제**: 코드를 수정해도 -resume 시 경고 지속

---

## 2. 원인 분석

### 2.1 Tuple 구조 이해

**정상적인 tuple 형식**:
```groovy
// 단일 요소 tuple
tuple val(meta)

// 두 요소 tuple
tuple val(meta), path(bam)

// 세 요소 tuple
tuple val(meta), path(bam), path(bai)
```

### 2.2 잘못된 tuple 형식

```groovy
// ❌ 잘못됨: list를 tuple로 감쌈
tuple([meta])

// ❌ 잘못됨: list of list
[[id: meta.id]]

// ✅ 올바름: 단일 요소 tuple
tuple(meta)

// ✅ 올바름: map을 통한 tuple 생성
ch.map { meta, bam, bai -> tuple(meta) }
```

### 2.3 METHBAT case 분석

**Process input 정의** (`modules/local/methbat/main.nf`):
```groovy
input:
tuple val(meta)
path methylation_pileup_beds
```

**Workflow에서의 호출** (잘못된 예):
```groovy
// ❌ 문제: tuple([meta])는 list를 tuple로 감싸서 이중 구조가 됨
METHBAT (
    HIPHASE.out.bam.map { meta, bam, bai -> tuple([meta]) },
    METHYLATION_PILEUP.out.bed.map { meta, bed -> bed }
)
```

**올바른 호출**:
```groovy
// ✅ 해결: tuple(meta)로 단일 요소 tuple 생성
METHBAT (
    HIPHASE.out.bam.map { meta, bam, bai -> tuple(meta) },
    METHYLATION_PILEUP.out.bed.map { meta, bed -> bed }
)
```

---

## 3. 진단 방법

### 3.1 단계 1: Module input 정의 확인

```bash
# Process input 구조 확인
grep -A 10 "input:" modules/local/methbat/main.nf
```

**확인할 내용**:
- `tuple val(meta)`: 단일 요소 tuple 기대
- `path methylation_pileup_beds`: path input 기대

### 3.2 단계 2: Workflow 호출 확인

```bash
# Workflow에서의 호출 확인
grep -B 2 -A 5 "METHBAT (" workflows/hifihumanwgs.nf
```

**확인할 내용**:
- Channel map 방식이 올바른지
- Tuple 생성 방식이 올바른지

### 3.3 단계 3: Nextflow 로그 확인

```bash
# 경고 메시지 확인
grep "Input.*tuple.*must define" .nextflow.log

# Process 시작 확인
grep "Starting process.*METHBAT" .nextflow.log
```

### 3.4 단계 4: Work directory 확인

```bash
# Process work directory 확인
find work -name ".command.sh" -exec grep -l "METHBAT" {} \;

# Command 스크립트 확인
cat work/<hash>/.command.sh
```

---

## 4. 해결 방법

### 방법 A: Tuple 형식 수정 (권장)

**문제 코드**:
```groovy
tuple([meta])
```

**해결 코드**:
```groovy
tuple(meta)
```

**적용 예시** (`workflows/hifihumanwgs.nf`):
```diff
  METHBAT (
-     HIPHASE.out.bam.map { meta, bam, bai -> tuple([meta]) },
+     HIPHASE.out.bam.map { meta, bam, bai -> tuple(meta) },
      METHYLATION_PILEUP.out.bed.map { meta, bed -> bed }
  )
```

### 방법 B: Channel 구조 재정의

**대안 1**: Meta만 전달
```groovy
HIPHASE.out.bam.map { meta, bam, bai -> tuple(meta) }
```

**대안 2**: Meta와 path 함께 전달
```groovy
// Module input도 수정 필요:
// input:
// tuple val(meta), path(methylation_pileup_beds)

HIPHASE.out.bam.map { meta, bam, bai -> tuple(meta, bed) }
```

### 방법 C: Cache 무효화 후 재실행

**문제**: 코드를 수정해도 -resume 시 캐시된 스크립트 사용

**해결**:
```bash
# 옵션 1: Work directory 정리
rm -rf work/*

# 옵션 2: 새로운 outdir 사용
TIMESTAMP=$(date +%Y%m%d_%H%M%S)
nextflow run . \
  -profile amdtb,docker \
  --input samplesheet.csv \
  --genome GRCh38 \
  --outdir results_${TIMESTAMP}
```

---

## 5. 사례별 해결 가이드

### Case 1: METHBAT tuple 경고

**증상**:
```
WARN: Input `tuple` must define at least two elements -- Check process METHBAT
```

**원인**: `tuple([meta])` 사용

**해결**:
```groovy
// workflows/hifihumanwgs.nf 수정
METHBAT (
    HIPHASE.out.bam.map { meta, bam, bai -> tuple(meta) },
    METHYLATION_PILEUP.out.bed.map { meta, bed -> bed }
)
```

### Case 2: Multiple 요소 tuple 필요 시

**증상**: Process가 여러 input을 기대하는데 tuple이 하나만 전달됨

**원인**: Input 정의와 호출이 불일치

**해결**:
```groovy
// Module input 정의
input:
tuple val(meta), path(bam), path(bai)
path reference

// Workflow 호출
ch_input = ch_aligned_bam.map { meta, bam, bai -> tuple(meta, bam, bai) }

MODULE (
    ch_input,
    ch_reference
)
```

### Case 3: Channel join 후 tuple 크기 불일치

**증상**: Join 후 tuple 요소 수가 기대와 다름

**해결**:
```groovy
// ❌ 문제: Join 후 map으로 재구성 안 함
ch_joined = ch_a.join(ch_b, by: 0)
MODULE(ch_joined)  // tuple(meta, a, b)가 전달됨

// ✅ 해결: 명시적 map으로 재구성
ch_joined = ch_a.join(ch_b, by: 0)
    .map { meta, a, b -> [meta, a, b] }

MODULE(ch_joined)
```

---

## 6. 예방 방법

### 6.1 Channel 구조 설계 원칙

**원칙 1**: Module input/output 명확히 정의
```groovy
// Module documentation에 input/output 명시
// input: tuple val(meta), path(bam), path(bai)
// output: tuple val(meta), path(result)
```

**원칙 2**: Workflow에서 channel 구조 일치
```groovy
// Input 요소 수와 output 요소 수를 명확히
```

**원칙 3**: 테스트로 검증
```bash
# Stub run으로 channel 구조 검증
nextflow run . -profile test,docker -stub-run
```

### 6.2 nf-core DSL2 가이드 따르기

**Tuple 표준**:
```groovy
// 단일 요소
tuple val(meta)

// 여러 요소
tuple val(meta), path(file1), path(file2)

// Emit (output)
tuple val(meta), path(result), emit: output
```

---

## 7. Troubleshooting Checklist

### 경고 발생 시 확인 목록

- [ ] Module input 정의 확인 (`modules/*/main.nf`)
- [ ] Workflow 호출 방식 확인 (`workflows/*.nf`)
- [ ] Channel map 연산자 확인
- [ ] Tuple 생성 방식 확인 (`tuple()` vs `tuple([])`)
- [ ] -resume으로 실행 중인지 확인 (캐시 가능성)
- [ ] Work directory 정리 후 새 실행 필요성 확인

### 에러 발생 시 확인 목록

- [ ] Process 종료 상태 확인 (`squeue`, `work/<hash>/.command.exit`)
- [ ] 에러 로그 확인 (`work/<hash>/.command.err`)
- [ ] Input 파일 존재 확인
- [ ] Container image 확인
- [ ] Memory/resource 부족 확인

---

## 8. 문서화 템플릿

문제 해결 후 다음 형식으로 문서화:

```markdown
## Issue: [문제 제목]

### 증상
- 경고/에러 메시지
- 발생 시점
- 영향받는 process

### 원인
- 근본 원인
- 관련 코드

### 해결
- 수정 전 코드
- 수정 후 코드
- 수정 파일

### 영향
- 파이프라인 실행 영향
- 재현 가능성

### 예방
- 코드 리뷰 체크리스트
- 테스트 방법
```

---

## 9. 참고 자료

- **Nextflow DSL2**: https://www.nextflow.io/docs/latest/dsl2.html
- **Channel operators**: https://www.nextflow.io/docs/latest/operator.html
- **nf-core DSL2 best practices**: https://nf-co.re/developers/adding_modules

---

**작성자**: Claude Sonnet
**최종 수정**: 2026-02-27
**버전**: 1.0.0
