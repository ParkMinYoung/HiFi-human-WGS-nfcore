#!/bin/bash

# Nextflow 실행 모니터링 스크립트
# 실시간 에러 및 SLURM job 상태 확인

set -euo pipefail

MONITOR_INTERVAL=60  # 1분 간격

echo "=========================================="
echo "Nextflow Process Monitor"
echo "Started: $(date)"
echo "Interval: ${MONITOR_INTERVAL}s"
echo "=========================================="

# Nextflow 프로세스 확인
if ! pgrep -f "nextflow run" > /dev/null; then
    echo "❌ No Nextflow process running"
    echo ""
    echo "Recent runs:"
    nextflow log | tail -5
    exit 1
fi

echo "✅ Nextflow process detected"
echo ""

# 모니터링 루프
iteration=0
while pgrep -f "nextflow run" > /dev/null; do
    iteration=$((iteration + 1))
    echo "=========================================="
    echo "[$(date)] Check #${iteration}"
    echo "=========================================="

    # 1) Nextflow 에러 확인
    if [ -f .nextflow.log ]; then
        error_count=$(grep -c "ERROR" .nextflow.log || true)
        if [ $error_count -gt 0 ]; then
            echo "⚠️  Total ERROR count: ${error_count}"

            # 최근 에러 표시
            echo ""
            echo "Recent errors:"
            grep "ERROR" .nextflow.log | tail -3
        else
            echo "✅ No errors in .nextflow.log"
        fi
    fi

    echo ""

    # 2) SLURM job 상태
    echo "SLURM jobs:"
    job_count=$(squeue -u $(whoami) 2>/dev/null | wc -l)
    if [ $job_count -gt 1 ]; then
        squeue -u $(whoami) --format="%10i %20j %8T %10M %6D %R"
    else
        echo "  No SLURM jobs running"
    fi

    echo ""

    # 3) 진행률 요약
    if [ -f .nextflow.log ]; then
        completed=$(grep -c "completed >" .nextflow.log || true)
        submitted=$(grep -c "submitted process >" .nextflow.log || true)
        echo "Progress: ${completed} completed / ${submitted} submitted"
    fi

    echo ""
    echo "Next check in ${MONITOR_INTERVAL}s..."
    echo "=========================================="
    sleep $MONITOR_INTERVAL
done

# Nextflow 종료 후 확인
echo ""
echo "=========================================="
echo "[$(date)] Nextflow process terminated"
echo "=========================================="

# 최종 상태
last_run=$(nextflow log | tail -1)
echo "Last run: ${last_run}"

exit_status=$(echo "${last_run}" | awk '{print $4}')
if [ "${exit_status}" != "OK" ]; then
    echo ""
    echo "❌ RUN FAILED!"
    echo ""
    echo "Check logs:"
    echo "  ls -lt logs/nextflow/"
    echo ""
    echo "View errors:"
    echo "  tail -100 logs/nextflow/nextflow_*_final.log | grep -A 10 ERROR"
else
    echo ""
    echo "✅ RUN COMPLETED SUCCESSFULLY!"
fi
