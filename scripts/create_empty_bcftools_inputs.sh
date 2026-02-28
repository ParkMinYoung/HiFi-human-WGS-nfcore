#!/bin/bash
# BCFTOOLS_STATS 선택적 입력을 위한 빈 파일 생성
# 파일 이름 충돌 방지를 위해 고유한 이름 사용

set -euo pipefail

WORKSPACE_DIR="${1:-workspace}"
mkdir -p "$WORKSPACE_DIR"

echo "Creating empty BCFTOOLS_STATS input files in $WORKSPACE_DIR..."

touch "$WORKSPACE_DIR/empty_bcftools_regions.bed"
touch "$WORKSPACE_DIR/empty_bcftools_targets.bed"
touch "$WORKSPACE_DIR/empty_bcftools_samples.txt"
touch "$WORKSPACE_DIR/empty_bcftools_exons.bed"

echo "✓ Empty files created:"
ls -lh "$WORKSPACE_DIR"/empty_bcftools_*

