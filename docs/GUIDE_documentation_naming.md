# 문서 네이밍 규칙 가이드

**작성일**: 2026-03-04
**버전**: 1.0.0
**대상**: nf-core/hifihumanwgs 문서 작성자

---

## 개요

이 문서는 nf-core/hifihumanwgs 프로젝트에서 문서 파일명을 어떻게 명명해야 하는지에 대한 표준 규칙을 정의합니다. 일관된 네이밍은 재사용성과 패턴 인식을 높이는 데 중요합니다.

---

## 핵심 원칙

### 1. 재사용성 및 확장성
네이밍 규칙은 다른 nf-core 프로젝트에도 적용 가능해야 하며, 새로운 모듈/기능 추가 시 동일한 패턴으로 확장 가능해야 합니다.

### 2. 직관적 인식
파일명만 보고 문서의 목적과 유형을 즉시 파악할 수 있어야 합니다.

### 3. 일관성 유지
같은 유형의 문서는 동일한 네이밍 패턴을 따라야 합니다.

---

## 네이밍 규칙 표

### 📚 가이드 문서 (GUIDE_*)

| 패턴 | 설명 | 예시 | 사용 시점 |
|------|------|------|-----------|
| `GUIDE_{topic}.md` | 일반 가이드 | `GUIDE_workflow_development.md` | 재사용 가능한 지침서 |
| `GUIDE_{module}_integration.md` | 모듈 통합 가이드 | `GUIDE_sawfish_integration.md` | 특정 모듈 통합 문서 |

**규칙**:
- `{topic}`: 소문자 snake_case (예: workflow_development, boolean_parameters)
- `{module}`: 소문자 모듈명 (예: sawfish, mitorsaw, trgt)

**재사용 패턴**: 새로운 모듈 통합 시 `GUIDE_{module}_integration.md`로 생성

### 📊 모니터링 문서 (MONITORING_*)

| 패턴 | 설명 | 예시 | 사용 시점 |
|------|------|------|-----------|
| `MONITORING_{purpose}.md` | 모니터링 시스템 | `MONITORING_COMPREHENSIVE.md` | 시스템 전체/부분 |

**규칙**:
- `{purpose}`: 소문자 snake_case (예: comprehensive, index, auto_response)
- 대문자로 시작하는 주제어 사용

### 📝 일반 문서 (snake_case)

| 패턴 | 설명 | 예시 | 사용 시점 |
|------|------|------|-----------|
| `{purpose}.md` | 단일 목적 문서 | `CODE_LOG.md` | 프로젝트 전체용 |
| `{topic}_{detail}.md` | 상세 문서 | `PIPELINE_FLOW_DETAIL.md` | 특정 주제 상세 |

**규칙**:
- 소문자 snake_case
- 목적을 명확히 표현

### 🔬 연구/설계 문서 (RESEARCH_*)

| 패턴 | 설명 | 예시 | 사용 시점 |
|------|------|------|-----------|
| `RESEARCH_{workflow}_{topic}.md` | 연구 계획 | `RESEARCH_singleton.md` | workflow 설계 |

**규칙**:
- `{workflow}`: 소문자 workflow명 (예: singleton, family)
- 대문자로 시작하는 주제어 사용

---

## 적용 예시

### 모듈 통합 문서 작성 시

새로운 모듈을 통합할 때 다음과 같이 문서를 생성합니다:

```bash
# Sawfish 통합
docs/GUIDE_sawfish_integration.md

# Mitorsaw 통합 (미래)
docs/GUIDE_mitorsaw_integration.md

# Tertiary analysis 통합 (미래)
docs/GUIDE_tertiary_integration.md
```

**네이밍 장점**:
- 파일명만 보고 "모듈 통합 가이드"임을 인식
- 검색 시 `GUIDE_*integration.md` 패턴으로 모든 모듈 통합 문서 검색 가능
- 다른 프로젝트에서도 동일 패턴으로 확장 가능

### 특정 주제 가이드 작성 시

