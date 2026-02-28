# 디렉토리 구조 가이드

본 문서는 nf-core hifihumanwgs 파이프라인의 표준화된 디렉토리 구조를 설명합니다.

---

## 전체 구조

```
nf-core-hifihumanwgs/
├── log/                    # 모든 로그 파일
│   ├── lint/              # nf-core lint 결과
│   ├── diagnose/          # 진단 보고서
│   ├── run/               # 일반 실행 로그
│   └── stub_run/          # stub 실행 로그
├── workspace/             # 실행 결과
│   ├── singleton/         # singleton workflow 결과
│   ├── family/            # family workflow 결과
│   ├── test/              # test 실행 결과
│   ├── full/              # full test 결과
│   └── debug/             # debug 실행 결과
├── work/                  # Nextflow work directory (임시 파일)
├── scripts/               # 헬퍼 스크립트
├── docs/                  # 문서
└── results/               # 레거시 결과 (archive로 이동 권장)
```

---

## 1. 로그 구조 (`log/`)

### 1.1 Lint Logs (`log/lint/`)

nf-core lint 검증 결과 저장

```
log/lint/
├── singleton/
│   ├── 20260225_212024.txt
│   ├── 20260225_214931.txt
│   └── latest.txt → 20260225_214931.txt
├── family/
│   └── 20260225_220000.txt
└── test/
    └── 20260225_220100.txt
```

**파일 명명 규칙**: `YYYYMMDD_HHMMSS.txt`

**생성 방법**:
```bash
# Lint 실행
NXF_OFFLINE=true nf-core pipelines lint 2>&1 | tee lint_output.log

# 로그 저장
./scripts/save_logs.sh singleton lint
```

### 1.2 Diagnose Logs (`log/diagnose/`)

파이프라인 진단 보고서

```
log/diagnose/
├── singleton/
│   ├── 20260225_212024.txt
│   ├── 20260225_214931.txt
│   └── latest.txt
└── family/
    └── 20260225_220000.txt
```

**생성 방법**:
```bash
# 진단 실행 (Nextflow diagnose skill 사용)
# 진단 보고서 자동 생성 후:

./scripts/save_logs.sh singleton diagnose
```

### 1.3 Run Logs (`log/run/`)

일반 Nextflow 실행 로그

```
log/run/
├── singleton/
│   ├── 20260225_212024.txt
│   ├── 20260225_214931.txt
│   └── latest.txt
├── family/
│   └── 20260225_220000.txt
└── test/
    └── 20260225_220100.txt
```

**생성 방법**:
```bash
# 자동 저장 (run_pipeline.sh 사용)
./scripts/run_pipeline.sh singleton real --input samplesheet.csv

# 또는 수동 저장
nextflow run . --input samplesheet.csv
./scripts/save_logs.sh singleton run
```

### 1.4 Stub Run Logs (`log/stub_run/`)

Stub test 실행 로그

```
log/stub_run/
├── singleton/
│   ├── 20260225_212024.txt
│   └── latest.txt
└── family/
    └── 20260225_220000.txt
```

**생성 방법**:
```bash
# Stub test 실행
./scripts/run_pipeline.sh singleton stub

# 또는 수동
nextflow run . -profile test,docker -stub-run
./scripts/save_logs.sh singleton stub_run
```

---

## 2. Workspace 구조 (`workspace/`)

실행 결과를 저장하는 표준화된 공간

### 2.1 Singleton Workflow (`workspace/singleton/`)

```
workspace/singleton/
├── results/                        # 일반 테스트 결과
├── results_stub_20260225_212024/   # Stub test 결과 (timestamp 포함)
└── results_real_20260225_224500/   # 실제 데이터 실행 결과 (timestamp 포함)
```

### 2.2 Family Workflow (`workspace/family/`)

```
workspace/family/
├── results/                        # 일반 테스트 결과
├── results_stub_20260225_220000/   # Stub test 결과 (timestamp 포함)
└── results_real_20260226_103000/   # 실제 데이터 실행 결과 (timestamp 포함)
```

### 2.3 결과 디렉토리 용도

| 디렉토리 | 용도 | 예시 | 명명 규칙 |
|---------|------|------|-----------|
| `results/` | 일반 테스트 결과 | 개발 중인 기능 테스트 | `results/` |
| `results_stub_*/` | Stub test 결과 | `--stub-run` 모의 실행 | `results_stub_$(date +%Y%m%d_%H%M%S)/` |
| `results_real_*/` | 실제 데이터 실행 | Production 데이터 분석 | `results_real_$(date +%Y%m%d_%H%M%S)/` |

---

## 3. Work Directory (`work/`)

Nextflow 작업 디렉토리 (임시 파일)

```
work/
├── [hash]/  # Process 작업 디렉토리
│   ├── .command.sh
│   ├── .command.out
│   ├── .command.err
│   └── [output files]
```

**참고**: work/ 디렉토리는 Git 추적에서 제외됨 (`.gitignore`)

---

## 4. 헬퍼 스크립트 (`scripts/`)

### 4.1 `save_logs.sh`

로그 파일을 표준화된 구조에 저장

```bash
./scripts/save_logs.sh <workflow_type> <log_type>

# Examples
./scripts/save_logs.sh singleton run
./scripts/save_logs.sh family lint
./scripts/save_logs.sh test diagnose
```

**Workflow Types**:
- `singleton`
- `family`
- `test`
- `full`
- `debug`

**Log Types**:
- `run`: 일반 실행 (.nextflow.log)
- `stub_run`: Stub 실행
- `lint`: nf-core lint 결과
- `diagnose`: 진단 보고서

### 4.2 `run_pipeline.sh`

파이프라인 실행 래퍼

