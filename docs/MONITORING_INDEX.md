#监控系统 문서 인덱스

**최종 업데이트**: 2026-02-27
**버전**: 1.0.0

---

##监控系统 개요

nf-core HiFi Human WGS 파이프라인은 **이중监控系统(Dual Monitoring System)**을 사용하여 장기 실행을 안정적으로 관리합니다.

---

## 문서 가이드

### 📖 필독 문서 (시작 전 필수)

| 문서 | 용도 | 대상 |
|------|------|------|
| **[MONITORING_COMPREHENSIVE.md](MONITORING_COMPREHENSIVE.md)** | **전체监控系统 총괄** | 모든 사용자 |
| [MONITORING_AUTO_RESPONSE.md](MONITORING_AUTO_RESPONSE.md) | Primary监控系统 상세 | 운영자 |
| [MONITORING_BACKUP_SYSTEM.md](MONITORING_BACKUP_SYSTEM.md) | Backup监控系统 상세 | 운영자 |

### 🔧 Troubleshooting 문서

| 문서 | 용도 | 대상 |
|------|------|------|
| [GUIDE_troubleshooting.md](GUIDE_troubleshooting.md) | Tuple 경고 해결 | 개발자 |
| [GUIDE_testing.md](GUIDE_testing.md) | -resume 사용법 | 모든 사용자 |
| [GUIDE_module_integration.md](GUIDE_module_integration.md) | HiFi modules 통합 | 개발자 |
| [GUIDE_optional_modules.md](GUIDE_optional_modules.md) | Optional modules | 개발자 |

### 📚 개발 문서

| 문서 | 용도 | 대상 |
|------|------|------|
| [GUIDES_INDEX.md](GUIDES_INDEX.md) | **가이드 문서 인덱스** | 모든 개발자 |
| [GIT.md](GIT.md) | Git 사용 가이드 | 개발자 |
| [CODE_LOG.md](CODE_LOG.md) | 코드 변경 로그 | 개발자 |
| [GUIDE_workflow_development.md](GUIDE_workflow_development.md) | 코드 수정 표준 절차 (SOP) | 개발자 |
| [DOCUMENTATION_STRUCTURE.md](DOCUMENTATION_STRUCTURE.md) | 문서 구조 표준 가이드 | 개발자 |

### 📦 Archive (과거 보고서)

| 문서 | 용도 | 대상 |
|------|------|------|
| [archive/README.md](archive/README.md) | Archive 인덱스 | 모든 사용자 |
| [archive/completion/real_tool_implementation.md](archive/completion/real_tool_implementation.md) | 실제 도구 실행 구현 완료 보고서 | 개발자 |
| [archive/reports/2026-02-28_pipeline_progress.md](archive/reports/2026-02-28_pipeline_progress.md) | Pipeline 진행 상황 보고 | 개발자 |
| [archive/completion/optional_modules_stub.md](archive/completion/optional_modules_stub.md) | Optional modules stub 구현 문서 | 개발자 |
| [archive/completion/singleton_workflow.md](archive/completion/singleton_workflow.md) | Singleton workflow 완료 문서 | 개발자 |

---

## 빠른 링크

### 1.监控系统 빠른 시작

```bash
# 1. 두监控系统 시작
nohup bash scripts/monitor_pipeline.sh > pipeline_monitor.log 2>&1 &
nohup bash scripts/monitor_nextflow_process.sh > nextflow_process_monitor.log 2>&1 &

# 2. 상태 확인
ps aux | grep monitor

# 3. 로그 확인
tail -f pipeline_monitor.log
tail -f nextflow_process_monitor.log
```

### 2. 알림 받았을 때

```bash
# 1. 진단 확인
grep "DIAGNOSIS:" nextflow_process_monitor.log | tail -1

# 2. 최근 알림 확인
grep -A 20 "ALERT" nextflow_process_monitor.log | tail -30

# 3. 진단 로그 확인
ls -lt logs/diagnosis_*/ | head -1
```

### 3. 수동 재시작 필요 시

```bash
# -resume로 재시작
TIMESTAMP=$(date +%Y%m%d_%H%M%S)
nextflow run . \
  -profile amdtb,docker \
  --input samplesheet_singleton_test.csv \
  --genome GRCh38 \
  --outdir workspace/singleton/results_real_${TIMESTAMP} \
  -resume
```

---

##监控系统 아키텍처

