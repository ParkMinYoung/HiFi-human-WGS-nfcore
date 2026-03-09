# 디렉토리 구조 설정 완료 보고서

날짜: 2026-02-25 21:50
Pipeline: nf-core/hifihumanwgs

---

## ✅ 완료된 작업

### 1. 표준화된 디렉토리 구조 생성

#### Log 구조
```
log/
├── diagnose/{singleton,family,test,full,debug}/
├── lint/{singleton,family,test,full,debug}/
├── run/{singleton,family,test,full,debug}/
└── stub_run/{singleton,family,test,full,debug}/
```

**총 생성**: 20개 디렉토리 (4개 유형 × 5개 workflow)

#### Workspace 구조
```
workspace/
├── singleton/{results,results_stub,results_real}/
├── family/{results,results_stub,results_real}/
├── test/{results,results_stub,results_real}/
├── full/{results,results_stub,results_real}/
└── debug/{results,results_stub,results_real}/
```

**총 생성**: 15개 디렉토리 (5개 workflow × 3개 결과 유형)

### 2. 기존 파일 이동

#### 로그 파일 (7개)
- ✅ `diagnosis_latest.txt` → `log/diagnose/singleton/20260225_214931.txt`
- ✅ `lint_offline.log` → `log/lint/singleton/20260225_214931.txt`
- ✅ `.nextflow.log` → `log/run/singleton/20260225_214942.txt`
- ✅ 진단 파일 3개 → `log/diagnose/singleton/`

#### 결과 파일 (14GB)
- ✅ `results/archive/strategy_a_final/` → `workspace/singleton/results_real/`
- ✅ `results/singleton_final/` → `workspace/singleton/results_real/`
- ✅ `results/archive/stub_test/` → `workspace/singleton/results_stub/`
- ✅ `results/archive/strategy_a_test/` → `workspace/singleton/results/`

### 3. 헬퍼 스크립트 생성

#### `scripts/save_logs.sh`
- 로그 파일을 표준화된 구조에 자동 저장
- 지원하는 로그 타입: run, stub_run, lint, diagnose
- 지원하는 workflow: singleton, family, test, full, debug

**사용법**:
```bash
./scripts/save_logs.sh <workflow_type> <log_type>
./scripts/save_logs.sh singleton run
./scripts/save_logs.sh family lint
```

#### `scripts/run_pipeline.sh`
- 파이프라인 실행 래퍼
- 자동으로 `--outdir`을 workspace 구조에 맞게 설정
- 실행 로그 자동 저장

**사용법**:
```bash
./scripts/run_pipeline.sh <workflow_type> <run_type> [nextflow_options...]
./scripts/run_pipeline.sh singleton real --input samplesheet.csv
./scripts/run_pipeline.sh family stub
```

### 4. 문서화

#### `docs/DIRECTORY_STRUCTURE.md`
- 전체 디렉토리 구조 설명
- 파일 명명 규칙 (YYYYMMDD_HHMMSS)
- 사용 예시
- 마이그레이션 가이드

---

## 📊 파일 명명 규칙

### 타임스탬프 형식
```
YYYYMMDD_HHMMSS
예: 20260225_214931 (2026-02-25 21:49:31)
```

### 로그 파일
```
log/<log_type>/<workflow>/<timestamp>.txt

예시:
- log/run/singleton/20260225_214931.txt
- log/lint/family/20260225_220000.txt
- log/diagnose/singleton/20260225_214931.txt
```

### 결과 디렉토리
```
workspace/<workflow>/results_<run_type>/

예시:
- workspace/singleton/results_real/  (실제 데이터)
- workspace/family/results_stub/     (stub test)
- workspace/test/results/            (일반 테스트)
```

---

## 🎯 주요 기능

### 1. 자동 로그 저장
```bash
# 파이프라인 실행
./scripts/run_pipeline.sh singleton real --input samplesheet.csv

# 자동으로 로그 저장됨
# → log/run/singleton/20260225_214931.txt
# → log/run/singleton/latest.txt (symlink)
```

### 2. 표준화된 결과 위치
```bash
# 실제 데이터 실행
./scripts/run_pipeline.sh singleton real --input samplesheet.csv
# → workspace/singleton/results_real/

# Stub test
./scripts/run_pipeline.sh singleton stub
# → workspace/singleton/results_stub/

# 일반 테스트
./scripts/run_pipeline.sh test test
# → workspace/test/results/
```

