# Pipeline 모니터링 시스템 설정 완료 보고서

**설정 일시**: 2026-02-28 10:33
**목적**: 30분 주기 자동 모니터링 및 에러 자동 대응

---

## ✅ 설정 완료

### 모니터링 시스템 구성

| 구성 요소 | 상태 | PID | 로그 파일 |
|----------|------|-----|----------|
| **Primary Monitor** | ✅ 실행 중 | 1246499 | `logs/pipeline_monitor.log` |
| **Backup Monitor** | ✅ 실행 중 | 1246551 | `logs/nextflow_process_monitor.log` |

---

## 📊 모니터링 기능

### Primary Monitor (30분 주기)

**감시 항목**:
1. **SLURM 작업 상태** - 실행/대기 작업 수 확인
2. **Work directory 활동** - 최근 60분 파일 수정 확인
3. **에러 감지** - nextflow.log, .exitcode 파일 확인
4. **Stuck 작업 감지** - 3시간 이상 실행 중인 작업 확인

**자동 대응**:

| 에러 유형 | 대응 방식 | 참고 문서 |
|-----------|----------|-----------|
| **TUPLE_ERROR** | 자동 resume (최대 3회) | `docs/GUIDE_troubleshooting.md` |
| **FILE_NOT_FOUND** | docs 확인 후 사용자 요청 | `docs/GUIDE_module_integration.md` |
| **MEMORY_ERROR** | 리소스 조정 안내 | `docs/GUIDE_troubleshooting.md` |
| **CONTAINER_ERROR** | 자동 resume (최대 3회) | `docs/GUIDE_optional_modules.md` |
| **NETWORK_ERROR** | 자동 resume (최대 3회) | - |

### Backup Monitor (30분 주기)

**감시 항목**:
1. **Nextflow 프로세스 감지** - Java process 확인
2. **2차 검증** - SLURM 작업 또는 work directory 활동 확인
3. **종료 감지 시 자동 진단** - diagnosis report 생성

**자동 대응**:
- Nextflow 종료 확인 시 자동 진단 실행
- Resume 명령어 준비 (사용자 승인 후 실행)

---

## 🎯 타겟 모듈

**주요 모니터링 대상**:
```
DEEPVARIANT → HIPHASE → PBSTARPHASE → METHBAT → PHARMCAT
```

**현재 실행 중**: `DEEPVARIANT` (Job 462032)

---

## 📁 생성된 스크립트

| 스크립트 | 용도 | 사용법 |
|----------|------|--------|
| `scripts/monitor_pipeline.sh` | Primary monitor daemon | 자동 실행 |
| `scripts/monitor_nextflow_process.sh` | Backup monitor daemon | 자동 실행 |
| `scripts/start_monitoring.sh` | 모니터링 시작 | `bash scripts/start_monitoring.sh` |
| `scripts/stop_monitoring.sh` | 모니터링 중지 | `bash scripts/stop_monitoring.sh` |
| `scripts/check_monitoring.sh` | 상태 확인 | `bash scripts/check_monitoring.sh` |

---

## 🔍 모니터링 로그 확인

```bash
# 실시간 로그 확인
tail -f logs/pipeline_monitor.log

# 알림 로그 확인
tail -f logs/pipeline_alerts.log

# 백업 모니터 로그 확인
tail -f logs/nextflow_process_monitor.log

# 진단 리포트 확인
ls -lt logs/diagnosis_*/
```

---

## 🚨 에러 발생 시 대응 절차

### 1. 자동 복구 가능한 에러

다음 경우 자동으로 -resume으로 재시작 (최대 3회):
- Tuple 구조 오류
- Container 이미지 오류
- 네트워크 타임아웃

### 2. 사용자 개입 필요한 에러

다음 경우 docs 확인 후 사용자에게 알림:
- 파일 없음 (Reference 파일)
- 메모리 부족
- 알 수 없는 에러

### 3. Resume 보장

- **Cache hit 보장**: -resume 사용으로 완료된 upstream task 재실행 방지
- **효율성 중시**: 실패한 task만 재실행
- **최대 3회 자동 재시도**: 그 이후 사용자 확인 요청

---

## 📋 모니터링 상태 확인

### 빠른 확인

```bash
# 상태 한눈에 보기
bash scripts/check_monitoring.sh

# SLURM 작업 확인
squeue -u $(whoami)

# Nextflow 프로세스 확인
ps aux | grep "java.*nextflow.*26.01.1-edge-one.jar" | grep -v grep

# 최근 로그 확인
tail -20 logs/pipeline_monitor.log
```

---

## 🎯 다음 단계

### Pipeline 완료 후

1. **실제 도구 실행 결과 확인**:
   - PBSTARPHASE: `workspace/singleton/*/pbstarphase/*.json`
   - METHBAT: `workspace/singleton/*/methbat/*.profile.tsv`
   - PHARMCAT: `workspace/singleton/*/pharmcat/*.html`

2. **문서 업데이트**:
   - `docs/CODE_LOG.md` - 완료 기록
   - `docs/archive/completion/real_tool_implementation.md` - 실제 실행 결과

3. **모니터링 중지**:
   ```bash
   bash scripts/stop_monitoring.sh
   ```

---

## 📝 참고 문서

- **[MONITORING_COMPREHENSIVE.md](docs/MONITORING_COMPREHENSIVE.md)** - 전체 모니터링 시스템 개요
- **[MONITORING_AUTO_RESPONSE.md](docs/MONITORING_AUTO_RESPONSE.md)** - Primary monitor 상세
- **[MONITORING_BACKUP_SYSTEM.md](docs/MONITORING_BACKUP_SYSTEM.md)** - Backup monitor 상세
- **[GUIDE_troubleshooting.md](docs/GUIDE_troubleshooting.md)** - 트러블슈팅 가이드
- **[GUIDE_testing.md](docs/GUIDE_testing.md)** - Resume 사용 가이드

---

## ✅ 체크리스트

- [x] Primary monitor 실행 중
- [x] Backup monitor 실행 중
- [x] 타겟 모듈 설정 완료 (PBSTARPHASE, METHBAT, PHARMCAT)
- [x] 에러 분류 기능 구현 완료
- [x] 자동 복구 기능 구현 완료 (최대 3회)
- [x] Docs 참조 기능 구현 완료
- [x] Resume 보장 기능 구현 완료
- [x] 모니터링 로그 설정 완료
- [x] 상태 확인 스크립트 생성 완료

---

**작성자**: Claude Sonnet
**설정 완료**: 2026-02-28 10:33
**다음 모니터링 체크**: 2026-02-28 11:03 (30분 후)
