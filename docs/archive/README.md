# Archive - 문서 보관소

**목적**: 이력 기록용 문서 보관소
**보관 기간**: 1년
**최종 업데이트**: 2026-03-06

---

## 📋 개요

이 폴더는 프로젝트 진행 중 생성된 임시 보고서와 완료 보고서를 보관합니다. 역사적 참조용으로 유지되며, 활성 문서는 `docs/` 루트에 위치합니다.

---

## 📁 폴더 구조

```
archive/
├── README.md                           # 이 파일 (보관소 인덱스)
├── reports/                            # 날짜별 진행 상황 보고서
│   └── 2026-02-28_docs_reorganization.md
└── completion/                         # 작업 완료 보고서
    └── monitoring_setup.md
```

---

## 📊 보고서 유형

### reports/ - 진행 상황 보고서

**특징**:
- 특정 날짜에 수행된 작업의 진행 상황 기록
- Pipeline 실행 상태, 진단 보고서 등
- 파일명: `YYYY-MM-DD_{주제}.md`

**주요 문서**:
| 문서 | 날짜 | 내용 |
|------|------|------|
| `2026-02-28_docs_reorganization.md` | 2026-02-28 | 문서 구조 체계화 완료 |

---

### completion/ - 작업 완료 보고서

**특징**:
- 특정 작업/기능 구현 완료 보고서
- 구현 상세, 변경 파일, 검증 결과 포함
- 파일명: `{주제}.md`

**주요 문서**:
| 문서 | 완료일 | 내용 |
|------|--------|------|
| `monitoring_setup.md` | 2026-02-28 | 모니터링 시스템 설정 완료 |

---

## 🔍 검색 가이드

### 기능 구현 이력 찾기

1. **[completion/](completion/)** 폴더 확인 → 관련 완료 보고서 검색
2. 보고서 내용 확인 → 구현 상세, 변경 파일, 검증 결과
3. **[CODE_LOG.md](../CODE_LOG.md)** → 동일 날짜의 변경 이력 확인

### 문제 해결 이력 찾기

1. **[reports/](reports/)** 폴더 확인 → 날짜순 보고서 검토
2. 관련 진단 보고서 확인 → 문제 원인, 해결 방법
3. **[../GUIDE_troubleshooting.md](../GUIDE_troubleshooting.md)** → 공통 트러블슈팅 가이드

### Pipeline 실행 이력 찾기

1. **[reports/](reports/)** 폴더 → 진행 상황 보고서 확인
2. 날짜순 정렬 → 최신 실행 상태 파악
3. **[../PIPELINE_FLOW_DETAIL.md](../PIPELINE_FLOW_DETAIL.md)** → 전체 플로우 참조

---

## 📋 보관 기준

### Archive로 이동하는 문서

- ✅ 특정 날짜의 일회성 작업 보고서
- ✅ 구현이 완료된 작업의 완료 보고서
- ✅ 테스트 실행 결과 보고서
- ✅ 진단/디버깅 보고서 (최신 1개월 이후)

### docs/ 루트에 남는 문서

- ✅ 최신 진행 상황 보고서 (최근 1개월)
- ✅ 자주 참조하는 활성 보고서
- ✅ 영구적으로 유지해야 하는 핵심 문서
- ✅ 연구/설계 문서 (RESEARCH_*.md)

---

## 🗑️ 보존 정책

### 보존 기간
- **reports/**: 1년
- **completion/**: 1년

### 삭제 기준
- 보관 후 1년 경과
- 동일 내용의 최신 보고서로 대체됨
- 프로젝트 종료 후 정리 시점

---

## 🔗 관련 문서

### 활성 문서 (docs/)
- **[CODE_LOG.md](../CODE_LOG.md)** - 모든 코드 변경 로그
- **[PIPELINE_FLOW_DETAIL.md](../PIPELINE_FLOW_DETAIL.md)** - 파이프라인 상세 플로우
- **[GUIDES_INDEX.md](../GUIDES_INDEX.md)** - 가이드 문서 인덱스
- **[MONITORING_INDEX.md](../MONITORING_INDEX.md)** - 모니터링 시스템 인덱스
- **[DOCUMENTATION_STRUCTURE.md](../DOCUMENTATION_STRUCTURE.md)** - 문서 구조 표준 가이드

---

**관리자**: Claude Sonnet
**최종 수정**: 2026-03-06
**버전**: 1.1.0
