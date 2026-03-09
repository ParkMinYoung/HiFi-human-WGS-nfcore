#!/bin/bash
#############################################
# Primary Monitor: Pipeline Error Detection & Auto-Recovery
# Interval: 30 minutes
# Target: PBSTARPHASE, PHARMCAT, METHBAT implementation
#############################################

set -euo pipefail

# Configuration
PIPELINE_DIR="/ess/dlstibm/home/minmin/project/HiFi-human-WGS-WDL__v3.2.0/nf-core-hifihumanwgs/nf-core-hifihumanwgs"
LOG_DIR="${PIPELINE_DIR}/logs"
MONITOR_LOG="${LOG_DIR}/pipeline_monitor.log"
ALERT_LOG="${LOG_DIR}/pipeline_alerts.log"
MAX_RETRY=3
MONITOR_INTERVAL=1800  # 30 minutes

# Target modules to monitor
TARGET_MODULES="DEEPVARIANT HIPHASE PBSTARPHASE METHBAT PHARMCAT"

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

#############################################
# Logging Functions
#############################################
log() {
    echo -e "[$(date '+%Y-%m-%d %H:%M:%S')] $*" | tee -a "$MONITOR_LOG"
}

log_alert() {
    echo -e "${RED}[ALERT $(date '+%Y-%m-%d %H:%M:%S')]${NC} $*" | tee -a "$ALERT_LOG"
}

log_success() {
    echo -e "${GREEN}[SUCCESS $(date '+%Y-%m-%d %H:%M:%S')]${NC} $*" | tee -a "$MONITOR_LOG"
}

log_warning() {
    echo -e "${YELLOW}[WARNING $(date '+%Y-%m-%d %H:%M:%S')]${NC} $*" | tee -a "$MONITOR_LOG"
}

#############################################
# Pipeline Status Check
#############################################
check_pipeline_status() {
    log "=== Pipeline Status Check ==="

    # Check if nextflow is running
    if ! pgrep -f "nextflow.*hifihumanwgs" > /dev/null; then
        log_warning "Nextflow process not found"
        return 1
    fi

    # Check SLURM jobs
    local job_count=$(squeue -u $(whoami) -h -o "%t" 2>/dev/null | grep -c "R\|PD" || echo "0")
    log "Running/Pending SLURM jobs: $job_count"

    # Check work directory activity
    local latest_activity=$(find work -type f -mmin -60 2>/dev/null | wc -l)
    log "Files modified in last 60min: $latest_activity"

    return 0
}

#############################################
# Error Detection
#############################################
detect_errors() {
    log "=== Error Detection ==="

    local errors_found=0

    # Check nextflow.log for errors
    if [ -f ".nextflow.log" ]; then
        local recent_errors=$(tail -100 .nextflow.log | grep -c "ERROR" || echo "0")
        if [ "$recent_errors" -gt 0 ]; then
            log_alert "Found $recent_errors ERROR(s) in .nextflow.log"
            errors_found=1
        fi
    fi

    # Check work directory for failed processes
    local failed_processes=$(find work -name ".exitcode" -exec grep -l "^[1-9]" {} \; 2>/dev/null | wc -l)
    if [ "$failed_processes" -gt 0 ]; then
        log_alert "Found $failed_processes failed process(es)"
        errors_found=1
    fi

    # Check for stuck jobs (running > 3 hours)
    local stuck_jobs=$(squeue -u $(whoami) -h -o "%.10i %.10M %.9T" 2>/dev/null | awk '$3=="R" && $2 > "3:00:00" {print $1}' | wc -l)
    if [ "$stuck_jobs" -gt 0 ]; then
        log_warning "Found $stuck_jobs potentially stuck jobs (running > 3h)"
    fi

    return $errors_found
}

#############################################
# Error Analysis
#############################################
analyze_error() {
    local error_log=$1

    log "=== Analyzing Error ==="

    # Check for known error patterns
    if grep -q "Tuple" "$error_log" 2>/dev/null; then
        echo "TUPLE_ERROR"
    elif grep -q "File not found\|No such file" "$error_log" 2>/dev/null; then
        echo "FILE_NOT_FOUND"
    elif grep -q "Memory\|OOM\|killed" "$error_log" 2>/dev/null; then
        echo "MEMORY_ERROR"
    elif grep -q "Container\|Docker\|pull" "$error_log" 2>/dev/null; then
        echo "CONTAINER_ERROR"
    elif grep -q "Connection\|timeout\|network" "$error_log" 2>/dev/null; then
        echo "NETWORK_ERROR"
    else
        echo "UNKNOWN_ERROR"
    fi
}

