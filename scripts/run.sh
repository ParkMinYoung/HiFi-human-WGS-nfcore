#!/bin/bash

# Nextflow 실행 및 모니터링 스크립트
# 실행별 로그 분리 + 실패한 run cleanup + 실시간 에러 모니터링
#
# 환경 변수:
#   AUTO_YES=true   - 사용자 확인 없이 자동으로 cleanup 진행
#   AUTO_CLEANUP=true - 실패한 run이 있을 때 자동으로 전체 cleanup 진행

set -euo pipefail

# 환경 변수 설정 (기본값: false)
AUTO_YES=${AUTO_YES:-false}
AUTO_CLEANUP=${AUTO_CLEANUP:-false}

TIMESTAMP=$(date +%Y%m%d_%H%M%S)
RUN_ID="singleton_${TIMESTAMP}"

# 로그 디렉토리 생성
mkdir -p logs
mkdir -p logs/nextflow
mkdir -p logs/archive

# 로그 정책 적용
setup_log_rotation() {
    echo ""
    echo "[System] Applying log retention policy..."

    # 1. 7일 이상 된 로그 자동 삭제
    find logs/nextflow/ -name "*.log" -mtime +7 -delete 2>/dev/null && echo "    ✅ Cleaned logs older than 7 days"
    find logs/ -name "run_*.log" -mtime +7 -delete 2>/dev/null && echo "    ✅ Cleaned run logs older than 7 days"

    # 2. 로그 파일 개수 제한 (최근 50개만 보관)
    ls -t logs/nextflow/*.log 2>/dev/null | tail -n +51 | xargs rm -f 2>/dev/null && echo "    ✅ Limited nextflow logs to 50 most recent"
    ls -t logs/run_*.log 2>/dev/null | tail -n +51 | xargs rm -f 2>/dev/null && echo "    ✅ Limited run logs to 50 most recent"

    # 3. 로그 디렉토리 크기 확인
    log_size=$(du -sm logs/ 2>/dev/null | cut -f1 || echo "0")
    if [ $log_size -gt 100 ]; then
        echo "    ⚠️  Log directory size: ${log_size}MB (>100MB)"
        echo "    💡 Tip: Run 'find logs/ -name '*.log' -mtime +7 -delete' to free space"
    else
        echo "    ✅ Log directory size: ${log_size}MB"
    fi
}

echo "=========================================="
echo "Nextflow Run with Auto-Cleanup"
echo "=========================================="
echo "Run ID: ${RUN_ID}"
echo "Started: $(date)"
echo "=========================================="

######################################
# PRE-FLIGHT CLEANUP FUNCTIONS
######################################

# 1. 실패한 run 확인 (.nextflow.log 분석)
check_failed_runs() {
    echo ""
    echo "[1] Checking previous runs..."

    if [ ! -f .nextflow.log ]; then
        echo "    ✅ No previous .nextflow.log found"
        return 0
    fi

    # 마지막 실행 상태 확인
    last_run_status=$(tail -20 .nextflow.log | grep -E "completed|failed|ERROR" | tail -1 || echo "")

    if echo "$last_run_status" | grep -q "ERROR\|failed"; then
        echo "    ⚠️  Previous run FAILED detected!"
        echo "    Last status: $last_run_status"
        return 1
    else
        echo "    ✅ Previous run completed successfully"
        return 0
    fi
}

# 2. LOCK 파일 제거
cleanup_lock_files() {
    echo ""
    echo "[2] Checking Nextflow lock files..."

    # 이 함수 내에서만 에러 무시 (부분적 실패 허용)
    (
        set +e
        local lock_count=0
        local cleanup_errors=0

        for lock in .nextflow/cache/*/db/LOCK; do
            if [ -f "$lock" ]; then
                lock_count=$((lock_count + 1))
                echo "    🔒 Found lock: $lock"

                # LOCK을 잡고 있는 프로세스 확인
                lock_pid=$(lsof "$lock" 2>/dev/null | awk 'NR==2 {print $2}' || echo "")
                if [ ! -z "$lock_pid" ]; then
                    echo "    📌 Held by PID: $lock_pid"

                    # 프로세스가 실제로 실행 중인지 확인
                    if ps -p $lock_pid > /dev/null 2>&1; then
                        echo "    ⚠️  Process $lock_pid is still running"

                        # 자동 모드 또는 대화형 모드
                        if [ "$AUTO_YES" = "true" ]; then
                            confirm_kill="y"
                            echo "    [AUTO] Auto-killing stale process (AUTO_YES=true)"
                        else
                            read -p "    Kill process $lock_pid? (y/N): " confirm_kill
                        fi

                        if [[ $confirm_kill =~ ^[Yy]$ ]]; then
                            kill -9 $lock_pid 2>/dev/null
                            if [ $? -eq 0 ]; then
                                echo "    ✅ Killed process $lock_pid"
                            else
                                echo "    ⚠️  Failed to kill process $lock_pid"
                                cleanup_errors=$((cleanup_errors + 1))
                            fi
                        else
                            echo "    ⏭️  Skipping lock cleanup"
                            exit 1  # 서브셸 종료로 메인 함수에 신호
                        fi
                    else
                        echo "    🧟 Stale process (not running)"
                    fi
                fi

                # LOCK 파일 제거
                rm -f "$lock" 2>/dev/null
                if [ $? -eq 0 ]; then
                    echo "    ✅ Removed lock file"
                else
                    echo "    ⚠️  Failed to remove lock file"
                    cleanup_errors=$((cleanup_errors + 1))
                fi
            fi
        done

        if [ $lock_count -eq 0 ]; then
            echo "    ✅ No lock files found"
        elif [ $cleanup_errors -gt 0 ]; then
            echo "    ⚠️  Cleanup completed with $cleanup_errors errors"
        fi
    )

    # 서브셸의 종료 코드 확인
    return $?
}

