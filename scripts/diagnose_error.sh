#!/bin/bash
#
# Nextflow 파이프라인 에러 자동 진단 스크립트
# 사용법: bash scripts/diagnose_error.sh [work_dir]
#

set -euo pipefail

# 색상 코드
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# 기본값
LOG_FILE=".nextflow.log"
WORK_DIR="${1:-}"

echo -e "${BLUE}=== Nextflow 파이프라인 에러 진단 ===${NC}"
echo ""

# Work directory 자동 찾기
if [ -z "$WORK_DIR" ]; then
    echo -e "${YELLOW}[1/5]${NC} 최신 실패한 작업 디렉토리 찾는 중..."

    # 최신 에러 로그 추출
    if [ -f "$LOG_FILE" ]; then
        WORK_PATH=$(tail -500 "$LOG_FILE" | grep -A 2 "Work dir:" | tail -1 | awk '{print $NF}')

        if [ -n "$WORK_PATH" ] && [ -d "$WORK_PATH" ]; then
            WORK_DIR="$WORK_PATH"
            echo -e "    ${GREEN}✓${NC} Work dir: $WORK_DIR"
        else
            echo -e "    ${RED}✗${NC} Work dir를 찾을 수 없음"
            echo -e "    ${YELLOW}ℹ${NC}  직접 work directory를 지정해주세요:"
            echo "        bash scripts/diagnose_error.sh work/xx/xxxxx"
            exit 1
        fi
    else
        echo -e "    ${RED}✗${NC} $LOG_FILE 파일을 찾을 수 없음"
        exit 1
    fi
else
    echo -e "${GREEN}[SKIP]${NC} Work dir 지정됨: $WORK_DIR"
fi

echo ""

# Work directory 존재 확인
if [ ! -d "$WORK_DIR" ]; then
    echo -e "${RED}에러:${NC} Work directory가 존재하지 않음: $WORK_DIR"
    exit 1
fi

# 진단 보고서 생성
REPORT_FILE="diagnosis_$(basename $WORK_DIR).txt"
exec > "$REPORT_FILE" 2>&1

cat << 'EOF'
====================================
Nextflow 파이프라인 에러 진단 보고서
====================================

작업 디렉토리:
EOF
echo "$WORK_DIR" >> "$REPORT_FILE"
echo "" >> "$REPORT_FILE"
echo "생성 시간: $(date)" >> "$REPORT_FILE"
echo "" >> "$REPORT_FILE"

# 1. 실행된 명령어 스크립트
echo -e "${BLUE}[2/5]${NC} Command Script 분석 중..." | tee -a "$REPORT_FILE"
echo "" >> "$REPORT_FILE"
echo "## 1. 실행된 명령어 스크립트 (.command.sh)" >> "$REPORT_FILE"
echo '------------------------------------' >> "$REPORT_FILE"

if [ -f "$WORK_DIR/.command.sh" ]; then
    cat "$WORK_DIR/.command.sh" >> "$REPORT_FILE"
else
    echo "파일 없음: .command.sh" >> "$REPORT_FILE"
fi

echo "" >> "$REPORT_FILE"

# 2. 에러 메시지
echo -e "${BLUE}[3/5]${NC} Error Output 분석 중..." | tee -a "$REPORT_FILE"
echo "" >> "$REPORT_FILE"
echo "## 2. 에러 메시지 (.command.err)" >> "$REPORT_FILE"
echo '------------------------------------' >> "$REPORT_FILE"

if [ -f "$WORK_DIR/.command.err" ]; then
    cat "$WORK_DIR/.command.err" >> "$REPORT_FILE"
    ERR_CONTENT=$(cat "$WORK_DIR/.command.err")
else
    echo "파일 없음: .command.err" >> "$REPORT_FILE"
    ERR_CONTENT=""
fi

echo "" >> "$REPORT_FILE"

# 3. 종료 코드
echo -e "${BLUE}[4/5]${NC} Exit Code 분석 중..." | tee -a "$REPORT_FILE"
echo "" >> "$REPORT_FILE"
echo "## 3. 종료 코드 (.exit)" >> "$REPORT_FILE"
echo '------------------------------------' >> "$REPORT_FILE"

