# Docs Index - 문서 시스템 안내

**작성일**: 2026-03-06
**버전**: 2.0.0
**목적**: AI Agent와 신규 개발자를 위한 문서 탐색 가이드

---

## 🎯 빠른 시작 (30초 요약)

**나는 누구인가요?**
- 🤖 **AI Agent** → [AI용 시작 가이드](#ai-agent-시작-가이드) 읽기
- 👨‍💻 **신규 개발자** → [신규 개발자 시작 가이드](#신규-개발자-시작-가이드) 읽기
- 👨‍🔧 **경험 개발자** → [경험 개발자 빠른 참조](#경험-개발자-빠른-참조) 확인

**어떤 문서가 항상 유지되나요?**
- ✅ `CODE_LOG.md` - 모든 코드 변경 이력
- ✅ `PIPELINE_FLOW_DETAIL.md` - 파이프라인 전체 구조
- ✅ `TODO.md` - 미완료 작업 목록

---

## 📊 문서 구조 맵

```
docs/
├── 📄 [핵심 문서](#핵심-문서-core)           # 영구 보관, 항상 유지
├── 🚀 [빠른 시작](#빠른-시작-quickstart)      # 신규 진입 가이드
├── 📚 [가이드 문서](#가이드-문서-guides)       # 재사용 가능, 범용
├── 📖 [모니터링](#모니터링-monitoring)         # 시스템 모니터링
├── 🔬 [프로젝트 문서](#프로젝트-문서-specific) # 이 프로젝트 특유
├── 🗄️ [archive](#archive-보관소)             # 역사 기록
└── 🛠️ [tools](#tools-지원)                    # 도구/자산
```

---

## 🤖 AI Agent 시작 가이드

### New Session 시 필독 순서

**1단계: 프로젝트 이해 (5분)**
```
📖 START.md
    └→ 전체 프로젝트 개요, 목표, 구조 이해
```

**2단계: 최근 변경 확인 (5분)**
```
📄 CODE_LOG.md (최신 10줄)
    └→ 최근 작업, 변경 파일, 문제 해결 내용
```

**3단계: 문제 해결 참조 (필요시)**
```
📚 GUIDES_INDEX.md
    └→ 문제 유형별 가이드 찾기
```

**4단계: 파이프라인 구조 파악 (10분)**
```
📄 PIPELINE_FLOW_DETAIL.md
    └→ 모듈 순서, 입출력, 채널 흐름 이해
```

### AI가 자주 묻는 질문과 답

| 질문 | 답변 문서 | 키워드 |
|------|----------|--------|
| "최근 무엇을 변경했나?" | CODE_LOG.md | 날짜 검색 |
| "이 모듈은 어디에 있나?" | PIPELINE_FLOW_DETAIL.md | 모듈명 |
| "에러가 발생했는데 해결?" | GUIDES_INDEX.md → 에러 핸들링 | 에러 메시지 |
| "이 코드 패턴이 맞나?" | GUIDE_module_integration.md | 모듈명 |
| "테스트는 어떻게?" | GUIDE_testing.md | 테스트 |

---

## 👨‍💻 신규 개발자 시작 가이드

### 1일 차: 프로젝트 이해

**오전 (2시간)**
1. 📖 [START.md](START.md) - 프로젝트 개요
2. 📄 [PIPELINE_FLOW_DETAIL.md](PIPELINE_FLOW_DETAIL.md) - 구조 파악
3. 📄 [CODE_LOG.md](CODE_LOG.md) - 최근 변경 확인

**오후 (2시간)**
1. 📚 [GUIDE_workflow_development.md](GUIDE_workflow_development.md) - 개발 SOP
2. 📚 [GUIDE_module_integration.md](GUIDE_module_integration.md) - 모듈 통합
3. 🧪 로컬 테스트 실행 (stub-run)

### 2일 차: 실습

1. 간단 모듈 추가 연습
2. 테스트 및 실행
3. CODE_LOG.md에 기록

---

## 👨‍🔧 경험 개발자 빠른 참조

| 작업 | 참조 문서 | 소요 시간 |
|------|----------|----------|
| 새로운 모듈 추가 | GUIDE_module_integration.md | 30분 |
| 에러 해결 | GUIDE_troubleshooting.md → GUIDE_error_handling.md | 10분 |
| 테스트 실행 | GUIDE_testing.md | 5분 |
| Cache 문제 | GUIDE_cache_invalidation.md | 15분 |
| Boolean 파라미터 | GUIDE_boolean_parameters.md | 10분 |

---

## 📄 핵심 문서 (Core)

항상 유지되는 영구 문서입니다.

| 문서 | 목적 | 갱신 주기 |
|------|------|----------|
| **README.md** | nf-core 표준 (수정 금지) | nf-core 릴리즈 |
| **CODE_LOG.md** | 모든 코드 변경 연속 기록 | 매 변경 시 |
| **PIPELINE_FLOW_DETAIL.md** | 파이프라인 상세 플로우 | 모듈 추가 시 |
| **TODO.md** | 미완료 작업 관리 | 주간 |
| **START.md** | 프로젝트 개요 및 빠른 시작 | 월간 |

---

## 🚀 빠른 시작 (Quickstart)

신규 진입을 위한 최소 경로 가이드입니다.

| 문서 | 설명 | 대상 |
|------|------|------|
| **[START.md](START.md)** | 5분 프로젝트 이해 | 모든 신규 |
| **[QUICKSTART.md](QUICKSTART.md)** | 15분 첫 실행 준비 | 개발자 |
| **[GLOSSARY.md](GLOSSARY.md)** | 용어 사전 | 비전문가 |

---

## 📚 가이드 문서 (Guides)

재사용 가능한 범용 가이드입니다.

### Workflow 개발
- **[GUIDE_workflow_development.md](GUIDE_workflow_development.md)** - SOP
- **[GUIDE_workflow_debug.md](GUIDE_workflow_debug.md)** - 디버깅

### Module 통합
- **[GUIDE_module_integration.md](GUIDE_module_integration.md)** - 일반 통합
- **[GUIDE_sawfish_integration.md](GUIDE_sawfish_integration.md)** - Sawfish 특화
- **[GUIDE_optional_modules.md](GUIDE_optional_modules.md)** - Optional 패턴

### 테스트 & 운영
- **[GUIDE_testing.md](GUIDE_testing.md)** - 테스트 절차
- **[GUIDE_lint_testing.md](GUIDE_lint_testing.md)** - Lint vs Test
- **[GUIDE_real_data_test.md](GUIDE_real_data_test.md)** - 실데이터 테스트

### 문제 해결
- **[GUIDE_troubleshooting.md](GUIDE_troubleshooting.md)** - 트러블슈팅
- **[GUIDE_error_handling.md](GUIDE_error_handling.md)** - 3회 규칙

### Nextflow 운영
- **[GUIDE_nextflow_log.md](GUIDE_nextflow_log.md)** - Log 분석
- **[GUIDE_cache_invalidation.md](GUIDE_cache_invalidation.md)** - Cache 관리
- **[GUIDE_boolean_parameters.md](GUIDE_boolean_parameters.md)** - Boolean 패턴

---

## 📖 모니터링 (Monitoring)

모니터링 시스템 관련 문서입니다.

- **[MONITORING_INDEX.md](MONITORING_INDEX.md)** - 시스템 인덱스
- **[MONITORING_COMPREHENSIVE.md](MONITORING_COMPREHENSIVE.md)** - 전체 개요
- **[MONITORING_AUTO_RESPONSE.md](MONITORING_AUTO_RESPONSE.md)** - Primary monitor
- **[MONITORING_BACKUP_SYSTEM.md](MONITORING_BACKUP_SYSTEM.md)** - Backup monitor

---

## 🔬 프로젝트 문서 (Specific)

이 프로젝트 특유의 문서입니다.

### 진단 & 리뷰
- **[SINGLETON_WORKFLOW_DIAGNOSIS.md](SINGLETON_WORKFLOW_DIAGNOSIS.md)** - 전체 진단 (최신)
- **[SINGLETON_WORKFLOW_REVIEW.md](SINGLETON_WORKFLOW_REVIEW.md)** - WDL vs Nextflow
- **[TERTIARY_ANALYSIS_REVIEW.md](TERTIARY_ANALYSIS_REVIEW.md)** - Tertiary 검토

### 연구 & 설계
- **[RESEARCH_singleton.md](RESEARCH_singleton.md)** - Singleton 연구
- **[PIPELINE_FLOW_DETAIL.md](PIPELINE_FLOW_DETAIL.md)** - 상세 플로우

### Git & 운영
- **[GIT.md](GIT.md)** - Git 사용 가이드
- **[RUN.md](RUN.md)** - 사용자 실행 가이드

---

## 🗄️ Archive (보관소)

역사 기록용 문서입니다.

### reports/ - 날짜별 보고서
- 진행 상황, 진단 보고서
- 파일명: `YYYY-MM-DD_{주제}.md`

### completion/ - 완료 보고서
- 기능 구현 완료 보고서
- 파일명: `{주제}.md`

> **[archive/README.md](archive/README.md)** - Archive 상세 인덱스

---

## 🛠️ Tools (지원)

도구 및 자산입니다.

| 항목 | 경로 | 설명 |
|------|------|------|
| 이미지 | `images/` | 문서용 이미지 |
| 로그 | `logs/` | 실행 로그 |
| 스크립트 | `scripts/` | 유틸리티 스크립트 |

---

## 📖 범용성 vs 특수성

### 범용 문서 (Universal)
다른 nf-core 프로젝트에도 적용 가능한 재사용 문서입니다.

- ✅ 모든 `GUIDE_*.md` 파일
- ✅ 모든 `MONITORING_*.md` 파일
- ✅ `DOCUMENTATION_STRUCTURE.md`
- ✅ `GIT.md`

**복사 방법**:
```bash
# 다른 프로젝트로 복사
cp docs/GUIDE_*.md /path/to/other/project/docs/
cp docs/GUIDES_INDEX.md /path/to/other/project/docs/
```

### 특수 문서 (Specific)
이 프로젝트에 특화된 문서입니다.

- ✅ `PIPELINE_FLOW_DETAIL.md` - HiFi WGS 특유
- ✅ `RESEARCH_*.md` - 프로젝트 연구
- ✅ `*_DIAGNOSIS.md`, `*_REVIEW.md` - 진단/리뷰
- ✅ `CODE_LOG.md` - 프로젝트 변경 이력

---

## 🔍 문서 검색 팁

### Grep 패턴

```bash
# 모든 가이드에서 키워드 검색
grep -r "키워드" docs/GUIDE_*.md

# 특정 주제의 모든 문서 찾기
grep -l "sawfish" docs/*md

# 최근 변경 사항 확인
head -50 docs/CODE_LOG.md
```

### 파일명으로 용도 파악

| 패턴 | 용도 |
|------|------|
| `GUIDE_*.md` | 재사용 가능한 가이드 |
| `MONITORING_*.md` | 모니터링 시스템 |
| `RESEARCH_*.md` | 연구/설계 문서 |
| `*_DIAGNOSIS.md` | 전체 진단 보고서 |
| `*_REVIEW.md` | 비교 분석 리뷰 |

---

## 📋 문서 갱신 정책

| 문서 유형 | 갱신 주기 | 책임자 |
|----------|----------|--------|
| CODE_LOG.md | 매 변경 시 | 개발자 |
| TODO.md | 주간 | 개발자 |
| GUIDES_INDEX.md | 가이드 추가 시 | 문서 관리자 |
| START.md | 월간 | 프로젝트 리드 |
| PIPELINE_FLOW_DETAIL.md | 모듈 추가 시 | 워크플로우 개발자 |

---

## 🔗 관련 링크

- **[DOCUMENTATION_STRUCTURE.md](DOCUMENTATION_STRUCTURE.md)** - 문서 구조 표준
- **[GUIDE_documentation_naming.md](GUIDE_documentation_naming.md)** - 네이밍 규칙
- **[GUIDES_INDEX.md](GUIDES_INDEX.md)** - 가이드 상세 인덱스

---

**관리자**: Claude Sonnet
**최종 수정**: 2026-03-06
**버전**: 2.0.0
