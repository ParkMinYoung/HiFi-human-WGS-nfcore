#!/bin/bash
# BCFTOOLS_STATS 선택적 입력을 위한 더미 파일 생성
# 빈 파일 대신 유효한 더미 파일 생성 (bcftools stats가 빈 BED를 처리하지 못함)

set -euo pipefail

WORKSPACE_DIR="${1:-workspace}"
mkdir -p "$WORKSPACE_DIR"

echo "Creating dummy BCFTOOLS_STATS input files in $WORKSPACE_DIR..."

# 유효한 더미 BED 파일 (chromosome 이름만 포함, 빈 인터벌)
cat > "$WORKSPACE_DIR/dummy_bcftools_regions.bed" << 'BED'
# Dummy regions file for bcftools stats (empty intervals)
BED

cat > "$WORKSPACE_DIR/dummy_bcftools_targets.bed" << 'BED'
# Dummy targets file for bcftools stats (empty intervals)
BED

# 빈 samples 파일
touch "$WORKSPACE_DIR/dummy_bcftools_samples.txt"

# 빈 exons 파일
touch "$WORKSPACE_DIR/dummy_bcftools_exons.bed"

echo "✓ Dummy files created:"
ls -lh "$WORKSPACE_DIR"/dummy_bcftools_*

