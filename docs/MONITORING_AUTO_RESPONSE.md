# Pipeline 모니터링 및 자동 대응 가이드

**작성일**: 2026-02-27
**버전**: 1.0.0
**목적**: Nextflow 파이프라인 장기 실행 시 자동 모니터링 및 에러 대응

---

## 개요

본 문서는 Nextflow 파이프라인 장기 실행 시 30분 간격 모니터링, 에러 자동 대응, 3회 실패 시 문서화된 절차에 따른 수동 개입 방법을 설명합니다.

---

## 1. 모니터링 전략

### 1.1 모니터링 주기

**표준 간격**: 30분

**모니터링 항목**:
- SLURM jobs 상태
- Nextflow process 진행 상황
- 에러 발생 여부
- 리소스 사용량

### 1.2 모니터링 방법

#### 방법 A: 자동 모니터링 스크립트 (권장)

```bash
# 백그라운드로 모니터링 시작
nohup bash scripts/monitor_pipeline.sh > pipeline_monitor.log 2>&1 &
```

#### 방법 B: 수동 주기적 확인

```bash
# 30분마다 실행
watch -n 1800 'bash -c "squeue -u \$USER; echo; tail -20 .nextflow.log"'
```

---

## 2. 자동 대응 절차

### 2.1 에러 분류

#### Class 1: 일시적 오류 (자동 재시도)

**증상**:
- SLURM job failure (비 일관적)
- Network timeout
- Disk I/O 임시 오류
- Container pull 실패

**자동 대응**:
```bash
# 1. 실패한 process 식별
FAILED_PROCESSES=$(grep "terminated with an error" .nextflow.log | tail -5)

# 2. -resume으로 자동 재시작
nextflow run . -profile amdtb,docker \
  --input samplesheet_singleton_test.csv \
  --genome GRCh38 \
  --outdir workspace/singleton/results_real_TIMESTAMP \
  -resume
```

**재시도 횟수**: 최대 3회

---

#### Class 2: 설정 오류 (수정 필요)

**증상**:
- "File does not exist" 에러
- "Invalid parameter" 에러
- Container image not found

**자동 대응**:
```bash
# 1. 에러 로그 분석
ERROR_LOG=$(find work -name ".command.err" -exec tail -20 {} \; | tail -50)

# 2. 에러 유형 식별
if echo "$ERROR_LOG" | grep -q "File does not exist"; then
    echo "ERROR: Missing file - Manual intervention required"
elif echo "$ERROR_LOG" | grep -q "Invalid.*parameter"; then
    echo "ERROR: Invalid parameter - Check configuration"
fi

# 3. 알림 및 대기
# 사용자에게 알림 후 수동 개입 대기
```

**재시도 횟수**: 0 (즉시 수동 개입 필요)

---

#### Class 3: 리소스 오류 (재구성 필요)

**증상**:
- Memory limit exceeded
- Walltime exceeded
- Disk space full

**자동 대응**:
```bash
# 1. 리소스 사용량 확인
sacct -j $JOBID --format=JobID,JobName,MaxRSS,State,AllocCPUS,Elapsed

# 2. conf/modules.config에서 resource 조정
# 예: memory 증가
# withName: 'DEEPVARIANT' {
#     memory = '200 GB'
# }

# 3. -resume으로 재시작
```

**재시도 횟수**: 1회 (resource 조정 후)

---

### 2.2 자동 대응 알고리즘

```python
def handle_error(error_type, attempt_count):
    if attempt_count >= 3:
        escalate_to_manual()
        return

    if error_type == "TEMPORARY":
        # Class 1: 일시적 오류
        resume_pipeline()
        attempt_count += 1

    elif error_type == "CONFIGURATION":
        # Class 2: 설정 오류
        notify_user("Configuration error detected")
        notify_user("Check docs/TROUBLESHOOTING_*.md")
        wait_for_manual_intervention()

    elif error_type == "RESOURCE":
        # Class 3: 리소스 오류
        if attempt_count < 1:
            adjust_resources()
            resume_pipeline()
            attempt_count += 1
        else:
            escalate_to_manual()
```

---

## 3. 3회 실패 후 수동 절차

### 3.1 실패 로그 수집

```bash
# 1. 전체 실패 로그 저장
TIMESTAMP=$(date +%Y%m%d_%H%M%S)
mkdir -p logs/failure_${TIMESTAMP}

# 2. Nextflow 로그
cp .nextflow.log logs/failure_${TIMESTAMP}/

# 3. 실패한 process work 디렉토리
find work -name ".command.err" -size +0 -exec cp {} logs/failure_${TIMESTAMP}/ \;

# 4. SLURM job history
sacct -u $(whoami) --format=JobID,JobName,State,ExitCode > logs/failure_${TIMESTAMP}/slurm_history.txt
```

