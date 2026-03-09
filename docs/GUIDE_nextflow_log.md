# Nextflow Log Usage Guide

**Purpose**: `nextflow log` 명령어를 활용한 파이프라인 실행 기록 분석

---

## 기본 사용법

### 실행 목록 확인

```bash
# 전체 실행 목록 (최신 순)
nextflow log

# 실행 이름으로 필터링
nextflow log | grep "2026-"

# 특정 날짜 범위
nextflow log | grep "2026-02-2[5-9]"
```

### 출력 형식

```
Timestamp       Name                     Status   Exit
2026-02-25 22:45 ecstatic_becquerel   OK       0
2026-02-25 20:30 cranky_caravaggio     OK       0
2026-02-25 18:15 prickly_ritchie       ERROR    1
```

---

## 상세 정보 조회

### 성공한 Run 분석

```bash
# 성공한 run_name으로 상세 정보 조회
nextflow log "run_name" -f hash,name,exit,status,container,module,native_id,realtime,workdir
```

### 필드 설명

| 필드 | 설명 | 예시 |
|------|------|------|
| `hash` | Run 고유 해시 | `a1b2c3d4-e5f6-7890-abcd-ef1234567890` |
| `name` | Run 이름 | `ecstatic_becquerel` |
| `exit` | 종료 코드 (0=성공) | `0` |
| `status` | 상태 | `complete`, `cached`, `failed` |
| `container` | 컨테이너 이미지 | `staphb/pbmm2:1.17.0` |
| `module` | 실행된 프로세스 | `PBMM2_ALIGN` |
| `native_id` | SLURM Job ID | `455557` |
| `realtime` | 실행 시간 | `45m30s` (45분30초) |
| `workdir` | 작업 디렉토리 | `/path/to/work/01/2345` |

### 출력 예시

```
hash                                      name                  exit status    container                    module      native_id  realtime    workdir
a1b2c3d4-e5f6-7890-abcd-ef1234567890   PBMM2_ALIGN           0   complete  staphb/pbmm2:1.17.0       PBMM2_ALIGN 455557     45m30s     /path/to/work/01/2345
a1b2c3d4-e5f6-7890-abcd-ef1234567891   DEEPVARIANT          0   complete  google/deepvariant:1.9.0  DEEPVARIANT 455558     1h20m      /path/to/work/02/3456
a1b2c3d4-e5f6-7890-abcd-ef1234567892   PARAPHASE            0   complete  quay.io/pacbio/paraphase   PARAPHASE   455559     30m15s     /path/to/work/03/4567
```

---

## 필드 해석

### Exit Code (종료 코드)

| 값 | 의미 | 일반 원인 |
|-----|------|----------|
| `0` | ✅ 성공 | 정상 완료 |
| `1` | ❌ 일반 에러 | Tool 에러, 입력 오류 |
| `127` | ❌ Command not found | 실행 파일 없음 |
| `137` | ❌ SIGKILL | 메모리 부족 등 강제 종료 |
| `247` | ❌ OOM | Out of Memory |
| `255` | ❌ 기타 에러 | 시스템 에러 |

### Status (실행 상태)

| 값 | 의미 | 설명 |
|-----|------|------|
| `complete` | ✅ 완전 실행 | 정상적으로 실행 완료 |
| `cached` | ✅ 캐시 사용 | 이전 결과 재사용 |
| `failed` | ❌ 실패 | 에러로 종료 |
| `ignored` | ⏭️ 스킵됨 | 조건 불충족으로 실행 안 함 |

### Realtime (실행 시간)

**포맷**:
- `45m30s` - 45분 30초
- `1h20m` - 1시간 20분
- `30s` - 30초

**해석**:
- 예상 시간과 비교하여 성능 확인
- 너무 긴 시간 = 병목 현상 가능성
- 캐시 사용 시 시간 단축 확인

---

## 실패한 Run 분석

### 실패한 프로세스 확인

```bash
# 실패한 run_name으로 조회
nextflow log "failed_run_name" -f hash,name,exit,status,module,exitstatus,message,workdir
```

### Workdir에서 에러 분석

```bash
# 실패한 프로세스의 workdir로 이동
cd /path/to/work/XX/YYYY/

# 에러 로그 확인
cat .command.err

# 실행된 스크립트 확인
cat .command.sh

# 표준 출력 확인
cat .command.out

# 전체 Nextflow 로그 확인
tail -100 .nextflow.log
```

