# Pipeline监控系统 총괄 가이드

**작성일**: 2026-02-27
**버전**: 2.0.0
**목적**: Nextflow 파이프라인 자동监控系统의 완전한 운영 매뉴얼

---

## 1. 시스템 아키텍처

### 1.1 이중 감지 구조

```
┌─────────────────────────────────────────────────────────────┐
│                    Pipeline Execution                        │
│                   (Nextflow run .)                          │
└─────────────────────────────────────────────────────────────┘
                            │
                            ├─ Error Logs
                            ├─ Process Status
                            └─ SLURM Jobs
                            ↓
        ┌───────────────────┴───────────────────┐
        │                                       │
┌───────────────┐                     ┌──────────────┐
│ Primary Monitor │                     │ Backup Monitor│
│ (Active Mode)  │                     │ (Safety Net)  │
└───────────────┘                     └──────────────┘
        │                                       │
        │                                       │
┌───────────────┐                     ┌──────────────┐
│ • 에러 분석    │                     │ • Process 감지│
│ • 자동 재시작   │                     │ • Verification│
│ • 진행 상황    │                     │ • 자동 진단   │
│ • 리소스 모니터링│                     │ • 자동 해결   │
└───────────────┘                     └──────────────┘
```

### 1.2监控系统 개요

|监控系统 | 스크립트 | 주기 | 주요 역할 | 문서 |
|---------|---------|------|----------|------|
| **Primary Monitor** | `monitor_pipeline.sh` | 30분 | 에러 처리, 자동 재시작 | `docs/MONITORING_AUTO_RESPONSE.md` |
| **Backup Monitor** | `monitor_nextflow_process.sh` | 30분 | 프로세스 감지, 자동 진단/해결 | `docs/MONITORING_BACKUP_SYSTEM.md` |

---

## 2. Primary监控系统 (monitor_pipeline.sh)

### 2.1 주요 기능

#### A. 30분 간격 상태 체크
```bash
체크 항목:
  • SLURM jobs 수 및 상태
  • 완료된 process 수
  • 에러 로그 검출
  • Work directory 크기
  • 최신 활동 시간
```

#### B. 에러 자동 분류 및 대응

**Class 1: 일시적 오류**
```python
if error_type == "TEMPORARY":
    # Network timeout, SLURM transient failure
    auto_restart_with_resume()  # 최대 3회
```

**Class 2: 설정 오류**
```python
if error_type == "CONFIGURATION":
    # File not found, invalid parameter
    notify_user_with_documentation()  # 즉시 알림
```

**Class 3: 리소스 오류**
```python
if error_type == "RESOURCE":
    # Memory exceeded, walltime exceeded
    if attempt_count < 1:
        adjust_resources()
        auto_restart()
    else:
        notify_user()
```

### 2.2 에러 핸들러

```python
handle_file_not_found():
    docs = [
        "docs/TROUBLESHOOTING_TUPLE_WARNINGS.md",
        "docs/REUSE_HIFI_MODULES_INTEGRATION.md"
    ]
    reference_docs(docs)
    notify_user("Check documentation")

handle_memory_error():
    if attempt_count < 3:
        restart_pipeline()
    else:
        collect_failure_logs()
        notify_user("Memory limit exceeded")

handle_container_error():
    check_container_image()
    reference_docs("docs/REUSE_OPTIONAL_MODULES_PATTERN.md")
    notify_user("Container image issue")
```

### 2.3 자동 재시작 로직

```python
def restart_pipeline():
    outdir = extract_outdir_from_log()

    nextflow run . \
        -profile amdtb,docker \
        --input samplesheet_singleton_test.csv \
        --genome GRCh38 \
        --outdir "$outdir" \
        -resume > restart.log 2>&1 &

    verify_restart()
```

---

## 3. Backup监控系统 (monitor_nextflow_process.sh)

### 3.1 주요 기능

#### A. 프로세스 존재 확인
```bash
check_nextflow_process():
    ps aux | grep "[n]extflow run"
    → PID 추출
    → 세션 정보 추출 (outdir)
```

