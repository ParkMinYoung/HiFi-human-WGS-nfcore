# Pipeline Cleanup 및 재사용 가이드

**작성일**: 2026-02-27
**버전**: 1.0.0
**상태**: 완료

---

## 개요

Pipeline 실행 중단 및 재시작을 위한 올바른 cleanup 방법입니다. **work 디렉토리를 삭제하지 않는 것이 핵심**입니다.

---

## 1. 올바른 Cleanup 방법

### ✅ 올바른 Cleanup
```bash
# 1. 실행 중인 프로세스 중단
scancel -u $(whoami)

# 2. Nextflow 프로세스 종료
pkill -9 -f "nextflow run"

# 3. 불필요한 임시 파일 정리 (선택)
# rm -f .nextflow.log.*  # 최신 로그 보존 필요 시

# ⚠️ work/ 디렉토리는 절대 삭제하지 않음!
# ❌ rm -rf work/  # 절대 금지
```

### ❌ 잘못된 Cleanup
```bash
# ❌ work/ 삭제로 인해 -resume 무의미해짐
rm -rf work/
```

---

## 2. Cleanup이 필요한 경우

### 상황 1: Pipeline 중단 후 재시작
```bash
# 프로세스만 중단하고 work 보존
scancel -u $(whoami)
pkill -9 -f "nextflow run"

# work 보존状态下에서 -resume로 재시작
nextflow run . \
  -profile amdtb,docker \
  --input samplesheet.csv \
  --genome GRCh38 \
  -resume  # 중요: work 보존
```

### 상황 2: 완전히 새로운 실행
```bash
# 프로세스 중단
scancel -u $(whoami)
pkill -9 -f "nextflow run"

# Work도 삭제 (완전 새 실행)
rm -rf work/.*

# -resume 없이 실행 (work가 새로 생성됨)
nextflow run . \
  -profile amdtb,docker \
  --input samplesheet.csv \
  --genome GRCh38
```

---

## 3. -resume 사용 지침

### 항상 -resume 사용
```bash
# ✅ 권장
nextflow run . \
  -profile amdtb,docker \
  --input samplesheet.csv \
  --genome GRCh38 \
  -resume  # 항상 사용
```

### -resume의 효과
- 완료된 작업은 건너뜀 (cache hit)
- 실패한 작업만 재실행
- Work directory 재사용으로 시간 절약

---

## 4. Work Directory 구조

### Work Directory 보존 필요성
```
work/
├── [hash]/              # Process 작업 디렉토리
│   ├── .command.sh      # 실행 스크립트
│   ├── .command.out     # stdout
│   ├── .command.err     # stderr
│   └── [output files]   # 결과 파일
```

### Cache 사용 확인
```bash
# Cache hit 로그
grep "cache hit" .nextflow.log

# 또는 제출된 작업 확인
grep "submitted process" .nextflow.log | wc -l
grep "completed process" .nextflow.log | wc -l
```

---

## 5. Cleanup 스크립트

### 표준 cleanup_script.sh
```bash
#!/bin/bash
# Pipeline cleanup script

echo "=== Pipeline Cleanup ==="

# 1. SLURM jobs 중단
echo "Stopping SLURM jobs..."
scancel -u $(whoami) 2>/dev/null

# 2. Nextflow 프로세스 종료
echo "Stopping Nextflow processes..."
pkill -9 -f "nextflow run" 2>/dev/null

# 3. 이전 실행 로그 정리 (선택, 최신 3개 보존)
echo "Cleaning old logs..."
# ls -t .nextflow.log.* | tail -n +4 | xargs rm -f 2>/dev/null

# ⚠️ work/는 보존
echo "✅ Work directory preserved"
ls work/ | wc -l
echo "=== Cleanup Complete ==="
```

---

## 6. 문제 해결

### 문제 1: "work directory permission denied"

### 원인
- 이전 실행에서 root 권한으로 생성된 파일
- Docker container 내에서 생성된 파일

### 해결
```bash
# 소유자 변경 (sudo 필요 시)
sudo chown -R $USER:$USER work/

# 또는 삭제 후 재생성
sudo rm -rf work/*
mkdir -p work
```

### 문제 2: "resume로 재시작 시 처음부터 실행"

### 원인
- Work directory가 삭제됨
- Cache 파일 손실

### 해결
```bash
# Work 보존 확인
ls work/

# 빈 경우에만 전체 재실행
if [ -z "$(ls -A work)" ]; then
    echo "Work directory empty, running fresh..."
    nextflow run . ...  # -resume 없이
else
    echo "Work directory exists, resuming..."
    nextflow run ... -resume  # -resume 필수
fi
```

---

## 7. 모니터링 명령어

### Pipeline 상태 확인
```bash
# SLURM jobs
squeue -u $(whoami)

# Nextflow 프로세스
ps aux | grep nextflow

# 완료된 작업 수
grep "completed process" .nextflow.log | tail -10

# 에러 확인
grep "ERROR" .nextflow.log
```

### Work directory 크기 확인
```bash
# Work directory 크기
du -sh work/

# Process 디렉토리 수
find work/ -type d -mindepth 1 | wc -l
```

---

## 8. 권장사항

### ✅ 권장 사항
1. **항상 -resume 사용**: Pipeline 재시작 시 필수
2. **Work 보존**: Cache 활용을 위해 work/ 삭제 금지
3. **프로세스만 중단**: scancel + pkill로 cleanup
4. **정기적 work 정리**: 주기적으로 성공한 실행 후에만 정리

### 정기 cleanup 주기
- **Weekly**: 성공한 실행 후 work/ 정리 (선택)
- **Monthly**: 오래된 로그 정리

### Cleanup 결정 트리
```
Pipeline 실행 실패?
  → YES: 프로세스만 cleanup, work 보존, -resume 재시작
  → NO: Work 정리 후 전체 재실행
```

---

## 9. 실전 예시

### Scenario 1: 에러 발생 후 수정 후 재시작
```bash
# 1. 프로세스 중단
scancel -u $(whoami)
pkill -9 -f "nextflow run"

# 2. 코드 수정 (vim, Edit tool 등)

# 3. -resume로 재시작 (work 보존)
nextflow run . \
  -profile amdtb,docker \
  --input samplesheet.csv \
  -genome GRCh38 \
  -resume  # 중요!
```

### Scenario 2: 완전히 새로운 테스트
```bash
# 1. 프로세스 중단
scancel -u $(whoami)
pkill -9 -f "nextflow run"

# 2. Work도 정리 (완전 새 실행)
rm -rf work/*

# 3. -resume 없이 실행
nextflow run . \
  -profile amdtb,docker \
  --input samplesheet.csv \
  --genome GRCh38
```

---

## 10. 참고 문서

- **Nextflow caching**: https://www.nextflow.io/docs/latest/caching.html
- **Work directory**: https://www.nextflow.io/docs/latest/workdir.html
- **Resume execution**: https://www.nextflow.io/docs/latest/cli.html#run

---

**작성자**: Claude Sonnet
**최종 수정**: 2026-02-27
**중요**: **work/ 디렉토리는 절대 삭제하지 말 것**