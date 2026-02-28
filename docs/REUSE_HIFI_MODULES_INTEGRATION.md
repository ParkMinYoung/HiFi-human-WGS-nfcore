# HiFi 필수 모듈 통합 가이드

**작성일**: 2026-02-27
**버전**: 1.0.0
**상태**: 완료

---

## 개요

nf-core HiFi Human WGS 파이프라인에 PacBio HiFi 전용 필수 모듈을 통합하는 방법에 대한 전문가 가이드입니다.

---

## 1. PARAPHASE (Read-based Phasing)

### 목적
- HiFi reads를 사용하여 read-based phasing 수행
- Haplotype block 생성

### 모듈 정보
- **Container**: `quay.io/pacbio/paraphase:3.4.0_build1`
- **Input**:
  - `tuple val(meta), path(bam), path(bai)`
  - `path ref_fasta`
  - `path ref_fasta_index`
- **Output**:
  - `tuple val(meta), path("*.paraphase.json"), emit: json`
  - `tuple val(meta), path("*.paraphase.bam"), path("*.paraphase.bam.bai"), emit: bam`
  - `tuple val(meta), path("*.paraphase.vcf.gz"), path("*.paraphase.vcf.gz.tbi"), emit: vcf`

### Workflow 통합 코드
```groovy
include { PARAPHASE } from '../modules/local/paraphase/main'

PARAPHASE (
    ch_aligned_bam,
    ch_fasta.collect(),
    ch_fasta_fai.collect()
)
ch_versions.bind(PARAPHASE.out.versions)
```

### 중요 사항
- PARAPHASE는 **PBMM2_ALIGN 후** 실행
- HIPHASE와는 별개의 phasing 방식
- 출력 VCF는 개별 gene VCF를 merge하여 생성

---

## 2. HIPHASE (Haplotype Phasing)

### 목적
- Haplotype-based phasing 수행
- DEEPVARIANT VCF 사용 (**중요**: PARAPHASE VCF 아님)

### 모듈 정보
- **Container**: `quay.io/pacbio/hiphase:1.6.0_build1`
- **Input**:
  - `tuple val(meta), path(bam), path(bai), path(vcf), path(vcf_tbi)`
  - `path ref_fasta`
  - `path ref_fasta_index`
- **Output**:
  - `tuple val(meta), path("*.hiphase.bam"), path("*.hiphase.bam.bai"), emit: bam`
  - `tuple val(meta), path("*.hiphase.vcf.gz"), path("*.hiphase.vcf.gz.tbi"), emit: vcf`
  - `path "*.hiphase.stats.json", emit: stats`
  - `path "*.hiphase.blocks.json", emit: blocks`
  - `path "*.hiphase.summary.json", emit: summary`

### Workflow 통합 코드
```groovy
include { HIPHASE } from '../modules/local/hiphase/main'

// 중요: HIPHASE는 DEEPVARIANT VCF 사용
ch_hiphase_input = PBMM2_ALIGN.out.bam
    .join(DEEPVARIANT.out.vcf, by: 0)
    .map { meta, bam, bai, vcf, tbi -> [meta, bam, bai, vcf, tbi] }

HIPHASE (
    ch_hiphase_input,
    ch_fasta.collect(),
    ch_fasta_fai.collect()
)
ch_versions.bind(HIPHASE.out.versions)
```

### 중요 사항
- **HIPHASE는 DEEPVARIANT VCF를 사용** (PARAPHASE VCF가 아님)
- Input: tuple(meta, bam, bai, vcf, tbi) - 5개 요소
- HIPHASE BAM은 downstream 모듈(TRGT, PBSTARPHASE, METHBAT)에서 사용

---

## 3. TRGT (Tandem Repeat Genotyping)

### 목적
- HiFi long-read 특성을 활용한 tandem repeat 정밀 분석
- STR (Short Tandem Repeat) genotyping

### 모듈 정보
- **Container**: `quay.io/pacbio/trgt:5.0.0_build3`
- **Input**:
  - `tuple val(meta), path(bam), path(bai)`
  - `path ref_fasta`
  - `path ref_fasta_index`
  - `path trgt_catalog`
  - `path expected_male_bed`
  - `path expected_female_bed`
- **Output**:
  - `tuple val(meta), path("*.trgt.sorted.vcf.gz"), path("*.trgt.sorted.vcf.gz.tbi"), emit: vcf`
  - `tuple val(meta), path("*.trgt.spanning.sorted.bam"), path("*.trgt.spanning.sorted.bam.bai"), emit: spanning_bam`

### Workflow 통합 코드
```groovy
include { TRGT } from '../modules/local/trgt/main'

TRGT (
    HIPHASE.out.bam,  // HIPHASE phased BAM 사용
    ch_fasta.collect(),
    ch_fasta_fai.collect(),
    channel.value(file(params.trgt_catalog, checkIfExists: false)),
    channel.value(file(params.expected_male_bed, checkIfExists: false)),
    channel.value(file(params.expected_female_bed, checkIfExists: false))
)
ch_versions.bind(TRGT.out.versions)
```

### 중요 사항
- **HIPHASE phased BAM 사용** (original BAM 아님)
- `meta.sex` 파라미터로 karyotype 결정 (MALE=XY, FEMALE=XX)
- TRGT catalog BED 파일 필요

### Reference 파일
```bash
trgt_catalog              = '.../adotto_strchive_20250827.hg38.bed.gz'
expected_male_bed          = '.../expected_cn.XY.bed'
expected_female_bed        = '.../expected_cn.XX.bed'
```

---

## 4. Workflow 의존성 관리

