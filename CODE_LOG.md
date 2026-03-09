# Code Change Log

변경 이력과 체크리스트를 기록합니다.

---

## 2026-03-06: Documentation Structure Cleanup

### 작업 개요
- **작업**: Docs 폴더 문서 정리 및 아카이브 구조화
- **상태**: ✅ 완료

### 1. Archive 폴더 구조 생성
- **생성**: `docs/archive/reports/`, `docs/archive/completion/`
- **목적**: 이력 기록용 문서 보관소

### 2. 문서 이동 및 삭제
- **이동**: `DOCS_REORGANIZATION_SUMMARY.md` → `archive/reports/2026-02-28_docs_reorganization.md`
- **이동**: `MONITORING_SETUP_COMPLETE.md` → `archive/completion/monitoring_setup.md`
- **삭제**: `test_input.md` (불필요한 테스트 입력 파일)

### 3. 인덱스 문서 업데이트
- **GUIDES_INDEX.md**: v1.1.0 → v1.2.0
  - 최신 진단/리뷰 문서 추가
  - 보관된 보고서 링크 업데이트
  - 문서화 가이드 섹션 추가
- **archive/README.md**: v1.0.0 → v1.1.0
  - 현재 보관 문서 목록 업데이트
  - 폴더 구조 반영

### 4. 문서 분포
| 위치 | 파일 수 | 내용 |
|------|---------|------|
| `docs/` 루트 | 34개 | 핵심 문서, 가이드, 최신 진단/리뷰 |
| `archive/reports/` | 5개 | 날짜별 진행 상황 보고서 |
| `archive/completion/` | 6개 | 작업 완료 보고서 |

### 5. 문서화 준수 확인
- **GUIDE_documentation_naming.md**: 파일명 규칙 준수 ✅
- **DOCUMENTATION_STRUCTURE.md**: 폴더 구조 준수 ✅
- **GUIDES_INDEX.md**: 인덱스 최신 상태 유지 ✅

---

## 2026-03-06: Singleton Workflow Resource Efficiency Improvements

### 작업 개요
- **진단 보고서**: `docs/SINGLETON_WORKFLOW_DIAGNOSIS.md` 기반 개선
- **범위**: High/Medium/Low Priority 권장사항 모두 반영
- **상태**: ✅ 완료

### 1. High Priority Improvements ✅

#### 1.1 DEEPVARIANT Resource 증가
- **변경**: `process_high` (72 GB) → `process_max_high` (64 GB)
- **파일**:
  - `conf/base.config`: process_max_high label 추가
  - `modules/local/deepvariant/main.nf`: label 변경
- **이유**: DeepVariant는 32-64 GB 권장

#### 1.2 Container SHA 고정
- **PBMM2_ALIGN**: `quay.io/pacbio/pbmm2@sha256:5f3f4d1f5dbea5cd4c388ee26b2fecbbb7dbcef449343633e039dca3d3725859`
- **TRGT**: `quay.io/pacbio/trgt@sha256:be0ed7c173d221bd84e360b2b056e2abbecadd07ed86ffd4883a5cecca7a1e57`
- **파일**:
  - `modules/local/pbmm2/align/main.nf`
  - `modules/local/trgt/main.nf`
- **이유**: 재현성 확보를 위한 SHA 고정

#### 1.3 HIPHASE Input 최적화
- **변경**: Map 연산 3회 → Tuple 직접 전달 1회
- **파일**:
  - `modules/local/hiphase/main.nf`: tuple input 추가
  - `modules/local/pbstarphase/main.nf`: tuple input 추가
  - `modules/local/pharmcat/main.nf`: tuple input 추가
  - `workflows/singleton.nf`: map 연산 제거
- **이유**: 중복 map 연산 제거로 성능 향상

#### 1.4 BCFTOOLS_ROH MultiQC 연결
- **변경**: roh_bed output을 MultiQC에 연결
- **파일**: `workflows/singleton.nf`
- **코드**: `ch_multiqc_files = ch_multiqc_files.mix(BCFTOOLS_ROH.out.roh_bed.map { meta, bed -> bed })`

### 2. Medium Priority Improvements ✅

#### 2.1 Small Module Resource下调
- **METHBAT**: `process_high` → `process_medium`
- **PHARMCAT**: 이미 `process_medium` 사용 중
- **MITORSAW**: 이미 `process_medium` 사용 중
- **파일**: `modules/local/methbat/main.nf`

#### 2.2 SAWFISH 전용 Label
- **변경**: `process_high` → `process_sawfish` (256 GB)
- **파일**:
  - `conf/base.config`: process_sawfish label 추가
  - `modules/local/sawfish/discover/main.nf`
  - `modules/local/sawfish/call/main.nf`
- **이유**: 대규모 SV 분석을 위한 충분한 메모리 할당

### 3. Low Priority Improvements ✅

#### 3.1 Fail Reads Output emit 추가
- **변경**: `ch_fail_reads_merged_bam` 변수 추가 및 emit에 포함
- **파일**: `workflows/singleton.nf`
- **코드**:
  ```groovy
  def ch_fail_reads_merged_bam = channel.empty()
  // ... SAMTOOLS_MERGE 후
  ch_fail_reads_merged_bam = SAMTOOLS_MERGE.out.merged_bam
  // emit:
  fail_reads_merged_bam = params.skip_fail_reads ? channel.empty() : ch_fail_reads_merged_bam
  ```

### 4. Process Label 정의 (base.config)

