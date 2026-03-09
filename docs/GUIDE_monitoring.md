# Monitoring System Guide

**Purpose**: 파이프라인 실행 중 자동 모니터링 및 에러 대응 시스템 사용 가이드

**작성일**: 2026-03-08
**버전**: 1.0

---

## 개요

본 시스템은 Nextflow 파이프라인 실행 중 다음 기능을 제공합니다:

1. **Pre-flight Cleanup**: 실행 전 실패한 run 정리
2. **실시간 에러 감지**: `.nextflow.log` 모니터링 및 즉시 알림
3. **동적 모니터링**: 실행 단계별 조절 가능한 체크 주기
4. **자동 로그 관리**: 7일 이상 로그 자동 삭제
5. **실패 시 자동 분석**: 에러 원인 파악 및 해결 가이드 제공

---

## 1. Pre-flight Cleanup

### 1.1 기능

실행 전 다음 정리 작업을 수행합니다:

| 단계 | 기능 | 설명 |
|------|------|------|
| **1** | 실패한 run 확인 | `.nextflow.log`에서 마지막 실행 상태 분석 |
| **2** | LOCK 파일 제거 | Nextflow cache LOCK 파일 및 관련 프로세스 정리 |
| **3** | SLURM jobs cleanup | 고아(Slurm) jobs 제거 |
| **4** | Work directory cleanup | 실패한 task work directories 선택적 제거 |
| **5** | 로그 정책 적용 | 7일 이상 로그 삭제, 50개 파일 제한 |

### 1.2 LOCK 파일 처리

**문제**: 이전 실행이 비정상 종료되면 LOCK 파일이 남아있어 새 실행 불가

**해결**:
```bash
# 자동 감지
$ lsof .nextflow/cache/*/db/LOCK

# 프로세스 확인
$ ps -p <PID>

# 자동/수동 제거
[AUTO_YES=true] → 자동 제거
[기본 모드]     → 사용자 확인 후 제거
```

### 1.3 SLURM Jobs 정리

**자동 모드** (`AUTO_YES=true`):
```bash
[3] Checking orphaned SLURM jobs...
    ⚠️  Found 2 SLURM jobs:
    [AUTO] Auto-confirming SLURM cleanup (AUTO_YES=true)
    ✅ Cancelled job 483728
    ✅ Cancelled job 483727
```

**수동 모드** (기본):
```bash
[3] Checking orphaned SLURM jobs...
    ⚠️  Found 2 SLURM jobs:
    Cancel these jobs? (y/N): [사용자 입력]
```

---

## 2. 실행 모드

### 2.1 자동 모드 (AUTO_YES=true)

**사용 시나리오**:
- Cron/Airflow 등 자동화 파이프라인
- 백그라운드 실행
- CI/CD 통합
- 대규모 테스트 (100회 반복 등)

**실행 방법**:
```bash
# 방법 1: 환경 변수 설정
export AUTO_YES=true
bash scripts/run.sh

# 방법 2: 한 줄 실행
AUTO_YES=true bash scripts/run.sh

# 방법 3: 백그라운드
nohup bash -c 'AUTO_YES=true bash scripts/run.sh' > run.log 2>&1 &

# 방법 4: Cron
0 2 * * * AUTO_YES=true /path/to/scripts/run.sh
```

**특징**:
- ✅ 사용자 확인 없이 자동 진행
- ✅ LOCK 파일 자동 제거
- ✅ SLURM jobs 자동 취소
- ✅ Work directories 자동 cleanup

### 2.2 수동 확인 모드 (기본)

**사용 시나리오**:
- 개발 중 테스트
- 중요한 실행 전 확인 필요
- 디버깅 및 문제 해결

**실행 방법**:
```bash
bash scripts/run.sh
```

**특징**:
- ✅ 각 단계마다 사용자 확인
- ✅ 문제 발생 시 즉시 대응 가능
- ✅ Cleanup 건너뛰기 가능

---

## 3. 실시간 에러 감지

### 3.1 동작 방식