### 문제: DEEPVARIANT가 SAMTOOLS_INDEX 완료 전 실행됨

### 원인
- Nextflow는 기본적으로 병렬 실행 최적화
- 명시적 의존성이 없으면 동시에 SLURM 제출

### 해결 방법 1: Channel join으로 의존성 강제 (실패)

```groovy
// ❌ 실패: SAMTOOLS_INDEX.out.bai가 optional이라 채널 비어있음
ch_deepvariant_input = ch_aligned_bam
    .join(SAMTOOLS_INDEX.out.bai, by: 0)
    .map { meta, bam, bai, index_bai -> [meta, bam, bai] }
```

### 해결 방법 2: 의존성 제거 (현재 적용)

```groovy
// ✅ 현재 방식: PBMM2_ALIGN 완료 후 자동 실행
DEEPVARIANT (
    ch_aligned_bam,  // PBMM2_ALIGN.out.bam
    ch_fasta.collect(),
    ch_fasta_fai.collect()
)
```

### 실제 실행 순서
```
PBMM2_ALIGN (완료)
    ↓
SAMTOOLS_INDEX, SAMTOOLS_FLAGSTAT, SAMTOOLS_STATS, MOSDEPTH (병렬)
    ↓
DEEPVARIANT (PBMM2_ALIGN 완료 후 시작)
```

---

## 5. Emit 출력 설정

### 모든 HiFi 모듈 출력
```groovy
emit:
    multiqc_report = MULTIQC.out.report.toList()
    versions       = ch_collated_versions.toList()
    aligned_bam    = PBMM2_ALIGN.out.bam
    small_vcf      = DEEPVARIANT.out.vcf
    gvcf           = DEEPVARIANT.out.gvcf
    paraphase_bam  = PARAPHASE.out.bam
    paraphase_vcf  = PARAPHASE.out.vcf
    hiphase_bam    = HIPHASE.out.bam
    hiphase_vcf    = HIPHASE.out.vcf
    trgt_vcf       = TRGT.out.vcf
```

### 중요 사항
- Emit은 Family workflow에서도 사용됨
- Tuple 형식: `tuple val(meta), path(file), path(index)`
- Channel.toList()로 단일 리스트로 변환

---

## 6. conf/modules.config 설정

### PublishDir 설정 예시
```groovy
withName: 'PARAPHASE' {
    label = 'process_high'
    publishDir = [
        path: { "${params.outdir}/paraphase" },
        mode: params.publish_dir_mode,
        saveAs: { filename -> filename.equals('versions.yml') ? null : filename }
    ]
}

withName: 'HIPHASE' {
    label = 'process_high'
    publishDir = [
        path: { "${params.outdir}/hiphase" },
        mode: params.publish_dir_mode,
        saveAs: { filename -> filename.equals('versions.yml') ? null : filename }
    ]
}

withName: 'TRGT' {
    label = 'process_high'
    publishDir = [
        path: { "${params.outdir}/trgt" },
        mode: params.publish_dir_mode,
        saveAs: { filename -> filename.equals('versions.yml') ? null : filename }
    ]
}
```

---

## 7. 전체 Workflow 순서

```
PBMM2_ALIGN (HiFi reads → aligned BAM)
    ↓
SAMTOOLS_INDEX (BAM indexing)
    ↓
QC modules (병렬):
    ├─ SAMTOOLS_FLAGSTAT
    ├─ SAMTOOLS_STATS
    └─ MOSDEPTH
    ↓
DEEPVARIANT (Small variant calling)
    ↓
PARAPHASE (Read-based phasing)
    ↓
HIPHASE (Haplotype phasing + DEEPVARIANT VCF)
    ↓
TRGT (Tandem repeat genotyping, HIPHASE BAM 사용)
    ↓
BCFTOOLS_STATS (VCF QC)
    ↓
Optional modules:
    ├─ PBSTARPHASE
    ├─ METHYLATION_PILEUP
    ├─ METHBAT
    └─ PHARMCAT
    ↓
MULTIQC (QC aggregation)
```

---

## 8. Troubleshooting

### 문제 1: HIPHASE input tuple 크기 불일치
```groovy
// ❌ 오류: HIPHASE는 5개 요소 필요
HIPHASE (
    HIPHASE.out.bam,  // tuple(meta, bam, bai) - 3개만 전달됨
    ...
)

// ✅ 해결: 명시적 join
ch_hiphase_input = HIPHASE.out.bam
    .join(HIPHASE.out.vcf, by: 0)
    .map { meta, bam, bai, vcf, tbi -> [meta, bam, bai, vcf, tbi] }

HIPHASE (
    ch_hiphase_input,
    ...
)
```

### 문제 2: TRGT expected_male_bed 파일 누락
```groovy
// ❌ 오류: file(params.xxx)가 null일 때 에러
TRGT (
    ...,
    channel.value(file(params.expected_male_bed, checkIfExists: false))
)

// ✅ 해결: 명시적 null 체크 후 file() 생성
def male_bed = params.expected_male_bed ? file(params.expected_male_bed) : file('/dev/null')
TRGT (
    ...,
    channel.value(male_bed)
)
```

---

## 9. 참고 문서

- **PacBio PARAPHASE**: https://github.com/PacificBiosciences/ParaPhase
- **PacBio HIPHASE**: https://github.com/PacificBiosciences/HiPhase
- **PacBio TRGT**: https://github.com/PacificBiosciences/trgt
- **nf-core DSL2 docs**: https://www.nextflow.io/docs/latest/dsl2.html

---

**작성자**: Claude Sonnet
**최종 수정**: 2026-02-27
