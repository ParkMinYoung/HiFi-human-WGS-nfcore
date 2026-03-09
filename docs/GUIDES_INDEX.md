# nf-core/hifihumanwgs 가이드 문서 인덱스

**최종 업데이트**: 2026-03-06
**버전**: 2.0.0

---

## 📚 가이드 문서 개요

이 인덱스는 nf-core HiFi Human WGS 파이프라인 개발 시 참조할 수 있는 모든 가이드 문서를 안내합니다.

**🔥 더 빠른 전체 문서 맵**: **[INDEX.md](INDEX.md)** - AI/신규 개발자용

---

## 🔥 필독 가이드 (개발 시작 전)

| 가이드 | 용도 | 대상 |
|--------|------|------|
| **[START.md](START.md)** | 5분 프로젝트 이해 | 모든 신규 |
| **[GUIDE_workflow_development.md](GUIDE_workflow_development.md)** | Workflow 개발 표준 절차 (SOP) | 모든 개발자 |
| **[GUIDE_testing.md](GUIDE_testing.md)** | 테스트 및 resume 사용법 | 모든 개발자 |
| **[GUIDE_module_integration.md](GUIDE_module_integration.md)** | Module 통합 방법 | 모듈 개발자 |

---

## 🔧 Workflow 개발

| 가이드 | 설명 | 관련 작업 |
|--------|------|-----------|
| [GUIDE_workflow_development.md](GUIDE_workflow_development.md) | 코드 수정 표준 절차 (SOP) | 새로운 프로세스 추가 |
| [GUIDE_module_integration.md](GUIDE_module_integration.md) | HiFi 필수 모듈 통합 가이드 (일반) | 모듈 통합 기본 원칙 |
| [GUIDE_sawfish_integration.md](GUIDE_sawfish_integration.md) | Sawfish SV calling 통합 가이드 | Sawfish 모듈 추가 |
| [GUIDE_optional_modules.md](GUIDE_optional_modules.md) | Optional 모듈 통합 패턴 | 조건부 실행 모듈 |
| [GUIDE_workflow_debug.md](GUIDE_workflow_debug.md) | Workflow 출력 디버깅 | 출력 문제 해결 |

---

## 🧪 테스트 및 디버깅

| 가이드 | 설명 | 사용 시점 |
|--------|------|-----------|
| [GUIDE_testing.md](GUIDE_testing.md) | 테스트 및 cleanup, resume 가이드 | 코드 변경 후 테스트 |
| [GUIDE_lint_testing.md](GUIDE_lint_testing.md) | Lint vs Test profile 비교 | nf-core 표준 준수 |
| [GUIDE_real_data_test.md](GUIDE_real_data_test.md) | 실제 데이터 테스트 가이드 | 실제 데이터 실행 시 |
| [GUIDE_troubleshooting.md](GUIDE_troubleshooting.md) | 트러블슈팅 가이드 (Tuple 경고 등) | 에러 발생 시 |

---

## 📝 Nextflow 운영

| 가이드 | 설명 | 사용 시점 |
|--------|------|-----------|
| [GUIDE_monitoring.md](GUIDE_monitoring.md) | **실행 모니터링 시스템 사용 가이드** | 파이프라인 실행 중 모니터링 및 에러 대응 ⭐ NEW |
| [GUIDE_cache_invalidation.md](GUIDE_cache_invalidation.md) | Resume cache 무효화 원인 분석 및 방지 가이드 | Resume 실패 및 cache 관리 |
| [GUIDE_nextflow_log.md](GUIDE_nextflow_log.md) | Nextflow log 사용법 | 실행 이력 확인 |
| [GUIDE_boolean_parameters.md](GUIDE_boolean_parameters.md) | Boolean 파라미터 표준 | skip 파라미터 추가 시 |
| [GUIDE_error_handling.md](GUIDE_error_handling.md) | 에러 핸들링 가이드 (3회 규칙) | 반복 에러 발생 시 |

---

## 📖 빠른 참조

### Workflow 개발 시 필독 순서

