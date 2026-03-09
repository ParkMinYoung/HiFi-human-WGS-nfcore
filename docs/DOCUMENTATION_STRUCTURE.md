# nf-core Pipeline 문서 구조 가이드

**작성일**: 2026-02-28
**최종 수정**: 2026-03-04
**버전**: 1.1.0
**대상**: nf-core 파이프라인 개발자

---

## 📋 목차

1. [개요](#개요)
2. [문서 폴더 구조](#문서-폴더-구조)
3. [문서 유형별 가이드라인](#문서-유형별-가이드라인)
4. [문서 작성 표준](#문서-작성-표준)
5. [파일명 규칙](#파일명-규칙)
6. [문서 보존 정책](#문서-보존-정책)
7. [마이그레이션 절차](#마이그레이션-절차)

---

## 개요

이 문서는 nf-core 기반 파이프라인 프로젝트의 문서를 체계적으로 관리하기 위한 표준 구조를 정의합니다. 재사용 가능한 틀을 제공하여 다른 nf-core 파이프라인에서도 동일하게 적용할 수 있습니다.

### 설계 원칙

1. **명확한 분리**: 영구 문서와 임시 보고서 분리
2. **직관적 탐색**: 문서 목적을 파일명으로 즉시 파악
3. **재사용성**: 다른 nf-core 프로젝트에서도 활용 가능
4. **최소 중복**: 중복 내용 최소화 및 참조 관계 명확화

---

## 문서 폴더 구조

### 표준 구조

```
docs/
├── 📄 핵심 문서 (Core Documents)
│   ├── README.md                  # nf-core 표준 (수정 금지)
│   ├── usage.md                   # nf-core 표준 (수정 금지)
│   ├── output.md                  # nf-core 표준 (수정 금지)
│   ├── RUN.md                     # 사용자 실행 가이드
│   ├── CODE_LOG.md                # 코드 변경 로그 (연속 기록)
│   ├── TODO.md                    # 미완료 작업 목록
│   ├── PIPELINE_FLOW_DETAIL.md    # 파이프라인 상세 플로우
│   ├── GIT.md                     # Git 사용 가이드
│   └── DIRECTORY_STRUCTURE.md     # 프로젝트 디렉토리 구조
│
├── 📚 가이드 문서 (Guides)
│   ├── GUIDES_INDEX.md            # 가이드 인덱스
│   ├── GUIDE_workflow_development.md      # Workflow 개발 가이드
│   ├── GUIDE_module_integration.md        # Module 통합 가이드
│   ├── GUIDE_optional_modules.md          # Optional modules 패턴
│   ├── GUIDE_code_modification_sop.md     # 코드 수정 표준 절차
│   ├── GUIDE_troubleshooting.md           # 트러블슈팅 가이드
│   ├── GUIDE_testing.md                   # 테스트 및 resume 가이드
│   ├── GUIDE_boolean_parameters.md        # Boolean 파라미터 가이드
│   └── GUIDE_error_handling.md            # 에러 핸들링 가이드
│
├── 📖 모니터링 문서 (Monitoring)
│   ├── MONITORING_INDEX.md        # 모니터링 시스템 인덱스
│   ├── MONITORING_COMPREHENSIVE.md # 모니터링 시스템 총괄
│   ├── MONITORING_AUTO_RESPONSE.md # Primary monitor 상세
│   └── MONITORING_BACKUP_SYSTEM.md # Backup monitor 상세
│
└── 📦 archive/                    # 임시 보고서 보관소
    ├── reports/                   # 날짜별 보고서
    │   ├── 2026-02-25_diagnosis_complete.md
    │   ├── 2026-02-26_diagnostic_report.md
    │   ├── 2026-02-26_multiqc_integration.md
    │   └── 2026-02-28_pipeline_progress.md
    └── completion/                # 작업 완료 보고서
        ├── singleton_qc.md
        ├── singleton_workflow.md
        ├── optional_modules_stub.md
        ├── real_tool_implementation.md
        └── cleanup/
            └── directory_structure.md
```

---

## 문서 유형별 가이드라인

### 1. 핵심 문서 (Core Documents)

**특징**: 영구적으로 유지되는 문서로, 프로젝트 전체를 아우르는 중요 정보

#### CODE_LOG.md
- **목적**: 모든 코드 변경 이력 연속 기록
- **형식**: 시간순 (최신 항목이 상단)
- **필수 항목**: 날짜, 작업 개요, 변경된 파일, 생성된 문서
- **규칙**:
  - 새로운 변경은 맨 위에 추가
  - 삭제 금지
  - 날짜 형식: `YYYY-MM-DD`

#### PIPELINE_FLOW_DETAIL.md
- **목적**: 파이프라인 전체 플로우 상세 설명
- **내용**: 워크플로우 다이어그램, 모듈 상세, 입출력
- **업데이트**: 새로운 프로세스 추가 시

#### GIT.md
- **목적**: Git 사용 가이드
- **내용**: Commit 규칙, PR 절차, Branch 전략
- **재사용성**: 다른 프로젝트에 그대로 적용 가능

---

### 2. 가이드 문서 (Guides)

**특징**: 재사용 가능한 지침서로, 다른 nf-core 프로젝트에도 적용 가능

#### 파일명 규칙

**일반 가이드**: `GUIDE_{주제}.md`

**모듈 통합 가이드**: `GUIDE_{module}_integration.md`

- `{module}`: 소문자 모듈명 (예: sawfish, mitorsaw, trgt)

**예시**:
- `GUIDE_workflow_development.md` - Workflow 개발
- `GUIDE_module_integration.md` - Module 통합 (일반)
- `GUIDE_sawfish_integration.md` - Sawfish 통합 (모듈별)
- `GUIDE_optional_modules.md` - Optional modules 패턴

#### 가이드 문서 구조 템플릿

```markdown
# {주제} 가이드

**작성일**: YYYY-MM-DD
**버전**: X.Y.Z
**대상**: nf-core 파이프라인 개발자

---

## 개요

이 가이드의 목적과 범위

---

## 1. 배경

왜 이 가이드가 필요한지

---

## 2. 표준 패턴

재사용 가능한 패턴/코드

---

## 3. 절차

단계별 수행 방법

---

## 4. 예제

실제 사용 예시

---

## 5. 참고자료

관련 문서 링크
```

---

### 3. 모니터링 문서 (Monitoring)

**특징**: 모니터링 시스템 관련 전용 문서

#### 구조
- `MONITORING_INDEX.md`: 모든 모니터링 문서의 중앙 인덱스
- `MONITORING_COMPREHENSIVE.md`: 전체 시스템 개요
- `MONITORING_AUTO_RESPONSE.md`: Primary monitor 상세
- `MONITORING_BACKUP_SYSTEM.md`: Backup monitor 상세

---

### 4. 임시 보고서 (archive/)

**특징**: 이력 기록용으로, 더 이상 참조하지 않는 보고서

#### 보관 기준

**archive/로 이동하는 경우**:
- 특정 날짜에 수행된 일회성 작업 보고서
- 구현이 완료된 작업의 완료 보고서
- 테스트 실행 결과 보고서

**docs/ 루트에 남는 경우**:
- 최신 진행 상황 보고서 (최근 1개월)
- 자주 참조하는 활성 보고서

#### 파일명 규칙

```
archive/reports/YYYY-MM-DD_{주제}.md
archive/completion/{주제}.md
```

---

## 문서 작성 표준

### 헤더 형식

모든 문서는 다음 헤더를 포함해야 합니다:

```markdown
# {문서 제목}

**작성일**: YYYY-MM-DD
**버전**: X.Y.Z
**상태**: {완료/진행중/초안}
**작성자**: {작성자}

---
```

### 섹션 구조

```markdown
## 📋 목차
(선택사항, 문서가 긴 경우)

## 개요
간단한 개요

---
(본문)

---
**작성자**: ...
**최종 수정**: YYYY-MM-DD
**버전**: X.Y.Z
```

### 목차 사용 가이드

| 이모지 | 용도 |
|--------|------|
| 📋 | 목차 |
| ✅ | 완료된 항목 |
| ⚠️ | 주의사항 |
| 🔄 | 진행 중 |
| 📊 | 데이터/상태 |
| 💡 | 팁/추천 |
| 📝 | 참고 |
| ❌ | 금지/오류 |

---

## 파일명 규칙

### 핵심 문서

```
{주요목적}.md
```

**예시**:
- `CODE_LOG.md`
- `PIPELINE_FLOW_DETAIL.md`
- `GIT.md`

### 가이드 문서

**일반 가이드**: `GUIDE_{주제}.md`
- `{주제}`: 소문자 snake_case

**모듈 통합 가이드**: `GUIDE_{module}_integration.md`
- `{module}`: 소문자 모듈명

**예시**:
- `GUIDE_workflow_development.md`
- `GUIDE_module_integration.md` (일반)
- `GUIDE_sawfish_integration.md` (모듈별)
- `GUIDE_mitorsaw_integration.md` (모듈별, 미래)

### 모니터링 문서

```
MONITORING_{세부주제}.md
```

**예시**:
- `MONITORING_COMPREHENSIVE.md`
- `MONITORING_AUTO_RESPONSE.md`

### 임시 보고서

```
archive/reports/YYYY-MM-DD_{주제}.md
archive/completion/{주제}.md
```

**예시**:
- `archive/reports/2026-02-28_real_tool_implementation.md`
- `archive/completion/real_tool_implementation.md`

---

## 문서 보존 정책

### 보존 기간

| 문서 유형 | 보존 기간 | 비고 |
|-----------|-----------|------|
| **핵심 문서** | 영구 | 삭제 금지 |
| **가이드 문서** | 영구 | 삭제 금지 |
| **모니터링 문서** | 영구 | 삭제 금지 |
| **임시 보고서** | 1년 | archive/로 이동 후 1년 보관 |

### 삭제 기준

다음 경우에만 문서 삭제 고려:
1. 완전히 대체된 새로운 문서가 작성된 경우
2. 프로젝트가 종료된 경우
3. 중복된 내용이 확인되고, 하나로 통합 가능한 경우

---

## 마이그레이션 절차

### 기존 문서 정리 절차

#### 1단계: 분류

```bash
# 기존 문서 목록 확인
ls -1 docs/*.md

# 문서 유형별 분류
# - 핵심 문서: CODE_LOG.md, PIPELINE_FLOW_DETAIL.md, GIT.md
# - 가이드 문서: REUSE_*.md, CODE_MODIFICATION_SOP.md, TROUBLESHOOTING_*.md
# - 모니터링: MONITORING_*.md
# - 임시 보고서: *_COMPLETE.md, *_2026*.md
```

#### 2단계: 파일명 변경

```bash
# REUSE_ → GUIDE_ 로 변경
mv REUSE_HIFI_MODULES_INTEGRATION.md GUIDE_module_integration.md
mv REUSE_OPTIONAL_MODULES_PATTERN.md GUIDE_optional_modules.md
mv REUSE_BOOLEAN_PARAMETERS.md GUIDE_boolean_parameters.md
mv REUSE_CLEANUP_RESUME.md GUIDE_testing.md
mv REUSE_CODE_CHANGE_CHECKLIST.md GUIDE_workflow_development.md
mv REUSE_ERROR_HANDLING_GUIDE.md GUIDE_error_handling.md
mv REUSE_LINT_VS_TEST_PROFILE.md GUIDE_lint_testing.md
mv REUSE_NEXTFLOW_LOG_USAGE.md GUIDE_nextflow_log.md
mv REUSE_REAL_DATA_TEST_GUIDE.md GUIDE_real_data_test.md
mv REUSE_WORKFLOW_OUTPUT_DEBUG.md GUIDE_workflow_debug.md

# 문서 개편
mv CODE_MODIFICATION_SOP.md GUIDE_code_modification_sop.md
mv TROUBLESHOOTING_TUPLE_WARNINGS.md GUIDE_troubleshooting.md
```

#### 3단계: archive 폴더로 이동

```bash
# archive 폴더 생성
mkdir -p docs/archive/reports
mkdir -p docs/archive/completion
mkdir -p docs/archive/completion/cleanup

# 임시 보고서 이동
mv CLEANUP_COMPLETE.md docs/archive/completion/cleanup/directory_structure.md
mv DIAGNOSIS_COMPLETE_20260225.md docs/archive/reports/2026-02-25_diagnosis_complete.md
mv DIAGNOSTIC_REPORT_20260226.md docs/archive/reports/2026-02-26_diagnostic_report.md
mv MULTIQC_INTEGRATION_20260226.md docs/archive/reports/2026-02-26_multiqc_integration.md
mv PIPELINE_PROGRESS_REPORT_20260228.md docs/archive/reports/2026-02-28_pipeline_progress.md
mv SINGLETON_QC_COMPLETE.md docs/archive/completion/singleton_qc.md
mv SINGLETON_WORKFLOW_COMPLETE.md docs/archive/completion/singleton_workflow.md
mv OPTIONAL_MODULES_IMPLEMENTATION_COMPLETE.md docs/archive/completion/optional_modules_stub.md
mv REAL_TOOL_IMPLEMENTATION_COMPLETE.md docs/archive/completion/real_tool_implementation.md
mv REAL_DATA_TEST.md docs/archive/reports/real_data_test.md
mv DIRECTORY_STRUCTURE_SETUP_COMPLETE.md docs/archive/completion/cleanup/directory_structure_setup.md
```

#### 4단계: 인덱스 문서 생성

```bash
# 가이드 인덱스 생성
touch docs/GUIDES_INDEX.md

# archive 인덱스 생성
touch docs/archive/README.md
```

#### 5단계: 내용 업데이트

- 이동된 파일들의 경로를 참조하는 문서 업데이트
- 내부 링크 수정

---

## 다른 nf-core 프로젝트에서의 재사용

### 1. 문서 구조 복사

```bash
# 대상 프로젝트로 복사
cp -r docs/GUIDE_*.md /path/to/other/nf-core/project/docs/
cp docs/GUIDES_INDEX.md /path/to/other/nf-core/project/docs/
```

### 2. 프로젝트별 맞춤

- `GUIDE_workflow_development.md`: 프로젝트 특성에 맞게 수정
- `GUIDE_module_integration.md`: 사용하는 모듈로 내용 수정
- 기타 가이드: 공통 부분 유지, 프로젝트 특유 부분만 수정

### 3. CODE_LOG.md 생성

새 프로젝트 시작 시:

```markdown
# Code Change Log

변경 이력과 체크리스트를 기록합니다.

---

## YYYY-MM-DD: 프로젝트 시작

### 작업 개요
- **Task**: {프로젝트 설명}
- **상태**: ✅ 완료

### 초기화된 항목
- nf-core 템플릿 적용
- 문서 구조 설정
- 가이드 문서 복사

---
```

---

## 부록: 체크리스트

### 새로운 문서 생성 시 체크리스트

- [ ] 파일명 규칙 준수
- [ ] 헤더 포함 (작성일, 버전, 상태, 작성자)
- [ ] 목차 포함 (문서가 긴 경우)
- [ ] 이모지 사용 일관성
- [ ] GUIDES_INDEX.md에 링크 추가 (가이드 문서인 경우)
- [ ] CODE_LOG.md에 기록

### 문서 수정 시 체크리스트

- [ ] 버전 번호 업데이트
- [ ] 최종 수정일 업데이트
- [ ] 관련 링크 유효성 확인
- [ ] CODE_LOG.md에 기록

---

## TODO 문서 관리

### TODO.md 목적

**TODO.md**는 미완료 작업과 개선 사항을 체계적으로 관리하기 위한 문서입니다.

### TODO 작성 규칙

**파일명**: `TODO.md` (핵심 문서)

**헤더 형식**:
```markdown
# TODO - 미완료 작업 목록

**작성일**: YYYY-MM-DD
**버전**: X.Y.Z
**상태**: 진행중
**작성자**: ...
```

**항목 구조**:
```markdown
### N. 작업 제목

**우선순위**: 높음/중간/낮음
**복잡도**: 낮음/중간/높음
**상태**: ⏳/🔄/✅/📝

**위치**: `{파일경로}:{행번호}`

**문제**:
...

**제안사항**:
...

**관련 문서**:
- ...
```

### TODO 관리 프로세스

#### 1. TODO 반영 요청

사용자가 "todo 반영해줘"라고 입력하면:

1. **TODO.md 읽기**: 미완료 항목 확인
2. **우선순위 선택**: 가장 높은 우선순위 작업 선택
3. **작업 수행**: 해당 작업 구현
4. **상태 업데이트**: ⏳ → ✅
5. **CODE_LOG.md 기록**: 변경 사항 기록

#### 2. 우선순위 규칙

| 우선순위 | 처리 순서 | 예시 |
|----------|-----------|------|
| 높음 | 가장 먼저 처리 | 버그 수정, 긴급 개선 |
| 중간 | 일반 처리 | 기능 개선, 리팩토링 |
| 낮음 | 향후 처리 | 새로운 기능, 최적화 |

#### 3. 상태 표시

| 이모지 | 상태 | 의미 |
|--------|------|------|
| ⏳ | 대기 중 | 작업 대기 중 |
| 🔄 | 진행 중 | 현재 작업 중 |
| ✅ | 완료 | 작업 완료 |
| 📝 | 계획 단계 | 구현 계획 수립 |
| ⚠️ | 주의 | 주의 필요 |
| ❌ | 취소 | 취소됨 |

### TODO 항목 추가 기준

다음 경우에 TODO 항목 추가:
1. **코드 검토 발견**: 리뷰 중 개선 필요 사항 발견
2. **사용자 요청**: 사용자가 추가/개선 요청
3. **버그 발견**: 실행 중 버그 발견 (긴급)
4. **향후 계획**: 구현 계획 수립

### TODO 완료 처리

작업 완료 시:
1. 상태를 ✅로 변경
2. 완료 날짜 추가
3. CODE_LOG.md에 기록
4. 관련 문서 업데이트

---

**작성자**: Claude Sonnet
**최종 수정**: 2026-03-04
**버전**: 1.2.0
**변경 이력**:
- v1.2.0 (2026-03-04): TODO 관리 규칙 추가
- v1.1.0 (2026-03-04): 모듈별 통합 가이드 네이밍 규칙 추가 (`GUIDE_{module}_integration.md`)
- v1.0.0 (2026-02-28): 초기 문서 구조 정의
