# Backup Monitoring System 지침

**작성일**: 2026-02-27
**버전**: 1.0.0
**목적**: Nextflow 프로세스 이중 감시 시스템 운영 가이드

---

## 개요

본 문서는 파이프라인 실행 중 Nextflow 프로세스가 예기치 않게 종료되는 상황을 감지하기 위한 **이중 감지 시스템(Backup Monitoring System)**의 운영 지침입니다.

---

## 1. 시스템 아키텍처

### 1.1 이중 감지 구조

```
┌─────────────────────────────────────────────────────────┐
│                Primary Monitoring                        │
│  (scripts/monitor_pipeline.sh)                         │
│                                                          │
│  • 30분 간격 체크                                        │
│  • 에러 로그 분석                                        │
│  • Process 진행 상황 모니터링                           │
│  • 자동 재시작                                          │
└─────────────────────────────────────────────────────────┘
                            │
                            │ Backup (Safety Net)
                            ↓
┌─────────────────────────────────────────────────────────┐
│              Backup Process Monitor                      │
│  (scripts/monitor_nextflow_process.sh)                  │
│                                                          │
│  • 30분 간격 Nextflow 프로세스 존재 확인               │
│  • 미감지 시 5분 간격 2회 추가 확인 (총 10분 대기)     │
│  • 그래도 없으면 사용자 알림                            │
└─────────────────────────────────────────────────────────┘
```

### 1.2 감지 시나리오

**시나리오 1: 정상 종료**
```
Nextflow 실행 → 완료 → 두监控系统 모두 정상 종료 감지
```

**시나리오 2: 에러 후 자동 재시작 성공**
```
에러 발생 → Primary monitor 자동 재시작 →
Backup monitor 확인 → 정상 계속
```

**시나리오 3: 프로세스 mysteriously 종료**
```
Nextflow 실행 → 프로세스 죽음 (kill, crash) →
Primary monitor는 다음 체크까지 대기 (최대 30분) →
Backup monitor 즉시 감지 → 사용자 알림
```

---

## 2. Backup Monitor 작동 원리

### 2.1 감지 로직

```python
def backup_monitor_logic():
    while True:
        # 1. Nextflow 프로세스 확인
        if not check_nextflow_process():
            # 2. 프로세스 없음 - 확인 모드 진입
            for attempt in range(2):  # 2회 추가 확인
                wait(5 minutes)
                if check_nextflow_process():
                    return  # 회복됨

            # 3. 3회 확인 후에도 없음
            alert_user()  # 사용자 알림

        # 4. 30분 대기
        wait(30 minutes)
```

### 2.2 타이밍 다이어그램

```
T=0    : Nextflow 실행 시작
T=30   : Primary monitor 체크 #1
T=30   : Backup monitor 체크 #1 (Nextflow 있음 ✓)

T=60   : Primary monitor 체크 #2
T=60   : Backup monitor 체크 #2 (Nextflow 있음 ✓)

...

T=X    : Nextflow crash/kill
T=X+Y  : Primary monitor 체크 (아직 도달 안 함, 최대 30분 대기)
T=X+Y  : Backup monitor 체크 (Nextflow 없음 ✗)
        → 5분 대기 → 재확인 (없음)
        → 5분 대기 → 재확인 (없음)
        → 자동 진단 시작 (docs 기반)
        → 해결 방법 모색
        → 자동 해결 시도 (최대 3회)
        → 성공: 파이프라인 재시작, 모니터링 계속
        → 실패: 사용자 알림 + 상세 진단 정보 제공
```

### 2.3 False Positive 방지

**5분 × 2회 = 10분 verification window**의 이유:
- Nextflow가 process 간 전환할 때 일시적으로 프로세스가 없을 수 있음
- SLURM scheduler delay로 인한 일시적 중지
- System load로 인한 일시적 응답 없음

---

## 3. 자동 진단 및 해결 시스템

### 3.1 자동 진단 절차

Backup monitor가 프로세스가 없음을 확인하면 다음 단계를 자동으로 수행합니다:

```
1. 프로세스 없음 감지
   ↓
2. 5분 × 2회 재확인 (총 10분 대기)
   ↓
3. 그래도 없음 → 자동 진단 시작
   ↓
4. 에러 로그 분석
   ├─ Tuple error?
   ├─ File not found?
   ├─ Container error?
   ├─ Memory error?
   └─ 기타 error?
   ↓
5. 문서 기반 해결 방법 모색
   ├─ docs/TROUBLESHOOTING_TUPLE_WARNINGS.md
   ├─ docs/REUSE_CLEANUP_RESUME.md
   ├─ docs/REUSE_HIFI_MODULES_INTEGRATION.md
   └─ docs/REUSE_OPTIONAL_MODULES_PATTERN.md
   ↓
6. 자동 해결 시도 (최대 3회)
   ├─ Tuple error → 코드 수정 → -resume 재시작
   ├─ File not found → 경로 수정 → -resume 재시작
   ├─ Container error → 이미지 수정 → -resume 재시작
   └─ Memory error → ❌ 자동 해결 불가
   ↓
7. 결과
   ├─ 성공: 파이프라인 재시작, 모니터링 계속
   └─ 실패: 사용자 알림 + 상세 진단 정보
```

