# Boolean Parameters Guide

**Purpose**: nf-core 파이프라인에서 Boolean 파라미터 표준 사용법

---

## nf-core Boolean 파라미터 표준

### 기본 원칙

> **중요**: nf-core 파이프라인에서 Boolean 파라미터는 `true` 또는 `false` 값을 직접 사용하지 않습니다.

### 동작 원리

Nextflow CLI 파라미터 해석 순서:
```
Command line → Nextflow parsing → Type assignment → nf-schema validation
                                    ↓
                         "true" (string)으로 인식
                                    ↓
                         ERROR: Expected boolean, got string
```

---

## ✅ 올바른 사용법 (nf-core 표준)

### 1. 파라미터만 지정 (true로 설정)

```bash
# Skip을 true로 설정
--skip_process

# 다중 skip
--skip_pbstarphase \
--skip_methbat \
--skip_pharmcat
```

### 2. --no- prefix 사용 (false로 설정)

```bash
# Skip을 false로 설정 (module 활성화)
--no-skip_process

# 다중 활성화
--no-skip_pbstarphase \
--no-skip_methbat \
--no-skip_pharmcat
```

### 3. 파라미터 제거 (schema default 값 사용)

```bash
# 파라미터를 아예 지정하지 않음
# Schema의 default 값이 사용됨

# 예시 (default: false인 경우)
nextflow run . \
  --input samplesheet.csv \
  --genome GRCh38
# 결과: skip_pbstarphase = false (module 실행됨)
```

---

## ❌ 잘못된 사용법

### 1. true/false 값을 직접 지정

```bash
# ❌ 에러 발생
--skip_process true     # string "true"로 인식됨
--skip_process false    # string "false"로 인식됨

# 에러 메시지:
ERROR ~ Validation of pipeline parameters failed!
* --skip_pharmcat (true): Value is [string] but should be [boolean]
* --skip_pbstarphase (true): Value is [string] but should be [boolean]
```

### 2. 따옴표로 감싸기

```bash
# ❌ 에러 발생
--skip_process 'true'
--skip_process "false"
```

---

## Schema 정의와 동작

### Schema 예시 (nextflow_schema.json)

```json
{
  "skip_pbstarphase": {
    "type": "boolean",
    "default": false,
    "description": "Skip PBSTARPHASE analysis.",
    "help_text": "Default: false (module is enabled by default). Use --skip_pbstarphase to disable."
  }
}
```

### 동작 표

| Command | Result | Type | Module Status |
|---------|--------|------|---------------|
| `--skip_process` | `true` | boolean ✅ | Disabled |
| `--no-skip_process` | `false` | boolean ✅ | Enabled |
| (omit) | `false` (default) | boolean ✅ | **Enabled (default)** |
| `--skip_process true` | `"true"` | string ❌ | **Validation error** |
| `--skip_process false` | `"false"` | string ❌ | **Validation error** |

---

## 실제 사용 예시

### Example 1: Optional modules disable (skip)

```bash
# PBSTARPHASE, METHBAT, PHARMCAT 비활성화
nextflow run nf-core/hifihumanwgs \
  -profile docker \
  --input samplesheet.csv \
  --genome GRCh38 \
  --skip_pbstarphase \
  --skip_methbat \
  --skip_pharmcat \
  --outdir results
```

### Example 2: Optional modules enable (default)

```bash
# PBSTARPHASE, METHBAT, PHARMCAT 활성화 (default)
nextflow run nf-core/hifihumanwgs \
  -profile docker \
  --input samplesheet.csv \
  --genome GRCh38 \
  --outdir results
# No --skip_* flags needed, modules run by default
```

### Example 3: Selective disable

```bash
# PBSTARPHASE, METHBAT만 disable, PHARMCAT는 실행
nextflow run nf-core/hifihumanwgs \
  -profile docker \
  --input samplesheet.csv \
  --genome GRCh38 \
  --skip_pbstarphase \
  --skip_methbat \
  --outdir results
```

---

## Default 값 변경 영향

### Case 1: default: true (기본적으로 skip)

