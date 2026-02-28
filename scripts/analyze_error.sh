#!/bin/bash
# Nextflow 에러 자동 분석 및 진단

PIPELINE_DIR="/ess/dlstibm/home/minmin/project/HiFi-human-WGS-WDL__v3.2.0/nf-core-hifihumanwgs"
cd "$PIPELINE_DIR"

echo "========================================="
echo "Nextflow Error Analysis"
echo "Date: $(date)"
echo "========================================="

# 1. 최근 실행 확인
echo ""
echo "1. Recent Nextflow runs:"
nextflow log | tail -5

# 2. .nextflow.log 에러 추출
echo ""
echo "2. Errors in .nextflow.log:"
tail -200 .nextflow.log | grep -E "ERROR|error|failed" | tail -20

# 3. Failed process 확인
echo ""
echo "3. Failed processes (last 24h):"
ERROR_COUNT=0
find work/ -name ".command.err" -mtime -1 -print0 2>/dev/null | while IFS= read -r -d '' err_file; do
    echo ""
    echo "Process: $(dirname "$err_file")"
    echo "Error:"
    tail -20 "$err_file"
    ERROR_COUNT=$((ERROR_COUNT+1))
done

if [ $ERROR_COUNT -eq 0 ]; then
    echo "No failed processes found."
fi

# 4. Container 에러 확인
echo ""
echo "4. Container-related errors:"
CONTAINER_ERRORS=$(grep -E "Unable to find image|manifest not found|docker.*error" .nextflow.log 2>/dev/null | tail -10 | wc -l)
if [ $CONTAINER_ERRORS -gt 0 ]; then
    grep -E "Unable to find image|manifest not found|docker.*error" .nextflow.log | tail -10
else
    echo "No container errors found."
fi

# 5. Slurm job 에러 확인
echo ""
echo "5. Slurm job failures:"
if command -v squeue &> /dev/null; then
    squeue -u $USER --states=FAILED --format="%.18i %.80j %.10M %.6D" | head -10
else
    echo "Slurm not available."
fi

# 6. Exit code 분석
echo ""
echo "6. Exit code analysis:"
EXIT_137=$(grep -c "exit status 137" .nextflow.log 2>/dev/null || echo 0)
EXIT_143=$(grep -c "exit status 143" .nextflow.log 2>/dev/null || echo 0)
EXIT_139=$(grep -c "exit status 139" .nextflow.log 2>/dev/null || echo 0)
EXIT_247=$(grep -c "exit status 247" .nextflow.log 2>/dev/null || echo 0)

echo "  Exit 137 (OOM): $EXIT_137"
echo "  Exit 143 (Timeout): $EXIT_143"
echo "  Exit 139 (SegFault): $EXIT_139"
echo "  Exit 247 (Batch OOM): $EXIT_247"

# 7. 자동 복구 가능 여부 판단
echo ""
echo "========================================="
echo "Auto-Recovery Analysis:"
echo "========================================="

AUTO_RECOVER=false

# Lock 파일 에러
if grep -q "Unable to acquire lock" .nextflow.log 2>/dev/null; then
    echo "✅ Lock file error detected - AUTO-RECOVERABLE"
    echo "   Action: Removing lock files..."
    rm -f .nextflow/cache/*/db/LOCK
    AUTO_RECOVER=true
fi

# OOM 에러
if [ $EXIT_137 -gt 0 ] || [ $EXIT_247 -gt 0 ]; then
    echo "⚠️  Out of Memory error detected"
    echo "   Suggestion: Increase memory in conf/base.config or use process_very_high label"
    echo "   Auto-retry is enabled in conf/base.config"
fi

# Container registry 에러
if grep -q "Unable to find image.*biocontainers" .nextflow.log 2>/dev/null; then
    echo "⚠️  Container registry error detected"
    echo "   Suggestion: Add 'docker.io/' prefix to biocontainers images"
fi

# DSL2 문법 에러
if grep -q "No such variable\|No signature of method" .nextflow.log 2>/dev/null; then
    echo "❌ DSL2 syntax error - MANUAL FIX REQUIRED"
    echo "   Action: Check workflow definitions and emit names"
fi

# 8. 추천 해결 방안
echo ""
echo "========================================="
echo "Recommended Actions:"
echo "========================================="

if [ "$AUTO_RECOVER" = true ]; then
    echo "✅ Auto-recovery attempted. Retry with -resume:"
    echo "   nextflow run main.nf -profile amdtb,docker ... -resume"
elif [ $ERROR_COUNT -eq 0 ] && [ $CONTAINER_ERRORS -eq 0 ]; then
    echo "✅ No errors found. Pipeline may be running normally."
else
    echo "⚠️  Manual intervention required:"
    echo "   1. Review error logs above"
    echo "   2. Check docs/PIPELINE_FLOW_DETAIL.md"
    echo "   3. Verify WDL original code"
    echo "   4. Fix issues and retry"
fi

echo ""
echo "For detailed logs:"
echo "  - .nextflow.log"
echo "  - work/*/.command.{sh,out,err}"
echo "  - tmp/logs/"