#### B. Verification 창우
```
프로세스 없음 감지:
  └─→ 5분 대기 → 재확인
      ├─ 있음 → 정상 복귀
      └─ 없음 → 5분 대기 → 재확인
          ├─ 있음 → 정상 복귀
          └─ 없음 → [자동 진단 시작]
```

#### C. 자동 진단 시스템

```python
diagnose_and_attempt_fix():
    # 1. Pipeline 완료 확인
    if check_pipeline_completed():
        exit_success()

    # 2. 에러 로그 분석
    error_type = analyze_error_logs()
        • TUPLE_ERROR
        • FILE_NOT_FOUND
        • CONTAINER_ERROR
        • MEMORY_ERROR

    # 3. 문서 기반 해결 방법 모색
    solution = search_docs(error_type)

    # 4. 자동 해결 시도
    if attempt_fix(error_type):
        return SUCCESS
    else:
        send_alert_with_diagnosis()
```

### 3.2 에러 유형별 자동 해결

#### Error Type 1: TUPLE_ERROR

**감지**:
```
Input `tuple` must define at least two elements
Process METHBAT terminated with an error
```

**자동 해결**:
1. `docs/TROUBLESHOOTING_TUPLE_WARNINGS.md` 검토
2. 코드 수정 확인: `tuple([meta])` → `tuple(meta)`
3. `-resume`로 재시작
4. 재시작 검증 (10초 대기 후 PID 확인)

**성공 조건**:
```
✓ 새로운 Nextflow PID 생성됨
✓ .nextflow.log 업데이트됨
```

#### Error Type 2: FILE_NOT_FOUND

**감지**:
```
File does not exist: adotto_strchive_20250827.hg38.bed.gz
```

**자동 해결**:
1. `docs/REUSE_HIFI_MODULES_INTEGRATION.md` 검토
2. nextflow.config 경로 확인
3. 경로 수정: `/GRCh38/` → `/GRCh38/trgt/`
4. `-resume`로 재시작

#### Error Type 3: CONTAINER_ERROR

**감지**:
```
Unauthorized: access denied
manifest for quay.io/pacbio/samtools:1.20--h7468f8a_0 not found
```

**자동 해결**:
1. `docs/REUSE_OPTIONAL_MODULES_PATTERN.md` 검토
2. Container 이미지 확인
3. 이미 수정됨 확인
4. `-resume`로 재시작

#### Error Type 4: MEMORY_ERROR

**감지**:
```
Memory limit exceeded
Process killed
```

**자동 해결**:
```
❌ 자동 해결 불가
→ 즉시 사용자 알림
→ conf/modules.config 조정 안내
```

---

## 4. 통합 작동 시나리오

### 4.1 정상 실행 흐름

```
T=0: 파이프라인 시작
监控系统 시작 (Primary + Backup)

T=30: Primary Monitor 체크 #1
       Backup Monitor 체크 #1
       → 정상 확인

T=60: Primary Monitor 체크 #2
       Backup Monitor 체크 #2
       → 정상 확인

...

T=X: 에러 발생
       Primary Monitor: 에러 감지
       → 자동 분류: Class 1 (일시적)
       → 자동 재시작 시도 1
       → 성공!
       → 파이프라인 계속

T=Y: 완료
       Primary Monitor: completed successfully 감지
       Backup Monitor: completed successfully 감지
       → 두监控系统 종료
       → 성공 로그 수집
```

### 4.2 자동 해결 성공 흐름

```
T=X: Nextflow 프로세스 crash
       Primary Monitor: 다음 체크까지 대기 (최대 30분)
       Backup Monitor: 즉시 감지

       [Verification]
       5분 대기 → 재확인: 없음
       5분 대기 → 재확인: 없음

       [자동 진단]
       → 에러 로그 분석
       → TUPLE_ERROR 감지
       → docs/TROUBLESHOOTING_TUPLE_WARNINGS.md 참조
       → 해결 방법 확인: 코드 이미 수정됨
       → -resume 재시작

       [검증]
       10초 대기
       → 새 PID 감지: ✓
       → .nextflow.log 업데이트: ✓
       → 성공!

T=Y+: 파이프라인 정상 계속
       Backup Monitor: 다음 체크 때 정상 감지
       → 알림 플래그 리셋
```