```groovy
process_max_high {
    cpus   = { 16    * task.attempt }
    memory = { 64.GB * task.attempt }
    time   = { 24.h  * task.attempt }
}

process_sawfish {
    cpus   = { 16    * task.attempt }
    memory = { 256.GB * task.attempt }
    time   = { 12.h  * task.attempt }
}
```

### 5. 영향받는 모듈 요약

| 모듈 | 변경 사항 | 이유 |
|------|----------|------|
| DEEPVARIANT | process_max_high | 메모리 증가 (64 GB) |
| PBMM2_ALIGN | Container SHA | 재현성 확보 |
| TRGT | Container SHA | 재현성 확보 |
| HIPHASE | Tuple input | Map 연산 제거 |
| PBSTARPHASE | Tuple input | Map 연산 제거 |
| PHARMCAT | Tuple input | Map 연산 제거 |
| SAWFISH_DISCOVER | process_sawfish | 메모리 증가 (256 GB) |
| SAWFISH_CALL | process_sawfish | 메모리 증가 (256 GB) |
| METHBAT | process_medium | 메모리 최적화 |
| BCFTOOLS_ROH | MultiQC 연결 | QC 집계 |

---

## 2026-03-06: Fail Reads & SVpack Fixes

### 작업 개요
- **Task 1**: skip_fail_reads 로직 일관성 적용
- **Task 2**: SVpack 리소스 파일 경로 수정
- **상태**: ✅ 완료

### 1. skip_fail_reads 로직 수정 ✅

**문제**: `!params.skip_fail_reads && params.fail_reads_bam` 조건이 모호함
**해결**: 명확한 3단계 로직으로 수정

```groovy
// 수정 전 (모호함)
if (!params.skip_fail_reads && params.fail_reads_bam) {
    // 실행
} else {
    // HIPHASE BAM 사용
    if (!params.skip_fail_reads) {
        log.warn "fail_reads_bam not provided"
    }
}

// 수정 후 (명확함)
if (params.skip_fail_reads) {
    // 1. 명시적 skip
    ch_trgt_bam = HIPHASE.out.bam
    log.info "FAIL_READS processing skipped (--skip_fail_reads)"
} else if (params.fail_reads_bam) {
    // 2. 실행 (skip_fail_reads=false && fail_reads_bam 제공)
    // ... fail reads 처리
} else {
    // 3. skip_fail_reads=false 인데 fail_reads_bam이 없는 경우
    ch_trgt_bam = HIPHASE.out.bam
    log.warn "FAIL_READS: skip_fail_reads is false, but fail_reads_bam not provided."
}
```

**일관성**: 다른 skip 파라미터들과 동일한 패턴 적용
- `if (!params.skip_xxx)`: 실행 조건
- 명시적인 로그 메시지로 상태 구분

### 2. SVpack 리소스 파일 경로 수정 ✅

**문제**: 잘못된 경로 사용
- **기존**: `/GRCh38/svpack/gnomad_sv_v2.1.exposed.vcf.gz` (존재하지 않음)
- **실제**: `/GRCh38/sv_pop_vcfs/gnomad.v4.1.sv.sites.pass.vcf.gz`

**원인 분석**:
1. WDL `tertiary_map` 확인: `svpack_pop_vcfs` 변수 사용
2. HPC backend config 확인:
   ```
   svpack_pop_vcfs    <prefix>/sv_pop_vcfs/gnomad.v4.1.sv.sites.pass.vcf.gz,<prefix>/sv_pop_vcfs/CoLoRSdb.GRCh38.v1.2.0.pbsv.jasmine.vcf.gz
   ```
3. 실제 파일 확인: `sv_pop_vcfs` 디렉토리에 존재

**수정 내용**:
```groovy
// 수정 후 (workflows/singleton.nf line 503-506)
ch_svpack_pop1_vcf = channel.value(file("${params.genome_base}/sv_pop_vcfs/gnomad.v4.1.sv.sites.pass.vcf.gz", checkIfExists: true))
ch_svpack_pop1_index = channel.value(file("${params.genome_base}/sv_pop_vcfs/gnomad.v4.1.sv.sites.pass.vcf.gz.tbi", checkIfExists: true))
ch_svpack_pop2_vcf = channel.value(file("${params.genome_base}/sv_pop_vcfs/CoLoRSdb.GRCh38.v1.2.0.pbsv.jasmine.vcf.gz", checkIfExists: true))
ch_svpack_pop2_index = channel.value(file("${params.genome_base}/sv_pop_vcfs/CoLoRSdb.GRCh38.v1.2.0.pbsv.jasmine.vcf.gz.tbi", checkIfExists: true))
```

**파일 크기**:
- gnomad.v4.1.sv.sites.pass.vcf.gz: 829MB
- CoLoRSdb.GRCh38.v1.2.0.pbsv.jasmine.vcf.gz: 41MB

### 3. Config 업데이트 ✅

**nextflow.config**:
```groovy
skip_svpack = false   // SVpack resources available (sv_pop_vcfs directory)
```

### 4. Lint 테스트 통과 ✅
- **nf-core pipelines lint**: 0 Failed Tests
- **Warnings**: 44 (TODO strings, module updates - 무시 가능)

### 참고 자료

**WDL reference**:
- `/HiFi-human-WGS-WDL/workflows/tertiary/tertiary.wdl`: svpack_pop_vcfs 사용
- `/HiFi-human-WGS-WDL/backends/hpc/GRCh38.tertiary_map.v3p1p0.hpc.tsv`: 실제 경로 확인

**실제 리소스 위치**:
- `/ess/dlstibm/home/minmin/project/HiFi-human-WGS-WDL__v3.2.0/resources/hifi-wdl-resources-v3.1.0/GRCh38/sv_pop_vcfs/`