### 에러 유형별 분석

#### Type 1: Input File Not Found

```bash
# .command.err 내용
ERROR: Input file 'sample.bam' does not exist

# 해결
ls -lh /path/to/sample.bam  # 파일 존재 확인
```

#### Type 2: Memory Error

```bash
# .command.err 내용
sbatch: error: Memory specification can not be satisfied
Exit code: 247

# 해결
# Resource label 조정
# conf/base.config 수정
```

#### Type 3: Container Error

```bash
# .command.err 내용
ERROR: Unable to find image 'quay.io/tool:version'

# 해결
# Container image 확인
docker pull quay.io/tool:version
# 또는
docker pull docker.io/tool:version
```

---

## SLURM Job 정보 확인

### SLURM Job ID로 상세 정보

```bash
# Job ID로 상세 정보 조회
sacct -j <job_id> --format=JobID,JobName,State,ExitCode,Elapsed,AllocCPUS,AllocGRES,NodeList

# 예시
sacct -j 455557 --format=JobID,JobName,State,ExitCode,Elapsed,AllocCPUS,AllocGRES,NodeList
```

### 내 Job 목록 확인

```bash
# 대기 중인 Job 확인
squeue -u $(whoami)

# 실시간 모니터링 (5초 갱신)
watch -n 5 'squeue -u $(whoami)'

# 상세 형식
squeue -u $(whoami) -o "%.10i %.9P %.20j %.8T %.10M %.6D %R"
```

---

## 실행 명령어 준비

### 이전 성공 Run 기반으로 재실행

```bash
# 1. 성공한 run 찾기
nextflow log | grep "OK"

# 2. 상세 정보 확인
nextflow log "successful_run" -f hash,name,exit

# 3. 동일 파라미터로 재실행 (캐시 활용)
nextflow run . \
  -profile amdtb,docker \
  --input samplesheet.csv \
  --genome GRCh38 \
  --ref_fasta /path/to/GRCh38.fa \
  --ref_fasta_index /path/to/GRCh38.fa.fai \
  --trgt_catalog /path/to/trgt.bed.gz \
  --outdir results/new_run \
  -resume  # 이전 실행 캐시 재사용
```

---

## 모니터링 및 진행 상황 확인

### 실시간 모니터링

```bash
# 방법 1: Nextflow log 실시간 확인
tail -f .nextflow.log

# 방법 2: 실행 중인 프로세스 확인
watch -n 10 'nextflow log -f hash,name,status,module,realtime'

# 방법 3: 에러만 필터링
tail -f .nextflow.log | grep -E "ERROR|WARN|completed"
```

### 실행 중인 Job 확인 (SLURM)

```bash
# 내 Job만 확인
squeue -u $(whoami)

# 특정 Job 상세 확인
sacct -j <job_id> --format=JobID,JobName,State,ExitCode,Elapsed,AllocCPUS,AllocGRES,NodeList
```

---

## 유용한 필드 조합

### 성능 분석

```bash
# 실행 시간, 메모리 사용 등 성능 정보
nextflow log "run_name" -f module,realtime,cpus,memory,duration
```

### Container 정보

```bash
# 사용된 컨테이너 이미지 확인
nextflow log "run_name" -f module,container
```

### 실패 원인 분석

```bash
# 실패한 프로세스의 에러 메시지
nextflow log "run_name" -f module,exit,status,exitmessage,message
```

---

## 팁 및 모범 사례

### 1. 항상 최신 실행부터 확인
```bash
nextflow log | tail -10  # 최근 10개 실행
```

### 2. 성공한 run 선택 기준
- Status: ✅ **OK** 또는 **complete**
- Exit: ✅ **0**
- 가장 최신 run (아래쪽)

### 3. 에러 분석 순서
1. `.nextflow.log` 전체 에러 파악
2. 실패한 process의 `.command.err` 확인
3. `.command.sh`로 실행된 명령어 확인
4. `work/` 디렉토리 구조 확인

### 4. 성공적인 `-resume` 사용
- 이전 성공 run의 파라미터 재사용
- 캐시된 작업은 즉시 완료
- 시간 절약 및 리소스 절약

---

## 참고 자료

- Nextflow documentation: https://www.nextflow.io/docs/latest/cli.html#log
- SLURM commands: https://slurm.schedmd.com/sacct.html

---

**작성일**: 2026-02-26
**버전**: 1.0