# 3. SLURM jobs cleanup
cleanup_slurm_jobs() {
    echo ""
    echo "[3] Checking orphaned SLURM jobs..."

    # 실행 중인 SLURM jobs 확인 (헤더 제외)
    my_jobs=$(squeue -u $(whoami) --format="%i %j %T" --noheader 2>/dev/null || echo "")

    if [ -z "$my_jobs" ]; then
        echo "    ✅ No SLURM jobs running"
        return 0
    fi

    job_count=$(echo "$my_jobs" | wc -l)
    echo "    ⚠️  Found $job_count SLURM jobs:"
    echo "$my_jobs"

    # 최근 .nextflow.log에서 제출된 jobs 확인
    if [ -f .nextflow.log ]; then
        recent_jobs=$(grep -oP "jobId: \K\d+" .nextflow.log 2>/dev/null | tail -10 || echo "")

        if [ ! -z "$recent_jobs" ]; then
            echo ""
            echo "    📋 Recent jobs from .nextflow.log:"
            echo "$recent_jobs" | nl -w2 -s'. '
        fi
    fi

    echo ""
    # 자동 모드 또는 대화형 모드 선택
    if [ "$AUTO_YES" = "true" ]; then
        confirm="y"
        echo "    [AUTO] Auto-confirming SLURM cleanup (AUTO_YES=true)"
    else
        read -p "    Cancel these jobs? (y/N): " confirm
    fi

    if [[ $confirm =~ ^[Yy]$ ]]; then
        job_ids=$(echo "$my_jobs" | awk '{print $1}')
        for job_id in $job_ids; do
            scancel $job_id 2>/dev/null && echo "    ✅ Cancelled job $job_id" || echo "    ⚠️  Failed to cancel job $job_id"
        done
    else
        echo "    ⏭️  Skipping SLURM cleanup"
    fi
}