### 3.2 문서 기반 진단

**진단 흐름**:

1. **에러 메시지 확인** → `docs/TROUBLESHOOTING_TUPLE_WARNINGS.md`
2. **Container 관련** → `docs/REUSE_HIFI_MODULES_INTEGRATION.md`
3. **Cleanup/Resume 문제** → `docs/REUSE_CLEANUP_RESUME.md`
4. **Optional 모듈 문제** → `docs/REUSE_OPTIONAL_MODULES_PATTERN.md`

### 3.3 진단 체크리스트

```markdown
## 진단 체크리스트

### 1. 에러 유형 확인
- [ ] 에러 메시지 확인
- [ ] 발생 시점 확인
- [ ] 영향받는 process 확인

### 2. 문서 참고
- [ ] 관련 troubleshooting 문서 확인
- [ ] 비슷한 사례 검색
- [ ] 해결 방법 문서화 여부 확인

### 3. 해결 시도
- [ ] 문서화된 해결 방법 시도
- [ ] 수정 후 -resume 재시작
- [ ] 결과 확인

### 4. 새로운 문제 발견 시
- [ ] 문서화 (docs/TROUBLESHOOTING_*.md)
- [ ] 재현 가능성 확인
- [ ] 근본 원인 분석
```

---

## 4. 모니터링 지침

### 4.1 주기적 확인 (30분)

**매 30분마다 실행**:

```bash
#!/bin/bash
# scripts/monitor_pipeline.sh

LOG_FILE="pipeline_monitor.log"
ERROR_COUNT=0
MAX_RETRY=3

while true; do
    TIMESTAMP=$(date '+%Y-%m-%d %H:%M:%S')
    echo "[$TIMESTAMP] === Pipeline Monitoring ===" | tee -a $LOG_FILE

    # 1. SLURM jobs 상태
    JOBS=$(squeue -u $(whoami) 2>/dev/null | wc -l)
    echo "Active SLURM jobs: $JOBS" | tee -a $LOG_FILE

    # 2. 에러 확인
    ERRORS=$(grep "terminated with an error" .nextflow.log 2>/dev/null | tail -1)
    if [ -n "$ERRORS" ]; then
        echo "ERROR DETECTED:" | tee -a $LOG_FILE
        echo "$ERRORS" | tee -a $LOG_FILE

        # 에러 분류
        if echo "$ERRORS" | grep -q "File does not exist"; then
            handle_file_not_found
        elif echo "$ERRORS" | grep -q "Memory"; then
            handle_memory_error
        elif echo "$ERRORS" | grep -q "Container"; then
            handle_container_error
        else
            handle_unknown_error
        fi
    fi

    # 3. 진행 상황
    COMPLETED=$(grep "completed process" .nextflow.log 2>/dev/null | wc -l)
    echo "Completed processes: $COMPLETED" | tee -a $LOG_FILE

    # 4. 리소스 사용량
    DISK=$(du -sh work/ 2>/dev/null | cut -f1)
    echo "Work directory size: $DISK" | tee -a $LOG_FILE

    echo "" | tee -a $LOG_FILE

    # 30분 대기
    sleep 1800
done
```

### 4.2 에러 핸들러

```bash
handle_file_not_found() {
    echo "[ERROR] File not found - Manual intervention required" | tee -a $LOG_FILE
    echo "Check docs/TROUBLESHOOTING_TUPLE_WARNINGS.md" | tee -a $LOG_FILE
    notify_user "Pipeline error: File not found"
    exit 1
}

handle_memory_error() {
    ERROR_COUNT=$((ERROR_COUNT + 1))
    echo "[ERROR] Memory error (Attempt $ERROR_COUNT/$MAX_RETRY)" | tee -a $LOG_FILE

    if [ $ERROR_COUNT -lt $MAX_RETRY ]; then
        echo "Auto-retrying with -resume..." | tee -a $LOG_FILE
        # 재시작 로직
    else
        echo "Max retries reached. Manual intervention required." | tee -a $LOG_FILE
        notify_user "Pipeline error: Memory limit exceeded"
        exit 1
    fi
}

handle_container_error() {
    echo "[ERROR] Container error - Check image availability" | tee -a $LOG_FILE
    echo "Check docs/REUSE_HIFI_MODULES_INTEGRATION.md" | tee -a $LOG_FILE
    notify_user "Pipeline error: Container image"
    exit 1
}
```