```bash
./scripts/run_pipeline.sh <workflow_type> <run_type> [nextflow_options...]

# Examples
./scripts/run_pipeline.sh singleton real --input samplesheet.csv --ref_map ref_map.tsv
./scripts/run_pipeline.sh family stub
./scripts/run_pipeline.sh test test --profile test,docker
```

**Workflow Types**:
- `singleton`, `family`, `test`, `full`, `debug`

**Run Types**:
- `real`: 실제 데이터 실행 → `workspace/<workflow>/results_real_$(date +%Y%m%d_%H%M%S)/`
- `stub`: Stub test → `workspace/<workflow>/results_stub_$(date +%Y%m%d_%H%M%S)/`
- `test`: 일반 테스트 → `workspace/<workflow>/results/`

---

## 5. 파일 명명 규칙

### 5.1 타임스탬프

형식: `YYYYMMDD_HHMMSS`

예시: `20260225_212024` (2026년 2월 25일 21시 20분 24초)

### 5.2 로그 파일

```
log/<log_type>/<workflow>/<timestamp>.txt
```

예시:
- `log/run/singleton/20260225_212024.txt`
- `log/lint/family/20260225_220000.txt`
- `log/diagnose/singleton/20260225_214931.txt`

### 5.3 결과 디렉토리

```
workspace/<workflow>/results_<run_type>_$(date +%Y%m%d_%H%M%S)/
```

예시:
- `workspace/singleton/results_real_20260225_224500/`
- `workspace/family/results_stub_20260225_220000/`
- `workspace/test/results/` (일반 테스트는 timestamp 없음)

---

## 6. 사용 예시

### 6.1 Singleton Workflow (실제 데이터)

```bash
# 실행 (outdir에 timestamp 자동 추가)
./scripts/run_pipeline.sh singleton real \
  --input samplesheet.csv \
  --genome GRCh38 \
  -profile amdtb,docker

# 결과 확인
ls workspace/singleton/results_real_*/
# DEEPVARIANT, HIPHASE, PARAPHASE, TRGT 결과
# 예: workspace/singleton/results_real_20260225_224500/

# 로그 확인
cat log/run/singleton/latest.txt
```

### 6.2 Family Workflow (Stub Test)

```bash
# 실행
./scripts/run_pipeline.sh family stub

# 결과 확인 (stub 파일들)
ls workspace/family/results_stub_*/
# 예: workspace/family/results_stub_20260225_220000/

# 로그 확인
cat log/stub_run/family/latest.txt
```

### 6.3 Lint 검증

```bash
# Lint 실행
NXF_OFFLINE=true nf-core pipelines lint 2>&1 | tee lint_output.log

# 로그 저장
./scripts/save_logs.sh singleton lint

# 최신 lint 결과 확인
cat log/lint/singleton/latest.txt
```

### 6.4 진단 (Diagnose)

```bash
# 진단 실행 (Claude Code /nextflow diagnose skill 사용)
# 자동으로 diagnosis_latest.txt 생성

# 로그 저장
./scripts/save_logs.sh singleton diagnose

# 최신 진단 보고서 확인
cat log/diagnose/singleton/latest.txt
```

---

## 7. 정리 및 관리

### 7.1 오래된 로그 정리

```bash
# 30일 이상 된 로그 삭제
find log/ -name "*.txt" -mtime +30 -delete

# 또는 archive로 이동
mkdir -p log/archive
find log/ -name "*.txt" -mtime +30 -exec mv {} log/archive/ \;
```

### 7.2 오래된 결과 정리

```bash
# 결과를 압축 후 archive로 이동
cd workspace/singleton/

# 특정 결과 압축 (예: 20260225_224500)
tar -czf results_real_20260225_224500.tar.gz results_real_20260225_224500/
mv results_real_20260225_224500.tar.gz ../../../archive/

# 또는 30일 이상 된 결과 자동 압축
find . -type d -name "results_real_*" -mtime +30 -exec tar -czf {}.tar.gz {} \;
find . -type d -name "results_real_*" -mtime +30 -exec rm -rf {} \;
```

### 7.3 Work Directory 정리

```bash
# 성공적으로 완료된 work 디렉토리 정리
nextflow clean -f

# 또는 수동 정리
rm -rf work/*
```

---

## 8. 마이그레이션 가이드

### 8.1 기존 결과를 새 구조로 이동

```bash
# 기존 results/ → workspace/ (timestamp 포함)
TIMESTAMP=$(date +%Y%m%d_%H%M%S)
mkdir -p workspace/singleton/results_real_${TIMESTAMP}
rsync -av results/strategy_a_final/ "workspace/singleton/results_real_${TIMESTAMP}/"

# 기존 로그 → log/
mkdir -p log/run/singleton
cp .nextflow.log "log/run/singleton/${TIMESTAMP}.txt"
```

### 8.2 레거시 파일 처리

```bash
# 기존 results/ 디렉토리를 archive로 이동
mkdir -p results/archive
mv results/strategy_a_* results/stub_test results/singleton_v* results/archive/
```

---

## 9. Git 설정

### 9.1 .gitignore

```
# 로그 (선택적 - 필요시 commit 가능)
log/

# Workspace 결과
workspace/

# Nextflow work directory
work/

# Nextflow cache
.nextflow/

# 임시 파일
*.tmp
diagnosis_*.txt
lint_*.log
```

### 9.2 Commit 추천

- ✅ Commit: `scripts/`, `docs/`
- ⚠️ 선택: `log/` (중요한 실행 로그만)
- ❌ 제외: `workspace/`, `work/`, `.nextflow/`

---

**작성일**: 2026-02-25
**버전**: 1.0.0
**상태: Active