if [ -f "$WORK_DIR/.exit" ]; then
    EXIT_CODE=$(cat "$WORK_DIR/.exit")
    echo "Exit code: $EXIT_CODE" >> "$REPORT_FILE"
    echo "" >> "$REPORT_FILE"

    # Exit code 해석
    case $EXIT_CODE in
        0)   echo "상태: 정상 종료" >> "$REPORT_FILE" ;;
        1)   echo "상태: ${RED}일반 에러${NC}" >> "$REPORT_FILE" ;;
        127) echo "상태: ${RED}Command not found${NC}" >> "$REPORT_FILE" ;;
        143) echo "상태: ${YELLOW}SIGTERM (종료됨)${NC}" >> "$REPORT_FILE" ;;
        *)   echo "상태: 에러 코드 $EXIT_CODE" >> "$REPORT_FILE" ;;
    esac
else
    echo "파일 없음: .exit" >> "$REPORT_FILE"
fi

echo "" >> "$REPORT_FILE"

# 4. SLURM job 정보 (있는 경우)
if [ -f "$WORK_DIR/.command.run" ]; then
    echo "## 4. SLURM 제출 정보" >> "$REPORT_FILE"
    echo '------------------------------------' >> "$REPORT_FILE"
    grep "^#SBATCH" "$WORK_DIR/.command.run" >> "$REPORT_FILE" 2>/dev/null || true
    echo "" >> "$REPORT_FILE"
fi

# 5. 자동 해결 제안
echo -e "${BLUE}[5/5]${NC} 해결 방안 제안 중..." | tee -a "$REPORT_FILE"
echo "" >> "$REPORT_FILE"
echo "## 5. 자동 해결 제안" >> "$REPORT_FILE"
echo '====================================' >> "$REPORT_FILE"
echo "" >> "$REPORT_FILE"

