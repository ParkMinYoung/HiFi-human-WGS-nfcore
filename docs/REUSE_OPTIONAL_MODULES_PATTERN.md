# Optional 모듈 통합 패턴 가이드

**작성일**: 2026-02-27
**버전**: 1.0.0
**상태**: 완료

---

## 개요

nf-core 파이프라인에서 optional 모듈을 통합하는 표준 패턴과 skip 파라미터 관리 방법입니다.

---

## 1. 기본 패턴: 조건부 실행

### 패턴 구조
```groovy
if (!params.skip_module_name) {
    MODULE (
        input_channels
    )
    ch_versions.bind(MODULE.out.versions)
} else {
    log.info "MODULE skipped (--skip_module_name)"
}
```

### 장점
- 코드가 명확히 보임
- Log에 skip 메시지 기록
- Emit에서 조건부 처리 필요 없음

---

## 2. Optional 모듈 Input 처리

### 문제: Optional reference 파일이 null일 때

### 해결 방법 1: Ternary operator
```groovy
def optional_file = params.optional_file ? file(params.optional_file) : file('/dev/null')

MODULE (
    ...,
    channel.value(optional_file)
)
```

### 해결 방법 2: channel.empty()
```groovy
MODULE (
    ...,
    params.optional_file ? channel.value(file(params.optional_file)) : channel.empty()
)
```

### 해결 방법 3: file() with checkIfExists
```groovy
// ⚠️ 주의: null이면 에러
MODULE (
    ...,
    channel.value(file(params.optional_file, checkIfExists: false))
)

// ✅ 권장: Ternary operator
def optional_file = params.optional_file ? file(params.optional_file) : file('/dev/null')
```

---

## 3. Emit에서 Optional 출력 처리

### 패턴 1: Ternary operator (권장)
```groovy
emit:
    optional_output = params.skip_module ? channel.empty() : MODULE.out.output
```

### 패턴 2: 항상 channel 반환
```groovy
emit:
    optional_output = MODULE.out.output  // skip 시 빈 channel, 모듈 미실행 시 빈 channel
```

### 권장 사항
- Ternary operator 사용으로 명시적 의도 표현
- Skip 시 빈 channel로 emit하여 downstream 처리 용이

---

## 4. PBSTARPHASE (Star-based Phasing)

### 목적
- SV VCF를 사용하여 star-based phasing
- HLA typing 및 pharmacogenomics

### 통합 코드
```groovy
include { PBSTARPHASE } from '../modules/local/pbstarphase/main'

if (!params.skip_pbstarphase) {
    // HIPHASE BAM + VCF 개별 추출
    PBSTARPHASE (
        HIPHASE.out.bam,
        HIPHASE.out.vcf.map { meta, vcf, tbi -> vcf },
        HIPHASE.out.vcf.map { meta, vcf, tbi -> tbi },
        ch_fasta.collect()
    )
    ch_versions.bind(PBSTARPHASE.out.versions)
} else {
    log.info "PBSTARPHASE skipped (--skip_pbstarphase)"
}
```

### Input 매핑
```groovy
// PBSTARPHASE input:
// 1. tuple val(meta), path(bam), path(bai)
// 2. path phased_vcf
// 3. path phased_vcf_tbi
// 4. path ref_fasta

// HIPHASE.out.vcf는 tuple(meta, vcf, tbi)이므로 개별 추출 필요
```

### Schema 설정
```json
"skip_pbstarphase": {
    "type": "boolean",
    "default": false,
    "description": "Skip PBSTARPHASE analysis.",
    "help_text": "Skip PBSTARPHASE (Star-based phasing). Default: false (enabled)."
}
```

---

## 5. METHYLATION_PILEUP + METHBAT

### 목적
- HiFi BAM에서 methylation pileup 생성
- CpG island region 분석

