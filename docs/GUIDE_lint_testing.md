# Lint vs Test Profile Comparison

**Purpose**: nf-core 파이프라인 검증 방법 선택 가이드

---

## 개요

nf-core 파이프라인을 개발할 때 두 가지 주요 검증 방법이 있습니다:
1. **nf-core lint**: 코드 품질 검증
2. **Test profile**: 기능 검증

---

## 비교표

| 항목 | Lint | Test Profile |
|------|------|--------------|
| **목적** | 코드 품질 검증 | 기능 검증 |
| **검증 내용** | - Schema 형식<br>- 문서 completeness<br>- 코드 스타일<br>- Container 이미지 | - 실제 프로세스 실행<br>- 입력/출력 검증<br>- Workflow 연결<br>- 전체 파이프라인 동작 |
| **실제 실행** | ❌ 안 함 | ✅ 함 |
| **소요 시간** | 1-2분 | 5-10분 |
| **신뢰도** | ⭐⭐⭐ | ⭐⭐⭐⭐⭐ |
| **검출 가능한 에러** | - Schema syntax error<br>- 누락된 문서<br>- 잘못된 설정 | - Channel 연결 오류<br>- 실행 시 에러<br>- 입력/출력 불일치<br>- Resource 부족 |
| **권장 시점** | - 코드 작성 후<br>- 커밋 전<br>- PR 전 | - 주요 기능 구현 후<br>- 배포 전<br>- 실제 데이터 사용 전 |
| **실행 명령어** | `nf-core pipelines lint` | `nextflow run . -profile test,docker` |

---

## nf-core Lint

### 사용법

```bash
# 기본 실행
nf-core pipelines lint

# 오프라인 모드 (GitHub API 미사용)
NXF_OFFLINE=true nf-core pipelines lint

# 결과 저장
nf-core pipelines lint 2>&1 | tee lint_output.txt
```

### 장점

- ✅ 빠른 검증 (1-2분)
- ✅ 코드 스타일 일관성 보장
- ✅ 누락된 문서 자동 검출
- ✅ nf-core 표준 준수 확인

### 단점

- ❌ 실제 실행하지 않음 (코드 정적 분석만)
- ❌ Runtime 에러 검출 불가
- ❌ Channel 연결 오류 검출 불가
- ❌ 기능적 버그 검출 불가

### 검출 에러 유형

```
ERROR: Schema validation failed
  - Missing required parameter: 'input'
  - Invalid type for parameter 'genome'

WARNING: Missing documentation
  - No description for parameter 'trgt_catalog'

WARNING: Unused configuration
  - Unknown parameter in nextflow.config
```

### 제한 사항

**nf-core tools 버전 문제**:
```bash
# 버전 3.5.2에서 발생하는 문제
CalledProcessError: Command '['nextflow', 'config', '-flat', '.']' returned non-zero exit status 1

# 원인: Brotli decoding error, Python library conflict

# 대안
nextflow config -flat .  # Nextflow 자체 config 검증
```

---

## Test Profile

### 사용법

```bash
# 기본 실행
nextflow run . -profile test,docker

# 결과 지정
nextflow run . -profile test,docker --outdir results/test

# 건너뛸 프로세스 지정
nextflow run . -profile test,docker --skip_process
```

### 장점

- ✅ 실제 실행으로 기능 검증
- ✅ Runtime 에러 검출
- ✅ Channel 연결 확인
- ✅ 입력/출력 검증
- ✅ 가장 높은 신뢰도

### 단점

- ⏱️ 상대적으로 느림 (5-10분)
- 💾 디스크 공간 사용
- 🐳 Docker/Singularity 필요

### 검출 에러 유형

```
ERROR ~ Unexpected error
  - Path value cannot be null
  - Input tuple does not match tuple declaration
  - Process 'DEEPVARIANT' has been already used

ERROR ~ Execution failed
  - Container image not found
  - Out of memory
  - File not found
```

---

## 권장 사용법

### 개발 단계별 검증 전략

#### 1. 코드 작성 후

```bash
# 간단한 config 검증
nextflow config -flat .
```

**목적**: Config 파일 syntax 확인

---

#### 2. 기능 구현 후

```bash
# Stub-run test (빠른 검사)
nextflow run . -profile test,docker -stub-run
```

**목적**: Workflow 구조 검증 (10-30초)
- 프로세스 실행 안 함
- Channel 연결 검증
- 입력/출력 타입 확인

**제한사항**:
- Process가 실행되지 않으므로 workflow output `.out` 프로퍼티가 존재하지 않을 수 있음
- Null-safe operator 사용 필요: `?:`, `channel.empty()`