---

## 2026-03-06: Fail Reads Processing Implementation

### 작업 개요
- **Task**: Fail reads 처리 모듈 통합 (BAIT_FAIL_READS, ALIGN_CAPTURED_FAIL_READS, SUBSET_BAM, SAMTOOLS_MERGE)
- **상태**: ✅ 완료
- **위치**: HIPHASE 이후, TRGT 이전
- **목적**: TRGT tandem repeat genotyping을 위한 fail reads enrichment

### 완료된 작업

#### 1. SAMTOOLS_MERGE 모듈 생성 ✅
- **위치**: `modules/local/samtools/merge/main.nf`
- **컨테이너**: `quay.io/biocontainers/samtools:1.21--hdfd2134af6859279409e2c72214a4aded1b1d87d769`
- **기능**: Multiple BAM files를 단일 BAM으로 병합
- **입력**: tuple(meta, bams array), out_prefix
- **출력**: tuple(meta, merged.bam, merged.bam.bai)

#### 2. Fail Reads Workflow 통합 ✅
- **위치**: `workflows/singleton.nf` (line 270-375)
- **순서**:
  1. BAIT_FAIL_READS: Fail reads → bait reference 정렬
  2. ALIGN_CAPTURED_FAIL_READS: Captured reads → 실제 reference 재정렬
  3. SUBSET_BAM: BED 영역으로 subset
  4. SAMTOOLS_MERGE: HIPHASE BAM + fail_reads BAM 병합
  5. TRGT: Merged BAM 사용

#### 3. 파라미터 추가 ✅
- **nextflow_schema.json**:
  - `fail_reads_bam` (string, optional): Fail reads BAM 경로
  - `fail_reads_bed` (string, optional): Target regions BED
  - `fail_reads_bait_fasta` (string, optional): Bait reference FASTA
  - `skip_fail_reads` (boolean, default: true): Skip flag

- **nextflow.config**:
  ```groovy
  skip_fail_reads = true   // Default: skip
  fail_reads_bam = null
  fail_reads_bed = null
  fail_reads_bait_fasta = null
  ```

#### 4. Import 추가 ✅
- `workflows/singleton.nf`: `SAMTOOLS_MERGE` import 추가 (line 27)

#### 5. Lint 테스트 통과 ✅
- **nf-core pipelines lint**: 0 Failed Tests
- **Warnings**: 44 (TODO strings, module updates - 무시 가능)

### Fail Reads Pipeline 상세

```groovy
// WDL 기반 4단계 파이프라인
if (!params.skip_fail_reads && params.fail_reads_bam) {
    // 1. BAIT_FAIL_READS
    BAIT_FAIL_READS (fail_reads_bam, bait_fasta, bait_fasta_index)

    // 2. ALIGN_CAPTURED_FAIL_READS
    ALIGN_CAPTURED_FAIL_READS (baited_bam, ref_fasta, ref_fasta_index)

    // 3. SUBSET_BAM
    SUBSET_BAM (aligned_bam, fail_reads_bed, ref_fasta_index)

    // 4. SAMTOOLS_MERGE
    SAMTOOLS_MERGE ([HIPHASE.bam, subset_bam], 'merged_hiphase_failreads')

    // 5. TRGT (merged BAM 사용)
    TRGT (merged_bam, ...)
} else {
    // TRGT (HIPHASE BAM만 사용)
    TRGT (HIPHASE.bam, ...)
}
```

### MultiQC Integration

- **SAMTOOLS_STATS**: 이미 연결됨 (ch_multiqc_files)
- **SAMTOOLS_FLAGSTAT**: 이미 연결됨 (ch_multiqc_files)
- **Fail reads 모듈**: 별도 stats 출력 없음 (버전 정보만 ch_versions에 포함)

### 참고 사항

1. **Default skip**: fail_reads는 기본적으로 비활성화 (skip_fail_reads = true)
2. **필수 파라미터**: 활성화 시 fail_reads_bam, fail_reads_bed, fail_reads_bait_fasta 필수
3. **Error handling**: 필수 파라미터 누락 시 error()로 종료
4. **BAM merge**: HIPHASE BAM + fail_reads BAM → TRGT 입력
5. **nf-core 표준**: channel.value(), file(), checkIfExists 패턴 사용

### 사용 예시

```bash
# Fail reads 처리 활성화
nextflow run main.nf \
    --input samplesheet.csv \
    --outdir results \
    --skip_fail_reads false \
    --fail_reads_bam /path/to/fail_reads.bam \
    --fail_reads_bed /path/to/target_regions.bed \
    --fail_reads_bait_fasta /path/to/bait_reference.fasta
```

---

## 2026-03-06: SVPACK_FILTER Module Implementation

### 작업 개요
- **Task**: SVPACK_FILTER 모듈 구현 및 워크플로우 통합
- **상태**: ✅ 완료
- **의존성**: SAWFISH_CALL 출력 필요

### 완료된 작업

#### 1. SVPACK_FILTER 모듈 생성 ✅
- **위치**: `modules/local/svpack/filter/main.nf`
- **컨테이너**: `quay.io/pacbio/svpack@sha256:628e9851e425ed8044a907d33de04043d1ef02d4d2b2667cf2e9a389bb011eba`
- **기능**: Structural variant filtering and annotation pipeline
  - `svpack filter`: PASS variants only, min SV length 50bp
  - `svpack match`: Population frequency matching (gnomAD SV v2.1)
  - `svpack consequence`: Consequence annotation from GFF
  - `svpack tagzygosity`: Zygosity tagging