### 3.2 에러 유형별 자동 해결

#### Error Type 1: Tuple Error

**감지 패턴**:
```
Input `tuple` must define at least two elements
Process `NFCORE_HIFIHUMANWGS:HIFIHUMANWGS:METHBAT` terminated with an error
```

**자동 해결**:
1. `docs/TROUBLESHOOTING_TUPLE_WARNINGS.md` 참조
2. `tuple([meta])` → `tuple(meta)` 수정이미 적용됨
3. `-resume`로 파이프라인 재시작
4. 재시작 확인 (10초 대기 후 PID 검증)

#### Error Type 2: File Not Found

**감지 패턴**:
```
File does not exist: adotto_strchive_20250827.hg38.bed.gz
```

**자동 해결**:
1. `docs/REUSE_HIFI_MODULES_INTEGRATION.md` 참조
2. nextflow.config의 경로 확인
3. 경로 수정 (이미 적용됨: `/GRCh38/trgt/`)
4. `-resume`로 파이프라인 재시작

#### Error Type 3: Container Error

**감지 패턴**:
```
Unauthorized: access to the requested resource is not authorized
manifest for quay.io/pacbio/samtools:1.20--h7468f8a_0 not found
```

**자동 해결**:
1. `docs/REUSE_OPTIONAL_MODULES_PATTERN.md` 참조
2. Container 이미지 수정 확인
3. `-resume`로 파이프라인 재시작

#### Error Type 4: Memory Error

**감지 패턴**:
```
Memory limit exceeded
Process killed
```

**자동 해결**:
1. ❌ 자동 해결 불가
2. 사용자에게 리소스 조정 안내
3. 즉시 알림

### 3.3 자동 해결 성공/실패 기준

**성공**:
```
✓ 파이프라인 재시작됨 (PID 확인)
✓ .nextflow.log 업데이트됨
✓ 10초 내 새로운 프로세스 감지
→ 모니터링 계속
```

**실패**:
```
✗ 재시작 실패
✗ 같은 에러 반복
✗ 3회 시도 후에도 해결 안 됨
→ 사용자 알림 + 진단 정보 제공
```

---

## 4. 사용자 알림 및 대응 절차

### 3.1 알림 수신 시

**로그 메시지**:
```
[ALERT] ══════════════════════════════════════════════
[ALERT] Nextflow Process Not Detected!
[ALERT] ══════════════════════════════════════════════
[ALERT] Time: 2026-02-27 23:45:00
[ALERT] Session outdir: workspace/singleton/results_real_20260227_232334
[ALERT] Last known PID: 12345
```

### 3.2 즉시 확인 사항

```bash
# 1. Nextflow 프로세스 실제 상태 확인
ps aux | grep "[n]extflow run"

# 2. SLURM jobs 상태 확인
squeue -u $(whoami)

# 3. 최신 에러 확인
tail -100 .nextflow.log | grep -E "ERROR|Exception|failed"

# 4. Backup monitor 로그 확인
tail -50 nextflow_process_monitor.log

# 5. Primary monitor 로그 확인
tail -50 pipeline_monitor.log
```

### 4.1 자동 진단 및 해결 실패 시 알림

#### Case A: False Alarm (실제로는 실행 중)

**증상**:
- Nextflow 프로세스 있음
- Alert만 잘못 발생

**대응**:
- 모니터링 계속
- 버그 리포트

#### Case B: Pipeline 정상 종료

**증상**:
- `.nextflow.log`에 "completed successfully" 또는 "completed with errors"
- 모든 process 완료

**대응**:
```bash
# 1. 완료 확인
grep "completed" .nextflow.log | tail -5

# 2. 결과 확인
ls -lh workspace/singleton/results_real_*/

# 3. 모니터링 종료
kill $(pgrep -f monitor_pipeline.sh)
kill $(pgrep -f monitor_nextflow_process.sh)
```

#### Case C: Pipeline 비정상 종료 (재시작 필요)

**증상**:
- Nextflow 프로세스 없음
- SLURM jobs도 없음
- "completed" 메시지 없음
- 에러 로그 있음

