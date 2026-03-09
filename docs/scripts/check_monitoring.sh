#!/bin/bash
#############################################
# Quick Monitoring Status Check
#############################################

PIPELINE_DIR="/ess/dlstibm/home/minmin/project/HiFi-human-WGS-WDL__v3.2.0/nf-core-hifihumanwgs/nf-core-hifihumanwgs"
cd "$PIPELINE_DIR"

# Colors
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
NC='\033[0m'

echo -e "${GREEN}========================================"
echo "Pipeline Monitoring Status"
echo "Time: $(date '+%Y-%m-%d %H:%M:%S')"
echo -e "========================================${NC}"
echo ""

# 1. Monitor processes
echo "=== Monitor Processes ==="
if pgrep -f "monitor_pipeline.sh" > /dev/null; then
    echo -e "${GREEN}✓ Primary Monitor Running${NC} (PID: $(pgrep -f 'monitor_pipeline.sh' | head -1))"
else
    echo -e "${RED}✗ Primary Monitor NOT Running${NC}"
fi

if pgrep -f "monitor_nextflow_process.sh" > /dev/null; then
    echo -e "${GREEN}✓ Backup Monitor Running${NC} (PID: $(pgrep -f 'monitor_nextflow_process.sh' | head -1))"
else
    echo -e "${RED}✗ Backup Monitor NOT Running${NC}"
fi
echo ""

# 2. Nextflow process
echo "=== Nextflow Process ==="
if pgrep -f "nextflow.*hifihumanwgs" > /dev/null; then
    local nf_pid=$(pgrep -f "nextflow.*hifihumanwgs" | head -1)
    echo -e "${GREEN}✓ Running${NC} (PID: $nf_pid)"
else
    echo -e "${RED}✗ Not Running${NC}"
fi
echo ""

# 3. SLURM Jobs
echo "=== SLURM Jobs ==="
local job_count=$(squeue -u $(whoami) -h -o "%t" 2>/dev/null | grep -c "R\|PD" || echo "0")
if [ "$job_count" -gt 0 ]; then
    echo -e "${GREEN}✓ $job_count job(s) active${NC}"
    squeue -u $(whoami) -o "%.18i %.30j %.2t %.10M" 2>/dev/null | head -5
else
    echo -e "${YELLOW}⚠ No active jobs${NC}"
fi
echo ""

# 4. Recent alerts
echo "=== Recent Alerts (last 10) ==="
if [ -f "logs/pipeline_alerts.log" ]; then
    tail -10 logs/pipeline_alerts.log 2>/dev/null
else
    echo "No alerts yet"
fi
echo ""

# 5. Quick commands
echo -e "${GREEN}========================================"
echo "Quick Commands:"
echo "  View monitor log: tail -f logs/pipeline_monitor.log"
echo "  Stop monitoring:  bash scripts/stop_monitoring.sh"
echo "  Start monitoring: bash scripts/start_monitoring.sh"
echo -e "========================================${NC}"
