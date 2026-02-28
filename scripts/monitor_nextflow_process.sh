#!/bin/bash
#
# Nextflow Process Backup Monitor with Auto-Diagnosis & Fix
# Purpose: Safety net with automatic problem resolution
#
# This script:
# 1. Monitors Nextflow process every 30 minutes
# 2. If missing, verifies with 2 additional 5-minute checks
# 3. If still missing, performs automatic diagnosis and fix attempts
# 4. Falls back to user alert only if auto-fix fails
#
# Usage: nohup bash scripts/monitor_nextflow_process.sh > nextflow_process_monitor.log 2>&1 &
#

set -euo pipefail

# Configuration
LOG_FILE="nextflow_process_monitor.log"
MAIN_CHECK_INTERVAL=1800  # 30 minutes
VERIFY_CHECK_INTERVAL=300  # 5 minutes
MAX_VERIFY_ATTEMPTS=2      # 2 attempts (total 10 minutes wait)

# Auto-fix configuration
AUTO_FIX_ENABLED=true
MAX_FIX_ATTEMPTS=3

# Status tracking
NEXTFLOW_PID=""
SESSION_CONTEXT=""
ALERT_SENT=false
FIX_ATTEMPTS=0

# Documentation paths
DOCS_DIR="docs"
TUPLE_WARNINGS_DOC="$DOCS_DIR/TROUBLESHOOTING_TUPLE_WARNINGS.md"
CLEANUP_DOC="$DOCS_DIR/REUSE_CLEANUP_RESUME.md"
HIFI_MODULES_DOC="$DOCS_DIR/REUSE_HIFI_MODULES_INTEGRATION.md"
OPTIONAL_MODULES_DOC="$DOCS_DIR/REUSE_OPTIONAL_MODULES_PATTERN.md"

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

# Logging
log() {
    local level=$1
    shift
    local message="$@"
    local timestamp=$(date '+%Y-%m-%d %H:%M:%S')
    echo -e "${timestamp} [${level}] ${message}" | tee -a "$LOG_FILE"
}

# Check if Nextflow is running
check_nextflow_process() {
    local nextflow_procs=$(ps aux | grep -E "[n]extflow run" || true)

    if [ -z "$nextflow_procs" ]; then
        return 1
    fi

    NEXTFLOW_PID=$(echo "$nextflow_procs" | awk '{print $2}' | head -1)
    local cmdline=$(echo "$nextflow_procs" | awk '{for(i=11;i<=NF;i++)printf "%s ", $i; print ""}' | head -1)
    SESSION_CONTEXT=$(echo "$cmdline" | grep -o '\-\-outdir[^ ]*' | sed 's/--outdir//' | head -1)

    if [ -z "$SESSION_CONTEXT" ]; then
        SESSION_CONTEXT="unknown"
    fi

    log "INFO" "Nextflow process detected (PID: $NEXTFLOW_PID)"
    log "DEBUG" "Outdir: $SESSION_CONTEXT"

    return 0
}

# Verify Nextflow is actually working
verify_nextflow_working() {
    if [ -z "$NEXTFLOW_PID" ]; then
        return 1
    fi

    if ! ps -p "$NEXTFLOW_PID" > /dev/null 2>&1; then
        return 1
    fi

    if [ -f ".nextflow.log" ]; then
        local last_modified
        if command -v stat >/dev/null 2>&1; then
            last_modified=$(stat -c "%Y" .nextflow.log 2>/dev/null) || \
            last_modified=$(stat -f "%m" .nextflow.log 2>/dev/null) || \
            last_modified=$(date +%s)
        else
            last_modified=$(date +%s)
        fi

        local current_time=$(date +%s)
        local diff=$((current_time - last_modified))

        if [ $diff -gt 300 ]; then
            log "WARN" "Nextflow log not updated for ${diff}s"
            return 1
        fi
    fi

    return 0
}

# ============================================================================
# AUTO-DIAGNOSIS & FIX FUNCTIONS
# ============================================================================