---

#### 3. 주요 마일스톤 후

```bash
# Full test profile 실행
nextflow run . -profile test,docker
```

**목적**: 전체 기능 검증 (5-10분)
- 모든 프로세스 실제 실행
- 입력/출력 파일 생성 확인
- 에러 조기 발견

---

#### 4. 배포 전 (Lint 실행)

```bash
# nf-core lint (도구가 정상 작동할 때)
NXF_OFFLINE=true nf-core pipelines lint
```

**목적**: nf-core 표준 준수 확인
- PR 제출 전 필수
- 릴리즈 전 필수

---

## 문제 해결 가이드

### Lint가 실패할 때

#### 문제 1: nf-core tools 버전 문제

**에러**:
```
CalledProcessError: Command '['nextflow', 'config', '-flat', '.']' returned non-zero exit status 1
```

**해결**:
```bash
# 대안: Test profile 사용
nextflow run . -profile test,docker

# 또는: Nextflow config 검증
nextflow config -flat .
```

---

#### 문제 2: Schema validation error

**에러**:
```
ERROR: Schema validation failed
```

**해결**:
```bash
# Schema 수동 검증
cat nextflow_schema.json | jq .

# 또는
nextflow schema validate
```

---

### Test Profile이 실패할 때

#### 문제 1: Process 실행 실패

**에러**:
```
ERROR ~ Execution failed
Process 'PROCESS_NAME' terminated with error
```

**해결**:
```bash
# Work 디렉토리에서 에러 로그 확인
find work/ -name ".command.err" -exec tail -50 {} \;

# 실행된 스크립트 확인
find work/ -name ".command.sh" -exec cat {} \;
```

---

#### 문제 2: Container image not found

**에러**:
```
ERROR: Unable to find image 'quay.io/tool:version'
```

**해결**:
```bash
# 이미지 존재 확인
docker pull quay.io/tool:version

# 또는 registry prefix 변경
docker.io/tool:version
```

---

## 권장 조합

### 개발 시

```bash
# 1. Config 검증
nextflow config -flat .

# 2. Stub-run test
nextflow run . -profile test,docker -stub-run

# 3. Full test (stub-run 성공 후)
nextflow run . -profile test,docker
```

### 배포 시

```bash
# 1. Test profile (가장 중요!)
nextflow run . -profile test,docker

# 2. nf-core lint (선택사항 - 도구 정상 시)
NXF_OFFLINE=true nf-core pipelines lint
```

---

## 핵심 교훈

### 1. Test Profile이 가장 신뢰 가능

> **"Lint is nice, test is essential"**

- Lint 실패 → 무시해도 될 때 있음 (도구 문제 등)
- Test 실패 → **반드시 해결해야 함** (실제 기능 문제)

---

### 2. Stub-run 제한 사항 이해

- Process 실행 안 됨 → workflow output 검증 불완전
- `.out` 프로퍼티 존재하지 않을 수 있음
- `?:`, `channel.empty()` 사용 필요
- Test profile이 더 신뢰 가능하고 빠름 (5-10분)

---

### 3. Lint vs Test 선택 기준

| 상황 | 권장 방법 |
|------|----------|
| 코드 스타일 확인 | Lint |
| Schema 형식 확인 | Lint |
| 문서 completeness 확인 | Lint |
| **기능 검증** | **Test** ✅ |
| **에러 발견** | **Test** ✅ |
| **배포 전 최종 검증** | **Test** ✅ |
| PR 전 nf-core 표준 확인 | Lint (도구 정상 시) |

---

## 요약

### 검증 순서 (권장)

```
1. Config 검증 (1분)
   ↓ 통과
2. Stub-run test (30초)
   ↓ 통과
3. Test profile (5-10분) ⭐ 가장 중요
   ↓ 통과
4. nf-core lint (선택사항)
```

### 신뢰도 순서

1. **Test profile** ⭐⭐⭐⭐⭐ (가장 신뢰 가능)
2. **nf-core lint** ⭐⭐⭐ (도구 문제 시 불가)
3. **Stub-run** ⭐⭐ (구조 검증만 가능)
4. **Config 검증** ⭐ (기본 syntax만 확인)

---

## 참고 자료

- nf-core lint documentation: https://nf-co.re/docs/contributing/lint
- nf-core test profiles: https://nf-co.re/docs/contributing/tests
- nf-core troubleshooting: https://nf-co.re/docs/usage/troubleshooting

---

**작성일**: 2026-02-26
**버전**: 1.0
