#!/bin/bash
# 자동 파이프라인 실행 및 모니터링 시스템
# Usage: ./scripts/auto_pipeline.sh singleton|family

set -euo pipefail

PIPELINE_DIR="/ess/dlstibm/home/minmin/project/HiFi-human-WGS-WDL__v3.2.0/nf-core-hifihumanwgs"
RES_DIR="/ess/dlstibm/home/minmin/project/HiFi-human-WGS-WDL__v3.2.0/resources/hifi-wdl-resources-v3.1.0/GRCh38"
WORKFLOW_TYPE="${1:-singleton}"

cd "$PIPELINE_DIR"

# 로그 디렉토리
mkdir -p tmp/logs

# 타임스탬프
TIMESTAMP=$(date +%Y%m%d_%H%M%S)
RUN_LOG="tmp/logs/run_${WORKFLOW_TYPE}_${TIMESTAMP}.log"
MONITOR_LOG="tmp/logs/monitor_${WORKFLOW_TYPE}_${TIMESTAMP}.log"

# Workflow별 설정
if [ "$WORKFLOW_TYPE" == "singleton" ]; then
    SAMPLESHEET="samplesheet_singleton_test.csv"
    OUTDIR="results"
elif [ "$WORKFLOW_TYPE" == "family" ]; then
    SAMPLESHEET="samplesheet_real_trio.csv"
    OUTDIR="results_family"
else
    echo "❌ ERROR: Invalid workflow type: $WORKFLOW_TYPE"
    echo "Usage: $0 singleton|family"
    exit 1
fi

# Step 1: 프로세스 정리
echo "[$(date)] Cleaning up existing processes..." | tee -a "$MONITOR_LOG"
pkill -f "nextflow run" || true
sleep 5
rm -f .nextflow/cache/*/db/LOCK

# Step 2: 백그라운드 실행
echo "[$(date)] Starting $WORKFLOW_TYPE workflow..." | tee -a "$RUN_LOG"

nohup nextflow run main.nf \
  -profile amdtb,docker \
  --workflow "$WORKFLOW_TYPE" \
  --input "$SAMPLESHEET" \
  --genome GRCh38 \
  --fasta "${RES_DIR}/human_GRCh38_no_alt_analysis_set.fasta" \
  --fasta_fai "${RES_DIR}/human_GRCh38_no_alt_analysis_set.fasta.fai" \
  --trgt_catalog "${RES_DIR}/adotto_strchive_20250827.hg38.bed.gz" \
  --sawfish_exclude_bed "${RES_DIR}/exclude_regions.hg38.bed.gz" \
  --expected_male_bed "${RES_DIR}/expected_cn.XY.bed" \
  --expected_female_bed "${RES_DIR}/expected_cn.XX.bed" \
  --outdir "$OUTDIR" \
  -resume \
  -with-report "${OUTDIR}/pipeline_info/execution_report_${TIMESTAMP}.html" \
  -with-timeline "${OUTDIR}/pipeline_info/execution_timeline_${TIMESTAMP}.html" \
  -with-trace "${OUTDIR}/pipeline_info/execution_trace_${TIMESTAMP}.txt" \
  &> "$RUN_LOG" &

NF_PID=$!
echo "[$(date)] Nextflow PID: $NF_PID" | tee -a "$MONITOR_LOG"

# Step 3: Self-Healing 모니터링 루프 (10분 간격)
echo "[$(date)] Monitoring started (10-minute intervals)..." | tee -a "$MONITOR_LOG"

ITERATION=0
while true; do
    sleep 600  # 10분 대기
    ITERATION=$((ITERATION+1))

    # Nextflow 프로세스 확인
    if ! kill -0 "$NF_PID" 2>/dev/null; then
        echo "[$(date)] Nextflow process terminated" | tee -a "$MONITOR_LOG"

        # 최종 상태 확인
        if tail -100 .nextflow.log | grep -q "Workflow completed successfully"; then
            echo "========================================" | tee -a "$MONITOR_LOG"
            echo "[SUCCESS] $WORKFLOW_TYPE workflow completed!" | tee -a "$MONITOR_LOG"
            echo "========================================" | tee -a "$MONITOR_LOG"

            # 출력 파일 요약
            echo "" | tee -a "$MONITOR_LOG"
            echo "Output summary:" | tee -a "$MONITOR_LOG"
            find "$OUTDIR" -type f | wc -l | xargs -I {} echo "  Total files: {}" | tee -a "$MONITOR_LOG"
            du -sh "$OUTDIR" | tee -a "$MONITOR_LOG"

            exit 0
        else
            echo "========================================" | tee -a "$MONITOR_LOG"
            echo "[ERROR] $WORKFLOW_TYPE workflow failed!" | tee -a "$MONITOR_LOG"
            echo "========================================" | tee -a "$MONITOR_LOG"

            # 에러 분석 스크립트 실행
            if [ -f "scripts/analyze_error.sh" ]; then
                echo "" | tee -a "$MONITOR_LOG"
                echo "Running automatic error analysis..." | tee -a "$MONITOR_LOG"
                bash scripts/analyze_error.sh | tee -a "$MONITOR_LOG"
            fi

            exit 1
        fi
    fi

    # 진행 상황 체크
    RUNNING=$(tail -50 .nextflow.log | grep -c "RUNNING" || true)
    COMPLETED=$(tail -50 .nextflow.log | grep -c "COMPLETED" || true)
    CACHED=$(tail -50 .nextflow.log | grep -c "CACHED" || true)
    FAILED=$(tail -50 .nextflow.log | grep -c "FAILED" || true)

    echo "[$(date)] Iteration $ITERATION: Running=$RUNNING, Completed=$COMPLETED, Cached=$CACHED, Failed=$FAILED" | tee -a "$MONITOR_LOG"

    # Slurm job 상태
    if command -v squeue &> /dev/null; then
        SLURM_JOBS=$(squeue -u $USER --format="%.18i %.80j %.2t" | grep -c "nf-" || true)
        echo "[$(date)] Active Slurm jobs: $SLURM_JOBS" | tee -a "$MONITOR_LOG"
    fi

    # OOM 에러 자동 복구
    if grep -q "exit status 137\|OutOfMemoryError" .nextflow.log; then
        echo "[$(date)] OOM detected - Auto-recovery initiated" | tee -a "$MONITOR_LOG"
        # Memory 자동 증가는 conf/base.config의 errorStrategy로 처리됨
    fi
done