1. **[START.md](START.md)** - 5분 프로젝트 이해
2. **[INDEX.md](INDEX.md)** - 전체 문서 맵
3. **[GUIDE_workflow_development.md](GUIDE_workflow_development.md)** - 전체 절차 파악
4. **[GUIDE_module_integration.md](GUIDE_module_integration.md)** - 모듈 통합 방법
5. **[GUIDE_optional_modules.md](GUIDE_optional_modules.md)** - Optional module 패턴
6. **[GUIDE_testing.md](GUIDE_testing.md)** - Test → Resume 절차

### 문제 해결 시 참조 순서

1. **[GUIDE_troubleshooting.md](GUIDE_troubleshooting.md)** - 공통 에러 해결
2. **[GUIDE_error_handling.md](GUIDE_error_handling.md)** - 3회 규칙 확인
3. **[GUIDE_workflow_debug.md](GUIDE_workflow_debug.md)** - 출력 디버깅
4. **[archive/reports/](archive/reports/)** - 과거 이슈 확인

---

## 🔗 관련 문서

### 메타 문서 (AI/신규 진입용)
- **[INDEX.md](INDEX.md)** - 전체 문서 시스템 안내
- **[START.md](START.md)** - 프로젝트 5분 이해

### 핵심 문서
- **[CODE_LOG.md](CODE_LOG.md)** - 코드 변경 로그
- **[PIPELINE_FLOW_DETAIL.md](PIPELINE_FLOW_DETAIL.md)** - 파이프라인 상세 플로우
- **[TODO.md](TODO.md)** - 미완료 작업 목록 (최신 업데이트: 2026-03-06)

### 진단/리뷰 문서 (최신)
- **[SINGLETON_WORKFLOW_DIAGNOSIS.md](SINGLETON_WORKFLOW_DIAGNOSIS.md)** - Singleton workflow 전체 진단 (2026-03-06)
- **[SINGLETON_WORKFLOW_REVIEW.md](SINGLETON_WORKFLOW_REVIEW.md)** - WDL vs Nextflow 비교 분석 (2026-03-06)
- **[TERTIARY_ANALYSIS_REVIEW.md](TERTIARY_ANALYSIS_REVIEW.md)** - Tertiary analysis 구현 검토 (2026-03-05)

### 연구 & 설계
- **[RESEARCH_singleton.md](RESEARCH_singleton.md)** - Singleton workflow 연구 (2026-03-05)

### 모니터링 문서
- **[MONITORING_INDEX.md](MONITORING_INDEX.md)** - 모니터링 시스템 인덱스
- **[MONITORING_COMPREHENSIVE.md](MONITORING_COMPREHENSIVE.md)** - 모니터링 시스템 총괄

### 문서화 가이드
- **[DOCUMENTATION_STRUCTURE.md](DOCUMENTATION_STRUCTURE.md)** - 문서 구조 표준 가이드
- **[GUIDE_documentation_naming.md](GUIDE_documentation_naming.md)** - 문서 네이밍 규칙

### 보관된 보고서
- **[archive/README.md](archive/README.md)** - Archive 인덱스
- **[archive/reports/2026-02-28_docs_reorganization.md](archive/reports/2026-02-28_docs_reorganization.md)** - 문서 구조 체계화 (2026-02-28)
- **[archive/completion/monitoring_setup.md](archive/completion/monitoring_setup.md)** - 모니터링 설정 완료 (2026-02-28)

---

## 🎯 가이드 활용 팁

### 신규 개발자
1. **[START.md](START.md)** - 5분 프로젝트 이해
2. **[INDEX.md](INDEX.md)** - 문서 시스템 파악
3. **[GUIDE_workflow_development.md](GUIDE_workflow_development.md)** - SOP 학습
4. **[PIPELINE_FLOW_DETAIL.md](PIPELINE_FLOW_DETAIL.md)** - 구조 파악
5. **[CODE_LOG.md](CODE_LOG.md)** - 최근 변경사항 확인

### 경험 개발자
1. **[CODE_LOG.md](CODE_LOG.md)** - 최근 변경사항 확인 (맨 위 50줄)
2. **[INDEX.md](INDEX.md)** - 필요한 가이드 빠른 찾기
3. **[TODO.md](TODO.md)** - 미완료 작업 확인
4. 필요한 가이드만 참조

### AI Agent (New Session)
1. **[START.md](START.md)** - 프로젝트 개요 (5분)
2. **[CODE_LOG.md](CODE_LOG.md)** - 최신 10줄 확인
3. **[INDEX.md](INDEX.md)** - 전체 맵 파악
4. **[PIPELINE_FLOW_DETAIL.md](PIPELINE_FLOW_DETAIL.md)** - 구조 이해