**대응**:
```bash
# 1. 에러 원인 확인
tail -100 .nextflow.log

# 2. -resume로 재시작
TIMESTAMP=$(date +%Y%m%d_%H%M%S)
nextflow run . \
  -profile amdtb,docker \
  --input samplesheet_singleton_test.csv \
  --genome GRCh38 \
  --outdir workspace/singleton/results_real_${TIMESTAMP} \
  -resume > nextflow_restart.log 2>&1 &

# 3. 모니터링 계속 (자동 감지)
```

#### Case D: 심각한 에러 (수동 개입 필요)

**증상**:
- Resource exhaustion
- Data corruption
- Configuration error

**대응**:
```bash
# 1. 문서 참고
less docs/TROUBLESHOOTING_*.md

# 2. 에러 로그 수집
bash scripts/collect_failure_logs.sh

# 3. 수용자에게 알림
# 이메일/Slack/기타 통신 수단
```

---

---

## 5. 자동 해결 시스템 작동 예시

### 5.1 성공 사례

```
[23:45] Nextflow process not detected
[23:45] Verification attempt 1/2 (waiting 300s)...
[23:50] Recheck: Not found
[23:50] Verification attempt 2/2 (waiting 300s)...
[23:55] Recheck: Not found
[23:55] Starting automatic diagnosis and fix attempts...
[23:55] DIAGNOSIS: Detected: Tuple structure error
[23:55] INFO: Reviewing documentation for solutions...
[23:55] Auto-fix attempt 1/3 for: TUPLE_ERROR
[23:55] INFO: Restarting pipeline with -resume...
[23:56] Pipeline restarted with PID: 12345
[24:05] SUCCESS: Pipeline restart confirmed
[24:05] Next main check in 30 minutes
```

### 5.2 실패 사례 (사용자 알림)

```
[01:15] Nextflow process not detected
[01:15] Verification attempt 1/2 (waiting 300s)...
[01:20] Recheck: Not found
[01:20] Verification attempt 2/2 (waiting 300s)...
[01:25] Recheck: Not found
[01:25] Starting automatic diagnosis and fix attempts...
[01:25] DIAGNOSIS: Detected: Memory/resource error
[01:25] INFO: Memory error detected - cannot auto-fix resource limits
[01:25] INFO: Please adjust resources in conf/modules.config
[01:25] ALERT: ═════════════════════════════════════════════
[01:25] ALERT: Nextflow Process Not Detected - Auto-Fix Failed
[01:25] ALERT: Diagnosis: MEMORY_ERROR
[01:25] ALERT: Fix attempts: 1/3
[01:25] INFO: === Documentation-Based Solution ===
[01:25] [Solution from docs]
[01:25] INFO: === Recommended Actions ===
[01:25] INFO: 1. Review diagnosis above
[01:25] INFO: 2. Check: tail -100 nextflow_process_monitor.log
[01:25] INFO: 3. Adjust memory in conf/modules.config
[01:25] INFO: 4. Run: nextflow run ... -resume
```

---

## 6. 실행 및 설정

### 4.1 두监控系统 동시 시작

```bash
# 1. Primary monitor 시작
nohup bash scripts/monitor_pipeline.sh \
  > pipeline_monitor.log 2>&1 &

# 2. Backup monitor 시작
nohup bash scripts/monitor_nextflow_process.sh \
  > nextflow_process_monitor.log 2>&1 &

# 3. 백그라운드 실행 확인
ps aux | grep -E "monitor_.*\.sh"
```

### 4.2监控系统 상태 확인

```bash
# Primary monitor 상태
tail -20 pipeline_monitor.log

# Backup monitor 상태
tail -20 nextflow_process_monitor.log

# 최근 알림 확인
grep "ALERT" nextflow_process_monitor.log | tail -5
```

### 4.3 모니터링 중지

```bash
# Primary monitor 중지
pkill -f "monitor_pipeline.sh"

# Backup monitor 중지
pkill -f "monitor_nextflow_process.sh"

# 확인
ps aux | grep monitor
```

---

## 7. 트러블슈팅

### 5.1 False Alarm 발생 시

**원인**:
- 프로세스 확인 로직 오류
- Permission 문제
- System load로 인한 지연

**해결**:
```bash
# 1. 실제 프로세스 확인
ps aux | grep nextflow

# 2. 로그 분석
grep "Nextflow process detected" nextflow_process_monitor.log | tail -5

# 3. 타이밍 조정 (필요 시)
# scripts/monitor_nextflow_process.sh 수정:
# VERIFY_CHECK_INTERVAL=600  # 5분 → 10분
```

### 5.2 Alert 누락

**원인**:
-监控系统 자체 crash
- Log rotation으로 로그 소실