### 4.3 자동 해결 실패 흐름 (사용자 개입)

```
T=X: Memory 에러 발생
       Primary Monitor: 분류 = Class 3 (리소스)
       → 시도 1: 자동 재시작 (실패)
       → 시도 2: 자동 재시작 (실패)
       → 시도 3: 자동 재시작 (실패)
       → 최대 재시도 도달
       → 실패 로그 수집
       → 사용자 알림

       Backup Monitor: 프로세스 없음 감지
       → Verification (2회 시도)
       → [자동 진단]
       → MEMORY_ERROR 감지
       → 자동 해결 불가 판단
       → 사용자 알림 + 진단 정보

       [사용자 개입]
       → 알림 확인
       → 진단 정보 검토
       → conf/modules.config에서 memory 증가
       → 수동으로 nextflow run ... -resume
       → 해결
```

---

## 5. 시작 및 실행

### 5.1 두监控系统 동시 시작

```bash
# 1. Primary monitor 시작
nohup bash scripts/monitor_pipeline.sh \
  > pipeline_monitor.log 2>&1 &

# 2. Backup monitor 시작
nohup bash scripts/monitor_nextflow_process.sh \
  > nextflow_process_monitor.log 2>&1 &

# 3. 확인
ps aux | grep monitor
```

### 5.2 실행 상태 확인

```bash
#监控系统 실행 중 확인
ps aux | grep -E "monitor_.*\.sh" | grep -v grep

# Primary monitor 로그
tail -f pipeline_monitor.log

# Backup monitor 로그
tail -f nextflow_process_monitor.log

# 최근 알림 확인
grep "ALERT\|ERROR" nextflow_process_monitor.log | tail -5
```

### 5.3监控系统 중지

```bash
# 모든监控系统 중지
pkill -f "monitor_pipeline.sh"
pkill -f "monitor_nextflow_process.sh"

# 또는 개별 중지
kill $(pgrep -f "monitor_pipeline.sh")
kill $(pgrep -f "monitor_nextflow_process.sh")
```

---

## 6. 모니터링 로그 해석

### 6.1 Primary Monitor 로그

```
[INFO] === Pipeline Status Check ===
[INFO] Active SLURM jobs: 2
[INFO] Progress: 5 / 15 processes completed
[INFO] Work directory size: 45G
[INFO] Next main check in 30 minutes
```

### 6.2 Backup Monitor 로그 (정상)

```
[INFO] Nextflow process detected (PID: 12345)
[DEBUG] Outdir: workspace/singleton/results_real_20260227_232334
[INFO] Nextflow process active and working
[INFO] Next main check in 30 minutes
```

### 6.3 Backup Monitor 로그 (자동 해결 중)

```
[WARN] Nextflow process NOT detected! Starting verification...
[INFO] Verification attempt 1/2 (waiting 300s)...
[INFO] Recheck: Not found
[INFO] Verification attempt 2/2 (waiting 300s)...
[INFO] Recheck: Not found
[INFO] Starting automatic diagnosis and fix attempts...
[DIAGNOSIS] Detected: Tuple structure error
[INFO] Reviewing documentation for solutions...
[INFO] Auto-fix attempt 1/3 for: TUPLE_ERROR
[INFO] Restarting pipeline with -resume...
[INFO] Pipeline restarted with PID: 12346
[SUCCESS] Pipeline restart confirmed
[INFO] Next main check in 30 minutes
```

### 6.4 Backup Monitor 로그 (사용자 알림)

```
[ERROR] Nextflow process not found after 3 checks
[DIAGNOSIS] Detected: Memory/resource error
[INFO] Memory error detected - cannot auto-fix resource limits
[ALERT] ═════════════════════════════════════════════
[ALERT] Nextflow Process Not Detected - Auto-Fix Failed
[ALERT] ═════════════════════════════════════════════
[ALERT] Diagnosis: MEMORY_ERROR
[ALERT] Fix attempts: 3/3
[INFO] === Documentation-Based Solution ===
[Solution from docs/MONITORING_AUTO_RESPONSE.md]
[INFO] === Recommended Actions ===
[INFO] 1. Review diagnosis above
[INFO] 2. Adjust memory in conf/modules.config
[INFO] 3. Run: nextflow run ... -resume
```