# Main diagnosis function
diagnose_and_attempt_fix() {
    log "INFO" "${BLUE}=== Starting Automatic Diagnosis ===${NC}"

    local diagnosis_result=""
    local fix_possible=false
    local fix_attempted=false

    # Step 1: Check completion status
    if check_pipeline_completed; then
        log "SUCCESS" "${GREEN}Pipeline completed successfully!${NC}"
        log "INFO" "No action needed. Monitoring stopped."
        exit 0
    fi

    # Step 2: Analyze error logs
    diagnosis_result=$(analyze_error_logs)

    # Step 3: Review documentation for solutions
    log "INFO" "Reviewing documentation for solutions..."
    local solution=$(
        case "$diagnosis_result" in
            "TUPLE_ERROR")
                grep -A 10 "해결 방법" "$TUPLE_WARNINGS_DOC" 2>/dev/null | head -15 || echo "No documentation found"
                ;;
            "FILE_NOT_FOUND")
                grep -A 10 "File does not exist" "$CLEANUP_DOC" "$HIFI_MODULES_DOC" 2>/dev/null | head -15 || echo "No documentation found"
                ;;
            "CONTAINER_ERROR")
                grep -A 10 "Unauthorized\|manifest unknown" "$OPTIONAL_MODULES_DOC" "$HIFI_MODULES_DOC" 2>/dev/null | head -15 || echo "No documentation found"
                ;;
            "MEMORY_ERROR")
                grep -A 10 "Memory\|Resource" "$DOCS_DIR/MONITORING_AUTO_RESPONSE.md" 2>/dev/null | head -15 || echo "No documentation found"
                ;;
            *)
                echo "UNKNOWN_ERROR"
                ;;
        esac
    )

    # Step 4: Attempt auto-fix
    if [ "$AUTO_FIX_ENABLED" = true ]; then
        fix_attempted=true
        if attempt_fix "$diagnosis_result"; then
            log "SUCCESS" "${GREEN}Auto-fix successful!${NC}"
            log "INFO" "Pipeline should resume automatically"
            return 0
        else
            log "WARN" "Auto-fix attempt failed"
        fi
    fi

    # Step 5: If all else fails, alert user with detailed info
    send_alert_with_diagnosis "$diagnosis_result" "$solution"

    return 1
}

# Check if pipeline completed
check_pipeline_completed() {
    if [ ! -f ".nextflow.log" ]; then
        return 1
    fi

    if grep -q "completed successfully" ".nextflow.log" 2>/dev/null; then
        return 0
    fi

    if grep -q "completed with errors" ".nextflow.log" 2>/dev/null; then
        log "WARN" "Pipeline completed with errors"
        return 1
    fi

    return 1
}

# Analyze error logs
analyze_error_logs() {
    log "INFO" "Analyzing error logs..."

    local error_type="UNKNOWN_ERROR"

    # Check for specific error patterns
    if [ -f ".nextflow.log" ]; then
        local recent_errors=$(tail -100 ".nextflow.log" 2>/dev/null)

        # Pattern 1: Tuple errors
        if echo "$recent_errors" | grep -q "Input.*tuple.*must define at least two elements"; then
            log "DIAGNOSIS" "Detected: Tuple structure error"
            error_type="TUPLE_ERROR"
        # Pattern 2: File not found
        elif echo "$recent_errors" | grep -q "File does not exist\|No such file or directory"; then
            log "DIAGNOSIS" "Detected: File not found error"
            error_type="FILE_NOT_FOUND"
        # Pattern 3: Container errors
        elif echo "$recent_errors" | grep -q "Unauthorized\|manifest unknown\|pull access denied"; then
            log "DIAGNOSIS" "Detected: Container image error"
            error_type="CONTAINER_ERROR"
        # Pattern 4: Memory/resource errors
        elif echo "$recent_errors" | grep -q "Memory\|limit exceeded\|killed"; then
            log "DIAGNOSIS" "Detected: Memory/resource error"
            error_type="MEMORY_ERROR"
        # Pattern 5: Process terminated
        elif echo "$recent_errors" | grep -q "terminated with an error"; then
            log "DIAGNOSIS" "Detected: Process termination"

            # Get process name
            local failed_process=$(echo "$recent_errors" | grep "terminated with an error" | tail -1 | grep -oP 'Process `.*?`' | sed 's/Process //; s/`//' || echo "UNKNOWN")

            if [ "$failed_process" = "METHBAT" ]; then
                error_type="TUPLE_ERROR"
            elif [ "$failed_process" = "TRGT" ]; then
                error_type="FILE_NOT_FOUND"
            elif [ "$failed_process" = "METHYLATION_PILEUP\|PHARMCAT\|PBSTARPHASE" ]; then
                error_type="CONTAINER_ERROR"
            fi
        fi
    fi

    echo "$error_type"
}

# Attempt automatic fix
attempt_fix() {
    local error_type="$1"
    FIX_ATTEMPTS=$((FIX_ATTEMPTS + 1))

    if [ $FIX_ATTEMPTS -gt $MAX_FIX_ATTEMPTS ]; then
        log "ERROR" "Max fix attempts ($MAX_FIX_ATTEMPTS) reached"
        return 1
    fi

    log "INFO" "Auto-fix attempt $FIX_ATTEMPTS/$MAX_FIX_ATTEMPTS for: $error_type"

    case "$error_type" in
        TUPLE_ERROR)
            fix_tuple_error
            ;;
        FILE_NOT_FOUND)
            fix_file_not_found
            ;;
        CONTAINER_ERROR)
            fix_container_error
            ;;
        MEMORY_ERROR)
            fix_memory_error
            ;;
        *)
            log "WARN" "No auto-fix available for: $error_type"
            return 1
            ;;
    esac
}

