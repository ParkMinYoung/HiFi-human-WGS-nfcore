#!/bin/bash
# Nextflow Pipeline Runner
# 표준화된 구조로 파이프라인 실행

set -euo pipefail

# 날짜 형식: YYYYMMDD_HHMMSS
TIMESTAMP=$(date +%Y%m%d_%H%M%S)

# 기본값
WORKFLOW_TYPE=${1:-"singleton"}  # singleton, family, test, full, debug
RUN_TYPE=${2:-"real"}             # real (실제 데이터), stub (stub test), test (일반 테스트)

# 사용법
usage() {
    cat << EOF
Usage: $0 <workflow_type> <run_type> [nextflow_options...]

Workflow Types:
  - singleton: Singleton workflow
  - family:    Family workflow
  - test:      Test execution
  - full:      Full test
  - debug:     Debug execution

Run Types:
  - real:      실제 데이터 실행 (→ results_real)
  - stub:      Stub 실행 (→ results_stub)
  - test:      일반 테스트 (→ results)

Examples:
  # Singleton workflow with real data
  $0 singleton real --input samplesheet.csv --ref_map ref_map.tsv

  # Family workflow stub test
  $0 family stub

  # Test execution
  $0 test test --profile test,docker

Output:
  - Results: workspace/<workflow>/results_<run_type>/
  - Logs:    log/run/<workflow>/<timestamp>.txt
  - Work:    work/ (unchanged)

EOF
    exit 1
}

# 인자 확인
if [[ $# -lt 2 ]]; then
    usage
fi

shift 2  # workflow_type과 run_type 제거
NXF_ARGS=("$@")

# 유효성 검사
VALID_WORKFLOWS=("singleton" "family" "test" "full" "debug")
VALID_RUN_TYPES=("real" "stub" "test")

if [[ ! " ${VALID_WORKFLOWS[@]} " =~ " ${WORKFLOW_TYPE} " ]]; then
    echo "Error: Invalid workflow type '$WORKFLOW_TYPE'"
    echo "Valid types: ${VALID_WORKFLOWS[*]}"
    exit 1
fi

if [[ ! " ${VALID_RUN_TYPES[@]} " =~ " ${RUN_TYPE} " ]]; then
    echo "Error: Invalid run type '$RUN_TYPE'"
    echo "Valid types: ${VALID_RUN_TYPES[*]}"
    exit 1
fi

# 출력 디렉토리 설정
OUTDIR="workspace/${WORKFLOW_TYPE}/results_${RUN_TYPE}"

# 실행 정보 표시
echo "=== Nextflow Pipeline Execution ==="
echo "Workflow: $WORKFLOW_TYPE"
echo "Run Type: $RUN_TYPE"
echo "Output: $OUTDIR"
echo "Timestamp: $TIMESTAMP"
echo ""

# --outdir가 이미 있으면 제거
NXF_ARGS_CLEAN=()
OUTDIR_PROVIDED=false
for arg in "${NXF_ARGS[@]}"; do
    if [[ "$arg" == --outdir* ]]; then
        OUTDIR_PROVIDED=true
    else
        NXF_ARGS_CLEAN+=("$arg")
    fi
done

# --outdir 추가
if [[ "$OUTDIR_PROVIDED" == false ]]; then
    NXF_ARGS_CLEAN+=("--outdir")
    NXF_ARGS_CLEAN+=("$OUTDIR")
fi

# 로그 디렉토리 생성
mkdir -p "log/run/${WORKFLOW_TYPE}"

# 파이프라인 실행
echo "Executing: nextflow run . ${NXF_ARGS_CLEAN[*]}"
echo ""

# Nextflow 실행 및 로그 저장
nextflow run . "${NXF_ARGS_CLEAN[@]}" 2>&1 | tee ".nextflow.log"

# 실행 완료 후 로그 저장
if [[ -f .nextflow.log ]]; then
    ./scripts/save_logs.sh "$WORKFLOW_TYPE" run
fi

echo ""
echo "=== Execution Complete ==="
echo "Results: $OUTDIR"
echo "Log: log/run/${WORKFLOW_TYPE}/${TIMESTAMP}.txt"