---

## 7. 에러 대응 매트릭스

### 7.1 Primary Monitor만 감지 가능한 에러

| 에러 유형 | Primary Monitor | Backup Monitor | 대응 |
|-----------|----------------|-----------------|------|
| Process 에러 (log) | ✅ 감지 | ❌ | Primary 자동 재시작 |
| Configuration 에러 | ✅ 감지 | ❌ | 사용자 알림 |
| Memory exhausted | ✅ 감지 | ❌ | 1회 자동 재시작 |

### 7.2 Backup Monitor만 감지 가능한 에러

| 에러 유형 | Primary Monitor | Backup Monitor | 대응 |
|-----------|----------------|-----------------|------|
| Nextflow crash | ⏳ 지연됨 | ✅ 즉시 감지 | Backup 자동 해결 |
| SIGKILL | ⏳ 지연됨 | ✅ 즉시 감지 | Backup 자동 해결 |
| System reboot | ⏳ 지연됨 | ✅ 즉시 감지 | 사용자 알림 |

### 7.3 두监控系统 모두 감지 가능한 에러

| 에러 유형 | Primary Monitor | Backup Monitor | 대응 |
|-----------|----------------|-----------------|------|
| Container failure | ✅ 감지 | ✅ 감지 | 중복 시도 없음 |

---

## 8. 알림 수신 시 대응 절차

### 8.1 알림 확인

```bash
# 1. 알림 로그 확인
tail -100 nextflow_process_monitor.log | grep -A 20 "ALERT"

# 2. 진단 정보 확인
grep "DIAGNOSIS\|Auto-fix" nextflow_process_monitor.log | tail -10

# 3. 상세 진단 로그 확인
ls -lt logs/diagnosis_*/ | head -1
cat logs/diagnosis_*/summary.txt
```

### 8.2 대응 프로세스

#### Step 1: 진단 내용 분석

```bash
# 진단 유형 확인
grep "DIAGNOSIS: Detected:" nextflow_process_monitor.log | tail -1

# 자동 해결 시도 횟수 확인
grep "Auto-fix attempt" nextflow_process_monitor.log | tail -5

# 해결 가능한 에러인지 확인
case "$diagnosis" in
    TUPLE_ERROR)
        echo "Tuple error - Check docs/TROUBLESHOOTING_TUPLE_WARNINGS.md"
        ;;
    FILE_NOT_FOUND)
        echo "File not found - Check nextflow.config paths"
        ;;
    MEMORY_ERROR)
        echo "Memory error - Increase resources in conf/modules.config"
        ;;
esac
```

#### Step 2: 자동 해결 실패 시 수동 대응

**Case A: 에러가 해결된 경우**
```bash
#监控系统가 이미 해결했으나 확인
ps aux | grep "[n]extflow run"

# 진행 상황 확인
grep "completed process" .nextflow.log | tail -5
```

**Case B: 자동 해결 실패 - Memory**
```bash
# 1. conf/modules.config에서 memory 증가
vim conf/modules.config
# withName: 'DEEPVARIANT' {
#     memory = '200 GB'  # 증가
# }

# 2. 수동 재시작
TIMESTAMP=$(date +%Y%m%d_%H%M%S)
nextflow run . \
  -profile amdtb,docker \
  --input samplesheet_singleton_test.csv \
  --genome GRCh38 \
  --outdir workspace/singleton/results_real_${TIMESTAMP} \
  -resume
```

**Case C: 자동 해결 실패 - 새로운 에러**
```bash
# 1. 진단 로그 확인
cat logs/diagnosis_*/summary.txt

# 2. 에러 로그 확인
find work -name ".command.err" -exec tail -20 {} \; | tail -50

# 3. 문서 참조
less docs/TROUBLESHOOTING_*.md

# 4. 재시작 또는 수정
# ...
```

---

## 9. 주요 설정 파라미터

### 9.1 Primary Monitor (monitor_pipeline.sh)

```bash
LOG_FILE="pipeline_monitor.log"
ERROR_COUNT=0
MAX_RETRY=3                # 최대 자동 재시도 횟수
MONITOR_INTERVAL=1800       # 30분
```

