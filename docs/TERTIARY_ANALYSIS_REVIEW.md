# Tertiary Analysis 구현을 위한 6단계 검토 보고

**작성일**: 2026-03-05
**버전**: 1.0.0
**목적**: Tertiary Analysis (Slivar + SVPack) 구현을 위한 체계적 분석

---

## 1. Resource Path Mapping ✅

### 1.1 리소스 파일 위치 확인

**Base Path**: `/ess/dlstibm/home/minmin/project/HiFi-human-WGS-WDL__v3.2.0/resources/hifi-wdl-resources-v3.1.0/GRCh38/`

| 카테고리 | 파일/디렉토리 | 경로 | 상태 |
|---------|--------------|------|------|
| **Annotation** | ensembl.GRCh38.101.reformatted.gff3.gz | `GRCh38/ensembl.GRCh38.101.reformatted.gff3.gz` | ✅ 존재 |
| **Slivar JS** | slivar-functions.v0.2.8.js | `slivar/slivar-functions.v0.2.8.js` | ✅ 존재 |
| **LOF Lookup** | lof.gnomadv4p1.lookup | `slivar/lof.gnomadv4p1.lookup` | ✅ 존재 |
| **Clinvar Lookup** | clinvar_gene_desc.20250618T144412.txt | `slivar/clinvar_gene_desc.20250618T144412.txt` | ✅ 존재 |
| **Gnotate Files** | slivar_gnotate/gnomad | `GRCh38/slivar_gnotate/gnomad/` | ✅ 존재 (22 chr + X/Y) |
| **Population SV VCFs** | sv_pop_vcfs/ | `GRCh38/sv_pop_vcfs/` | ✅ 존재 |
| **Phrank Lookup** | phrank.tsv | **runtime 생성** (calculate_phrank.py) | ⚠️ 동적 생성 |

### 1.2 Gnotate Files 구조

```
GRCh38/slivar_gnotate/gnomad/
├── sli.var/1/gnotate-gnomad_{ac,af,nhomalt}.bin
├── sli.var/2/gnotate-gnomad_{ac,af,nhomalt}.bin
├── ...
├── sli.var/22/gnotate-gnomad_{ac,af,nhomalt}.bin
├── sli.var/X/gnotate-gnomad_{ac,af,nhomalt}.bin
├── sli.var/Y/gnotate-gnomad_{ac,af,nhomalt}.bin
└── gnomad.hg38.v4.1.custom.v1.zip
```

**특징**: slivar gnotate binary 파일들 (chromosome별)

### 1.3 Population SV VCFs

```
GRCh38/sv_pop_vcfs/
├── gnomad.v4.1.sv.sites.pass.vcf.gz
├── gnomad.v4.1.sv.sites.pass.vcf.gz.tbi
└── CoLoRSdb.GRCh38.v1.2.0.pbsv.jasmine.vcf.gz
```

---

## 2. Task 구현을 위한 디자인

### 2.1 WDL Task 분석

**Slivar Small Variant Task** (`tertiary.wdl` line 199-468):

**입력 파라미터** (13개):
```wdl
vcf, vcf_index                                    # HIPHASE small VCF
sample_metadata                                  # PED format
phrank_lookup                                     # 동적 생성
reference, reference_index                        # FASTA
gff                                                # Ensembl GFF
lof_lookup, clinvar_lookup                        # Lookup TSVs
slivar_js                                          # JavaScript expressions
gnotate_files                                    # gnomAD gnotate (zip 파일들)
af_expr, nhomalt_expr, ac_expr                   # Filtering expressions
info_fields                                       # Array[String]
min_gq                                             # Min GQ quality
```

**출력** (3개):
```wdl
filtered_vcf, filtered_vcf_index                 # Filtered small variants
compound_het_vcf, compound_het_vcf_index          # Compound heterozygous
filtered_tsv                                      # TSV output
```

**SVPack Filter Task** (`tertiary.wdl` line 469+):

**입력 파라미터**:
```wdl
sv_vcf, sv_vcf_index                              # HIPHASE/SAWFISH SV VCF
sample_metadata
population_vcfs                                  # gnomAD SV VCF + CoLoRSdb
gff                                                # Ensembl GFF
```

**출력**:
```wdl
svpack_vcf, svpack_vcf_index                     # Filtered SV VCF
```

### 2.2 Nextflow 디자인

**모듈 구조**:
```
modules/local/tertiary/
├── write_phrank/
│   └── main.nf
├── slivar_filter/
│   └── main.nf
└── svpack_filter/
    └── main.nf
```

**Workflow 통합 위치**:
- HIPHASE 이후
- MULTIQC 이전
- Optional: `--skip_tertiary` 파라미터로 제어

---

## 3. Module 확인

### 3.1 필요한 모듈 목록

