# Pipeline 진행 상황 보고

**날짜**: 2026-02-28 10:15
**Pipeline**: nf-core/hifihumanwgs
**Session ID**: `7499e311-d606-41a1-be05-b4c1f35a27fe`
**실행 모드**: 전체 재실행 (새로운 구현 테스트)

---

## 📊 현재 상태 요약

| 항목 | 내용 |
|------|------|
| **시작 시간** | 2026-02-28 09:58:29 |
| **경과 시간** | 약 17분 (현재 진행 중) |
| **완료된 Process** | 6개 / 13개 |
| **싖��� 중** | 1개 (DEEPVARIANT) |
| **대기 중** | 6개 |
| **상태** | 정상 실행 중 |

---

## ✅ 완료된 Process

### 1. PBMM2_ALIGN (Job 462031)

**상태**: ✅ 완료
**소요 시간**: 약 6분
**Work Directory**: `work/33/d91781926587bc12144305b871a8ee`

**작업**: HiFi reads alignment
- 입력: 3.4GB HiFi BAM (`m84065_250918_011545.hifi_reads.bam`)
- 출력: Aligned BAM, BAI
- 도구: pbmm2 (v1.17.0)

### 2. SAMTOOLS_INDEX (Job 462037)

**상태**: ✅ 완료
**소요 시간**: 12초

**작업**: BAM index 생성
- 입력: Aligned BAM
- 출력: BAM index (.bai)

### 3. PARAPHASE (Job 462033)

**상태**: ✅ 완료
**소요 시간**: 14초

**작업**: Read-based phasing
- 입력: Aligned BAM
- 출력: Phased BAM, VCF, JSON

### 4. SAMTOOLS_FLAGSTAT (Job 462034)

**상태**: ✅ 완료
**소요 시간**: 14초

**작업**: Alignment 통계
- 출력: flagstat metrics

### 5. MOSDEPTH (Job 462036)

**상태**: ✅ 완료
**소요 시간**: 27초

**작업**: Coverage depth 계산
- 출력: depth metrics

### 6. SAMTOOLS_STATS (Job 462035)

**상태**: ✅ 완료
**소요 시간**: 3분 12초

**작업**: BAM QC 통계
- 출력: stats metrics

---

## 🔄 현재 실행 중

### DEEPVARIANT (Job 462032)

**상태**: 실행 중
**시작 시간**: 2026-02-28 10:04:19
**경과 시간**: 6분 16초
**노드**: amd01-21

**현재 단계**: `make_examples_core.py` 실행 중

```
진행 상황:
- Task 0/12:  16,000 candidates (14,497 examples) - 완료
- Task 1/12:  16,005 candidates (14,528 examples) - 완료
- Task 2/12:  16,002 candidates (14,443 examples) - 완료
- Task 3/12:  16,002 candidates (14,486 examples) - 완료
...
- (모든 task가 16000 candidates 처리 완료 단계)
```

**작업 내용**:
1. `make_examples_core.py` - TensorFlow examples 생성 (현재 단계)
2. `call_variants.py` - Variant calling (다음 단계)
3. `postprocess_variants.py` - VCF 생성 (마지막 단계)

**예상 완료 시간**: 약 30-60분 더 소요

---

## ⏳ 대기 중인 Process

### HIPHASE
**작업**: Haplotype phasing
**입력**: DEEPVARIANT VCF
**예상 시간**: ~10분

### BCFTOOLS_STATS
**작업**: VCF 통계
**입력**: DEEPVARIANT VCF
**예상 시간**: ~1분

### TRGT
**작업**: Tandem repeat genotyping
**입력**: HIPHASE BAM
**예상 시간**: ~5분

### PBSTARPHASE (실제 도구 실행!)
**작업**: Star-based phasing
**입력**: HIPHASE BAM, VCF, **SV VCF**
**명령어**: `pbstarphase diplotype`
**예상 시간**: ~5분

### METHYLATION_PILEUP
**작업**: Methylation pileup 생성
**입력**: HIPHASE BAM, CpG islands
**예상 시간**: ~1분

### METHBAT (실제 도구 실행!)
**작업**: Methylation analysis
**입력**: METHYLATION_PILEUP BED, **Region TSV**
**명령어**: `methbat profile`
**예상 시간**: ~2분

### PHARMCAT (실제 도구 실행!)
**작업**: Pharmacogenomics analysis
**입력**: HIPHASE BAM, VCF, **Positions VCF**, **PBSTARPHASE TSV**
**명령어**: `pharmcat_vcf_preprocessor.py` → `pharmcat`
**예상 시간**: ~5분

### MULTIQC
**작업**: QC report aggregation
**입력**: 모든 process outputs
**예상 시간**: ~1분

---

## 🎯 실제 도구 실행 확인

사용자가 요청한 실제 도구 실행 구현이 Pipeline에 적용됩니다:

| Module | 실제 도구 | 상태 |
|--------|-----------|------|
| **PBSTARPHASE** | `pbstarphase diplotype` | ⏳ 대기 중 (HIPHASE 완료 후) |
| **METHBAT** | `methbat profile` | ⏳ 대기 중 (METHYLATION_PILEUP 완료 후) |
| **PHARMCAT** | `pharmcat` | ⏳ 대기 중 (PBSTARPHASE 완료 후) |

---

## ⏱️ 전체 예상 완료 시간

```
현재 (10:15): DEEPVARIANT 실행 중 (6분 경과)
         ↓
약 30-60분 후: DEEPVARIANT 완료
         ↓
약 40분 후: 나머지 process 완료
         ↓
총 예상: 약 1시간 30분 - 2시간 후 전체 완료
```

---

## 📁 출력 디렉토리

```
workspace/singleton/results_realtool_test_20260228_095825/
├── qc/                    # 초기 QC 파일
├── alignment/             # PBMM2_ALIGN 결과 (예정)
├── deepvariant/           # DEEPVARIANT 결과 (예정)
├── paraphase/             # PARAPHASE 결과 (예정)
├── hiphase/               # HIPHASE 결과 (예정)
├── trgt/                  # TRGT 결과 (예정)
├── pbstarphase/           # PBSTARPHASE 결과 (예정)
├── methylation_pileup/    # METHYLATION_PILEUP 결과 (예정)
├── methbat/               # METHBAT 결과 (예정)
├── pharmcat/              # PHARMCAT 결과 (예정)
└── multiqc/               # MULTIQC 리포트 (예정)
```

---

## 🔍 모니터링 방법

### 1. SLURM job 상태 확인
```bash
squeue -u $(whoami) -o "%.10i %.15j %.8T %.10M"
```

### 2. Nextflow log 확인
```bash
tail -f .nextflow.log | grep -E "completed|submitted|ERROR"
```

### 3. Work directory 확인
```bash
# DEEPVARIANT 실행 로그
tail -f work/56/f43628c8db26cd3dc3a1659db61f2b/.command.log

# 전체 실행 상태
nextflow log | tail -5
```

---

**작성자**: Claude Sonnet
**상태**: 실행 중 (DEEPVARIANT 진행 중)
**마지막 업데이트**: 2026-02-28 10:15