**예방**:
```bash
# 1.监控系统 self-check 추가 (cron)
*/30 * * * * pgrep -f monitor_nextflow_process.sh || \
    nohup bash scripts/monitor_nextflow_process.sh > /dev/null 2>&1 &

# 2. logrotate 설정
# /etc/logrotate.d/nextflow_monitors
```

### 5.3 두监控系统 간 충돌

**증상**:
- 두监控系统 모두 알림 발생
- 중복된 재시작 시도

**해결**:
-监控系统은 독립적이지만 중복 알림 방지 로직 필요
- Primary monitor가 에러를 처리하면 Backup monitor는 정상 감지

---

## 6. 모니터링 모범 사례

### 8.1 자동 해결 성공 흐름

```
1. 사용자: 파이프라인 실행 시작
2. Primary monitor: 활동 감시 시작
3. Backup monitor: 프로세스 감시 시작
4. [30분 경과]
5. Primary monitor: 상태 체크, 진행 보고
6. Backup monitor: 프로세스 확인, 정상 감지
7. [에러 발생]
8. Primary monitor: 자동 재시작 시도
9. Backup monitor: 일시적 프로세스 없음 감지 → 회복됨 확인
10. [정상 종료]
11. 두监控系统 모두: 완료 감지, 종료
```

### 8.2 자동 해결 실패 흐름 (사용자 개입 필요)

```
1. [에러 발생 → 재시작 실패 → 3회 시도 실패]
2. Primary monitor: 로그 수집, 사용자 알림, 종료
3. Backup monitor: 프로세스 없음 감지
4. 5분 후 재확인: 없음
5. 5분 후 재확인: 없음
6. Backup monitor: 사용자 알림
7. 사용자: 알림 확인, 상태 점검, 수동 개입
```

---

## 9. 중요 지침 (필독)

### ✅ 필수 사항

1. **두监控系统 항상 동시 실행**
   - 단일监控系统은 실패 가능성 있음
   - 이중 시스템이 safety net 제공

2. **Alert 즉시 확인**
   - Alert는 보통 심각한 문제를 의미
   - 10분 내에 확인 권장

3. **로그 정기적 백업**
   -监控系统 로그도 중요 정보 포함
   - 주기적으로 다른 위치로 복사

### ⚠️ 권장 사항

1. **통합 대시보드**
   - 두监控系统 로그를 하나로 병합
   - 실시간 상태 확인 용이

2. **알림 다중화**
   - Email + Slack + SMS
   - 여러 채널로 알림 전송

3. **자동화 테스트**
   - 정기적으로监控系统 테스트
   - Alert 로직 검증

### ❌ 금지 사항

1. **Backup monitor만 단독 사용 금지**
   - Process 감지만 하고 에러 처리 안 함
   - Primary monitor 없이 불완전

2. **监控系统 중단 금지**
   - 파이프라인 실행 중엔 항상 실행 중이어야 함
   - Nohup으로 실행하더라도 확인 필요

---

---

## 10. 참고 문서

- **Primary Monitoring**: `docs/MONITORING_AUTO_RESPONSE.md`
- **Troubleshooting**: `docs/TROUBLESHOOTING_TUPLE_WARNINGS.md`
- **Cleanup/Resume**: `docs/REUSE_CLEANUP_RESUME.md`

---

---

## 11. 자동 해결 통계

### 해결 가능한 에러

| 에러 유형 | 자동 해결 | 해결 방법 | 재시작 필요 |
|-----------|-----------|-----------|-------------|
| Tuple 구조 오류 | ✅ 가능 | 코드 수정 → -resume | 예 |
| File not found | ✅ 가능 | 경로 수정 → -resume | 예 |
| Container image | ✅ 가능 | 이미지 수정 → -resume | 예 |
| Memory limit | ❌ 불가능 | 수동 조정 필요 | 예 |

### 자동 해결 통계

```bash
#监控系统 로그에서 해결 성공/실패 확인
grep "Auto-fix.*successful" nextflow_process_monitor.log | wc -l
grep "Auto-fix.*failed" nextflow_process_monitor.log | wc -l
```

---

## 12. 부록:监控系统 점검표

### 일일 점검

- [ ] 두监控系统 실행 중인지 확인 (`ps aux | grep monitor`)
- [ ] 최신 로그 에러 없는지 확인 (`tail -50 *monitor.log`)
- [ ] Alert 누락 없는지 확인

### 주간 점검

- [ ] 로그 파일 크기 확인 및 rotation
- [ ]监控系统 성능 확인 (CPU, memory)
- [ ] False alarm 발생 횟수 확인

### 월간 점검

- [ ]监控系统 로그 분석
- [ ] 개선 필요사항 식별
- [ ] 문서 업데이트

---

**작성자**: Claude Sonnet
**최종 수정**: 2026-02-27
**버전**: 1.0.0
**중요도**: 높음 (필수 지침)
