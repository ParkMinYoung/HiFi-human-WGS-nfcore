#!/bin/bash
#############################################
# Backup Monitor: Nextflow Process Detection & Auto-Diagnosis
# Interval: 30 minutes
# Purpose: Detect if Nextflow crashes and auto-recover with resume
#############################################

set -euo pipefail

# Configuration
PIPELINE_DIR="/ess/dlstibm/home/minmin/project/HiFi-human-WGS-WDL__v3.2.0/nf-core-hifihumanwgs/nf-core-hifihumanwgs"
LOG_DIR="${PIPELINE_DIR}/logs"
MONITOR_LOG="${LOG_DIR}/nextflow_process_monitor.log"
DIAGNOSIS_DIR="${LOG_DIR}/diagnosis_$(date +%Y%m%d_%H%M%S)"
MAIN_CHECK_INTERVAL=1800     # 30 minutes
VERIFY_CHECK_INTERVAL=300     # 5 minutes
MAX_VERIFY_ATTEMPTS=2
AUTO_FIX_ENABLED=true
MAX_FIX_ATTEMPTS=3

# Target modules
TARGET_MODULES="DEEPVARIANT HIPHASE PBSTARPHASE METHBAT PHARMCAT"

# Create diagnosis directory
mkdir -p "$DIAGNOSIS_DIR"

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

#############################################
# Logging Functions
#############################################
log() {
    echo -e "[$(date '+%Y-%m-%d %H:%M:%S')] $*" | tee -a "$MONITOR_LOG"
}

log_alert() {
    echo -e "${RED}[ALERT $(date '+%Y-%m-%d %H:%M:%S')]${NC} $*" | tee -a "$MONITOR_LOG"
}

log_success() {
    echo -e "${GREEN}[SUCCESS $(date '+%Y-%m-%d %H:%M:%S')]${NC} $*" | tee -a "$MONITOR_LOG"
}

log_info() {
    echo -e "${BLUE}[INFO $(date '+%Y-%m-%d %H:%M:%S')]${NC} $*" | tee -a "$MONITOR_LOG"
}

#############################################
# Nextflow Process Check
#############################################
check_nextflow_process() {
    log "=== Checking Nextflow Process ==="

    local nf_pid=$(pgrep -f "nextflow.*hifihumanwgs" | head -1 || echo "")

    if [ -z "$nf_pid" ]; then
        log_alert "Nextflow process NOT found"
        return 1
    else
        log_success "Nextflow process found (PID: $nf_pid)"
        return 0
    fi
}

#############################################
# SLURM Job Check
#############################################
check_slurm_jobs() {
    log "=== Checking SLURM Jobs ==="

    local running_jobs=$(squeue -u $(whoami) -h -o "%t" 2>/dev/null | grep -c "R" || echo "0")
    local pending_jobs=$(squeue -u $(whoami) -h -o "%t" 2>/dev/null | grep -c "PD" || echo "0")

    log "Running jobs: $running_jobs, Pending jobs: $pending_jobs"

    if [ "$running_jobs" -eq 0 ] && [ "$pending_jobs" -eq 0 ]; then
        log_warning "No SLURM jobs found"
        return 1
    fi

    return 0
}

#############################################
# Work Directory Activity Check
#############################################
check_work_activity() {
    log "=== Checking Work Directory Activity ==="

    local recent_files=$(find work -type f -mmin -30 2>/dev/null | wc -l)
    log "Files modified in last 30min: $recent_files"

    if [ "$recent_files" -eq 0 ]; then
        log_warning "No recent work directory activity"
        return 1
    fi

    return 0
}