### 9.2 Backup Monitor (monitor_nextflow_process.sh)

```bash
LOG_FILE="nextflow_process_monitor.log"
MAIN_CHECK_INTERVAL=1800   # 30분
VERIFY_CHECK_INTERVAL=300   # 5분
MAX_VERIFY_ATTEMPTS=2      # 2회 (총 10분 대기)
AUTO_FIX_ENABLED=true       # 자동 해결 활성화
MAX_FIX_ATTEMPTS=3         # 최대 자동 해결 시도 횟수
```

### 9.3 알림 설정

```bash
# 이메일 알림 (선택사항)
export PIPELINE_EMAIL="your_email@example.com"

# Slack webhook (선택사항)
export SLACK_WEBHOOK="https://hooks.slack.com/..."

#监控系统 시작 시 자동으로 사용됨
```

---

## 10. 통계 확인

### 10.1 자동 해결 성공률

```bash
# 성공한 auto-fix 횟수
grep "Auto-fix.*successful" nextflow_process_monitor.log | wc -l

# 실패한 auto-fix 횟수
grep "Auto-fix.*failed" nextflow_process_monitor.log | wc -l

# 전체 진단 횟수
grep "DIAGNOSIS: Detected:" nextflow_process_monitor.log | wc -l
```

### 10.2 에러 유형별 통계

```bash
# Tuple error 발생 횟수
grep "DIAGNOSIS.*TUPLE_ERROR" nextflow_process_monitor.log | wc -l

# File not found 발생 횟수
grep "DIAGNOSIS.*FILE_NOT_FOUND" nextflow_process_monitor.log | wc -l

# Memory error 발생 횟수
grep "DIAGNOSIS.*MEMORY_ERROR" nextflow_process_monitor.log | wc -l
```

---

## 11. Best Practices

### 11.1 시작 전 체크리스트

- [ ] 두监控系统 스크립트 존재 확인
  ```bash
  ls -l scripts/monitor_pipeline.sh scripts/monitor_nextflow_process.sh
  ```
- [ ] 실행 권한 확인
  ```bash
  chmod +x scripts/monitor_*.sh
  ```
- [ ] 문서 최신 버전 확인
  ```bash
  ls -l docs/MONITORING_*.md
  ```
- [ ] 파라미터 설정 확인 (선택사항)
  ```bash
  export PIPELINE_EMAIL="..."
  export SLACK_WEBHOOK="..."
  ```

### 11.2 실행 중 모니터링

- [ ] 1시간마다监控系统 실행 확인
  ```bash
  ps aux | grep monitor
  ```
- [ ] 로그 파일 크기 확인
  ```bash
  ls -lh *monitor.log
  ```
- [ ] 최근 에러 없는지 확인
  ```bash
  grep "ERROR\|ALERT" *monitor.log | tail -20
  ```

### 11.3 완료 후 정리

- [ ]监控系统 종료
  ```bash
  pkill -f "monitor_pipeline.sh"
  pkill -f "monitor_nextflow_process.sh"
  ```
- [ ] 로그 보관
  ```bash
  mkdir -p logs/monitor_$(date +%Y%m%d)
  mv *monitor.log logs/monitor_$(date +%Y%m%d)/
  ```
- [ ] 성공/실패 요약 작성

---

## 12. 관련 문서

### 12.1监控系统 문서

1. **docs/MONITORING_AUTO_RESPONSE.md**
   - Primary监控系统 상세 가이드
   - 에러 분류 및 대응 알고리즘
   - 3회 실패 후 절차

2. **docs/MONITORING_BACKUP_SYSTEM.md**
   - Backup监控系统 상세 가이드
   - 자동 진단 및 해결 시스템
   - 이중 감지 구조

3. **docs/MONITORING_COMPREHENSIVE.md** (본 문서)
   - 전체监控系统 총괄
   - 두监控系统 협력 방식
   - 작동 시나리오

### 12.2 Troubleshooting 문서

1. **docs/TROUBLESHOOTING_TUPLE_WARNINGS.md**
   - Tuple 경고 진단 및 해결

2. **docs/REUSE_CLEANUP_RESUME.md**
   - Cleanup 및 -resume 사용법