# 4. Work directory cleanup (선택적)
cleanup_work_directory() {
    echo ""
    echo "[4] Work directory cleanup (optional)..."

    # 실패한 work directories 확인
    failed_works=$(find work -name ".exit" -exec grep -l "^[1-9]" {} \; 2>/dev/null || echo "")

    if [ ! -z "$failed_works" ]; then
        failed_count=$(echo "$failed_works" | wc -l)
        echo "    ⚠️  Found $failed_count failed task directories"

        echo ""
        # 자동 모드 또는 대화형 모드 선택
        if [ "$AUTO_YES" = "true" ]; then
            confirm="y"
            echo "    [AUTO] Auto-confirming work cleanup (AUTO_YES=true)"
        else
            read -p "    Clean up failed work directories? (y/N): " confirm
        fi

        if [[ $confirm =~ ^[Yy]$ ]]; then
            echo "$failed_works" | while read exit_file; do
                work_dir=$(dirname "$exit_file")
                task_name=$(basename "$work_dir")
                echo "    🗑️  Removing: $task_name"
                rm -rf "$work_dir"
            done
            echo "    ✅ Cleaned up $failed_count failed directories"
        else
            echo "    ⏭️  Skipping work cleanup"
        fi
    else
        echo "    ✅ No failed work directories"
    fi
}

# 5. 통합 cleanup 실행
run_preflight_cleanup() {
    echo ""
    echo "=========================================="
    echo "PRE-FLIGHT CLEANUP"
    echo "=========================================="

    local cleanup_needed=false

    # 1단계: 실패한 run 확인
    if check_failed_runs; then
        cleanup_needed=true
    fi

    # 2단계: LOCK 파일 제거
    cleanup_lock_files

    # 3단계: SLURM jobs cleanup (automated with confirmation)
    cleanup_slurm_jobs

    # 4단계: Work directory cleanup (optional)
    cleanup_work_directory

    # 5단계: 로그 정책 적용
    setup_log_rotation

    echo ""
    echo "=========================================="
    echo "CLEANUP COMPLETE"
    echo "=========================================="
}

######################################
# MAIN EXECUTION
######################################

# 사전 cleanup 실행
run_preflight_cleanup

# Nextflow 실행 (백그라운드)
echo ""
echo "Starting Nextflow..."
nextflow run . \
  -profile amdtb,docker \
  --input samplesheet_singleton_test.csv \
  --genome GRCh38 \
  --outdir workspace/singleton/results_${RUN_ID} \
  --workflow singleton \
  -resume \
  > logs/run_${RUN_ID}.log 2>&1 &

NEXTFLOW_PID=$!
echo "[$(date)] Nextflow started: PID=${NEXTFLOW_PID}"

# 실시간 .nextflow.log 백업
(
  sleep 5  # Nextflow 시작 대기
  if [ -f .nextflow.log ]; then
    tail -f --pid=$NEXTFLOW_PID .nextflow.log > logs/nextflow/nextflow_${RUN_ID}.log 2>/dev/null || true
  fi
) &
LOG_BACKUP_PID=$!
echo "[$(date)] Log backup: PID=${LOG_BACKUP_PID}"

# 에러 모니터링 함수
monitor_errors() {
    local last_error_count=0
    local start_time=$(date +%s)

    while kill -0 $NEXTFLOW_PID 2>/dev/null; do
        current_time=$(date +%s)
        elapsed=$((current_time - start_time))

        # 동적 모니터링 주기 결정
        if [ $elapsed -lt 300 ]; then
            # 초기 5분: 30초 간격 (빈번한 체크)
            sleep_interval=30
            phase="INITIAL"
        elif [ $elapsed -lt 1800 ]; then
            # 5~30분: 1분 간격
            sleep_interval=60
            phase="STABILIZING"
        else
            # 30분 이후: 2분 간격
            sleep_interval=120
            phase="STABLE"
        fi

        # .nextflow.log에서 ERROR 카운트
        if [ -f .nextflow.log ]; then
            current_error_count=$(grep -c "ERROR" .nextflow.log || true)

            if [ $current_error_count -gt $last_error_count ]; then
                echo "[$(date)] ❌ NEW ERROR detected! (Phase: $phase, Elapsed: ${elapsed}s)"
                echo "Check: logs/nextflow/nextflow_${RUN_ID}.log"
                echo ""
                echo "Recent errors:"
                tail -20 .nextflow.log | grep -A 3 "ERROR" | tail -12
                echo ""
                echo "Run 'tail -f logs/nextflow/nextflow_${RUN_ID}.log' for details"
                last_error_count=$current_error_count
            fi
        fi

        # SLURM job 상태 확인
        running_jobs=$(squeue -u $(whoami) --format="%i %T" 2>/dev/null | grep "R" | wc -l)
        running_jobs=${running_jobs:-0}
        if [ "$running_jobs" -gt 0 ]; then
            echo "[$(date)] ⏳ Running SLURM jobs: ${running_jobs} (Phase: $phase, Next check: ${sleep_interval}s)"
        fi

        sleep $sleep_interval
    done

    echo "[$(date)] Monitoring ended - Nextflow process terminated"
}