| 모듈 | WDL Task | 복잡도 | 우선순위 | 비고 |
|------|----------|--------|----------|------|
| **WRITE_phrank** | write_phrank | 중간 | 1 | Phrank 계산 (Python) |
| **SLIVAR_FILTER** | slivar_small_variant | 높음 | 2 | Variant filtering & annotation |
| **SVPACK_FILTER** | svpack_filter_annotated | 높음 | 3 | SV filtering |
| **SLIVAR_SVPACK_TSV** | slivar_svpack_tsv | 중간 | 4 | SV VCF → TSV 변환 |

### 3.2 Container 이미지

**WDL reference**:
```wdl
write_phrank: wgs_tertiary@sha256:41059703...
slivar: quay.io/pacbio/slivar@sha256:f71a27f...
svpack: quay.io/pacbio/slivar@sha256:f71a27f... (동일)
```

---

## 4. 코드 확인

### 4.1 WDL Command 분석

**write_phrank** (line 32-50):
```bash
calculate_phrank.py \
  "${HPO_TERMS_TSV}" \
  "${HPO_DAG_TSV}" \
  "${ENSEMBL_TO_HPO_TSV}" \
  "${ENSEMBL_TO_HGNC}" \
  "${PHENOTYPES}" \
  phrank.tsv
```

**문제점**: HPO 관련 데이터 파일들이 container 내부에 있음 (`/opt/data/hpo/`)

**slivar_small_variant** command (line 250+):
```wdl
slivar expr \
  --processes ${threads} \
  --fasta ${reference} \
  --pass-only \
  --js ${slivar_js} \
  --vcf ${vcf} \
| bcftools csq \
  --local-csq \
  --ncsq 40 \
  --gff-annot ${gff} \
  --fasta-ref ${reference} \
  - \
  --output-type z \
  --output ${prefix}.norm.vcf.gz

slivar compound-hets \
  --vcf ${prefix}.norm.vcf.gz \
  --sample-field comphet_side \
  --allow-non-trios \
| bcftools view \
  --output-type z \
  --output ${prefix}.compound_het.vcf.gz
```

**특징**:
1. Slivar expr → bcftools csq (CSQ annotation)
2. Slivar compound-hets (compound heterozygous detection)
3. Gzip 압축 출력

### 4.2 주요 도구

| 도구 | 버전 | 용도 |
|------|------|------|
| slivar | v0.2.8 | Variant filtering & expression |
| bcftools | - | CSQ annotation, VCF manipulation |
| calculate_phrank.py | - | Phrank score 계산 |
| gnotate | - | gnomAD annotation (사전 처리됨) |

---

## 5. 전체 뼈대 구성 및 이후 살 붙이기

### 5.1 Workflow 통합 구조

```groovy
workflow SINGLETON {
    take:
    ch_samplesheet
    main:

    // ... existing modules ...

    // HIPHASE 완료 후
    if (!params.skip_tertiary) {
        // 1. Write Phrank lookup
        WRITE_phrank (
            params.phenotypes  // HPO terms
        )

        // 2. Slivar filter (small variants)
        SLIVAR_FILTER (
            HIPHASE.out.small_vcf,
            ch_sample_metadata,      // PED format
            WRITE_phrANK.out.phrank_lookup,
            ch_fasta.collect(),
            ch_fasta_fai.collect(),
            ch_gff,
            ch_lof_lookup,
            ch_clinvar_lookup,
            ch_slivar_js,
            ch_gnotate_files,
            params.tertiary_map.slivar_max_af,
            params.tertiary_map.slivar_max_nhomalt,
            params.tertiary_map.slivar_max_ac,
            params.tertiary_map.slivar_min_gq
        )

        // 3. SVPack filter (SV)
        if (!params.skip_svpack) {
            SVPACK_FILTER (
                HIPHASE.out.sv_vcf,
                ch_sample_metadata,
                ch_sv_pop_vcfs,
                ch_gff
            )

            // 4. SV VCF → TSV
            SLIVAR_SVPACK_TSV (
                SVPACK_FILTER.out.svpack_vcf,
                ch_sample_metadata,
                ch_lof_lookup,
                ch_clinvar_lookup,
                WRITE_phrANK.out.phrank_lookup
            )
        }
    }

    // ... rest of workflow ...
}
```

### 5.2 필요한 파라미터 (nextflow_schema.json)

```json
{
  "tertiary_map_file": {
    "type": "string",
    "format": "file-path",
    "description": "Path to tertiary analysis map file"
  },
  "skip_tertiary": {
    "type": "boolean",
    "description": "Skip tertiary analysis (variant filtering)",
    "default": true
  },
  "skip_svpack": {
    "type": "boolean",
    "description": "Skip SVPACK SV filtering",
    "default": true
  },
  "phenotypes": {
    "type": "string",
    "description": "Comma-delimited HPO terms for phenotypes",
    "default": "HP:0000001"
  }
}
```

