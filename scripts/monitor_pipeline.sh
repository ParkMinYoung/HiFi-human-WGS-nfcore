#!/bin/bash
#
# Pipeline Auto-Monitoring Script
# Purpose: Monitor Nextflow pipeline every 30 minutes and auto-respond to errors
# Usage: nohup bash scripts/monitor_pipeline.sh > pipeline_monitor.log 2>&1 &
#

set -euo pipefail

# Configuration
LOG_FILE="pipeline_monitor.log"
NEXTFLOW_LOG=".nextflow.log"
WORK_DIR="work"
ERROR_COUNT=0
MAX_RETRY=3
RESTART_COUNT=0
MAX_RESTART=3
MONITOR_INTERVAL=1800  # 30 minutes in seconds

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# Logging function
log() {
    local level=$1
    shift
    local message="$@"
    local timestamp=$(date '+%Y-%m-%d %H:%M:%S')
    echo -e "${timestamp} [${level}] ${message}" | tee -a "$LOG_FILE"
}

# Error handlers
handle_file_not_found() {
    log "ERROR" "${RED}File not found error - Manual intervention required${NC}"
    log "INFO" "Check docs/TROUBLESHOOTING_TUPLE_WARNINGS.md"
    log "INFO" "Check docs/REUSE_HIFI_MODULES_INTEGRATION.md"
    notify_user "Pipeline error: File not found"
    exit 1
}

handle_memory_error() {
    ERROR_COUNT=$((ERROR_COUNT + 1))
    log "ERROR" "${YELLOW}Memory error (Attempt $ERROR_COUNT/$MAX_RETRY)${NC}"

    if [ $ERROR_COUNT -lt $MAX_RETRY ]; then
        log "INFO" "Attempting auto-restart with -resume..."
        restart_pipeline
    else
        log "ERROR" "${RED}Max retries reached. Manual intervention required.${NC}"
        notify_user "Pipeline error: Memory limit exceeded after $MAX_RETRY attempts"
        collect_failure_logs
        exit 1
    fi
}

handle_container_error() {
    log "ERROR" "${RED}Container error - Check image availability${NC}"
    log "INFO" "Check docs/REUSE_HIFI_MODULES_INTEGRATION.md"

    # Check if container pull issue
    local container_err=$(find "$WORK_DIR" -name ".command.err" -exec grep -l "Unauthorized\|manifest unknown" {} \; 2>/dev/null | head -1)
    if [ -n "$container_err" ]; then
        log "INFO" "Container image issue detected in $(dirname $container_err)"
        log "INFO" "Process: $(basename $(dirname $container_err))"
    fi

    notify_user "Pipeline error: Container image"
    exit 1
}

handle_unknown_error() {
    local err_msg="$1"
    log "ERROR" "${RED}Unknown error: $err_msg${NC}"
    log "INFO" "Collecting failure logs..."

    collect_failure_logs

    log "INFO" "Please check:"
    log "INFO" "  1. $LOG_FILE"
    log "INFO" "  2. logs/failure_*/"
    log "INFO" "  3. docs/TROUBLESHOOTING_*.md"

    notify_user "Pipeline error: Unknown error - Manual intervention required"
    exit 1
}

# Restart pipeline
restart_pipeline() {
    RESTART_COUNT=$((RESTART_COUNT + 1))

    if [ $RESTART_COUNT -gt $MAX_RESTART ]; then
        log "ERROR" "${RED}Max restarts ($MAX_RESTART) reached. Stopping.${NC}"
        notify_user "Pipeline stopped: Maximum restart attempts reached"
        exit 1
    fi

    log "INFO" "${GREEN}Restarting pipeline (Attempt $RESTART_COUNT/$MAX_RESTART)...${NC}"

    # Get original outdir from nextflow.log
    local OUTDIR=$(grep "outdir :" "$NEXTFLOW_LOG" | head -1 | awk '{print $2}')

    if [ -z "$OUTDIR" ]; then
        log "ERROR" "Cannot determine outdir from log"
        OUTDIR="workspace/singleton/results_real_RESTART_${RESTART_COUNT}"
    fi

    # Restart with resume
    local timestamp=$(date +%Y%m%d_%H%M%S)
    local restart_log="nextflow_restart_${timestamp}.log"

    nextflow run . \
        -profile amdtb,docker \
        --input samplesheet_singleton_test.csv \
        --genome GRCh38 \
        --outdir "$OUTDIR" \
        -resume > "$restart_log" 2>&1 &

    local nextflow_pid=$!
    log "INFO" "Nextflow restarted with PID: $nextflow_pid"
    log "INFO" "Restart log: $restart_log"
}

# Collect failure logs
collect_failure_logs() {
    local timestamp=$(date +%Y%m%d_%H%M%S)
    local failure_dir="logs/failure_${timestamp}"

    mkdir -p "$failure_dir"

    log "INFO" "Collecting failure logs to $failure_dir..."

    # Nextflow log
    cp "$NEXTFLOW_LOG" "$failure_dir/"

    # Error logs from failed processes
    find "$WORK_DIR" -name ".command.err" -size +0 -exec cp {} "$failure_dir"/ \; 2>/dev/null || true
    find "$WORK_DIR" -name ".command.sh" -exec cp {} "$failure_dir"/ \; 2>/dev/null || true

    # SLURM history
    sacct -u "$(whoami)" --format=JobID,JobName,State,ExitCode,MaxRSS,Elapsed > "$failure_dir/slurm_history.txt" 2>/dev/null || true

    # Monitor log
    cp "$LOG_FILE" "$failure_dir/"

    # Summary
    {
        echo "=== Pipeline Failure Summary ==="
        echo "Time: $(date)"
        echo "User: $(whoami)"
        echo "Host: $(hostname)"
        echo "Work directory: $(pwd)"
        echo ""
        echo "=== Recent Errors ==="
        grep "terminated with an error\|ERROR\|WARN" "$NEXTFLOW_LOG" | tail -20
    } > "$failure_dir/summary.txt"

    log "INFO" "Failure logs collected: $failure_dir"
}