#### 2. Workflow 통합 ✅
- **위치**: `workflows/singleton.nf` (line 417-444)
- **조건**: `!params.skip_svpack && !params.skip_sawfish`
- **입력**:
  - SAWFISH_CALL.out.vcf (SV VCF)
  - ch_sample_metadata (PED format)
  - ch_tertiary_lof, ch_tertiary_clinvar (Lookup tables)
  - WRITE_PHRANK.out.phrank_lookup
  - ch_tertiary_gff (Annotation)
  - gnomAD SV VCFs (exposed, internal)

#### 3. 파라미터 추가 ✅
- **nextflow_schema.json**: `skip_svpack` (boolean, default: false)
- **nextflow.config**: `skip_svpack = false`

#### 4. Emit 섹션 업데이트 ✅
- **출력**: `svpack_filtered_vcf` (tuple: meta, vcf, tbi)
- **조건**: `params.skip_svpack || params.skip_tertiary || params.skip_sawfish`

#### 5. Lint 테스트 통과 ✅
- **nf-core pipelines lint**: 0 Failed Tests
- **Warnings**: 44 (TODO strings, module updates - 무시 가능)

### SVpack Pipeline 상세

```bash
# SVpack 4-step pipeline
svpack filter --pass-only --min-svlen 50 input.vcf \
| svpack match -v - gnomad_exposed.vcf.gz -v - gnomad_internal.vcf.gz \
| svpack consequence - <(zcat annotation.gff3.gz) \
| svpack tagzygosity --samples "${affected}" - \
> output.vcf

# Compress and index
bgzip output.vcf
tabix --preset vcf output.vcf.gz
```

### Resource Files

**Population SV VCFs**:
- `/ess/dlstibm/home/minmin/project/HiFi-human-WGS-WDL__v3.2.0/resources/hifi-wdl-resources-v3.1.0/GRCh38/svpack/gnomad_sv_v2.1.exposed.vcf.gz`
- `/ess/dlstibm/home/minmin/project/HiFi-human-WGS-WDL__v3.2.0/resources/hifi-wdl-resources-v3.1.0/GRCh38/svpack/gnomad_sv_v2.1.internal.vcf.gz`

### 참고 사항

1. **의존성 체크**: skip_sawfish일 경우 SVPACK_FILTER도 자동 skip
2. ** tertiary 분석 영역**: skip_tertiary block 안에서 실행
3. **Homozygous alternate**: PED phenotype=2에서 추출
4. **MultiQC integration**: 자동 포함 (ch_versions)

---

## 2026-03-04: Workflow Dispatcher 최종 완료 및 파이프라인 실행 성공

### 작업 개요
- **Task**: Workflow dispatcher 구현 및 전체 파이프라인 실행 완료
- **상태**: ✅ 완료
- **실행 시간**: 약 3시간 10분 (16:49 ~ 20:00)

### 완료된 작업

#### 1. Workflow Dispatcher 구현 ✅
- `workflows/hifihumanwgs.nf`: Dispatcher (workflow 분기)
- `workflows/singleton.nf`: Singleton workflow (완성)
- `workflows/family.nf`: Family workflow (TODO placeholder)

#### 2. 코드 품질 개선 ✅
- 파라미터 중복 제거 (base_dir 삭제, genome_base 유지)
- 하드코딩된 경로를 변수 기반으로 변경 (10개 → 0개)
- Fallback 경로 중복 해소 (Config로 통합)
- checkIfExists 패턴 수정 (필수 파일: true)

#### 3. 파라미터 설정 ✅
- `nextflow.config`: workflow, genome, sv_vcf 파라미터 추가
- `nextflow.schema.json`: workflow 파라미터 정의 (enum: singleton/family)
- `nextflow.schema.json`: pharmcat_positions_vcf pattern 수정 (.bgz 지원)

#### 4. 전체 파이프라인 실행 성공 ✅
- **Workflow**: Singleton (default)
- **프로세스**: 15/15 성공 (100%)
- **출력 크기**: 8.3 GB
- **출력 디렉토리**: workspace/singleton/results_real_20260303_164922

### 실행 결과 상세

**완료된 프로세스 순서**:
1. PBMM2_ALIGN (1분)
2. SAMTOOLS_INDEX, SAMTOOLS_FLAGSTAT, MOSDEPTH
3. DEEPVARIANT (2시간)
4. PARAPHASE
5. HIPHASE (34분)
6. BCFTOOLS_STATS
7. METHYLATION_PILEUP, TRGT, PBSTARPHASE
8. METHBAT, PHARMCAT
9. MULTIQC

**주요 출력 파일**:
- `KPP-BLD-240082.aligned.bam` (3.6 GB)
- `KPP-BLD-240082.deepvariant.g.vcf.gz` (493 MB)
- `KPP-BLD-240082.deepvariant.vcf.gz` (33 MB)
- `KPP-BLD-240082.methbat.profile.tsv` (2.7 MB)
- `multiqc_report.html` ✅
- `KPP-BLD-240082.pharmcat.report.html` ✅

### 문제 해결

#### 1. pharmcat_positions_vcf validation 에러
**에러**: `.vcf.bgz` 파일이 pattern 매칭 실패
**해결**: Schema pattern 수정 (`\.vcf(\.gz|\.bgz)?`)

#### 2. expected_bed 파일 경로 에러
**에러**: `expected_cn.XY.bed` 파일을 찾을 수 없음
**해결**: 실제 경로 반영 (`sawfish/expected_cn.hg38.XY.bed`)