### 5.3 Channel 준비

```groovy
// Tertiary resources
ch_gff = channel.value(file("/path/to/ensembl.GRCh38.101.reformatted.gff3.gz"))
ch_lof_lookup = channel.value(file("/path/to/lof.gnomadv4p1.lookup"))
ch_clinvar_lookup = channel.value(file("/path/to/clinvar_gene_desc.20250618T144412.txt"))
ch_slivar_js = channel.value(file("/path/to/slivar-functions.v0.2.8.js"))
ch_gnotate_files = channel.value([
    file("/path/to/gnomad.hg38.v4.1.custom.v1.zip"),
    file("/path/to/CoLoRSdb.GRCh38.v1.2.0.deepvariant.glnexus.zip")
])
ch_sv_pop_vcfs = channel.value([
    file("/path/to/gnomad.v4.1.sv.sites.pass.vcf.gz"),
    file("/path/to/CoLoRSdb.GRCh38.v1.2.0.pbsv.jasmine.vcf.gz")
])
```

---

## 6. 전체 검토 및 누락 확인 및 개선

### 6.1 누락 항목 확인 ✅

| 항목 | 상태 | 비고 |
|------|------|------|
| Resource files | ✅ 확인 | 모든 파일 존재 확인 |
| WDL task 정의 | ✅ 확인 | 3개 task 분석 완료 |
| Container 이미지 | ✅ 확인 | wgs_tertiary, slivar |
| Command structure | ✅ 확인 | slivar expr + bcftools csq |
| Gnotate files | ✅ 확인 | Binary files (22 chr + X/Y) |
| Lookup files | ✅ 확인 | LOF, Clinvar, Phrank (동적) |

### 6.2 잠재적 문제점

**문제 1: Gnotate Files 구조**
- WDL에서는 zip 파일 사용
- 실제 directory는 binary 파일들 (chromosome별)
- **해결**: zip 파일 경로 사용

**문제 2: Phrank Lookup 동적 생성**
- calculate_phrank.py 실행 필요
- HPO 데이터 파일들이 container 내부에 존재
- **해결**: WRITE_phrANK 모듈로 분리

**문제 3: Sample Metadata (PED format)**
- singleton workflow에서는 미정의
- **해결**: 빈 PED 파일 생성 또는 optional로 처리

**문제 4: 복잡도**
- Slivar expression 파싱
- gnotate 파일 처리
- Multiple output files
- **해결**: WDL command 그대로 사용

### 6.3 개선 사항

**1. 간소화 버전 우선 구현**
- Phase 1: WRITE_phrank + SLIVAR_FILTER만
- Phase 2: SVPACK_FILTER는 추후 추가
- 이유: SVPACK는 population VCF 필요, 복잡도 높음

**2. Default: skip_tertiary = true**
- Tertiary analysis는 기본적으로 비활성
- 명시적으로 활성화할 때만 실행

**3. Phenotypes 파라미터**
- 기본값: "HP:0000001" (All diseases)
- 사용자가 samplesheet에 입력 가능

---

## 7. 구현 순서 (권장)

### Phase 1: WRITE_phrank 모듈 (선택적)
```
modules/local/tertiary/write_phrank/main.nf
```
- Phrank 계산
- Python container 필요

### Phase 2: SLIVAR_FILTER 모듈 (핵심)
```
modules/local/tertiary/slivar_filter/main.nf
```
- Variant filtering & annotation
- Compound heterozygous detection

### Phase 3: Workflow 통합
```
workflows/singleton.nf
```
- HIPHASE 이후에 추가
- emit에 tertiary outputs 추가

### Phase 4: Schema & Config
```
nextflow_schema.json
nextflow.config
```
- 파라미터 추가
- Container 경로 설정

---

## 8. 참고 자료

### WDL 파일
- `/ess/.../workflows/tertiary/tertiary.wdl` - 전체 workflow
- `/ess/.../workflows/wdl-common/wdl/tasks/write_phrank.wdl` - Phrank task

### 리소스 경로
- `/ess/.../resources/hifi-wdl-resources-v3.1.0/GRCh38/` - 기본 리소스
- `/ess/.../resources/hifi-wdl-resources-v3.1.0/slivar/` - Slivar 리소스

### Container
- `wgs_tertiary@sha256:41059703...` - Tertiary analysis
- `quay.io/pacbio/slivar@sha256:f71a27f...` - Slivar

---

## 9. 다음 단계

1. **WRITE_phrank 모듈 생성** (30분)
2. **SLIVAR_FILTER 모듈 생성** (2시간)
3. **Workflow 통합** (30분)
4. **Schema 업데이트** (30분)
5. **테스트 실행** (1시간)

**총 예상 시간**: 4-5시간

---

**작성자**: Claude Sonnet
**검토 상태**: ✅ 완료
**다음 작업**: 모듈 구현 시작