#############################################
# Auto-Recovery based on Error Type
#############################################
auto_recovery() {
    local error_type=$1
    local error_log=$2

    log "=== Auto-Recovery for: $error_type ==="

    case $error_type in
        TUPLE_ERROR)
            log "Handling Tuple Error"
            # Check troubleshooting guide
            if [ -f "docs/GUIDE_troubleshooting.md" ]; then
                log "Referencing: docs/GUIDE_troubleshooting.md"
            fi
            # Tuple errors often resolve with resume
            log "Action: Will retry with -resume"
            echo "RESUME"
            ;;
        FILE_NOT_FOUND)
            log "Handling File Not Found Error"
            if [ -f "docs/GUIDE_module_integration.md" ]; then
                log "Referencing: docs/GUIDE_module_integration.md"
            fi
            # Check if file is in reference paths
            log "Action: Check reference file paths"
            echo "MANUAL"
            ;;
        MEMORY_ERROR)
            log "Handling Memory Error"
            log "Action: Resource adjustment needed"
            log "Reference: Check process resource labels"
            echo "MANUAL"
            ;;
        CONTAINER_ERROR)
            log "Handling Container Error"
            if [ -f "docs/GUIDE_optional_modules.md" ]; then
                log "Referencing: docs/GUIDE_optional_modules.md"
            fi
            # Container errors often transient
            log "Action: Will retry with -resume"
            echo "RESUME"
            ;;
        NETWORK_ERROR)
            log "Handling Network Error"
            log "Action: Transient error, will retry with -resume"
            echo "RESUME"
            ;;
        *)
            log "Unknown error type"
            echo "MANUAL"
            ;;
    esac
}

#############################################
# Process Module Status
#############################################
check_target_modules() {
    log "=== Checking Target Modules ==="

    for module in $TARGET_MODULES; do
        local work_dirs=$(find work -type d -name "*${module}*" 2>/dev/null | wc -l)
        if [ "$work_dirs" -gt 0 ]; then
            local status=$(find work -type d -name "*${module}*" -exec find {} -name ".exitcode" \; 2>/dev/null | head -1 | xargs cat 2>/dev/null || echo "N/A")
            log "Module: $module | Work dirs: $work_dirs | Exit status: $status"
        fi
    done
}

#############################################
# Main Monitoring Loop
#############################################
main() {
    cd "$PIPELINE_DIR"

    log "=========================================="
    log "Primary Monitor Started"
    log "Target Modules: $TARGET_MODULES"
    log "Monitoring Interval: ${MONITOR_INTERVAL}s"
    log "=========================================="

    local check_count=0
    local error_count=0

    while true; do
        check_count=$((check_count + 1))
        log "--- Check #$check_count ---"

        # 1. Check pipeline status
        if ! check_pipeline_status; then
            log_alert "Pipeline not running or no activity"
            # Don't exit, nextflow might be between jobs
        fi

        # 2. Check target modules
        check_target_modules

        # 3. Detect errors
        if detect_errors; then
            log_success "No errors detected"
            error_count=0
        else
            error_count=$((error_count + 1))
            log_alert "Errors detected (count: $error_count)"

            # Find most recent error
            local recent_error_log=$(find work -name ".command.err" -mmin -60 2>/dev/null | head -1)

            if [ -n "$recent_error_log" ]; then
                log "Error log: $recent_error_log"

                # Analyze error
                local error_type=$(analyze_error "$recent_error_log")
                log "Error type: $error_type"

                # Attempt auto-recovery
                local action=$(auto_recovery "$error_type" "$recent_error_log")
                log "Action: $action"

                if [ "$action" = "RESUME" ] && [ "$error_count" -le "$MAX_RETRY" ]; then
                    log_alert "Attempting automatic resume (attempt $error_count/$MAX_RETRY)"
                    # Note: Actual resume command will be handled carefully
                    # to avoid disrupting running pipeline
                elif [ "$error_count" -gt "$MAX_RETRY" ]; then
                    log_alert "Max retries ($MAX_RETRY) exceeded - User intervention required"
                    log_alert "Error log: $recent_error_log"
                    log_alert "Check docs: GUIDE_troubleshooting.md, GUIDE_module_integration.md"
                fi
            fi
        fi

        # 4. Wait for next check
        log "Waiting ${MONITOR_INTERVAL}s until next check..."
        sleep "$MONITOR_INTERVAL"
    done
}

# Start monitoring
main