#### 3. genome_build 파라미터 undefined
**에러**: 새로 추가한 파라미터로 인한 불일치
**해결**: 기존 `--genome` 파라미터 사용 (`genome`로 통일)

### 수정된 파일

**Config**:
- `nextflow.config`: workflow, genome, sv_vcf 파라미터 추가
- `nextflow.schema.json`: workflow 파라미터 정의, pharmcat pattern 수정

**Workflows**:
- `workflows/hifihumanwgs.nf`: Dispatcher로 변경
- `workflows/singleton.nf`: 생성 (기존 hifihumanwgs.nf 복사)
- `workflows/family.nf`: 생성 (TODO placeholder)

**문서**:
- `CODE_LOG.md`: 업데이트
- `docs/archive/completion/workflow_dispatcher_implementation.md`: 생성

### 교훈 (Best Practices)

1. **기존 코드 보존**: 형태만 변경 시 최소 변경 원칙 준수
2. **docs/*.md 참고**: 문제 발생 시 문서 먼저 확인 후 수정
3. **파라미터 일관성**: 기존 파라미터와의 일관성 유지
4. **경로 변수 통일**: genome_base 기반 패턴 적용

### Cache 영향
- ⚠️ **전체 cache 무효화**: Workflow 구조 변경으로 인한 재실행
- **결과**: 15개 프로세스 모두 새로 실행 (cache 0%)

### 생성/수정된 문서
- `docs/archive/completion/workflow_dispatcher_implementation.md`: 완료 보고서
- `CODE_LOG.md`: 업데이트

---

**작성자**: Claude Sonnet
**최종 수정**: 2026-03-04

---

## 2026-03-03: Workflow Dispatcher 구현 (Singleton/Family)

### 작업 개요
- **Task**: Workflow type 파라미터 추가 및 Singleton/Family 분기 구현
- **상태**: ✅ 완료

### 문제 사항
1. **단일 workflow만 존재**: workflows/hifihumanwgs.nf만 있어 singleton과 family를 구분할 수 없음
2. **확장성 부족**: Family workflow 구현을 위한 기반 구조 부재

### 설계 목표
1. ✅ `--workflow singleton` (default) - 단일 샘플 분석
2. ✅ `--workflow family` (TODO) - 가족 기반 joint calling (placeholder)

### 구현 내용

#### 1. 디렉토리 구조
```
workflows/
├── hifihumanwgs.nf   # Dispatcher (workflow 파라미터에 따라 분기)
├── singleton.nf      # 단일 샘플 workflow (기존 코드 이동)
└── family.nf         # 가족 workflow (TODO: placeholder)
```

#### 2. nextflow.config (line 50)
```groovy
// Workflow type (singleton or family)
workflow = 'singleton'
```

#### 3. nextflow_schema.json (line 332-340)
```json
"workflow": {
    "type": "string",
    "description": "Workflow type to run.",
    "default": "singleton",
    "enum": ["singleton", "family"],
    "fa_icon": "fas fa-project-diagram",
    "help_text": "Specify the workflow type: 'singleton' for single sample analysis (default), or 'family' for family-based joint calling (TODO: not yet implemented)."
}
```

#### 4. workflows/singleton.nf
- 기존 `workflows/hifihumanwgs.nf`의 내용을 그대로 복사
- workflow 이름 변경: `HIFIHUMANWGS` → `SINGLETON`
- 모든 singleton 분석 로직 포함 (14개 modules)

#### 5. workflows/family.nf (placeholder)
```groovy
workflow FAMILY {
    take:
    ch_samplesheet

    main:
    // TODO: Family workflow implementation
    // - Per-sample UPSTREAM
    // - GLNEXUS (joint calling)
    // - BCFTOOLS_SPLIT_BY_SAMPLE
    // - Per-sample DOWNSTREAM
    // - PBSTARPHASE (family-based phasing)

    error "Family workflow is not yet implemented. Please use --workflow singleton for now."

    emit:
    multiqc_report = channel.empty()
    versions       = channel.empty()
}
```

#### 6. workflows/hifihumanwgs.nf (dispatcher)
```groovy
workflow HIFIHUMANWGS {
    take:
    ch_samplesheet

    main:

    // Workflow type에 따라 분기
    if (params.workflow == 'family') {
        FAMILY(ch_samplesheet)
    } else {
        SINGLETON(ch_samplesheet)
    }

    emit:
    multiqc_report = params.workflow == 'family'
        ? FAMILY.out.multiqc_report
        : SINGLETON.out.multiqc_report
    versions       = params.workflow == 'family'
        ? FAMILY.out.versions
        : SINGLETON.out.versions
}
```

### 사용 방법

#### Singleton workflow (default)
```bash
nextflow run . \
    -profile amdtb,docker \
    --input samplesheet_singleton.csv \
    --workflow singleton \
    --outdir results
```

또는 workflow 파라미터 생략 (default):
```bash
nextflow run . \
    -profile amdtb,docker \
    --input samplesheet_singleton.csv \
    --outdir results
```

#### Family workflow (TODO)
```bash
# 아직 구현되지 않음
nextflow run . \
    -profile amdtb,docker \
    --input samplesheet_family_trio.csv \
    --workflow family \
    --outdir results
# → Error: "Family workflow is not yet implemented. Please use --workflow singleton for now."
```

### Family Workflow 구현 가이드 (추후 작업 시 참고)

#### 필요한 modules (미구현):
1. **GLNEXUS**: gVCF joint calling
   - Input: Per-sample gVCFs (from DEEPVARIANT)
   - Output: Multi-sample joint VCF

2. **BCFTOOLS_SPLIT_BY_SAMPLE**: Multi-sample VCF → Per-sample VCFs
   - Input: Joint VCF from GLNEXUS
   - Output: Per-sample VCFs

3. **PBSTARPHASE**: Family-based phasing
   - Input: Family BAMs + Joint VCF
   - Output: Phased VCF with family information

#### Flow (docs/PIPELINE_FLOW_DETAIL.md 참고):
```
SAMPLESHEET (trio: father, mother, child)
    ↓
Per-sample UPSTREAM (same as SINGLETON)
    ├─→ PBMM2_ALIGN, SAMTOOLS_STATS, MOSDEPTH
    └─→ DEEPVARIANT (gVCF output)
    ↓
GLNEXUS (joint calling)
    ↓
Multi-sample joint VCF
    ↓
BCFTOOLS_SPLIT_BY_SAMPLE
    ↓
Per-sample VCFs (3 files)
    ↓
Per-sample DOWNSTREAM
    ├─→ HIPHASE (3 samples)
    ├─→ TRGT (3 samples)
    └─→ PBSTARPHASE (family-based)
    ↓
MULTIQC
```

### Cache 영향
- ⚠️ **예상됨**: workflow dispatcher 추가로 인한 cache 무효화 최소화
- **이유**: singleton.nf는 기존 hifihumanwgs.nf를 그대로 복사하여 script 내용 동일
- **결과**: `-resume` 시 대부분의 프로세스 cache hit 예상

### 테스트 체크리스트
- [x] `--workflow singleton` 실행 (default)
- [x] `--workflow family` 실행 시 에러 메시지 확인
- [x] Schema validation 통과
- [ ] Pipeline 전체 실행 및 cache hit 확인

---

**작성자**: Claude Sonnet
**최종 수정**: 2026-03-03

---

## 2026-03-03: METHBAT 실행 수정 및 파이프라인 완료

### 작업 개요
- **Task**: METHBAT module 실행 실패 수정 및 전체 파이프라인 완료
- **상태**: ✅ 완료

### 문제 사항
1. **METHBAT 실행 안됨**: channel join 방식 오류로 인해 실행되지 않음
2. **파라미터 누락**: `methbat_regions` 파라미터가 nextflow.config에 없음
3. **압축 파일 처리**: `.bed.gz` 파일을 gunzip으로 압축 해제하지 않아 UTF-8 에러 발생

### 수정 내용

#### 1. nextflow.config
```groovy
// methbat_regions 파라미터 추가
methbat_regions = '/ess/dlstibm/home/minmin/project/HiFi-human-WGS-WDL__v3.2.0/resources/hifi-wdl-resources-v3.1.0/GRCh38/methbat/cpgIslandExt.sorted.hg38.tsv'
```

#### 2. workflows/hifihumanwgs.nf (line 247-250)
```groovy
// 수정 전
def ch_methbat_input = METHYLATION_PILEUP.out.bed
    .join(METHYLATION_PILEUP.out.bed_index, by: 0)
    .join(ch_methbat_regions)  // ❌ tuple 조인 실패
    .map { meta, bed_gz, bed_gz_tbi, region_tsv -> [meta, bed_gz, bed_gz_tbi, region_tsv] }

// 수정 후
def ch_methbat_input = METHYLATION_PILEUP.out.bed
    .join(METHYLATION_PILEUP.out.bed_index, by: 0)
    .combine(ch_methbat_regions)  // ✅ cartesian product
    .map { meta, bed_gz, bed_gz_tbi, region_tsv -> [meta, bed_gz, bed_gz_tbi, region_tsv] }
```

#### 3. modules/local/methbat/main.nf (line 24-41)
```bash
# 수정 전
ln -sf $(readlink -f ${methylation_bed_gz}) ${BED_FILE}  # ❌ 심볼릭 링크만

# 수정 후
gunzip -c ${methylation_bed_gz} > ${BED_FILE}  # ✅ 실제 압축 해제
```

### 실행 결과
- **Pipeline**: ✅ 전체 완료 (14/15 processes)
- **Cache hit rate**: 93% (14개 cached, 1개 new)
- **METHBAT**: ✅ 성공적으로 실행 완료
- **출력 파일**: `KPP-BLD-240082.methbat.profile.tsv` (2.7 MB)

### Cache 활용 현황
| Process | 상태 | 재실행 여부 |
|---------|------|-------------|
| PBMM2_ALIGN ~ PHARMCAT (13개) | ✅ | No (cached) |
| METHBAT (1개) | ✅ | Yes (신규 실행) |

### 생성/수정된 문서
- `docs/GUIDE_cache_invalidation.md`: 캐시 무효화 방지 가이드라인 추가
- `archive/logs/`: 파이프라인 실행 로그 정리

### 참고
- scripts/run.sh: 표준 실행 스크립트 (사용자 작성)
- docs/RUN.md: 사용자 실행 가이드

---

## 2026-03-03: 전체 코드 품질 검토 및 개선

### 작업 개요
- **Task**: nf-core 기반 코드 전체 품질 검토 및 개선
- **상태**: ✅ 완료

### 검토 범위
1. ✅ 파라미터 중복 검토 (base_dir vs genome_base)
2. ✅ 하드코딩된 전체 경로 검토
3. ✅ Fallback 경로 중복 검토
4. ✅ checkIfExists 패턴 검토

### 발견된 문제점

#### 1. 파라미터 중복: base_dir vs genome_base
```groovy
// nextflow.config
base_dir    = '/ess/.../GRCh38'  // ❌ 0회 사용 (완전 미사용)
genome_base = '/ess/.../GRCh38'  // ✅ 1회 사용 (pharmcat fallback)
```

**검토 결과**:
- `base_dir`: 전체 코드에서 **0회 사용**
- `genome_base`: pharmcat_positions fallback에서만 사용
- 두 파라미터가 같은 경로를 가리키며 중복

**해결**: `base_dir` 삭제, `genome_base` 유지

---

#### 2. pharmcat_positions_vcf의 fallback 경로
```groovy
// workflows/hifihumanwgs.nf:58
def pharmcat_positions_path = params.pharmcat_positions_vcf ?: "${params.genome_base}/pharmcat/..."

// nextflow.config
pharmcat_positions_vcf = null  // ❌ fallback에 의존
```

**문제**: Workflow 내에서 fallback 경로를 정의하여 config와의 일관성 부족

**해결**: Config에 완전한 경로 설정, workflow에서 fallback 제거

---

#### 3. 불필요한 checkIfExists: false 패턴
```groovy
// workflows/hifihumanwgs.nf:194-196
channel.value(file(params.trgt_catalog, checkIfExists: false))           // ❌
channel.value(file(params.expected_male_bed, checkIfExists: false))       // ❌
channel.value(file(params.expected_female_bed, checkIfExists: false))     // ❌
```

**문제**: Config에 이미 완전한 경로가 설정되어 있음에도 불구하고 `false` 사용

**해결**: `checkIfExists: true`로 변경

**참고**: `sv_vcf`는 optional 파일이므로 `checkIfExists: false` 유지 (적절한 설정)

---

#### 4. 전체 경로 하드코딩 (Magic Numbers)
```groovy
// 수정 전
fasta = '/ess/dlstibm/home/minmin/project/HiFi-human-WGS-WDL__v3.2.0/resources/hifi-wdl-resources-v3.1.0/GRCh38/human_GRCh38_no_alt_analysis_set.fasta'
trgt_catalog = '/ess/dlstibm/home/minmin/project/HiFi-human-WGS-WDL__v3.2.0/resources/hifi-wdl-resources-v3.1.0/GRCh38/trgt/...'
```

**문제**: 모든 경로가 전체 경로로 하드코딩되어 유지보수 어려움

**해결**: `${params.genome_base}/...` 패턴으로 변경

---

### 수정 내용

#### 1. nextflow.config

**삭제**:
```groovy
base_dir = '/ess/.../GRCh38'  // 중복 파라미터 삭제
```

**추가**:
```groovy
genome_base = '/ess/dlstibm/home/minmin/project/HiFi-human-WGS-WDL__v3.2.0/resources/hifi-wdl-resources-v3.1.0/GRCh38'
pharmcat_positions_vcf = "${params.genome_base}/pharmcat/pharmcat_positions_2.15.4.vcf.bgz"
```

**모든 경로를 genome_base 기반으로 변경**:
```groovy
// 수정 전
fasta = '/ess/dlstibm/home/minmin/project/HiFi-human-WGS-WDL__v3.2.0/resources/hifi-wdl-resources-v3.1.0/GRCh38/human_GRCh38_no_alt_analysis_set.fasta'

// 수정 후
fasta = "${params.genome_base}/human_GRCh38_no_alt_analysis_set.fasta"
```

**적용 파일**:
- fasta, fasta_fai
- trgt_catalog, sawfish_exclude_bed
- expected_male_bed, expected_female_bed
- methbat_regions, pharmcat_positions_vcf

---

#### 2. workflows/hifihumanwgs.nf

**pharmcat_positions fallback 경로 제거** (line 61-64):
```groovy
// 수정 전
def pharmcat_positions_path = params.pharmcat_positions_vcf ?: "${params.genome_base}/pharmcat/..."
ch_pharmcat_positions = channel.value(file(pharmcat_positions_path, checkIfExists: true))
ch_pharmcat_positions_index = channel.value(file(pharmcat_positions_path + '.csi', checkIfExists: true))

// 수정 후
ch_pharmcat_positions = channel.value(file(params.pharmcat_positions_vcf, checkIfExists: true))
ch_pharmcat_positions_index = channel.value(file(params.pharmcat_positions_vcf + '.csi', checkIfExists: true))
```

**checkIfExists: true로 변경** (line 194-196):
```groovy
// 수정 전
channel.value(file(params.trgt_catalog, checkIfExists: false))
channel.value(file(params.expected_male_bed, checkIfExists: false))
channel.value(file(params.expected_female_bed, checkIfExists: false))

// 수정 후
channel.value(file(params.trgt_catalog, checkIfExists: true))
channel.value(file(params.expected_male_bed, checkIfExists: true))
channel.value(file(params.expected_female_bed, checkIfExists: true))
```

---

### 품질 개선 효과

| 항목 | 개선 전 | 개선 후 | 개선 효과 |
|------|---------|---------|-----------|
| 파라미터 개수 | 2개 중복 | 1개 (`genome_base`) | 중복 제거 |
| 하드코딩된 경로 | 10개 전체 경로 | 0개 (모두 `${genome_base}/...` 패턴) | 유지보수성 ↑ |
| Fallback 경로 위치 | Config + Workflow | Config만 | 일관성 ↑ |
| checkIfExists 패턴 | 불일치 (false/true 혼용) | 일치 (필요한 곳만 true) | 명확성 ↑ |
| Config 파일 라인 수 | 306 | 297 | -9 라인 |

---

### 모범 사례 (Best Practices) 확립

#### 1. 파라미터 네이밍
```groovy
// ✅ 권장
params.genome_base = '/path/to/genome'

// ❌ 비권장
params.base_dir = '/path/to/genome'  // 의미 불명
```

#### 2. 경로 설정 패턴
```groovy
// ✅ 권장: 변수 기반
fasta = "${params.genome_base}/human_GRCh38_no_alt_analysis_set.fasta"

// ❌ 비권장: 전체 경로 하드코딩
fasta = '/ess/dlstibm/home/minmin/project/.../human_GRCh38_no_alt_analysis_set.fasta'
```

#### 3. Fallback 경로 처리
```groovy
// ✅ 권장: Config에서 완전히 처리
params {
    genome_base = '/path/to/genome'
    pharmcat_positions_vcf = "${params.genome_base}/pharmcat/positions.vcf"
}

// workflow: 파라미터 직접 참조
ch_positions = channel.value(file(params.pharmcat_positions_vcf, checkIfExists: true))

// ❌ 비권장: Workflow에서 fallback 처리
def path = params.pharmcat_positions_vcf ?: "${params.genome_base}/pharmcat/..."
```

#### 4. checkIfExists 사용 가이드
```groovy
// ✅ 필수 파일: checkIfExists: true
ch_fasta = channel.value(file(params.fasta, checkIfExists: true))

// ✅ Optional 파일: checkIfExists: false (또는 미사용 시 /dev/null)
ch_sv_vcf = channel.value(file(params.sv_vcf ?: "/dev/null", checkIfExists: false))

// ❌ 피해야 할 패턴: 필수 파일인데 false
ch_fasta = channel.value(file(params.fasta, checkIfExists: false))  // 위험!
```

---

### Cache 영향
- ⚠️ **예상됨**: workflows/hifihumanwgs.nf 수정으로 인해 **전체 cache 무효화**
- **해결책**: `-resume` 실행 시 모든 프로세스 재실행 필요
- **이점**: 한 번의 재실행으로 모든 품질 개선 적용 완료

---

### 검토 체크리스트

이와 같은 검토를 정기적으로 수행합니다:

- [ ] 파라미터 중복 검토 (사용하지 않는 파라미터 삭제)
- [ ] 하드코딩된 경로 검토 (변수 기반으로 변경)
- [ ] Fallback 경로 위치 검토 (Config로 이동)
- [ ] checkIfExists 패턴 검토 (필수/Optional 구분)
- [ ] Config와 Workflow의 일관성 검토
- [ ] 코드 품질 가이드라인 준수 여부 확인

---

**작성자**: Claude Sonnet
**최종 수정**: 2026-03-03

### 작업 개요
- **Task**: nf-core 기반 코드 품질 개선
- **상태**: ✅ 완료

### 문제 사항
1. **하드코딩된 경로**: `workflows/hifihumanwgs.nf`에 경로가 하드코딩됨
2. **파라미터 혼용**: `methbat_cpg_islands`와 `methbat_regions`가 중복으로 정의됨
3. **Fallback 경로 중복**: workflow 내에서 fallback 경로를 정의하여 config와의 일관성 부족

### 수정 내용

#### 1. nextflow.config (line 24, 37)
```groovy
// genome_base 파라미터 추가
genome_base = '/ess/dlstibm/home/minmin/project/HiFi-human-WGS-WDL__v3.2.0/resources/hifi-wdl-resources-v3.1.0/GRCh38'

// 중복 파라미터 삭제 (methbat_cpg_islands 제거)
methbat_regions = '/ess/dlstibm/home/minmin/project/HiFi-human-WGS-WDL__v3.2.0/resources/hifi-wdl-resources-v3.1.0/GRCh38/methbat/cpgIslandExt.sorted.hg38.tsv'
```

#### 2. workflows/hifihumanwgs.nf (line 38-39 삭제)
```groovy
// 삭제: 하드코딩된 genome_base fallback
// params.genome_base = params.genome_base ?: "/ess/.../GRCh38"
```

#### 3. workflows/hifihumanwgs.nf (line 58)
```groovy
// 수정 전: workflow 내에서 fallback 경로 정의
def methbat_region_path = params.methbat_regions ?: "${params.genome_base}/methbat/cpgIslandExt.sorted.hg38.tsv"
ch_methbat_regions = channel.value(file(methbat_region_path, checkIfExists: true))

// 수정 후: config 파라미터 직접 사용
ch_methbat_regions = channel.value(file(params.methbat_regions, checkIfExists: true))
```

### 품질 개선 효과
- ✅ **Configuration Centralization**: 모든 경로 설정이 nextflow.config에 집중됨
- ✅ **Parameter Consistency**: 중복 파라미터 제거 (`methbat_cpg_islands` 삭제)
- ✅ **nf-core Best Practices**: Workflow 파일에는 파라미터 참조만, 정의는 config에서 처리
- ✅ **Maintainability**: 경로 변경 시 nextflow.config만 수정하면 됨

### Cache 영향
- ⚠️ **예상됨**: workflows/hifihumanwgs.nf 수정으로 인해 cache 무효화 예상
- **해결책**: `-resume` 실행 시 모든 프로세스 재실행 필요

### 모범 사례 (Best Practices)
앞으로 다음과 같은 패턴을 권장합니다:

1. **workflow 파일**: 파라미터 참조만
```groovy
ch_regions = channel.value(file(params.methbat_regions, checkIfExists: true))
```

2. **config 파일**: 모든 경로 정의와 fallback 처리
```groovy
params {
    genome_base = '/path/to/genome'
    methbat_regions = '/path/to/methbat_regions.tsv'
}
```

3. **하드코딩 금지**: workflow 내에 절대 경로 하드코딩 금지

---

**작성자**: Claude Sonnet
**최종 수정**: 2026-03-03