```bash
# 테스트 관련
docs/GUIDE_testing.md           # 일반 테스트
docs/GUIDE_lint_testing.md      # Lint 테스트
docs/GUIDE_real_data_test.md    # 실제 데이터 테스트

# 파라미터 관련
docs/GUIDE_boolean_parameters.md     # Boolean 파라미터
docs/GUIDE_cache_invalidation.md    # Cache 관리
```

---

## 부정적인 네이밍 예시

### ❌ 피해야 할 패턴

| 비권장 파일명 | 문제점 | 권장 대안 |
|--------------|--------|-----------|
| `SAWFISH_INTEGRATION.md` | GUIDE_ 접두사 누락, 재사용성 낮음 | `GUIDE_sawfish_integration.md` |
| `SawfishIntegration.md` | 대문자 혼합, 패턴 불일치 | `GUIDE_sawfish_integration.md` |
| `sawfish-guide.md` | 하이픈 사용, 일관성 없음 | `GUIDE_sawfish_integration.md` |
| `integration_sawfish.md` | 접미사 사용, 가이드임 불명확 | `GUIDE_sawfish_integration.md` |
| `Sawfish_Integration_Guide.md` | 대문자 과다, 너무 김 | `GUIDE_sawfish_integration.md` |

### ❌ 재사용성이 낮은 네이밍

```bash
# 나쁜 예
sawfish_integration_complete.md     # "complete"는 임시적 상태
sawfish_integration_v2.md           # 버전 번호는 문서 내부 관리
integration-guide-for-sawfish.md  # 너무 김, 불필요한 단어
HowToIntegrateSawfish.md           # 문장형 네이밍
```

---

## 네이밍 결정 트리

```
새 문서 필요
    ↓
가이드 문서인가?
    YES → 모듈별 통합인가?
           ├── YES → GUIDE_{module}_integration.md
           └── NO  → GUIDE_{topic}.md
    NO
    ↓
모니터링인가?
    YES → MONITORING_{purpose}.md
    NO
    ↓
임시 보고서인가?
    YES → archive/reports/ YYYY-MM-DD_{topic}.md
           → archive/completion/ {topic}.md
    NO
    ↓
CODE_LOG.md / PIPELINE_FLOW_DETAIL.md 등 기존 패턴 확인
```

---

## 파일명 변경 템플릿

### 모듈 통합 문서 템플릿

파일명 결정: `GUIDE_{module}_integration.md`

문서 헤더:
```markdown
# {Module Name} Integration Guide

**작성일**: YYYY-MM-DD
**버전**: 1.0.0
**대상**: nf-core/hifihumanwgs 개발자

---

## 개요

이 문서는 {module} 모듈을 nf-core/hifihumanwgs 파이프라인에 통합한 내용을 설명합니다.

---
```

**예시**:
- 파일: `GUIDE_sawfish_integration.md`
- 제목: `Sawfish Integration Guide`

---

## 검색 패턴

### 파일명으로 문서 유형 찾기

```bash
# 모든 가이드 문서 찾기
ls docs/GUIDE_*.md

# 모든 모듈 통합 문서 찾기
ls docs/GUIDE_*_integration.md

# 모든 모니터링 문서 찾기
ls docs/MONITORING_*.md
```

### Grep 패턴

```bash
# 문서에서 참조 찾기
grep -r "GUIDE_sawfish_integration" docs/

# 모든 모듈 통합 문서 찾기
grep -l "integration" docs/GUIDE_*.md
```

---

## 참고 문서

### 관련 문서
- **[DOCUMENTATION_STRUCTURE.md](DOCUMENTATION_STRUCTURE.md)** - 문서 구조 전체 가이드
- **[GUIDES_INDEX.md](GUIDES_INDEX.md)** - 가이드 문서 인덱스

### 네이밍 규칙 변경 이력
- **v1.0.0 (2026-03-04)**: 최초 작성, 모듈별 통합 가이드 규칙 정의

---

**작성자**: Claude Sonnet
**최종 수정**: 2026-03-04
**버전**: 1.0.0