### 통합 코드
```groovy
include { METHYLATION_PILEUP } from '../modules/local/methylation_pileup/main'
include { METHBAT } from '../modules/local/methbat/main'

if (!params.skip_methbat) {
    def ch_cpg_islands = params.methbat_cpg_islands
        ? file(params.methbat_cpg_islands)
        : file('/dev/null')

    METHYLATION_PILEUP (
        HIPHASE.out.bam,
        ch_cpg_islands,
        ch_fasta.collect()
    )
    ch_versions.bind(METHYLATION_PILEUP.out.versions)

    METHBAT (
        HIPHASE.out.bam.map { meta, bam, bai -> [[id: meta.id]] },
        METHYLATION_PILEUP.out.bed.map { meta, bed -> bed }
    )
    ch_versions.bind(METHBAT.out.versions)
} else {
    log.info "METHBAT skipped (--skip_methbat)"
}
```

### METHYLATION_PILEUP 모듈
```groovy
process METHYLATION_PILEUP {
    input:
    tuple val(meta), path(bam), path(bai)
    path cpg_islands_tsv
    path ref_fasta

    output:
    tuple val(meta), path("${meta.id}.methylation.pileup.bed"), emit: bed

    script:
    """
    # CpG island TSV → BED 변환
    awk 'NR>1 {print $1"\\t"$2"\\t"$3"\\t"$4}' ${cpg_islands_tsv} > cpg_islands.bed

    # Methylation pileup 생성
    # (실제 구현 시 modbam2bed 등 필요)
    """
}
```

### Reference 파일
```bash
methbat_cpg_islands = '/path/to/cpgIslandExt.sorted.hg38.tsv'
```

### Schema 설정
```json
"methbat_cpg_islands": {
    "type": "string",
    "format": "file-path",
    "pattern": "^\\S+\\.(bed|tsv)(\\.gz)?$",
    "description": "Path to CpG islands BED/TSV file (optional).",
    "help_text": "CpG islands for methylation analysis. BED or TSV format (chrom, start, end, name)."
}
```

---

## 6. PHARMCAT (Pharmacogenomics)

### 목적
- Pharmacogenomics 분석
- PGx (Pharmacogenomics) allele identification

### 통합 코드
```groovy
include { PHARMCAT } from '../modules/local/pharmcat/main'

if (!params.skip_pharmcat) {
    def pharmcat_positions = params.pharmcat_positions_vcf
        ? file(params.pharmcat_positions_vcf)
        : file('/dev/null')

    PHARMCAT (
        HIPHASE.out.bam,
        HIPHASE.out.vcf.map { meta, vcf, tbi -> vcf },
        HIPHASE.out.vcf.map { meta, vcf, tbi -> tbi },
        ch_fasta.collect(),
        channel.value(pharmcat_positions)
    )
    ch_versions.bind(PHARMCAT.out.versions)
} else {
    log.info "PHARMCAT skipped (--skip_pharmcat)"
}
```

### Input 매핑
```groovy
// PHARMCAT input:
// 1. tuple val(meta), path(bam), path(bai)
// 2. path phased_vcf
// 3. path phased_vcf_tbi
// 4. path ref_fasta
// 5. path pharmcat_positions
```

---

## 7. Skip 파라미터 관리

### nextflow.config 설정
```groovy
params {
    // Optional analysis modules
    skip_pbstarphase = false  // default: 활성화
    skip_methbat     = false  // default: 활성화
    skip_pharmcat    = false  // default: 활성화
}
```

### nextflow_schema.json 설정
```json
{
    "skip_pbstarphase": {
        "type": "boolean",
        "default": false,
        "description": "Skip PBSTARPHASE analysis.",
        "help_text": "Skip PBSTARPHASE (Star-based phasing). Default: false (enabled)."
    },
    "skip_methbat": {
        "type": "boolean",
        "default": false,
        "description": "Skip METHBAT methylation analysis.",
        "help_text": "Skip METHBAT (Methylation analysis). Default: false (enabled)."
    },
    "skip_pharmcat": {
        "type": "boolean",
        "default": false,
        "description": "Skip PHARMCAT pharmacogenomics analysis.",
        "help_text": "Skip PHARMCAT (Pharmacogenomics). Default: false (enabled)."
    }
}
```