---

## 📋 전체 가이드 목록

```
docs/
├── 📌 메타 문서 (AI/신규 진입용)
│   ├── INDEX.md                         # 전체 문서 맵 ⭐ NEW
│   └── START.md                         # 5분 프로젝트 이해 ⭐ NEW
│
├── 📄 핵심 문서 (항상 유지)
│   ├── CODE_LOG.md                      # 코드 변경 로그
│   ├── TODO.md                          # 미완료 작업 (2026-03-06 업데이트)
│   ├── PIPELINE_FLOW_DETAIL.md          # 파이프라인 상세 플로우
│   ├── GIT.md                           # Git 사용 가이드
│   └── RUN.md                           # 사용자 실행 가이드
│
├── 📚 가이드 문서 (범용, 재사용 가능)
│   ├── GUIDES_INDEX.md                  # 이 파일
│   ├── GUIDE_workflow_development.md    # Workflow 개발 SOP
│   ├── GUIDE_module_integration.md      # HiFi 모듈 통합 (일반)
│   ├── GUIDE_sawfish_integration.md     # Sawfish SV calling (2026-03-04)
│   ├── GUIDE_optional_modules.md       # Optional modules 패턴
│   ├── GUIDE_code_modification_sop.md  # 코드 수정 SOP
│   ├── GUIDE_workflow_debug.md         # Workflow 출력 디버깅
│   ├── GUIDE_testing.md                # 테스트 및 resume
│   ├── GUIDE_lint_testing.md           # Lint vs Test profile
│   ├── GUIDE_real_data_test.md         # 실제 데이터 테스트
│   ├── GUIDE_troubleshooting.md        # 트러블슈팅
│   ├── GUIDE_nextflow_log.md           # Nextflow log 사용법
│   ├── GUIDE_boolean_parameters.md     # Boolean 파라미터
│   ├── GUIDE_error_handling.md         # 에러 핸들링 (3회 규칙)
│   └── GUIDE_cache_invalidation.md     # Resume cache 관리 (2026-03-03)
│
├── 📖 모니터링 문서 (범용)
│   ├── MONITORING_INDEX.md              # 모니터링 시스템 인덱스
│   ├── MONITORING_COMPREHENSIVE.md      # 모니터링 시스템 총괄
│   ├── MONITORING_AUTO_RESPONSE.md      # Primary monitor 상세
│   └── MONITORING_BACKUP_SYSTEM.md      # Backup monitor 상세
│
├── 🔬 프로젝트 문서 (특수)
│   ├── DOCUMENTATION_STRUCTURE.md      # 문서 구조 표준
│   ├── GUIDE_documentation_naming.md # 문서 네이밍 규칙
│   ├── RESEARCH_singleton.md           # Singleton 연구 (2026-03-05)
│   ├── SINGLETON_WORKFLOW_DIAGNOSIS.md # 전체 진단 (2026-03-06)
│   ├── SINGLETON_WORKFLOW_REVIEW.md    # WDL vs Nextflow (2026-03-06)
│   └── TERTIARY_ANALYSIS_REVIEW.md     # Tertiary 검토 (2026-03-05)
│
├── 🗄️ archive/                         # 보관소
│   ├── README.md                        # Archive 인덱스
│   ├── reports/                         # 날짜별 보고서
│   └── completion/                     # 완료 보고서
│
└── 🛠️ tools/
    ├── images/                         # 문서용 이미지
    ├── logs/                           # 실행 로그
    └── scripts/                        # 유틸리티
```

---

## 🔄 문서 업데이트 내역 (2026-03-06)

### 추가된 문서
- **INDEX.md**: 전체 문서 시스템 안내 (AI/신규용)
- **START.md**: 5분 프로젝트 이해 가이드

### 업데이트된 문서
- **GUIDES_INDEX.md**: v1.2.0 → v2.0.0 (메타 문서 링크 추가)
- **TODO.md**: 완료 항목 업데이트 (Resource improvements, Mitorsaw, Tertiary, Fail reads)

---

**관리자**: Claude Sonnet
**최종 수정**: 2026-03-06
**버전**: 2.0.0
