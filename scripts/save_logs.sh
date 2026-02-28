#!/bin/bash
# Nextflow Pipeline Log Saver
# 자동으로 로그를 표준화된 구조에 저장

set -euo pipefail

# 날짜 형식: YYYYMMDD_HHMMSS
TIMESTAMP=$(date +%Y%m%d_%H%M%S)

# 기본값
WORKFLOW_TYPE=${1:-"singleton"}  # singleton, family, test, full, debug
LOG_TYPE=${2:-"run"}              # run, stub_run, lint, diagnose

# 사용법
usage() {
    cat << EOF
Usage: $0 <workflow_type> <log_type>

Workflow Types:
  - singleton: Singleton workflow 실행
  - family:    Family workflow 실행
  - test:      Test 실행
  - full:      Full test 실행
  - debug:     Debug 실행

Log Types:
  - run:       일반 실행 로그 (.nextflow.log)
  - stub_run:  Stub 실행 로그
  - lint:      nf-core lint 결과
  - diagnose:  진단 보고서

Examples:
  $0 singleton run
  $0 family stub_run
  $0 test lint

EOF
    exit 1
}

# 인자 확인
if [[ $# -lt 2 ]]; then
    usage
fi

# 유효성 검사
VALID_WORKFLOWS=("singleton" "family" "test" "full" "debug")
VALID_LOG_TYPES=("run" "stub_run" "lint" "diagnose")

if [[ ! " ${VALID_WORKFLOWS[@]} " =~ " ${WORKFLOW_TYPE} " ]]; then
    echo "Error: Invalid workflow type '$WORKFLOW_TYPE'"
    echo "Valid types: ${VALID_WORKFLOWS[*]}"
    exit 1
fi

if [[ ! " ${VALID_LOG_TYPES[@]} " =~ " ${LOG_TYPE} " ]]; then
    echo "Error: Invalid log type '$LOG_TYPE'"
    echo "Valid types: ${VALID_LOG_TYPES[*]}"
    exit 1
fi

# 로그 디렉토리 경로
LOG_DIR="log/${LOG_TYPE}/${WORKFLOW_TYPE}"
LOG_FILE="${LOG_DIR}/${TIMESTAMP}.txt"

# 디렉토리 생성
mkdir -p "$LOG_DIR"

# 로그 저장
save_log() {
    local source_file=$1
    local target_file=$2

    if [[ ! -f "$source_file" ]]; then
        echo "Error: Source file '$source_file' not found"
        return 1
    fi

    cp "$source_file" "$target_file"
    echo "✅ Log saved: $target_file"
}

# 로그 타입별 처리
case "$LOG_TYPE" in
    run)
        if [[ -f .nextflow.log ]]; then
            save_log .nextflow.log "$LOG_FILE"
        else
            echo "Error: .nextflow.log not found"
            exit 1
        fi
        ;;
    stub_run)
        if [[ -f .nextflow.log ]]; then
            save_log .nextflow.log "$LOG_FILE"
        else
            echo "Error: .nextflow.log not found"
            exit 1
        fi
        ;;
    lint)
        if [[ -f lint_output.log ]]; then
            save_log lint_output.log "$LOG_FILE"
        elif [[ -f lint_offline.log ]]; then
            save_log lint_offline.log "$LOG_FILE"
        else
            echo "Error: Lint log file not found (expected lint_output.log or lint_offline.log)"
            exit 1
        fi
        ;;
    diagnose)
        if [[ -f diagnosis_latest.txt ]]; then
            save_log diagnosis_latest.txt "$LOG_FILE"
        else
            echo "Error: diagnosis_latest.txt not found"
            exit 1
        fi
        ;;
    *)
        echo "Error: Unknown log type '$LOG_TYPE'"
        exit 1
        ;;
esac

# 최신 로그 심볼릭 링크
LATEST_LINK="${LOG_DIR}/latest.txt"
ln -sf "$(basename "$LOG_FILE")" "$LATEST_LINK"
echo "✅ Latest log symlink: $LATEST_LINK → $(basename "$LOG_FILE")"

echo ""
echo "=== Log Summary ==="
echo "Workflow: $WORKFLOW_TYPE"
echo "Log Type: $LOG_TYPE"
echo "File: $LOG_FILE"
echo "Timestamp: $TIMESTAMP"