# Notify user
notify_user() {
    local message="$1"
    local timestamp=$(date '+%Y-%m-%d %H:%M:%S')

    # Log
    log "ALERT" "${RED}$message${NC}"

    # Email (if configured)
    if [ -n "${PIPELINE_EMAIL:-}" ]; then
        echo "$message" | mail -s "Pipeline Alert: $(hostname)" "$PIPELINE_EMAIL" 2>/dev/null || true
    fi

    # Slack webhook (if configured)
    if [ -n "${SLACK_WEBHOOK:-}" ]; then
        curl -s -X POST "$SLACK_WEBHOOK" \
            -H 'Content-Type: application/json' \
            -d "{\"text\": \"Pipeline Alert on $(hostname): $message\"}" \
            2>/dev/null || true
    fi
}

# Check pipeline status
check_pipeline_status() {
    local timestamp=$(date '+%Y-%m-%d %H:%M:%S')
    echo "" | tee -a "$LOG_FILE"
    log "INFO" "=== Pipeline Status Check ==="

    # 1. SLURM jobs
    local job_count=$(squeue -u "$(whoami)" 2>/dev/null | grep -v "^JOBID" | wc -l)
    log "INFO" "Active SLURM jobs: ${GREEN}$job_count${NC}"

    if [ "$job_count" -gt 0 ]; then
        squeue -u "$(whoami)" | tee -a "$LOG_FILE"
    fi

    # 2. Process completion status
    local completed=$(grep -c "completed process" "$NEXTFLOW_LOG" 2>/dev/null || echo "0")
    local submitted=$(grep -c "Submitted process" "$NEXTFLOW_LOG" 2>/dev/null || echo "0")
    log "INFO" "Progress: $completed / $submitted processes completed"

    # 3. Error check
    local errors=$(grep "terminated with an error" "$NEXTFLOW_LOG" 2>/dev/null | tail -1)
    if [ -n "$errors" ]; then
        log "ERROR" "${RED}Error detected!${NC}"
        echo "$errors" | tee -a "$LOG_FILE"

        # Categorize error
        if echo "$errors" | grep -qi "File does not exist"; then
            handle_file_not_found
        elif echo "$errors" | grep -qi "Memory\|limit exceeded"; then
            handle_memory_error
        elif echo "$errors" | grep -qi "Container\|Unauthorized\|manifest"; then
            handle_container_error
        else
            handle_unknown_error "$errors"
        fi
    fi

    # 4. Check for successful completion
    if grep -q "completed successfully" "$NEXTFLOW_LOG" 2>/dev/null; then
        log "SUCCESS" "${GREEN}Pipeline completed successfully!${NC}"
        collect_success_logs
        notify_user "Pipeline completed successfully!"
        exit 0
    fi

    # 5. Resource usage
    local work_size=$(du -sh "$WORK_DIR" 2>/dev/null | cut -f1 || echo "N/A")
    log "INFO" "Work directory size: $work_size"

    # 6. Recent activity
    local last_activity=$(tail -1 "$NEXTFLOW_LOG" 2>/dev/null | cut -d' ' -f1-2 || echo "N/A")
    log "INFO" "Last activity: $last_activity"

    log "INFO" "Next check in 30 minutes..."
}

# Collect success logs
collect_success_logs() {
    local timestamp=$(date +%Y%m%d_%H%M%S)
    local success_dir="logs/success_${timestamp}"

    mkdir -p "$success_dir"

    log "INFO" "Collecting success logs to $success_dir..."

    # Copy logs
    cp "$NEXTFLOW_LOG" "$success_dir/"
    cp "$LOG_FILE" "$success_dir/"

    # Create summary
    {
        echo "=== Pipeline Success Summary ==="
        echo "Time: $(date)"
        echo "User: $(whoami)"
        echo "Host: $(hostname)"
        echo ""
        echo "=== Statistics ==="
        echo "Completed processes: $(grep -c "completed process" "$NEXTFLOW_LOG")"
        echo "Total runtime: $(head -1 "$NEXTFLOW_LOG" | grep -oP '\d+:\d+:\d+' || echo 'N/A')"
        echo ""
        echo "=== Results ==="
        find workspace -name "multiqc_report.html" 2>/dev/null
        find workspace -name "*.vcf.gz" 2>/dev/null | head -5
    } > "$success_dir/summary.txt"

    log "INFO" "Success logs collected: $success_dir"
}

# Main monitoring loop
main() {
    log "INFO" "=== Pipeline Monitoring Started ==="
    log "INFO" "Monitoring interval: $MONITOR_INTERVAL seconds (30 minutes)"
    log "INFO" "Max auto-retry: $MAX_RETRY"
    log "INFO" "Max restart: $MAX_RESTART"

    # Initial status
    check_pipeline_status

    # Monitoring loop
    while true; do
        sleep "$MONITOR_INTERVAL"
        check_pipeline_status
    done
}

# Trap signals
trap 'log "INFO" "Monitoring stopped by user"; exit 0' INT TERM

# Start monitoring
main