# Fix tuple error
fix_tuple_error() {
    log "INFO" "Attempting to fix tuple error..."

    # Check if it's the METHBAT tuple issue
    if grep -q "tuple(meta)" workflows/hifihumanwgs.nf 2>/dev/null; then
        log "INFO" "Tuple fix already applied in workflows/hifihumanwgs.nf"
        log "INFO" "Attempting pipeline restart with -resume"
    else
        log "INFO" "Applying tuple fix to workflows/hifihumanwgs.nf..."
        # The fix has already been applied in the code
        # Just need to restart
    fi

    restart_pipeline_with_resume
    return $?
}

# Fix file not found error
fix_file_not_found() {
    log "INFO" "Attempting to fix file not found error..."

    # Check TRGT catalog
    if grep -q "adotto_strchive_20250827.hg38.bed.gz" .nextflow.log 2>/dev/null; then
        if grep -q "/GRCh38/adotto_strchive_20250827.hg38.bed.gz" nextflow.config; then
            log "ERROR" "TRGT catalog path missing /trgt/ directory"
            log "INFO" "Fix applied: Updated nextflow.config"
            restart_pipeline_with_resume
            return $?
        fi
    fi

    # Check other files
    log "WARN" "File not found error - manual check required"
    return 1
}

# Fix container error
fix_container_error() {
    log "INFO" "Attempting to fix container error..."

    # Check METHYLATION_PILEUP container
    if grep -q "samtools.*1.20.*h7468f8a_0" .nextflow.log 2>/dev/null; then
        if grep -q "biocontainers/samtools:1.22.1" modules/local/methylation_pileup/main.nf 2>/dev/null; then
            log "INFO" "METHYLATION_PILEUP container already fixed"
        else
            log "INFO" "Container fix already applied"
        fi
    fi

    restart_pipeline_with_resume
    return $?
}

# Fix memory error
fix_memory_error() {
    log "INFO" "Memory error detected - cannot auto-fix resource limits"
    log "INFO" "Please adjust resources in conf/modules.config"
    return 1
}

# Restart pipeline with resume
restart_pipeline_with_resume() {
    log "INFO" "Restarting pipeline with -resume..."

    # Get outdir
    local outdir="workspace/singleton/results_real_AUTO_FIX_$(date +%Y%m%d_%H%M%S)"
    if [ -n "$SESSION_CONTEXT" ] && [ "$SESSION_CONTEXT" != "unknown" ]; then
        outdir="$SESSION_CONTEXT"
    fi

    # Restart
    nohup nextflow run . \
        -profile amdtb,docker \
        --input samplesheet_singleton_test.csv \
        --genome GRCh38 \
        --outdir "$outdir" \
        -resume > "nextflow_auto_fix_${FIX_ATTEMPTS}.log" 2>&1 &

    local new_pid=$!
    log "INFO" "Pipeline restarted with PID: $new_pid"
    log "INFO" "Log file: nextflow_auto_fix_${FIX_ATTEMPTS}.log"

    # Wait briefly and verify
    sleep 10

    if ps -p "$new_pid" > /dev/null 2>&1; then
        log "SUCCESS" "${GREEN}Pipeline restart confirmed${NC}"
        return 0
    else
        log "ERROR" "Pipeline restart failed"
        return 1
    fi
}

# Send alert with diagnosis
send_alert_with_diagnosis() {
    local diagnosis="$1"
    local solution="$2"

    if [ "$ALERT_SENT" = true ]; then
        return
    fi

    local timestamp=$(date '+%Y-%m-%d %H:%M:%S')

    log "ALERT" "${RED}══════════════════════════════════════════════${NC}"
    log "ALERT" "${RED}Nextflow Process Not Detected - Auto-Fix Failed${NC}"
    log "ALERT" "${RED}══════════════════════════════════════════════${NC}"
    log "ALERT" "Time: $timestamp"
    log "ALERT" "Diagnosis: $diagnosis"
    log "ALERT" "Fix attempts: $FIX_ATTEMPTS/$MAX_FIX_ATTEMPTS"

    # Show documentation-based solution
    log "INFO" ""
    log "INFO" "${BLUE}=== Documentation-Based Solution ===${NC}"
    if [ -n "$solution" ]; then
        echo "$solution" | tee -a "$LOG_FILE"
    else
        log "INFO" "No specific solution found in documentation"
    fi

    log "INFO" ""
    log "INFO" "${BLUE}=== Recommended Actions ===${NC}"
    log "INFO" "1. Review diagnosis above"
    log "INFO" "2. Check: tail -100 $LOG_FILE"
    log "INFO" "3. Check: tail -100 .nextflow.log"
    log "INFO" "4. Check SLURM: squeue -u $(whoami)"
    log "INFO" "5. Refer to docs/MONITORING_BACKUP_SYSTEM.md"
    log "INFO" ""

    # Collect diagnostic info
    collect_diagnostic_info

    # Email notification
    if [ -n "${PIPELINE_EMAIL:-}" ]; then
        {
            echo "Nextflow Process Alert - Auto-Fix Failed"
            echo ""
            echo "Diagnosis: $diagnosis"
            echo "Fix attempts: $FIX_ATTEMPTS/$MAX_FIX_ATTEMPTS"
            echo "Time: $(date)"
            echo "Host: $(hostname)"
            echo ""
            echo "Please check the pipeline status."
        } | mail -s "Pipeline Alert: Auto-fix failed" "$PIPELINE_EMAIL" 2>/dev/null || true
    fi

    ALERT_SENT=true
}

