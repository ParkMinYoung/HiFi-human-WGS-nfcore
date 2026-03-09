#!/bin/bash
#############################################
# Start Pipeline Monitoring System
# Launches both Primary and Backup monitors
#############################################

set -euo pipefail

PIPELINE_DIR="/ess/dlstibm/home/minmin/project/HiFi-human-WGS-WDL__v3.2.0/nf-core-hifihumanwgs/nf-core-hifihumanwgs"
cd "$PIPELINE_DIR"

# Colors
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m'

echo -e "${GREEN}========================================"
echo "Starting Pipeline Monitoring System"
echo -e "========================================${NC}"
echo ""

# Check if already running
if pgrep -f "monitor_pipeline.sh" > /dev/null; then
    echo -e "${YELLOW}Primary monitor already running${NC}"
else
    echo "Starting Primary Monitor..."
    nohup bash scripts/monitor_pipeline.sh > logs/pipeline_monitor.log 2>&1 &
    echo "  - PID: $!"
    echo "  - Log: logs/pipeline_monitor.log"
fi

if pgrep -f "monitor_nextflow_process.sh" > /dev/null; then
    echo -e "${YELLOW}Backup monitor already running${NC}"
else
    echo "Starting Backup Monitor..."
    nohup bash scripts/monitor_nextflow_process.sh > logs/nextflow_process_monitor.log 2>&1 &
    echo "  - PID: $!"
    echo "  - Log: logs/nextflow_process_monitor.log"
fi

echo ""
echo -e "${GREEN}========================================"
echo "Monitoring System Active"
echo -e "========================================${NC}"
echo ""
echo "Monitor status:"
ps aux | grep -E "monitor_.*.sh" | grep -v grep
echo ""
echo "To stop monitoring: bash scripts/stop_monitoring.sh"
echo "To view logs: tail -f logs/pipeline_monitor.log"