# 에러 유형별 분류
if [ -n "$ERR_CONTENT" ]; then
    if echo "$ERR_CONTENT" | grep -q "syntax error"; then
        ERROR_LINE=$(echo "$ERR_CONTENT" | grep -n "syntax error" | head -1 | cut -d: -f1)
        echo -e "${GREEN}✅${NC} 에러 유형: ${RED}Bash Syntax Error${NC}" | tee -a "$REPORT_FILE"
        echo "" >> "$REPORT_FILE"
        echo "위치: .command.sh line ${ERROR_LINE}" >> "$REPORT_FILE"
        echo "" >> "$REPORT_FILE"
        echo "원인:" >> "$REPORT_FILE"
        echo "  Groovy template 변수가 bash script에서 제대로 치환되지 않음" >> "$REPORT_FILE"
        echo "" >> "$REPORT_FILE"
        echo "해결 방법:" >> "$REPORT_FILE"
        echo "  1. modules/local/PROCESS/main.nf의 script block 확인" >> "$REPORT_FILE"
        echo "  2. Groovy 변수 escaping 확인:" >> "$REPORT_FILE"
        echo "     - 변수는 \${var} 형식 (이중 curl braces)" >> "$REPORT_FILE"
        echo "     - 예: echo \${task.cpus} (O), echo $task.cpus (X)" >> "$REPORT_FILE"
        echo "  3. script block 시작 부분의 def 변수 선언 확인" >> "$REPORT_FILE"
        echo "" >> "$REPORT_FILE"
        echo "검증 명령어:" >> "$REPORT_FILE"
        echo "  cat $WORK_DIR/.command.sh | head -30" >> "$REPORT_FILE"

    elif echo "$ERR_CONTENT" | grep -q "No such file or directory"; then
        MISSING_FILE=$(echo "$ERR_CONTENT" | grep "No such file or directory" | sed 's/.*No such file or directory: //' | sed 's/`.*//' | head -1)
        echo -e "${GREEN}✅${NC} 에러 유형: ${RED}Missing File Error${NC}" | tee -a "$REPORT_FILE"
        echo "" >> "$REPORT_FILE"
        echo "파일: $MISSING_FILE" >> "$REPORT_FILE"
        echo "" >> "$REPORT_FILE"
        echo "해결 방법:" >> "$REPORT_FILE"
        echo "  1. 파일 존재 확인:" >> "$REPORT_FILE"
        echo "     ls -l \"$MISSING_FILE\"" >> "$REPORT_FILE"
        echo "  2. Symlink 확인:" >> "$REPORT_FILE"
        echo "     readlink -f \"$MISSING_FILE\"" >> "$REPORT_FILE"
        echo "  3. Samplesheet 경로 확인:" >> "$REPORT_FILE"
        echo "     cat tests/data/samplesheet_*.csv" >> "$REPORT_FILE"
        echo "" >> "$REPORT_FILE"

    elif echo "$ERR_CONTENT" | grep -q "CPU count per node can not be satisfied"; then
        echo -e "${GREEN}✅${NC} 에러 유형: ${RED}SLURM Resource Error${NC}" | tee -a "$REPORT_FILE"
        echo "" >> "$REPORT_FILE"
        echo "원인: 요청한 CPU 수가 노드에서 사용 가능한 CPU를 초과" >> "$REPORT_FILE"
        echo "" >> "$REPORT_FILE"
        echo "해결 방법:" >> "$REPORT_FILE"
        echo "  1. 노드 사양 확인:" >> "$REPORT_FILE"
        echo "     scontrol show 노드이름" >> "$REPORT_FILE"
        echo "  2. conf/base.config의 process label CPUs 확인:" >> "$REPORT_FILE"
        echo "     cat conf/base.config | grep -A 3 'withLabel:process_max'" >> "$REPORT_FILE"
        echo "  3. cpus 요청치 조정:" >> "$REPORT_FILE"
        echo "     - process_max: 64 CPUs" >> "$REPORT_FILE"
        echo "     - process_very_high: 64 CPUs" >> "$REPORT_FILE"
        echo "     - process_high: 12 CPUs (안전)" >> "$REPORT_FILE"
        echo "" >> "$REPORT_FILE"

    elif echo "$ERR_CONTENT" | grep -q "error: invalid value.*--repeats"; then
        echo -e "${GREEN}✅${NC} 에러 유형: ${RED}TRGT File Format Error${NC}" | tee -a "$REPORT_FILE"
        echo "" >> "$REPORT_FILE"
        echo "원인: TRGT는 압축되지 않은 BED 파일 요구, .gz 파일 제공됨" >> "$REPORT_FILE"
        echo "" >> "$REPORT_FILE"
        echo "해결 방법:" >> "$REPORT_FILE"
        echo "  1. 압축 해제된 BED 파일 생성:" >> "$REPORT_FILE"
        echo "     zcat /path/to/catalog.bed.gz > /path/to/catalog.bed" >> "$REPORT_FILE"
        echo "  2. 또는 TRGT 모듈에서 자동 압축 해제 로직 추가" >> "$REPORT_FILE"
        echo "" >> "$REPORT_FILE"

    elif echo "$ERR_CONTENT" | grep -q "Command not found"; then
        CMD=$(echo "$ERR_CONTENT" | grep "Command not found" | sed 's/.*Command not found: //' | sed 's/`.*//' | head -1)
        echo -e "${GREEN}✅${NC} 에러 유형: ${RED}Missing Command Error${NC}" | tee -a "$REPORT_FILE"
        echo "" >> "$REPORT_FILE"
        echo "명령어: $CMD" >> "$REPORT_FILE"
        echo "" >> "$REPORT_FILE"
        echo "해결 방법:" >> "$REPORT_FILE"
        echo "  1. Container 내부 명령어 확인:" >> "$REPORT_FILE"
        echo "     docker run --rm quay.io/biocontainers/toolname:version which $CMD" >> "$REPORT_FILE"
        echo "  2. modules/local/PROCESS/main.nf의 container 이미지 확인" >> "$REPORT_FILE"
        echo "  3. 필요시 대체 이미지 사용 또는 별도 설치" >> "$REPORT_FILE"
        echo "" >> "$REPORT_FILE"

    else
        echo -e "${YELLOW}⚠️  알 수 없는 에러 유형${NC}" | tee -a "$REPORT_FILE"
        echo "" >> "$REPORT_FILE"
        echo "전체 에러 메시지:" >> "$REPORT_FILE"
        echo "$ERR_CONTENT" >> "$REPORT_FILE"
        echo "" >> "$REPORT_FILE"
        echo "제안:" >> "$REPORT_FILE"
        echo "  1. 위 에러 메시지로 Google 검색" >> "$REPORT_FILE"
        echo "  2. nf-core troubleshooting 참고:" >> "$REPORT_FILE"
        echo "     https://nf-co.re/docs/usage/troubleshooting" >> "$REPORT_FILE"
        echo "  3. pipeline_dev 에이전트에게 에러 해결 요청" >> "$REPORT_FILE"
    fi
else
    echo -e "${YELLOW}⚠️  에러 내용 없음${NC}" | tee -a "$REPORT_FILE"
fi

echo "" >> "$REPORT_FILE"
echo "====================================" >> "$REPORT_FILE"

# 보고서 출력
cat "$REPORT_FILE"

echo ""
echo -e "${GREEN}진단 완료!${NC}"
echo -e "${BLUE}상세 보고서: ${REPORT_FILE}${NC}"
echo ""
echo -e "${YELLOW}다음 단계:${NC}"
echo "  1. 보고서 검토"
echo "  2. 제안된 해결 방법 적용"
echo "  3. 재실행: nextflow run . -profile amdtb -resume"
