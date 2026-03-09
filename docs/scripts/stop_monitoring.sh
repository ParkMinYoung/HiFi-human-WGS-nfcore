#!/bin/bash
#############################################
# Stop Pipeline Monitoring System
#############################################

set -euo pipefail

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
NC='\033[0m'

echo -e "${RED}========================================"
echo "Stopping Pipeline Monitoring System"
echo -e "========================================${NC}"
echo ""

# Stop primary monitor
if pgrep -f "monitor_pipeline.sh" > /dev/null; then
    echo "Stopping Primary Monitor..."
    pkill -f "monitor_pipeline.sh"
    echo "  - Stopped"
else
    echo "Primary monitor not running"
fi

# Stop backup monitor
if pgrep -f "monitor_nextflow_process.sh" > /dev/null; then
    echo "Stopping Backup Monitor..."
    pkill -f "monitor_nextflow_process.sh"
    echo "  - Stopped"
else
    echo "Backup monitor not running"
fi

echo ""
echo -e "${GREEN}========================================"
echo "Monitoring System Stopped"
echo -e "========================================${NC}"