### 중요 사항
- **default: false** = 기본적으로 **활성화**
- `--skip_module` flag로 비활성화
- nf-core 관행: skip으로 시작하지 않음

---

## 8. Emit 처리

```groovy
emit:
    // 필수 모듈
    aligned_bam    = PBMM2_ALIGN.out.bam
    small_vcf      = DEEPVARIANT.out.vcf
    paraphase_bam  = PARAPHASE.out.bam
    hiphase_bam    = HIPHASE.out.bam
    trgt_vcf       = TRGT.out.vcf

    // Optional 모듈
    pbstarphase_json = params.skip_pbstarphase ? channel.empty() : PBSTARPHASE.out.json
    pbstarphase_tsv  = params.skip_pbstarphase ? channel.empty() : PBSTARPHASE.out.tsv
    methbat_profile  = params.skip_methbat ? channel.empty() : METHBAT.out.profile
    pharmcat_report  = params.skip_pharmcat ? channel.empty() : PHARMCAT.out.report_html
```

---

## 9. conf/modules.config 설정

### PublishDir 패턴
```groovy
withName: 'PBSTARPHASE' {
    label = 'process_high'
    publishDir = [
        path: { "${params.outdir}/pbstarphase" },
        mode: params.publish_dir_mode,
        saveAs: { filename -> filename.equals('versions.yml') ? null : filename }
    ]
}

withName: 'METHYLATION_PILEUP' {
    label = 'process_medium'
    publishDir = [
        path: { "${params.outdir}/methylation_pileup" },
        mode: params.publish_dir_mode,
        saveAs: { filename -> filename.equals('versions.yml') ? null : filename }
    ]
}

withName: 'METHBAT' {
    label = 'process_high'
    publishDir = [
        path: { "${params.outdir}/methbat" },
        mode: params.publish_dir_mode,
        saveAs: { filename -> filename.equals('versions.yml') ? null : filename }
    ]
}

withName: 'PHARMCAT' {
    label = 'process_medium'
    publishDir = [
        path: { "${params.outdir}/pharmcat" },
        mode: params.publish_dir_mode,
        saveAs: { filename -> filename.equals('versions.yml') ? null : filename }
    ]
}
```

---

## 10. 전체 Workflow 구조

```
필수 모듈:
  PBMM2_ALIGN → DEEPVARIANT → PARAPHASE → HIPHASE → TRGT → MULTIQC

Optional 모듈 (skip 파라미터로 제어):
  HIPHASE → PBSTARPHASE
  HIPHASE → METHYLATION_PILEUP → METHBAT
  HIPHASE → PHARMCAT
```

---

## 11. Troubleshooting

### 문제 1: Optional reference 파일 null 에러
```
ERROR ~ Argument of `file()` function cannot be null
```

**원인**: `file(params.xxx, checkIfExists: false)`가 null일 때 에러

**해결**:
```groovy
// ❌ 실패
channel.value(file(params.optional_file, checkIfExists: false))

// ✅ 해결
def optional_file = params.optional_file ? file(params.optional_file) : file('/dev/null')
channel.value(optional_file)
```

### 문제 2: Emit에서 채널 크기 불일치

**원인**: Skip 시 빈 채널 반환 안 함

**해결**:
```groovy
// ❌ 문제: skip 시에도 MODULE.out.output 접근 시도
optional_output = MODULE.out.output

// ✅ 해결: Ternary operator
optional_output = params.skip_module ? channel.empty() : MODULE.out.output
```

---

## 12. 참고 문서

- **nf-core skip patterns**: https://nf-co.re/looper/
- **Nextflow conditionals**: https://www.nextflow.io/docs/latest/script.html#conditionals
- **DSL2 best practices**: https://www.nextflow.io/docs/latest/dsl2.html

---

**작성자**: Claude Sonnet
**최종 수정**: 2026-02-27