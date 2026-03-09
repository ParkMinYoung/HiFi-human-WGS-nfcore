#!/bin/bash
# Fix process detection pattern in monitor scripts

PIPELINE_DIR="/ess/dlstibm/home/minmin/project/HiFi-human-WGS-WDL__v3.2.0/nf-core-hifihumanwgs/nf-core-hifihumanwgs"
cd "$PIPELINE_DIR"

# Update primary monitor
sed -i 's/pgrep -f "nextflow\.\*hifihumanwgs"/pgrep -f "nextflow.*run.*--input samplesheet_singleton_test.csv"/' scripts/monitor_pipeline.sh

# Update backup monitor  
sed -i 's/pgrep -f "nextflow\.\*hifihumanwgs"/pgrep -f "nextflow.*run.*--input samplesheet_singleton_test.csv"/' scripts/monitor_nextflow_process.sh

# Update check script
sed -i 's/pgrep -f "nextflow\.\*hifihumanwgs"/pgrep -f "nextflow.*run.*--input samplesheet_singleton_test.csv"/' scripts/check_monitoring.sh

echo "Monitor pattern fixed"
echo "Restarting monitors..."
bash scripts/stop_monitoring.sh
sleep 2
bash scripts/start_monitoring.sh