#############################################
# Comprehensive Diagnosis
#############################################
run_diagnosis() {
    log_alert "=== Running Comprehensive Diagnosis ==="

    local diagnosis_file="${DIAGNOSIS_DIR}/diagnosis_$(date +%Y%m%d_%H%M%S).txt"

    {
        echo "========================================"
        echo "Pipeline Diagnosis Report"
        echo "Time: $(date)"
        echo "========================================"
        echo ""

        echo "1. Nextflow Process Status:"
        pgrep -fa "nextflow.*hifihumanwgs" || echo "  Not found"
        echo ""

        echo "2. SLURM Jobs:"
        squeue -u $(whoami) -o "%.18i %.9P %.30j %.8u %.2t %.10M %.6D %R" 2>/dev/null || echo "  No jobs"
        echo ""

        echo "3. Work Directory:"
        find work -type d -name "*hf*" 2>/dev/null | head -10
        echo ""

        echo "4. Recent Errors:"
        find work -name ".command.err" -mmin -60 2>/dev/null -exec echo "=== {} ===" \; -exec tail -20 {} \;
        echo ""

        echo "5. Target Modules Status:"
        for module in $TARGET_MODULES; do
            local count=$(find work -type d -name "*${module}*" 2>/dev/null | wc -l)
            echo "  $module: $count work directories"
        done

    } > "$diagnosis_file"

    log "Diagnosis saved to: $diagnosis_file"
    log_alert "DIAGNOSIS: Check $diagnosis_file"
}

#############################################
# Auto-Fix: Resume Pipeline
#############################################
auto_fix_resume() {
    local attempt=$1

    if [ "$AUTO_FIX_ENABLED" != "true" ]; then
        log_info "Auto-fix disabled, skipping resume"
        return 1
    fi

    if [ "$attempt" -gt "$MAX_FIX_ATTEMPTS" ]; then
        log_alert "Max fix attempts ($MAX_FIX_ATTEMPTS) exceeded"
        return 1
    fi

    log_alert "=== Attempting Auto-Fix #$attempt ==="
    log_alert "Action: Resume pipeline with -resume"

    # Note: Don't actually restart here - let user decide
    # Just prepare the command
    local resume_cmd="nextflow run . -profile amdtb,docker --input samplesheet_singleton_test.csv --genome GRCh38 -resume"

    log "Resume command: $resume_cmd"
    log "IMPORTANT: This will resume from cached results, upstream tasks won't re-run"
    log ""

    return 0
}

#############################################
# Main Monitoring Loop
#############################################
main() {
    cd "$PIPELINE_DIR"

    log "=========================================="
    log "Backup Monitor Started"
    log "Diagnosis directory: $DIAGNOSIS_DIR"
    log "Main check interval: ${MAIN_CHECK_INTERVAL}s"
    log "Verify check interval: ${VERIFY_CHECK_INTERVAL}s"
    log "=========================================="

    local check_count=0
    local fix_attempts=0

    while true; do
        check_count=$((check_count + 1))
        log "--- Main Check #$check_count ---"

        # 1. Check Nextflow process
        if check_nextflow_process; then
            log_success "Nextflow running, checking secondary indicators..."

            # 2. Verify with secondary checks
            local verify_count=0
            while [ $verify_count -lt $MAX_VERIFY_ATTEMPTS ]; do
                verify_count=$((verify_count + 1))
                log "Verification #$verify_count..."

                if check_slurm_jobs || check_work_activity; then
                    log_success "Pipeline activity confirmed"
                    break
                fi

                if [ $verify_count -lt $MAX_VERIFY_ATTEMPTS ]; then
                    log "Waiting ${VERIFY_CHECK_INTERVAL}s before re-verification..."
                    sleep "$VERIFY_CHECK_INTERVAL"
                fi
            done

            if [ $verify_count -ge $MAX_VERIFY_ATTEMPTS ]; then
                log_alert "Verification failed - process exists but no activity"
                run_diagnosis
            fi

            fix_attempts=0  # Reset fix attempts on success

        else
            log_alert "Nextflow process not found!"

            # Verify it's really gone (not transient)
            sleep 10
            if ! check_nextflow_process; then
                log_alert "Confirmed: Nextflow has stopped"

                # Run diagnosis
                run_diagnosis

                # Attempt auto-fix
                fix_attempts=$((fix_attempts + 1))
                if auto_fix_resume "$fix_attempts"; then
                    log_info "Auto-fix prepared, awaiting user action"
                else
                    log_alert "Auto-fix failed or disabled - USER INTERVENTION REQUIRED"
                fi
            else
                log "Nextflow process recovered (was transient)"
            fi
        fi

        # Wait for next main check
        log "Waiting ${MAIN_CHECK_INTERVAL}s until next main check..."
        sleep "$MAIN_CHECK_INTERVAL"
    done
}

# Start monitoring
main