```json
{
  "skip_process": {
    "type": "boolean",
    "default": true  // 기본적으로 비활성화
  }
}
```

**동작**:
```bash
# 플래그 없음 → 모듈 skip 됨 (기본 동작)
nextflow run . --input samplesheet.csv
# 결과: PROCESS skip 됨

# 모듈 실행하려면 명시적으로
nextflow run . --input samplesheet.csv --no-skip_process
# 결과: PROCESS 실행됨
```

### Case 2: default: false (기본적으로 실행)

```json
{
  "skip_process": {
    "type": "boolean",
    "default": false  // 기본적으로 활성화
  }
}
```

**동작**:
```bash
# 플래그 없음 → 모듈 실행됨 (기본 동작)
nextflow run . --input samplesheet.csv
# 결과: PROCESS 실행됨

# 모듈 skip 하려면 명시적으로
nextflow run . --input samplesheet.csv --skip_process
# 결과: PROCESS skip 됨
```

---

## 왜 이 문법을 사용하는가?

### 1. nf-schema plugin 처리 방식

nf-schema는 다음과 같이 Boolean을 처리합니다:
- `--param`만 지정 → true
- `--no-param` → false
- 아무것도 지정 안 함 → schema default 값
- `--param value` 형식 → value를 string으로 인식 (에러!)

### 2. Nextflow 파라미터 파싱

Nextflow CLI에서 `--param value` 형식은 항상 value를 string으로 해석합니다:
```bash
--param value     # value가 string "value"로 해석됨
--param true      # string "true"로 해석됨 (not boolean!)
```

### 3. Type safety

Boolean 타입 안전성 보장:
```bash
# ✅ 타입 안전
--skip_process    # boolean true
--no-skip_process # boolean false

# ❌ 타입 불안전
--skip_process true     # string "true"
--skip_process false    # string "false"
```

---

## 문서화 예시

### README.md 예시

```markdown
### Optional Analysis Modules

The following optional downstream analysis modules are **enabled by default**:

- **PBSTARPHASE**: Star-based phasing (requires SV VCF)
- **METHBAT**: Methylation analysis (requires methylation pileup BEDs)
- **PHARMCAT**: Pharmacogenomics analysis (requires PharmCAT positions VCF)

> [!NOTE]
> These modules run by default. Use the `--skip_*` flags to disable them.

#### Usage

> [!WARNING]
> **Important**: Boolean parameters follow nf-core standard syntax. Do NOT use `true`/`false` values.

**To disable optional modules (use skip flags):**
```bash
nextflow run nf-core/hifihumanwgs \
   -profile docker \
   --input samplesheet.csv \
   --skip_pbstarphase \
   --skip_methbat \
   --skip_pharmcat \
   --outdir results
```

**To enable modules (default behavior, flags can be omitted):**
```bash
nextflow run nf-core/hifihumanwgs \
   -profile docker \
   --input samplesheet.csv \
   --outdir results
```

**❌ Incorrect usage (will cause errors):**
```bash
# DO NOT use true/false values
--skip_pbstarphase true   # ERROR: Value is [string] but should be [boolean]
--skip_pharmcat false     # ERROR: Value is [string] but should be [boolean]
```
```

---

## 향후 개선 사항

### Schema에 enum 추가 (장기 권장)

현재 제한 사항:
- `--skip_process true` 형식이 지원되지 않음

제안된 해결책:
```json
{
  "skip_process": {
    "type": "boolean",
    "default": false,
    "enum": [true, false]  // 명시적 enum 추가
  }
}
```

**장점**:
- `--skip_process true` 허용
- `--skip_process` 허용
- `--no-skip_process` 허용
- nf-core 표준 완전 준수

**참고**: 이 기능은 향후 nf-core/nf-schema 버전에서 지원될 수 있습니다.

---

## 참고 자료

- nf-core documentation: https://nf-co.re/docs
- nf-schema plugin: https://github.com/nf-core/nf-schema
- Schema validation: https://nf-co.re/docs/contributing/schemas

---

**작성일**: 2026-02-26
**버전**: 1.0
