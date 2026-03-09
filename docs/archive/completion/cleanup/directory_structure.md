# 디렉토리 구조 정리 완료 보고서

날짜: 2026-02-25 21:58
Pipeline: nf-core/hifihumanwgs

---

## ✅ 정리 완료

### 삭제된 항목

#### 1. 로그 회전 파일 (9개)
```
.nextflow.log.1
.nextflow.log.2
...
.nextflow.log.9
```
- **사유**: 이미 log/run/singleton/에 저장됨
- **용량**: ~260 KB
- **작업**: 삭제 완료

#### 2. 구 로그 디렉토리
```
logs/ (24개 파일, 309KB)
```
- **파일들**:
  - pipeline_*.log (15개)
  - process_max_*.log (3개)
  - docker_test.log, singularity_bind_test.log
  - auto_monitor.log
- **작업**: `log/archive/`로 이동
- **새 경로**: `log/archive/*.log`

#### 3. 임시 디렉토리
```
null/  (테스트용 임시 디렉토리)
tmp/   (임시 로그 3개 파일)
```
- **작업**: 삭제 완료
- **tmp/ 로그**: `log/archive/`로 이동 후 삭제

---

## 📁 정리 후 구조

### 루트 디렉토리 상태
```
nf-core-hifihumanwgs/
├── assets/
├── conf/
├── docs/
├── log/                    # ✅ 표준화된 로그 구조
├── logs/                   # ❌ 제거됨 (log/archive/로 이동)
├── modules/
├── null/                   # ❌ 제거됨
├── scripts/                # ✅ 헬퍼 스크립트
├── subworkflows/
├── tests/
├── tmp/                    # ❌ 제거됨
├── workspace/              # ✅ 표준화된 결과 구조
├── work/                   # Nextflow work directory
├── main.nf
├── nextflow.config
└── ... (필수 파일들)
```

### Log 구조
```
log/
├── archive/          # ✅ 27개 오래된 로그
│   ├── pipeline_*.log
│   ├── process_max_*.log
│   └── stub_run_*.log
├── diagnose/
│   ├── singleton/    # 5개 파일
│   ├── family/
│   ├── test/
│   ├── full/
│   └── debug/
├── lint/
│   ├── singleton/    # 1개 파일
│   ├── family/
│   └── ...
├── run/
│   ├── singleton/    # 1개 파일
│   ├── family/
│   └── ...
└── stub_run/
    ├── singleton/
    ├── family/
    └── ...
```

### Workspace 구조
```
workspace/
├── singleton/
│   ├── results/         # 4.3 GB (strategy_a_test)
│   ├── results_stub/    # 4.4 GB (stub_test)
│   └── results_real/    # 8.7 GB (strategy_a_final)
├── family/
├── test/
├── full/
└── debug/
```

---

## 💾 디스크 사용량

| 디렉토리 | 용량 | 상태 |
|----------|------|------|
| work/ | 49 GB | Nextflow 작업 디렉토리 |
| workspace/ | 14 GB | 실행 결과 저장소 |
| log/ | 433 KB | 로그 저장소 |

**총 절감**: ~260 KB (로그 회전 파일)

---

## 🔄 정리 전후 비교

### Before
```
루트/
├── .nextflow.log.1 ~ .9  (9개 파일)
├── logs/                  (24개 파일)
├── null/                  (임시 디렉토리)
└── tmp/                   (3개 파일)
```

### After
```
루트/ (깔끔하게 정리됨)
├── main.nf, nextflow.config
├── log/                   (표준화된 구조)
└── workspace/             (표준화된 구조)
```

---

## ✅ 정리 완료 항목

### 1. 중복 로그 제거
- ✅ `.nextflow.log.*` 파일들 삭제
- ✅ `logs/` → `log/archive/` 통합
- ✅ `tmp/logs/` → `log/archive/` 이동

### 2. 임시 디렉토리 제거
- ✅ `null/` 삭제
- ✅ `tmp/` 삭제

### 3. 로그 아카이브 생성
- ✅ `log/archive/` 생성
- ✅ 27개 오래된 로그 보관

### 4. 표준화된 구조 유지
- ✅ `log/{diagnose,lint,run,stub_run}/`
- ✅ `workspace/{singleton,family,...}/`

---

## 📊 파일 분류

### Archive (log/archive/)
```
- pipeline_final_*.log (8개)
- pipeline_final_v*.log (4개)
- pipeline_v*.log (5개)
- pipeline_*_deepvariant*.log (3개)
- process_max_*.log (3개)
- docker_test.log
- singularity_bind_test.log
- stub_run_*.log (3개)
- auto_monitor.log
```

### Active Logs
- `log/diagnose/singleton/`: 5개
- `log/lint/singleton/`: 1개
- `log/run/singleton/`: 1개

---

## 🎯 향후 관리 가이드

### 1. 로그 정리 주기
```bash
# 30일 이상 된 archive 로그 삭제
find log/archive/ -name "*.log" -mtime +30 -delete

# 또는 압축 후 보관
cd log/archive/
tar -czf old_logs_$(date +%Y%m).tar.gz *.log
rm -f *.log
```

### 2. Work Directory 정리
```bash
# 성공적으로 완료된 작업 정리
nextflow clean -f

# 또는 전체 정리
rm -rf work/*
```

### 3. 오래된 Workspace 정리
```bash
# 6개월 이상 된 결과 압축
find workspace/ -name "results_*" -type d -mtime +180 -exec tar -czf {}.tar.gz {} \;
```

---

## ⚠️ 주의사항

### 1. Work Directory
- `work/` 디렉토리는 그대로 유지됨
- Nextflow 작업 디렉토리로 필수적임
- 필요시 `nextflow clean -f`로 정리

### 2. Archive 로그
- `log/archive/`에 있는 로그들은 참조용으로 보관됨
- 필요시 정리 가능 (30일 이상 된 것들)

### 3. Samplesheet 파일
- 루트 디렉토리의 samplesheet 파일들은 유지됨
- 테스트용으로 필요함

---

## ✅ 체크리스트

- [x] 중복 로그 파일 삭제
- [x] 임시 디렉토리 삭제
- [x] 로그 아카이브 생성 및 이동
- [x] 표준화된 구조 확인
- [x] 디스크 사용량 확인
- [x] 문서화

---

## 📞 관련 명령어

### 로그 확인
```bash
# 최신 로그 확인
cat log/run/singleton/latest.txt
cat log/lint/singleton/latest.txt
cat log/diagnose/singleton/latest.txt

# 아카이브 로그 확인
ls -lh log/archive/
```

### 구조 확인
```bash
# Log 구조
tree log/ -L 2

# Workspace 구조
tree workspace/ -L 2

# 디스크 사용량
du -sh log/ workspace/ work/
```

---

**작성자**: Claude (Directory Cleanup)
**승인자**: Minyoung Park
**상태**: ✅ 완료
**버전**: 1.0.0

---

## 📝 변경 이력

| 날짜 | 작업 | 비고 |
|------|------|------|
| 2026-02-25 | 초기 정리 | logs/, null/, tmp/ 제거 |
| 2026-02-25 | 아카이브 생성 | log/archive/ 생성 |
| 2026-02-25 | 문서화 | 본 문서 작성 |
