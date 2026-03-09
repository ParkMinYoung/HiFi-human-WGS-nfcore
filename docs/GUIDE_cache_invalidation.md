# Nextflow Resume Cache Invalidation 가이드

## 목차

1. [개요](#개요)
2. [Cache 무효화 5가지 원인](#cache-무효화-5가지-원인)
3. [Cache 무효화 방지 체크리스트](#cache-무효화-방지-체크리스트)
4. [실전 사례 분석](#실전-사례-분석)
5. [모범 사례 및 권장 사항](#모범-사례-및-권장-사항)

---

## 개요

Nextflow의 `-resume` 기능은 workflow 실행 중 이전에 완료된 작업을 건너뛰어 중단된 지점부터 실행을 재개하는 강력한 기능입니다. 그러나 특정 조건에서는 cache가 무효화되어 모든 작업이 처음부터 다시 실행될 수 있습니다.

본 가이드는 cache 무효화 원인을 분석하고, 이를 방지하기 위한 전문가 수준의 제안을 제공합니다.

**핵심 원칙:** > "Cache 무효화는 피할 수 없지만, 최소화하고 관리할 수는 있습니다."

---

## Cache 무효화 5가지 원인

### 1. Workflow-level Parameter 변경 ⚠️ **가장 흔한 원인**

#### 원인
Workflow에서 새로운 parameter가 추가되거나 기존 parameter의 기본값이 변경되면, **모든 downstream process의 cache hash가 재계산**됩니다.

#### 예시

```groovy
// workflows/hifihumanwgs.nf

// ❌ 문제 사례: workflow 내부에서 기본값 설정
workflow HIFIHUMANWGS {
    take:
    ch_samplesheet
    main:

    // 새로운 parameter 추가 → 모든 downstream cache 무효화
    params.genome_base = params.genome_base ?: "/path/to/resources"

    // genome_base를 사용하는 channel들
    ch_methbat_regions = channel.value(file(
        "${params.genome_base}/methbat/cpgIslandExt.sorted.hg38.tsv"
    ))
    ch_pharmcat_positions = channel.value(file(
        "${params.genome_base}/pharmcat/pharmcat_positions.vcf.bgz"
    ))

    // PBMM2_ALIGN부터 모든 process가 재실행됨
}
```

#### 결과
```
캐시된 process: PBMM2_ALIGN, SAMTOOLS_INDEX, DEEPVARIANT...
재실행되는 process: 전체 (upstream + downstream)
```

#### 해결 방법

**Option 1: Schema에서 기본값 설정**
```json
// nextflow_schema.json
{
  "params.genome_base": {
    "type": "string",
    "default": "/path/to/resources",
    "description": "Genome resource base directory"
  }
}
```

**Option 2: Channel에서 `checkIfExists` 사용**
```groovy
ch_methbat_regions = channel.value(file(
    params.methbat_regions ?: "${params.genome_base}/methbat/...",
    checkIfExists: true  // 파일이 없으면 경로만 생성, hash에 영향 최소화
))
```

**Option 3: Late binding 사용**
```groovy
// 필요한 시점에만 channel 생성
if (!params.skip_methbat) {
    ch_methbat_regions = channel.value(file(params.methbat_regions))
}
```

---

### 2. Work Directory 삭제 ❌ **치명적 원인**

#### 원인
Nextflow는 work directory의 결과물을 기반으로 cache를 판단합니다. Work directory를 삭제하면 모든 cache가 소멸됩니다.

#### 예시

```bash
# ❌ 잘못된 정리 방법
rm -rf work/*/                    # 모든 캐시 삭제
rm -rf work/*/METHBAT*            # 특정 process 삭제라도 hash 영향
find work -name ".exitcode" -exec sh -c 'if [ $(cat {}) -ne 0 ]; then dirname {} | xargs rm -rf; fi' \;  # directory path 변경으로 hash 무효화
```

#### 해결 방법

**Option 1: 실패한 work만 정리 (Nextflow CLI)**
```bash
# 24시간 전의 실패한 작업만 정리
nextflow clean -f -before 24h

# 실패한 작업만 정리
nextflow clean -f -failed
```

**Option 2: Interactive 정리**
```bash
# 정리할 작업을 선택적으로 삭제
nextflow clean -dry-run  # 미리보기
nextflow clean -f          # 실제 정리
```

**Option 3: 특정 process만 정리**
```bash
# 특정 process만 완전히 삭제 (신중하게 사용)
rm -rf work/*/<hash>/METHBAT*  # Hash directory 직접 삭제
```

---

### 3. Process Script/Container 변경

#### 원인
Process의 script 내용, container image, resource 설정이 변경되면 해당 process의 cache가 무효화됩니다.

#### 예시

```groovy
// ❌ Container 변경
process METHYLATION_PILEUP {
    - container "biocontainers/samtools:1.22.1"
    + container "quay.io/pacbio/pb-cpg-tools@sha256:..."

    // Cache 무효화
}

// ❌ Label 변경 (resource hash 변경)
process METHYLATION_PILEUP {
    - label 'process_medium'
    + label 'process_high'

    // Memory/CPU resource 변경으로 cache 무효화
}

// ❌ Script 로직 변경
process METHYLATION_PILEUP {
    script:
    """
    - echo "stub output" > output.bed
    + aligned_bam_to_cpg_scores --bam ${bam} --ref ${ref}

    // Script hash 변경으로 cache 무효화
    """
}
```

#### 해결 방법

**Option 1: Container image 고정**
```dockerfile
# Dockerfile
# ❌ Bad: tag만 사용 (최신 버전으로 자동 업데이트)
FROM biocontainers/samtools:latest

# ✅ Good: SHA256 고정
FROM quay.io/pacbio/pb-cpg-tools@sha256:afd5468a423fe089f1437d525fdc19c704296f723958739a6fe226caa01fba1c
```

**Option 2: Label/resource 안정화**
```groovy
// ✅ 처음부터 적절한 resource 할당
process METHYLATION_PILEUP {
    tag "$meta.id"
    label 'process_high'  // High memory/CPU 필요

    cpus 16
    memory '32 GB'
    time '4h'

    // 변경 최소화
}
```

**Option 3: Version 관리**
```groovy
// ✅ Process versioning
process METHYLATION_PILEUP {
    tag "$meta.id"
    label 'process_high'

    // Version 2: 실제 tool 구현
    script:
    """
    aligned_bam_to_cpg_scores --version
    ...
    """
}
```

---

### 4. Input Channel 구조 변경

#### 원인
Process의 input tuple 구조가 변경되면 input hash가 재계산되어 cache가 무효화됩니다.

#### 예시

```groovy
// ❌ Input tuple 구조 변경
process METHBAT {
    - input:
    -     tuple val(meta), path(methylation_pileup_beds)

    + input:
    +     tuple val(meta), path(methylation_bed_gz), path(methylation_bed_gz_tbi), path(region_tsv)

    // Input hash 변경으로 cache 무효화
}
```

#### 해결 방법

**Option 1: Tuple append 패턴 사용**
```groovy
// ✅ Downstream에서 필요한 정보만 추가
workflow HIFIHUMANWGS {
    // 기존 output 유지
    def ch_base_output = PROCESS_A.out.file  // tuple(meta, file)

    // 필요한 정보만 join (구조 변경 최소화)
    def ch_enhanced = ch_base_output
        .join(PROCESS_A.out.index, by: 0)
        .map { meta, file, index -> [meta, file, index] }

    PROCESS_B(ch_enhanced)
}
```

**Option 2: Optional input 처리**
```groovy
// ✅ Optional input은 별도 channel로 처리
process METHBAT {
    input:
    tuple val(meta), path(methylation_bed_gz)
    path methylation_bed_gz_tbi    // Optional
    path region_tsv                // Optional

    script:
    """
    # Conditional logic로 cache hash 최소화
    if [ -f "${methylation_bed_gz_tbi}" ]; then
        # index 사용
    else
        # index 없이도 작동하도록
    fi
    """
}
```

---

### 5. Output 파일 이름/경로 변경

#### 원인
Process의 output 파일 이름이나 경로가 변경되면 downstream process의 input hash가 변경됩니다.

#### 예시

```groovy
// ❌ Output 파일명 변경
process METHYLATION_PILEUP {
    output:
    - tuple val(meta), path("${meta.id}.methylation.pileup.bed"), emit: bed

    + tuple val(meta), path("${meta.id}.cpg_pileup.combined.bed.gz"), emit: bed

    // Downstream에서 file명 참조로 cache 무효화
}
```

#### 해결 방법

**Option 1: 일관된 파일 네이밍 규칙**
```groovy
// ✅ 처음부터 파일 네이밍 규칙 정립
process METHYLATION_PILEUP {
    output:
    tuple val(meta), path("${meta.id}.cpg_pileup.combined.bed.gz"), emit: bed
    tuple val(meta), path("${meta.id}.cpg_pileup.combined.bed.gz.tbi"), emit: bed_index

    // {process}_{sample}.{ext} 패턴 유지
}
```

**Option 2: Downstream에서 파일명 무시**
```groovy
// ✅ Downstream에서 meta 정보만 사용
process METHBAT {
    input:
    tuple val(meta), path(bed_gz), path(bed_gz_tbi), path(region_tsv)

    script:
    """
    # File명이 아니라 meta.id 사용
    ln -sf $(readlink -f ${bed_gz}) ${meta.id}.bed.gz
    ...
    """
}
```

---

## Cache 무효화 방지 체크리스트

### 📋 Pipeline 작성 시

#### 설계 단계
- [ ] **Parameter 최소화**: 필수 parameter만 workflow에 추가
- [ ] **Schema 기본값**: 모든 기본값은 `nextflow_schema.json`에 정의
- [ ] **Input/output 구조 안정화**: Process I/O 구조는 한 번 정하고 유지
- [ ] **Container 고정**: SHA256 digest 사용으로 버전 고정
- [ ] **Resource 설정**: Label/CPU/Memory는 처음부터 적절히 설정

#### Module 개발 시
- [ ] **단일 책임 범위**: 하나의 process가 하나의 작업만 담당
- [ ] **Output 안정화**: 파일명 패턴을 일관되게 유지
- [ ] **Optional 처리**: Optional input은 conditional logic으로 처리
- [ ] **Stub 구현**: Stub는 실제 output과 동일한 구조 생성

#### 테스트 단계
- [ ] **단위 테스트**: 각 process 개별적으로 cache 작동 확인
- [ ] **Integration 테스트**: Workflow 전체 cache 작동 확인
- [ ] **Resume 테스트**: 중단 후 resume로 정상 작동 확인

---

### 🔄 Resume 실행 시

#### 실행 전
- [ ] **변경사항 확인**: Git diff로 무엇이 변경되었는지 파악
- [ ] **영향도 분석**: 변경사항이 cache에 미칠 영향 평가
- [ ] **백업 전략**: Work directory 백업 여부 결정
- [ ] **Dry-run**: `nextflow run -dry-run`으로 실행 계획 확인

#### 실행 중
- [ ] **Work directory 보존**: 절대 삭제하지 않음
- [ ] **모니터링**: 어떤 process가 cached되고 재실행되는지 확인
- [ ] **로그 확인**: `.nextflow.log`로 cache hit rate 확인

#### 실행 후
- [ ] **성공 여부 확인**: 모든 process가 완료되었는지 확인
- [ ] **Git commit**: 성공한 실행 상태를 commit
- [ ] **Tag 생성**: 안정화된 버전에 tag 부여
- [ ] **문서화**: Cache 무효화 이력 기록

---

### 🛠️ 개발 시

#### Feature Branch 전략
```
main (production)
  ↓
develop (integration)
  ↓
feature/methylation-real-tool (experiment)
```

- [ ] **Feature branch**: 실험적 변경은 feature branch에서
- [ ] **Develop branch**: 안정화된 기능만 merge
- [ ] **Main branch**: Production-ready 버전만 유지
- [ ] **Tag 전략**: 안정화된 버전마다 semantic tag 부여

#### Merge 리뷰 체크리스트
- [ ] **Process I/O 변경**: Downstream 영향 검토
- [ ] **Parameter 추가**: 전체 workflow 영향 평가
- [ ] **Container 업데이트**: SHA256 확인
- [ ] **Resource 변경**: Cluster 영향 검토

---

## 실전 사례 분석

### 📌 사례 1: HiFi-human-WGS Pipeline METHYLATION_PILEUP 구현

#### 문제 상황

```groovy
// 변경 전 (Stub)
process METHYLATION_PILEUP {
    container "biocontainers/samtools:1.22.1"
    output: tuple val(meta), path("${meta.id}.methylation.pileup.bed")
    script: """
        echo "stub output" > ${meta.id}.methylation.pileup.bed
    """
}

// 변경 후 (실제 Tool)
process METHYLATION_PILEUP {
    container "quay.io/pacbio/pb-cpg-tools@sha256:..."
    output: tuple val(meta), path("${meta.id}.cpg_pileup.combined.bed.gz"), emit: bed
    output: tuple val(meta), path("${meta.id}.cpg_pileup.combined.bed.gz.tbi"), emit: bed_index
    script: """
        aligned_bam_to_cpg_scores --bam ${bam} --ref ${ref_fasta}
    """
}
```

#### Cache 무효화 분석

1. ✅ **Container 변경**: biocontainers/samtools → pb-cpg-tools
2. ✅ **Output 구조 변경**: 단일 file → (file, index) tuple
3. ✅ **Script 변경**: stub → 실제 tool 실행
4. ❌ **Work directory 삭제**: `rm -rf work/*/` 실행

#### 결과
```
전체 process 재실행 (0/13 cached)
소요 시간: 약 6-8시간 (원래 30분 → 6시간)
```

#### 개선 방안

```bash
# 1. Feature branch에서 개발
git checkout -b feature/methylation-real-tool

# 2. Work directory 삭제하지 않고 테스트
nextflow run . -profile amdtb,docker \
  --input samplesheet.csv \
  --outdir results/test_methylation

# 3. 성공 시 merge
git checkout develop
git merge feature/methylation-real-tool

# 4. Tag 생성
git tag v1.1.0-methylation-real-tool

# 5. Production 실행 (cache 작동)
nextflow run . -profile amdtb,docker \
  --input samplesheet.csv \
  --outdir results/v1.1.0 \
  -resume
```

---

### 📌 사례 2: Workflow Parameter 추가

#### 문제 상황

```groovy
// 변경 사항
workflow HIFIHUMANWGS {
    // 새로운 parameter 추가
    params.genome_base = params.genome_base ?: "/path/to/resources"

    // 이 parameter를 사용하는 channel들
    ch_methbat_regions = channel.value(file(
        "${params.genome_base}/methbat/cpgIslandExt.sorted.hg38.tsv"
    ))
    ch_pharmcat_positions = channel.value(file(
        "${params.genome_base}/pharmcat/pharmcat_positions.vcf.bgz"
    ))
}
```

#### Cache 무효화 분석

- `params.genome_base`가 workflow 실행 시마다 평가됨
- Channel 생성 코드가 workflow 본문에 있어 매번 실행
- 결과: 모든 downstream process cache 무효화

#### 개선 방안

```groovy
// ✅ 개선된 방법

// 1. Schema에서 기본값 정의
// nextflow_schema.json
{
  "params.genome_base": {
    "type": "string",
    "default": "/path/to/resources"
  }
}

// 2. Workflow에서는 간단히 참조만
workflow HIFIHUMANWGS {
    take:
    ch_samplesheet
    main:

    // Check 없이 바로 사용 (schema에서 기본값 처리)
    ch_methbat_regions = channel.value(file(params.methbat_regions ?:
        "${params.genome_base}/methbat/cpgIslandExt.sorted.hg38.tsv"))
}
```

---

### 📌 사례 3: Work Directory 실수

#### 문제 상황

```bash
# ❌ 실패한 작업 정리 시도
find work -name ".exitcode" -exec sh -c '
    exitcode=$(cat {} 2>/dev/null)
    if [ "$exitcode" -ne 0 ]; then
        dirname {} | xargs rm -rf
    fi
' \;
```

#### 문제점

- `dirname {}`로 directory 경로를 얻음
- `xargs rm -rf`로 directory 삭제
- **결과**: Directory path가 변경되어 cache hash 무효화

#### 개선 방안

```bash
# ✅ 올바른 정리 방법

# 방법 1: Nextflow CLI 사용
nextflow clean -f -before 24h  # 24시간 전 정리
nextflow clean -f -failed          # 실패한 작업만 정리

# 방법 2: 특정 hash directory만 삭제
# 1. 실패한 process의 hash 확인
find work -name ".exitcode" -exec sh -c 'if [ $(cat {}) -ne 0 ]; then dirname {}; fi' \;

# 2. 해당 hash directory만 삭제
rm -rf work/b9/4412f31411f4e8a8685f2798bc40f6  # 특정 hash directory

# 방법 3: 전체 재시작 (cache 포기)
rm -rf work .nextflow
```

---

## 개발 가이드라인 (Coding Guidelines)

### 🎯 최초 코딩 시 Cache 친화적 설계 원칙

#### 1. Parameter 설계 원칙

**✅ 좋은 설계: Schema 중심**
```groovy
// nextflow_schema.json에서 모든 기본값 정의
{
  "params.genome_base": {
    "type": "string",
    "default": "/path/to/resources",
    "description": "Genome resource base directory"
  }
}

// workflow에서는 단순 참조만
workflow HIFIHUMANWGS {
    // Schema에서 기본값 처리하므로 추가 검증 불필요
    ch_fasta = channel.value(file(params.fasta))
}
```

**❌ 나쁜 설계: Workflow에서 기본값 설정**
```groovy
// 모든 downstream cache 무효화
workflow HIFIHUMANWGS {
    // 새로운 parameter 추가 → hash 변경
    params.genome_base = params.genome_base ?: "/path/to/resources"
    ch_fasta = channel.value(file(params.fasta))
}
```

**체크리스트:**
- [ ] 모든 parameter는 `nextflow_schema.json`에 기본값 정의
- [ ] Workflow에서는 `params.xxx ?: default` 패턴 사용하지 않기
- [ ] 필수 parameter는 schema에서 `required: true`로 명시
- [ ] Optional parameter는 조건부 실행으로 처리

---

#### 2. Process I/O 설계 원칙

**✅ 안정적인 I/O 구조:**
```groovy
process METHYLATION_PILEUP {
    tag "$meta.id"
    label 'process_high'

    container "quay.io/pacbio/pb-cpg-tools@sha256:afd5468a423fe089f1437d525fdc19c704296f723958739a6fe226caa01fba1c"

    input:
    tuple val(meta), path(bam), path(bai)
    path ref_fasta

    output:
    // 파일명 패턴: {process}_{sample}.{ext}
    tuple val(meta), path("${meta.id}.cpg_pileup.combined.bed.gz"), emit: bed
    tuple val(meta), path("${meta.id}.cpg_pileup.combined.bed.gz.tbi"), emit: bed_index
    path "versions.yml", emit: versions

    script:
    """
    aligned_bam_to_cpg_scores \\
        --bam ${bam} \\
        --ref ${ref_fasta} \\
        --output-prefix ${meta.id}.cpg_pileup
    """
}
```

**체크리스트:**
- [ ] Input/output 구조는 한 번 정하면 변경하지 않기
- [ ] 파일명 패턴: `{process_name}_{sample}.{ext}` 일관성 유지
- [ ] Container는 SHA256 digest로 고정
- [ ] Resource label은 처음부터 적절하게 설정
- [ ] Stub 구현도 실제 output과 동일한 구조로

---

#### 3. Workflow Channel 설계 원칙

**✅ 안정적인 Channel 연결:**
```groovy
workflow HIFIHUMANWGS {
    take:
    ch_samplesheet
    main:

    // 1. Reference는 channel.value()로 안정적 전달
    ch_fasta = channel.value(file(params.fasta))
    ch_fasta_fai = channel.value(file(params.fasta_fai))

    // 2. Optional module은 late binding
    if (!params.skip_methbat) {
        def methbat_region_path = params.methbat_regions ?:
            "${params.genome_base}/methbat/cpgIslandExt.sorted.hg38.tsv"
        ch_methbat_regions = channel.value(file(methbat_region_path, checkIfExists: true))
    }

    // 3. Process 호출은 최소한의 변환만
    PBMM2_ALIGN(ch_samplesheet, ch_fasta.collect(), ch_fasta_fai.collect(), params.genome)
}
```

**체크리스트:**
- [ ] Reference 파일은 `channel.value()`로 전달
- [ ] Optional module은 조건부 실행 내부에서 channel 생성
- [ ] Channel transformation은 최소화
- [ ] Tuple 구조는 단순하게 유지

---

### ⚠️ Hash 변경 시 사용자 확인 절차

#### 변경 사항 분석 단계

**Step 1: 영향도 분석**
```bash
# 1. Git diff로 변경사항 확인
git diff HEAD~1 HEAD -- workflows/ modules/

# 2. Cache 영향 process 식별
# - Container 변경: 해당 process만 무효화
# - Script 변경: 해당 process만 무효화
# - Input/output 구조 변경: downstream 전체 무효화
# - Workflow parameter 변경: 전체 무효화
```

**Step 2: 사용자 승인 템플릿**
```markdown
## Cache Hash 변경 알림

### 변경 내용
- **Process**: METHYLATION_PILEUP
- **변경 사항**: Stub → 실제 tool 구현
- **Container**: biocontainers/samtools:1.22.1 → quay.io/pacbio/pb-cpg-tools@sha256:...
- **Output**: .methylation.pileup.bed → .cpg_pileup.combined.bed.gz + .tbi

### Cache 영향 분석
| Process | Cache 상태 | 재실행 여부 | 예상 시간 |
|---------|-----------|-----------|----------|
| PBMM2_ALIGN | ✅ 유지 | No | - |
| DEEPVARIANT | ✅ 유지 | No | - |
| METHYLATION_PILEUP | ❌ 무효화 | Yes | ~20분 |
| METHBAT | ❌ 무효화 (input 변경) | Yes | ~10분 |

**총 재실행 시간**: 약 30분
**Cache hit rate**: 11/13 (84%)

### 변경 적용 확인
- [ ] 변경 내용 확인
- [ ] 재실행 시간 수락
- [ ] 변경 적용 승인

진행하시겠습니까?
```

---

#### 코드 변경 시 Hash 확인 체크리스트

**변경 전 확인:**
```bash
# 1. 현재 cache 상태 확인
nextflow log -f .nextflow.log | grep "Cached process" | wc -l
nextflow log -f .nextflow.log | grep "Submitted process" | wc -l

# 2. Work directory 백업 (선택사항)
cp -r work work.backup.$(date +%Y%m%d_%H%M%S)
```

**변경 시 기록:**
```groovy
// modules/local/methylation_pileup/main.nf
/*
 * CHANGE LOG:
 * - Version 1.0.0: Initial stub implementation (2026-02-28)
 * - Version 2.0.0: Real tool implementation
 *   - Container: biocontainers/samtools → pb-cpg-tools
 *   - Output: .bed → .bed.gz + .tbi
 *   - Cache impact: METHYLATION_PILEUP + METHBAT invalidated
 *   - Expected runtime: ~30 min for both
 */
process METHYLATION_PILEUP {
    // ...
}
```

**변경 후 사용자 승인:**
```bash
# 변경 사항 요약
cat <<EOF
Cache Hash 변경 알림:
- Process: METHYLATION_PILEUP
- Version: 1.0.0 → 2.0.0
- Container: biocontainers/samtools → pb-cpg-tools
- Impact: 2 processes 재실행 (METHYLATION_PILEUP, METHBAT)
- Time: ~30분

승인하시겠습니까? (y/n):
EOF

read -r approval
if [ "$approval" != "y" ]; then
    echo "변경 취소"
    git checkout .
    exit 1
fi
```

---

### 📋 Cache 친화적 개발 워크플로우

#### Phase 1: 설계 (Design)

```
1. 요구사항 분석
   ↓
2. Process I/O 구조 설계 (변경 최소화 고려)
   ↓
3. Parameter schema 정의 (모든 기본값 포함)
   ↓
4. Container SHA256 확정
   ↓
5. Resource label 결정 (process_low/medium/high)
```

**체크리스트:**
- [ ] Process I/O 구조 문서화
- [ ] Schema에 모든 parameter 정의
- [ ] Container SHA256 확인
- [ ] Resource 요구사항 파악

---

#### Phase 2: 개발 (Development)

```
1. Feature branch 생성
   git checkout -b feature/new-module
   ↓
2. Module 구현 (실제 tool 또는 stub)
   - 실제 tool: 처음부터 최종 I/O 구조로
   - Stub: 실제 output과 동일한 구조로
   ↓
3. 단위 테스트 (nextflow run -profile test)
   ↓
4. Code review (I/O 구조, container, resource)
   ↓
5. Feature branch 완료
```

**체크리스트:**
- [ ] Feature branch에서 개발
- [ ] 실제 output 구조를 준수하는 stub
- [ ] Container SHA256 사용
- [ ] 적절한 resource label
- [ ] 단위 테스트 통과

---

#### Phase 3: 통합 (Integration)

```
1. Develop branch에 merge
   git checkout develop
   git merge feature/new-module
   ↓
2. Integration 테스트
   nextflow run . -profile amdtb,docker --input test.csv
   ↓
3. Cache 작동 확인
   - 첫 실행: 모든 process 실행
   - 재실행: cache 작동 확인
   ↓
4. 문서화 (CODE_LOG.md, GUIDE_*.md)
   ↓
5. Tag 생성
   git tag -a v1.1.0 -m "Release v1.1.0"
```

**체크리스트:**
- [ ] Integration 테스트 통과
- [ ] Cache 작동 확인
- [ ] 문서 업데이트
- [ ] Tag 생성

---

#### Phase 4: 배포 (Deployment)

```
1. Main branch에 merge
   git checkout main
   git merge develop
   ↓
2. Production 실행
   nextflow run . -profile production --input samples.csv \
     --outdir results/v1.1.0
   ↓
3. 모니터링
   - Cache hit rate 확인
   - 성능 지표 기록
   ↓
4. 문제 발생 시 hotfix branch
   ↓
5. 안정화 후 다시 develop → main
```

**체크리스트:**
- [ ] Production 데이터로 테스트
- [ ] Cache hit rate 기록
- [ ] 성능 지표 기록
- [ ] 롤백 계획 준비

---

## 모범 사례 및 권장 사항

### 🏆 모범 사례

#### 1. 버전 관리 전략

```
프로젝트 구조:
├── main (production)
│   ├── v1.0.0 (초기 버전)
│   ├── v1.1.0 (METHYLATION 실제 구현)
│   └── v1.2.0 (PHARMCAT bugfix)
├── develop (integration)
└── feature/* (experiment)
```

```bash
# 1. Feature branch에서 개발
git checkout -b feature/new-module

# 2. 개발 및 테스트
nextflow run . -profile test --input test.csv

# 3. 성공 시 develop에 merge
git checkout develop
git merge feature/new-module

# 4. Production release 전에 tag
git tag -a v1.1.0 -m "Release v1.1.0: Add real METHYLATION_PILEUP"

# 5. Production 실행
nextflow run . -profile production --input samples.csv \
  --outdir results/v1.1.0
```

#### 2. Container 관리

```dockerfile
# Dockerfile
FROM ubuntu:22.04

# ❌ Bad: Latest tag
RUN apt-get install -y samtools=1.22

# ✅ Good: Specific version
RUN apt-get install -y samtools=1.22.1 \
    && samtools --version

# ✅ Best: Digest
FROM quay.io/biocontainers/samtools@sha256:abc123...
```

#### 3. Workflow 설계 패턴

```groovy
// ✅ 안정적인 workflow 설계

workflow HIFIHUMANWGS {
    take:
    ch_samplesheet
    main:

    // 1. 필수 parameter만 검증
    if (!params.input) {
        error "Missing required parameter: --input"
    }

    // 2. Optional parameter는 late binding
    if (!params.skip_methbat) {
        ch_methbat_regions = channel.value(file(
            params.methbat_regions ?: "${params.genome_base}/methbat/...",
            checkIfExists: true
        ))
    }

    // 3. Process 호출은 변경 최소화
    PBMM2_ALIGN(ch_samplesheet, ch_fasta.collect())
    SAMTOOLS_INDEX(PBMM2_ALIGN.out.bam.map { meta, bam -> [meta, bam] })
}
```

---

### 💡 권장 사항

#### 파이프라인 개발 시

1. **Feature Branch Workflow**
   - 실험적 변경은 feature branch에서
   - 안정화 후 develop → main 순으로 merge
   - Semantic versioning으로 tag 관리

2. **Container 이미지 관리**
   - 항상 SHA256 digest 사용
   - Private registry에 등록 권장
   - 정기적인 보안 업데이트

3. **Process 설계 원칙**
   - 단일 책임: 하나의 process는 하나의 작업만
   - Input/output 구조 안정화
   - Optional input은 조건부 logic으로 처리

#### 실행 시 관리

1. **Resume 전 Checklist**
   ```bash
   # 1. 변경사항 확인
   git diff HEAD~1 HEAD

   # 2. Dry-run으로 계획 확인
   nextflow run . -dry-run -profile production

   # 3. Work directory 보존 확인
   ls -la work/ | head -20

   # 4. Resume 실행
   nextflow run . -profile production -resume
   ```

2. **Work Directory 관리**
   ```bash
   # 절대 하지 말 것
   rm -rf work/*/

   # Nextflow CLI 사용
   nextflow clean -f -before 7d
   ```

3. **모니터링**
   ```bash
   # Cache hit rate 확인
   grep "Cached process" .nextflow.log | wc -l
   grep "Submitted process" .nextflow.log | wc -l
   ```

---

## 결론

Nextflow resume 기능은 강력하지만 cache 무효화는 주의 깊게 관리해야 합니다. **핵심은 "안정성"과 "예측 가능성"**입니다:

1. **안정성**: 변경의 영향 범위를 예측하고 최소화
2. **예측 가능성**: 어떤 변경이 cache에 영향을 줄지 파악
3. **버전 관리**: Git tag로 안정화된 버전을 관리
4. **신중한 작업**: Work directory는 보존하고 정리는 Nextflow CLI 활용

다음 순서를 준수하면 cache 무효화를 최소화할 수 있습니다:

1. **Plan**: 변경 사항이 cache에 미칠 영향 분석
2. **Test**: Feature branch에서 테스트
3. **Tag**: 안정화된 버전에 tag 부여
4. **Resume**: Production에서 `-resume`로 안정 실행

---

## 추가 참고자료

- [Nextflow Documentation: Caching and Execution](https://www.nextflow.io/docs/latest/process.html#cache)
- [nf-core Pipeline Best Practices](https://nf-co.re/2022/240305-pipeline-best-practices/)
- [Nextflow CLI: nextflow clean](https://www.nextflow.io/docs/latest/cli.html#clean)
- [Git Workflow: Feature Branch](https://www.atlassian.com/git/tutorials/comparing-workflows/gitflow-workflow)

---

**마지막 업데이트**: 2026-03-03
**버전**: 1.0.0
**유지보관**: nf-core/hifihumanwgs
