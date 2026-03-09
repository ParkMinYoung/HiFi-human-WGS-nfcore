# Project Start - nf-core/hifihumanwgs

**작성일**: 2026-03-06
**버전**: 1.0.0
**목적**: 5분 프로젝트 이해

---

## 🎯 프로젝트 개요

**nf-core/hifihumanwgs**는 PacBio HiFi reads를 이용한 인간 전장유전체(WGS) 분석 파이프라인입니다.

### 핵심 특징
- 🧬 **HiFi 전용**: PacBio HiFi long reads 최적화
- 🔄 **WDL 이식**: WDL 버전(v3.2.0)을 Nextflow로 이식
- 📊 **Comprehensive**: Small variant + SV + Methylation + Pharmacogenomics
- 🏗️ **Modular**: nf-core DSL2 기반 모듈형 구조

---

## 🏗️ 파이프라인 구조

### 실행 워크플로우
```
singleton (단일 샘플)
└── family (가족 기반 예정 추가 예정)
```

### 주요 분석 모듈 (21개)

**1. Alignment & Preprocessing (3개)**
- PBMM2_ALIGN - HiFi reads 정렬
- SAMTOOLS_FLAGSTAT - BAM 통계
- SAMTOOLS_STATS - BAM QC

**2. Small Variant Calling (1개)**
- DEEPVARIANT - Small variant (SNV/Indel)

**3. Haplotype Phasing (3개)**
- PARAPHASE - Read-based phasing
- SAWFISH_DISCOVER/CALL - SV discovery
- HIPHASE - Haplotype phasing (small + SV)

**4. SV & Annotation (4개)**
- TRGT - Tandem repeat genotyping
- PBSTARPHASE - Star-based phasing (HLA)
- SVPACK_FILTER - SV filtering (optional)
- SLIVAR_FILTER - Tertiary analysis (optional)

**5. Methylation (2개)**
- METHYLATION_PILEUP - CpG methylation scores
- METHBAT - Methylation analysis

**6. Pharmacogenomics (1개)**
- PHARMCAT - Drug response prediction

**7. Quality Control (4개)**
- MOSDEPTH - Depth analysis
- BCFTOOLS_STATS - VCF statistics
- BCFTOOLS_ROH - Runs of homozygosity
- MULTIQC - Report aggregation

**8. Specialized (2개)**
- MITORSAW - Mitochondrial DNA analysis
- WRITE_PHRANK - Phrank score calculation

---

## 📂 프로젝트 구조

### 필수 디렉토리

```
nf-core-hifihumanwgs/
├── workflows/          # 워크플로우 정의
│   ├── singleton.nf    # 단일 샘플 워크플로우
│   └── family.nf       # 가족 워크플로우 (미구현)
├── modules/            # 분석 모듈
│   ├── local/          # 로컬 모듈 (이 프로젝트 특유)
│   └── nf-core/        # nf-core 표준 모듈
├── docs/               # 문서 (이 문서 포함)
├── conf/               # 설정 파일
└── nextflow.config      # 메인 설정
```

### 참고 리소스

**WDL 원본**: `/path/to/HiFi-human-WGS-WDL__v3.2.0/`
**리소스**: `/path/to/resources/hifi-wdl-resources-v3.1.0/GRCh38/`

---

## 🚀 빠른 시작

### 1. Lint 테스트
```bash
nf-core pipelines lint --dir .
```

### 2. 실제 데이터 실행
```bash
bash scripts/run.sh
```

### 3. 출력 확인
```bash
ls results/
```

---

## 📖 문서 가이드

### AI Agent 추천 경로
1. 📄 이 문서 (START.md) - 5분
2. 📄 [CODE_LOG.md](CODE_LOG.md) - 최신 변경 확인
3. 📄 [PIPELINE_FLOW_DETAIL.md](PIPELINE_FLOW_DETAIL.md) - 구조 파악
4. 📚 [INDEX.md](INDEX.md) - 전체 문서 맵

### 신규 개발자 추천 경로
1. 📖 [START.md](START.md) - 프로젝트 이해
2. 📚 [GUIDES_INDEX.md](GUIDES_INDEX.md) - 가이드 목록
3. 📄 [PIPELINE_FLOW_DETAIL.md](PIPELINE_FLOW_DETAIL.md) - 구조 학습
4. 📝 [GUIDE_workflow_development.md](GUIDE_workflow_development.md) - SOP 학습

---

## 🧩 핵심 기술

### Nextflow DSL2
- Process-based 모듈 구조
- Channel-based 데이터 흐름
- Container support (Docker/Singularity)

### Skip 파라미터
```groovy
skip_sawfish         = false   // SV calling
skip_mitorsaw        = false   // mtDNA 분석
skip_methbat          = false   // Methylation
skip_pharmcat        = false   // Pharmacogenomics
skip_svpack          = false   // SV filtering
skip_tertiary        = false   // Tertiary analysis
skip_fail_reads      = true    // Fail reads 처리
```

### Resource Labels
```groovy
process_low           // 12 GB
process_medium        // 36 GB
process_high          // 72 GB
process_max_high      // 64 GB (new)
process_sawfish       // 256 GB (new)
process_max           // 240 GB
```

---

## ⚙️ 개발 환경

### 필수 도구
- Nextflow 24.10.0+
- Docker 또는 Singularity
- nf-core toolkit

### 참조 설정
```bash
nextflow.config      # 메인 설정
base.config           # 기본 리소스
modules.config        # 모듈별 설정
```

---

## 🎓 학습 경로

### Level 1: 이해 (1일)
- 프로젝트 개요 파악
- 문서 구조 이해
- 기본 용어 학습

### Level 2: 실습 (3일)
- 간단 모듈 추가
- 테스트 실행
- 문서 기록

### Level 3: 숙련 (1주)
- 복잡한 모듈 통합
- 문제 해결
- 코드 리뷰

---

## 🔗 중요 링크

| 문서 | 용도 |
|------|------|
| **[INDEX.md](INDEX.md)** | 전체 문서 맵 |
| **[CODE_LOG.md](CODE_LOG.md)** | 변경 이력 |
| **[PIPELINE_FLOW_DETAIL.md](PIPELINE_FLOW_DETAIL.md)** | 상세 플로우 |
| **[TODO.md](TODO.md)** | 미완료 작업 |
| **[GUIDES_INDEX.md](GUIDES_INDEX.md)** | 가이드 목록 |

---

## 💡 자주 묻는 질문

**Q: 새로운 모듈을 추가하려면?**
A: [GUIDE_module_integration.md](GUIDE_module_integration.md) 참조

**Q: 에러가 발생했는데?**
A: [GUIDE_troubleshooting.md](GUIDE_troubleshooting.md) → [GUIDE_error_handling.md](GUIDE_error_handling.md)

**Q: 테스트는 어떻게?**
A: [GUIDE_testing.md](GUIDE_testing.md)

**Q: Cache가 안 먹는데?**
A: [GUIDE_cache_invalidation.md](GUIDE_cache_invalidation.md)

---

**관리자**: Claude Sonnet
**최종 수정**: 2026-03-06
**버전**: 1.0.0