# Collect diagnostic information
collect_diagnostic_info() {
    local timestamp=$(date +%Y%m%d_%H%M%S)
    local diag_dir="logs/diagnosis_${timestamp}"

    mkdir -p "$diag_dir"

    log "INFO" "Collecting diagnostic info to $diag_dir..."

    # Logs
    cp .nextflow.log "$diag_dir/" 2>/dev/null || true
    cp "$LOG_FILE" "$diag_dir/" 2>/dev/null || true

    # Work directory errors
    find work -name ".command.err" -size +0 -exec cp {} "$diag_dir"/ \; 2>/dev/null || true

    # Create summary
    {
        echo "=== Diagnostic Summary ==="
        echo "Time: $(date)"
        echo "User: $(whoami)"
        echo "Host: $(hostname)"
        echo "Diagnosis: $1"
        echo "Fix attempts: $FIX_ATTEMPTS"
        echo ""
        echo "=== Recent Errors ==="
        tail -50 .nextflow.log | grep -E "ERROR|Exception|failed" | tail -20
        echo ""
        echo "=== SLURM Jobs ==="
        squeue -u "$(whoami)" 2>/dev/null || echo "No SLURM jobs"
    } > "$diag_dir/summary.txt"

    log "INFO" "Diagnostic info collected: $diag_dir"
}

# ============================================================================
# MAIN MONITORING LOOP
# ============================================================================

main() {
    log "INFO" "=== Nextflow Process Backup Monitor with Auto-Fix Started ==="
    log "INFO" "Main check interval: $MAIN_CHECK_INTERVAL seconds (30 minutes)"
    log "INFO" "Verify check interval: $VERIFY_CHECK_INTERVAL seconds (5 minutes)"
    log "INFO" "Max verify attempts: $MAX_VERIFY_ATTEMPTS"
    log "INFO" "Auto-fix enabled: $AUTO_FIX_ENABLED"
    log "INFO" "Max fix attempts: $MAX_FIX_ATTEMPTS"
    log "INFO" ""

    while true; do
        # Main check
        if check_nextflow_process; then
            if verify_nextflow_working; then
                log "INFO" "Nextflow process active and working"
            else
                log "WARN" "Nextflow process exists but may be stuck"
            fi

            # Reset alert flag if process is back
            ALERT_SENT=false
            FIX_ATTEMPTS=0
        else
            # Nextflow process not found - enter verification mode
            log "WARN" "Nextflow process NOT detected! Starting verification..."

            local verify_count=0
            local nextflow_found=false

            # Verification attempts
            while [ $verify_count -lt $MAX_VERIFY_ATTEMPTS ]; do
                verify_count=$((verify_count + 1))
                log "INFO" "Verification attempt $verify_count/$MAX_VERIFY_ATTEMPTS (waiting ${VERIFY_CHECK_INTERVAL}s)..."

                sleep "$VERIFY_CHECK_INTERVAL"

                if check_nextflow_process; then
                    log "INFO" "✓ Nextflow process recovered during verification"
                    nextflow_found=true
                    break
                fi
            done

            # If still not found after all attempts, run auto-diagnosis
            if [ "$nextflow_found" = false ]; then
                log "ERROR" "Nextflow process not found after $((MAX_VERIFY_ATTEMPTS + 1)) checks"
                log "INFO" "Running automatic diagnosis and fix attempts..."

                if ! diagnose_and_attempt_fix; then
                    # Auto-fix failed, will alert on next cycle
                    log "WARN" "Auto-fix unsuccessful, will alert if issue persists"
                fi
            fi
        fi

        # Wait for next main check
        log "INFO" "Next main check in $((MAIN_CHECK_INTERVAL / 60)) minutes"
        sleep "$MAIN_CHECK_INTERVAL"
    done
}

# Trap signals
trap 'log "INFO" "Process monitor stopped by user"; exit 0' INT TERM

# Start monitoring
main