```
┌─────────────────────────────────────────────────┐
│                  Pipeline Execution                   │
│              (Nextflow run .)                        │
└─────────────────────────────────────────────────┘
                         │
        ┌────────────────┴────────────────┐
        │                                 │
┌───────────────┐             ┌──────────────┐
│ Primary Monitor │             │ Backup Monitor│
│ • 에러 분석    │             │ • Process 감지│
│ • 자동 재시작   │             │ • 자동 진단   │
│ • 30분 체크     │             │ • 자동 해결   │
└───────────────┘             └──────────────┘
        │                                 │
        ↓                                 ↓
   [에러 발생 시]                    [프로세스 없음]
        ↓                                 ↓
   자동 분류 및 재시작            자동 진단 및 해결
```

---

## 에러 대응 매트릭스

| 상황 | Primary Monitor | Backup Monitor | 사용자 개입 |
|------|----------------|-----------------|------------|
| **Process 에러** | 자동 재시작 (최대 3회) | - | 실패 시 |
| **Nextflow crash** | 30분 후 감지 | 즉시 감지 | 해결 실패 시 |
| **Memory 부족** | 1회 재시작 후 알림 | - | 수동 조정 |
| **Container 오류** | 알림 | - | 문서 참고 |

---

## 자동 해결 가능한 에러

| 에러 | 감지 | 자동 해결 | 문서 참고 |
|------|------|----------|----------|
| Tuple 구조 오류 | ✅ | ✅ 재시작 | TROUBLESHOOTING_TUPLE_WARNINGS.md |
| File not found | ✅ | ✅ 재시작 | REUSE_HIFI_MODULES_INTEGRATION.md |
| Container image | ✅ | ✅ 재시작 | REUSE_OPTIONAL_MODULES_PATTERN.md |
| Memory exceeded | ✅ | ❌ 불가 | 수동 조정 필요 |

---

## 주요 설정

###监控系统 파라미터

```bash
# Primary Monitor
MAX_RETRY=3                    # 최대 재시도 횟수
MONITOR_INTERVAL=1800           # 30분 간격

# Backup Monitor
MAIN_CHECK_INTERVAL=1800       # 30분
VERIFY_CHECK_INTERVAL=300       # 5분 (재확인)
MAX_VERIFY_ATTEMPTS=2          # 2회 재확인
AUTO_FIX_ENABLED=true          # 자동 해결 활성화
MAX_FIX_ATTEMPTS=3            # 최대 해결 시도
```

### 알림 설정 (선택사항)

```bash
# 이메일 알림
export PIPELINE_EMAIL="your_email@example.com"

# Slack webhook
export SLACK_WEBHOOK="https://hooks.slack.com/..."
```

---

## 문서 참조 순서

### 1.监控系统 이해를 위한 순서

1. [MONITORING_COMPREHENSIVE.md] - 전체 이해
2. [MONITORING_AUTO_RESPONSE.md] - Primary monitor 상세
3. [MONITORING_BACKUP_SYSTEM.md] - Backup monitor 상세

### 2. 문제 해결을 위한 순서

1. [MONITORING_COMPREHENSIVE.md] - Section 8 (대응 절차)
2. [TROUBLESHOOTING_TUPLE_WARNINGS.md] - Tuple error
3. [REUSE_CLEANUP_RESUME.md] - -resume 사용법

### 3. 개발를 위한 순서

1. [MONITORING_BACKUP_SYSTEM.md] - 자동 진단 시스템
2. [REUSE_HIFI_MODULES_INTEGRATION.md] - Module 통합
3. [REUSE_OPTIONAL_MODULES_PATTERN.md] - Optional modules

---

## 최신 업데이트

### 2026-02-27: v2.0.0

**주요 변경사항**:
- Backup monitor에 **자동 진단 및 해결 시스템** 추가
- 에러 유형별 자동 해결 기능 구현
- docs 기반 solution search 추가
- 4가지 에러 유형 자동 감지

**추가된 기능**:
```
• Tuple error → 자동 재시작
• File not found → 자동 재시작
• Container error → 자동 재시작
• Memory error → 사용자 알림 (자동 불가)
```

---

## 지원

문제가 있거나监控系统에 대한 질문이 있으시면:

1. 먼저 [MONITORING_COMPREHENSIVE.md] 확인
2. 관련 troubleshooting 문서 확인
3. 진단 로그 확인 (`logs/diagnosis_*/`)

---

**관리자**: Claude Sonnet
**최종 수정**: 2026-02-27
**버전**: 1.0.0