```
Nextflow 실행 시작
    ↓
.monitor_errors() 함수 시작 (백그라운드)
    ↓
[초기 5분] 30초 간격 모니터링
    - ERROR 감지: 즉시 알림
    - SLURM 상태: 매번 보고
    ↓
[5분~30분] 1분 간격 모니터링
    - ERROR 감지: 즉시 알림
    - SLURM 상태: 매번 보고
    ↓
[30분 이후] 2분 간격 모니터링
    - ERROR 감지: 즉시 알림
    - SLURM 상태: 매번 보고
```

### 3.2 에러 알림 형식

```bash
[Sun Mar 8 12:47:22 KST 2026] ❌ NEW ERROR detected! (Phase: INITIAL, Elapsed: 0s)
Check: logs/nextflow/nextflow_singleton_20260308_124722.log

Recent errors:
[에러 내용...]

Run 'tail -f logs/nextflow/nextflow_singleton_20260308_124722.log' for details
```

### 3.3 모니터링 단계 (Phase)

| Phase | 시간 | 간격 | 목적 |
|-------|------|------|------|
| **INITIAL** | 0-5분 | 30초 | 초기 에러 빠른 감지 |
| **STABILIZING** | 5-30분 | 1분 | 안정화 확인 |
| **STABLE** | 30분+ | 2분 | 리소스 절약 |

---

## 4. 로그 관리

### 4.1 로그 파일 구조

```
logs/
├── nextflow/
│   ├── nextflow_singleton_20260308_124722.log        # 실시간 백업
│   ├── nextflow_singleton_20260308_124722_final.log # 완료 후 최종본
│   └── ...
├── run_*.log                                         # 실행 로그
└── archive/                                          # (예정됨)
```

### 4.2 로그 정책

자동으로 적용되는 정책:

| 정책 | 설정 | 설명 |
|------|------|------|
| **보관 기간** | 7일 | 7일 이상 된 로그 자동 삭제 |
| **파일 제한** | 50개 | 최근 50개만 보관 |
| **크기 경고** | 100MB | 100MB 초과 시 경고 |

### 4.3 로그 정책 실행 로그

```bash
[System] Applying log retention policy...
    ✅ Cleaned logs older than 7 days
    ✅ Cleaned run logs older than 7 days
    ✅ Limited nextflow logs to 50 most recent
    ✅ Limited run logs to 50 most recent
    ✅ Log directory size: 2MB
```

---

## 5. 실패 시 자동 분석

### 5.1 분석 항목

실패 시 다음 정보를 자동으로 제공:

1. **에러 요약**
   ```bash
   🔍 Auto-analysis:
     • Total ERRORs: 3
     • Failed tasks: 2
   ```

2. **분석 단계 안내**
   ```bash
   📋 Analysis steps:
     1. Check error log:
        grep -A 10 ERROR logs/nextflow/nextflow_${RUN_ID}_final.log
     2. Check failed tasks:
        nextflow log -f module,exit,status | grep -v 'exit:0'
     3. Find error work dirs:
        find work -name '.command.err' -newer logs/nextflow/...
     4. Check SLURM history:
        sacct -u $(whoami) --format=JobID,JobName,State,ExitCode,Start,End
   ```

3. **재실행 가이드**
   ```bash
   🔄 Re-run with cleanup:
        bash scripts/run.sh
   ```

### 5.2 실패 원인별 대응

| 에러 유형 | 증상 | 해결 방법 |
|----------|------|----------|
| **LOCK 에러** | "Unable to acquire lock" | 자동으로 프로세스 제거 후 재시도 |
| **SLURM job 실패** | "Submitted process failed" | SLURM logs 확인 (`sacct -j <jobid>`) |
| **메모리 부족** | Exit code 247 | Resource label 조정 (`process_high`) |
| **입력 파일 없음** | "Input file not found" | Samplesheet 확인 |

---

## 6. 사용 예시

### 6.1 개발 중 테스트 (수동 모드)

```bash
# 1. 실행
bash scripts/run.sh

# 2. Pre-flight cleanup 확인
# > [2] Checking Nextflow lock files...
# > Kill process 3038888? (y/N): y

# 3. 실행 완료 후 로그 확인
tail -100 logs/nextflow/nextflow_singleton_*.log
```