### 3. Lint 및 진단 로그 관리
```bash
# Lint 실행
NXF_OFFLINE=true nf-core pipelines lint 2>&1 | tee lint_output.log
./scripts/save_logs.sh singleton lint
# → log/lint/singleton/20260225_214931.txt

# 진단 실행
# diagnosis_latest.txt 생성 후
./scripts/save_logs.sh singleton diagnose
# → log/diagnose/singleton/20260225_214931.txt
```

---

## 📁 현재 상태

### 로그 파일
```
log/diagnose/singleton/: 5 files
log/lint/singleton/: 1 file
log/run/singleton/: 1 file
```

### Workspace
```
workspace/singleton/results_real/: 8.7 GB (strategy_a_final)
workspace/singleton/results_stub/: 4.4 GB (stub_test)
workspace/singleton/results/: 4.3 GB (strategy_a_test)
```

---

## 🔄 마이그레이션 완료 상황

### 기존 파일 → 새 구조
- ✅ Diagnosis files (6개) → `log/diagnose/singleton/`
- ✅ Lint logs (1개) → `log/lint/singleton/`
- ✅ Run logs (1개) → `log/run/singleton/`
- ✅ Results (14GB) → `workspace/singleton/`

### 레거시 정리
- ✅ `results/archive/` 생성 및 이동 완료
- ⏳ 루트 디렉토리 정리 (선택사항)

---

## 📖 사용 가이드

### Singleton Workflow 실행 (실제 데이터)
```bash
./scripts/run_pipeline.sh singleton real \
  --input tests/data/samplesheet_singleton_test.csv \
  --genome GRCh38 \
  --ref_map /path/to/ref_map.tsv \
  -profile amdtb,docker

# 결과: workspace/singleton/results_real/
# 로그: log/run/singleton/latest.txt
```

### Family Workflow 실행 (Stub Test)
```bash
./scripts/run_pipeline.sh family stub

# 결과: workspace/family/results_stub/
# 로그: log/stub_run/family/latest.txt
```

### Lint 검증
```bash
NXF_OFFLINE=true nf-core pipelines lint 2>&1 | tee lint_output.log
./scripts/save_logs.sh singleton lint

# 결과: log/lint/singleton/latest.txt
```

---

## ⚠️ 주의사항

### 1. Work Directory
`work/` 디렉토리는 그대로 유지됩니다.
- Nextflow 작업 디렉토리
- Git 추적 제외 (`.gitignore`)
- 필요시 `nextflow clean -f`로 정리

### 2. Results 디렉토리
기존 `results/` 디렉토리는 `results/archive/`로 이동했습니다.
- 새로운 실행은 `workspace/`로 저장됩니다
- 레거시 `results/`는 참조용으로 보관

### 3. 로그 파일
루트 디렉토리의 로그 파일들은 복사되었습니다.
- 원본 파일들은 그대로 유지됨
- 필요시 삭제 가능:
  ```bash
  rm -f diagnosis_latest.txt lint_*.log
  ```

---

## 🔧 다음 작업 (선택사항)

### 1. 루트 디렉토리 정리
```bash
# 레거시 로그 파일 삭제
rm -f diagnosis_*.txt lint_*.log

# 또는 archive로 이동
mkdir -p archive/logs
mv diagnosis_*.txt lint_*.log archive/logs/
```

### 2. Git 설정 업데이트
```bash
# .gitignore에 추가
echo "log/" >> .gitignore
echo "workspace/" >> .gitignore
```

### 3. README 업데이트
- 새로운 디렉토리 구조 반영
- `scripts/run_pipeline.sh` 사용법 추가

---

## ✅ 완료 체크리스트

- [x] Log 디렉토리 구조 생성 (20개)
- [x] Workspace 디렉토리 구조 생성 (15개)
- [x] 기존 로그 파일 이동 (7개)
- [x] 기존 결과 파일 이동 (14GB)
- [x] save_logs.sh 스크립트 생성
- [x] run_pipeline.sh 스크립트 생성
- [x] DIRECTORY_STRUCTURE.md 문서 작성
- [x] 실행 권한 부여 (chmod +x)

---

## 📞 도움말

### 스크립트 사용법 확인
```bash
./scripts/save_logs.sh --help
./scripts/run_pipeline.sh --help
```

### 문서 참조
```bash
cat docs/DIRECTORY_STRUCTURE.md
```

---

**작성자**: Claude (Directory Structure Setup)
**승인자**: Minyoung Park
**상태**: ✅ 완료
**버전**: 1.0.0