# 모니터링 시작
monitor_errors &
MONITOR_PID=$!
echo "[$(date)] Error monitor: PID=${MONITOR_PID}"

# 완료 대기
echo "[$(date)] Waiting for completion..."
wait $NEXTFLOW_PID
EXIT_CODE=$?

# 모니터링 프로세스 정리
kill $LOG_BACKUP_PID $MONITOR_PID 2>/dev/null || true

# 최종 로그 백업
if [ -f .nextflow.log ]; then
    cp .nextflow.log logs/nextflow/nextflow_${RUN_ID}_final.log
fi

echo ""
echo "=========================================="
echo "[$(date)] Run completed!"
echo "Exit code: ${EXIT_CODE}"
echo "=========================================="

# Nextflow log 조회
echo ""
echo "Recent runs:"
nextflow log | tail -3

# 실패 시 분석 가이드
if [ $EXIT_CODE -ne 0 ]; then
    echo ""
    echo "=========================================="
    echo "❌ RUN FAILED!"
    echo "=========================================="
    echo ""
    echo "🔍 Auto-analysis:"
    echo ""

    # 에러 요약
    error_count=$(grep -c "ERROR" logs/nextflow/nextflow_${RUN_ID}_final.log || echo "0")
    echo "  • Total ERRORs: ${error_count}"

    # 실패한 tasks
    if [ -f .nextflow.log ]; then
        failed_tasks=$(grep -oP "TaskHandler.*?status: COMPLETED.*?exit: [1-9]" .nextflow.log || echo "")
        if [ ! -z "$failed_tasks" ]; then
            echo "  • Failed tasks detected"
        fi
    fi

    echo ""
    echo "📋 Analysis steps:"
    echo "  1. Check error log:"
    echo "     grep -A 10 ERROR logs/nextflow/nextflow_${RUN_ID}_final.log"
    echo ""
    echo "  2. Check failed tasks:"
    echo "     nextflow log -f module,exit,status | grep -v 'exit:0'"
    echo ""
    echo "  3. Find error work dirs:"
    echo "     find work -name '.command.err' -newer logs/nextflow/nextflow_${RUN_ID}.log"
    echo ""
    echo "  4. Check SLURM job history:"
    echo "     sacct -u $(whoami) --format=JobID,JobName,State,ExitCode,Start,End -S $(date +%Y-%m-%d)"
    echo ""
    echo "🔄 Re-run with cleanup:"
    echo "     bash scripts/run.sh"
    echo "=========================================="
    exit $EXIT_CODE
else
    echo ""
    echo "✅ SUCCESS!"
    echo ""
    echo "📁 Results: workspace/singleton/results_${RUN_ID}/"
    echo "📊 MultiQC: workspace/singleton/results_${RUN_ID}/multiqc_report.html"
    echo ""
    echo "📝 Logs:"
    echo "  • Run log: logs/run_${RUN_ID}.log"
    echo "  • Nextflow log: logs/nextflow/nextflow_${RUN_ID}_final.log"
fi

exit 0