### 6.2 자동화 테스트 (자동 모드)

```bash
# 1. 자동 모드 실행
export AUTO_YES=true

# 2. 100회 반복 실행
for i in {1..100}; do
    bash scripts/run.sh
done

# 3. 로그 자동 정리됨
# - 7일 이상 된 로그 자동 삭제
# - 최근 50개만 보관
```

### 6.3 장기 실행 (Cron)

```cron
# 매주 금요일 오후 10시, 월요일 아침 8시
# 0 10 * * 5 AUTO_YES=true /path/to/scripts/run.sh
# 0 8 * * 1 AUTO_YES=true /path/to/scripts/run.sh

# 매일 밤 2시 (자동 cleanup + log rotation)
# 0 2 * * * AUTO_YES=true /path/to/scripts/run.sh
```

### 6.4 CI/CD 통합

```yaml
# .github/workflows/pipeline.yml
name: Run Pipeline

on: [push]

jobs:
  run:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v2
      - name: Run HiFi WGS Pipeline
        env:
          AUTO_YES: true
        run: |
          bash scripts/run.sh
```

---

## 7. 문제 해결 가이드

### 7.1 Pre-flight Cleanup 실패

**문제**: Lock 파일 제거 실패

```bash
# 수동 제거
rm -f .nextflow/cache/*/db/LOCK

# 프로세스 강제 종료
kill -9 <PID>
```

### 7.2 SLURM Jobs가 취소되지 않음

**문제**: CG(Cancelling) 상태로 멈춤

```bash
# 강제 종료
scancel -f <jobid>

# 전체 사용자 jobs 취소
scancel -u $(whoami)
```

### 7.3 모니터링이 에러 감지 못함

**문제**: 에러 발생했는데 알림 없음

**해결**:
```bash
# 직접 로그 확인
tail -f logs/nextflow/nextflow_${RUN_ID}.log

# 또는
tail -f .nextflow.log | grep --line-buffered ERROR
```

### 7.4 로그 디스크 부족

**문제**: 로그가 너무 많이 쌓임

**해결**:
```bash
# 수동 정리
find logs/ -name "*.log" -mtime +1 -delete

# 정책 변경 (scripts/run.sh 수정)
LOG_RETENTION_DAYS=3  # 7일 → 3일로 변경
```

---

## 8. 환경 변수 참조

| 변수 | 기본값 | 설명 |
|------|--------|------|
| `AUTO_YES` | false | 사용자 확인 없이 자동 진행 |
| `AUTO_CLEANUP` | false | 실패한 run 자동 전체 cleanup |

---

## 9. 모니터링 최적화 전략

### 9.1 개발 단계

- **모드**: 수동 확인 모드 (기본)
- **모니터링**: 초기 단계 (30초 간격)
- **목적**: 빠른 에러 발견 및 수정

### 9.2 프로덕션 단계

- **모드**: 자동 모드 (`AUTO_YES=true`)
- **모니터링**: 전체 단계
- **목적**: 안정적인 장기 실행

### 9.3 문제 해결 단계

- **모드**: 수동 확인 모드
- **모니터링**: INITIAL 단계 (30초 간격)
- **로그**: 실시간 tail
- **목적**: 빠른 에러 추적

---

## 10. 참고 자료

### 10.1 관련 문서

- [GUIDE_nextflow_log.md](GUIDE_nextflow_log.md) - Nextflow log 분석 방법
- [GUIDE_error_handling.md](GUIDE_error_handling.md) - 에러 핸들링 가이드
- [GUIDE_troubleshooting.md](GUIDE_troubleshooting.md) - 문제 해결 가이드

### 10.2 스크립트

- `scripts/run.sh` - 메인 실행 스크립트
- `scripts/monitor.sh` - 별도 모니터링 스크립트

### 10.3 로그 파일

- `logs/nextflow/nextflow_*.log` - Nextflow 실행 로그
- `logs/run_*.log` - 실행 로그
- `.nextflow.log` - 현재 세션 로그

---

**부록**: 본 문서는 2026-03-08에 작성되었으며, 파이프라인 버전 1.0.0dev를 기준으로 합니다.