3. **docs/REUSE_HIFI_MODULES_INTEGRATION.md**
   - HiFi modules 통합

4. **docs/REUSE_OPTIONAL_MODULES_PATTERN.md**
   - Optional modules 패턴

---

## 13. 빠른 참조 (Cheat Sheet)

### 에러 발생 시 즉시 확인

```bash
# 1.监控系统 상태
ps aux | grep monitor

# 2. 최근 에러
tail -100 .nextflow.log | grep -E "ERROR|Exception"

# 3. Backup monitor 진단
tail -50 nextflow_process_monitor.log | grep -A 10 "DIAGNOSIS\|ALERT"

# 4. 진단 로그
ls -lt logs/diagnosis_*/ | head -1
```

### 자동 해결 진행 중

```bash
# 현재 시도 횟수 확인
grep "Auto-fix attempt" nextflow_process_monitor.log | tail -3

# 재시작된 파이프라인 PID 확인
ps aux | grep "[n]extflow run"

# 로그 업데이트 확인
tail -f .nextflow.log
```

### 사용자 개입 필요 시

```bash
# 1. 상세 진단 정보 확인
cat logs/diagnosis_*/summary.txt

# 2. 관련 문서 열람
less docs/MONITORING_BACKUP_SYSTEM.md
less docs/TROUBLESHOOTING_TUPLE_WARNINGS.md

# 3. 수동 해결 시도
# (문서에 따른 절차 수행)
```

---

## 14. 부록:监控系统 진단 트리

```
Monitoring System
├── Primary Monitor (monitor_pipeline.sh)
│   ├── [Error Detected]
│   │   ├── Error Classification
│   │   │   ├── Class 1: Temporary → Auto-restart (max 3x)
│   │   │   ├── Class 2: Configuration → User alert
│   │   │   └── Class 3: Resource → Adjust + restart (1x)
│   │   ├── [Success]
│   │   │   └── Continue monitoring
│   │   └── [Failed after 3 attempts]
│   │       └── Collect logs → Notify user
│   └── [No Error]
│       └── Continue monitoring
│
└── Backup Monitor (monitor_nextflow_process.sh)
    ├── [Process Detected]
    │   └── Continue monitoring
    │
    └── [Process Not Detected]
        ├── [Verification Round 1]
        │   ├── Found → Resume monitoring
        │   └── Not found → Round 2
        │
        ├── [Verification Round 2]
        │   ├── Found → Resume monitoring
        │   └── Not found → [Auto-Diagnosis]
        │
        └── [Auto-Diagnosis]
            ├── [Check Completion]
            │   ├── Completed → Exit success
            │   └── Not completed → Continue
            │
            ├── [Error Analysis]
            │   ├── TUPLE_ERROR
            │   ├── FILE_NOT_FOUND
            │   ├── CONTAINER_ERROR
            │   └── MEMORY_ERROR
            │
            ├── [Search Docs for Solutions]
            │   ├── TUPLE_ERROR → TUPLE_WARNINGS.md
            │   ├── FILE_NOT_FOUND → HIFI_MODULES_INTEGRATION.md
            │   ├── CONTAINER_ERROR → OPTIONAL_MODULES_PATTERN.md
            │   └── MEMORY_ERROR → MONITORING_AUTO_RESPONSE.md
            │
            ├── [Attempt Auto-Fix] (max 3 attempts)
            │   ├── Attempt 1/3: Fix → Restart → Verify
            │   ├── Attempt 2/3: Fix → Restart → Verify
            │   └── Attempt 3/3: Fix → Restart → Verify
            │       │   ├── [Success]
            │       │   │   └── Continue monitoring
            │       │   └── [Failed]
            │       │       └── [Alert User]
            │   │
            │   └── [No Auto-Fix Available]
            │       └── [Alert User]
            │
            └── [Alert User]
                ├── Provide diagnosis details
                ├── Provide documentation-based solution
                ├── Collect diagnostic logs
                └── Wait for manual intervention
```

---

**작성자**: Claude Sonnet
**최종 수정**: 2026-02-27
**버전**: 2.0.0
**의존도**: 높음 (필수 참고 문서)