### 4.3 사용자 알림

```bash
notify_user() {
    MESSAGE="$1"

    # 1. 로그 기록
    echo "[$(date)] NOTIFY: $MESSAGE" | tee -a $LOG_FILE

    # 2. 이메일 (설정 시)
    if [ -n "$PIPELINE_EMAIL" ]; then
        echo "$MESSAGE" | mail -s "Pipeline Alert" $PIPELINE_EMAIL
    fi

    # 3. Slack webhook (설정 시)
    if [ -n "$SLACK_WEBHOOK" ]; then
        curl -X POST $SLACK_WEBHOOK \
          -H 'Content-Type: application/json' \
          -d "{\"text\": \"Pipeline Alert: $MESSAGE\"}"
    fi
}
```

---

## 5. 실행 상황 보고 양식

### 5.1 30분 리포트

```markdown
## Pipeline 상태 보고

**시간**: YYYY-MM-DD HH:MM
**경과 시간**: X분

### 실행 중인 Process
- Process 1: XX분 경과
- Process 2: XX분 경과

### 완료된 Process
- Process 1
- Process 2

### 에러
- 없음 / 에러 있음 (상세)

### 예상 완료 시간
- YYYY-MM-DD HH:MM

### 다음 모니터링
- YYYY-MM-DD HH:MM (30분 후)
```

### 5.2 에러 발생 시 리포트

```markdown
## Pipeline 에러 보고

**시간**: YYYY-MM-DD HH:MM
**Process**: PROCESS_NAME
**에러 코드**: XXX

### 에러 메시지
```
[에러 내용]
```

### 원인 분석
- [ ] 설정 오류
- [ ] 리소스 부족
- [ ] 일시적 오류
- [ ] 기타

### 대응 조치
- 시도 1: [조치 내용] - 결과: 성공/실패
- 시도 2: [조치 내용] - 결과: 성공/실패
- 시도 3: [조치 내용] - 결과: 성공/실패

### 다음 단계
- [ ] 자동 재시작
- [ ] 수동 개입 필요
- [ ] 문서 참고: docs/XXX.md
```

---

## 6. 장기 실행 관리

### 6.1 백그라운드 실행 설정

```bash
# 1. nohup으로 실행
nohup nextflow run . \
  -profile amdtb,docker \
  --input samplesheet.csv \
  --genome GRCh38 \
  --outdir results_TIMESTAMP \
  > nextflow.log 2>&1 &

# 2. 모니터링 스크립트 시작
nohup bash scripts/monitor_pipeline.sh \
  > monitor.log 2>&1 &

# 3. 로그아웃해도 계속 실행
exit
```

### 6.2 원격 확인 (SSH 세션 종료 후)

```bash
# SSH 재접속 후 상태 확인
ssh cluster

# 실행 중인 프로세스 확인
ps aux | grep nextflow

# SLURM jobs 확인
squeue -u $(whoami)

# 최신 로그 확인
tail -50 nextflow.log
tail -50 monitor.log
```

---

## 7. 완료 후 절차

### 7.1 성공 완료 확인

```bash
# 성공 메시지 확인
grep "completed successfully" .nextflow.log

# 결과 파일 확인
ls -lh workspace/singleton/results_real_*/
```

### 7.2 로그 저장

```bash
# 성공한 실행 로그 저장
TIMESTAMP=$(date +%Y%m%d_%H%M%S)
mkdir -p logs/success_${TIMESTAMP}

cp .nextflow.log logs/success_${TIMESTAMP}/
cp nextflow.log logs/success_${TIMESTAMP}/
cp monitor.log logs/success_${TIMESTAMP}/

# 실행 요약
echo "Pipeline completed successfully at $(date)" > logs/success_${TIMESTAMP}/summary.txt
echo "Total runtime: $(grep 'real' /usr/bin/time -v 2>&1)" >> logs/success_${TIMESTAMP}/summary.txt
```

---

## 8. 참고 문서

- **Tuple 경고**: `docs/TROUBLESHOOTING_TUPLE_WARNINGS.md`
- **Cleanup/Resume**: `docs/REUSE_CLEANUP_RESUME.md`
- **HiFi modules**: `docs/REUSE_HIFI_MODULES_INTEGRATION.md`
- **Optional modules**: `docs/REUSE_OPTIONAL_MODULES_PATTERN.md`
- **실행 가이드**: `docs/RUN.md`

---

**작성자**: Claude Sonnet
**최종 수정**: 2026-02-27
**버전**: 1.0.0
