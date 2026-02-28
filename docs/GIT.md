# Git Guide for nf-core HiFi Human WGS Pipeline

**최종 업데이트**: 2026-02-28
**버전**: 1.0.0

---

## 목차

1. [Git 설정](#git-설정)
2. [커밋 메시지 가이드](#커밋-메시지-가이드)
3. [브랜치 전략](#브랜치-전략)
4. [Workflow](#workflow)
5. [현재 커밋 히스토리](#현재-커밋-히스토리)
6. [.gitignore 설정](#gitignore-설정)

---

## Git 설정

### 초기 설정

프로젝트별 Git 사용자 정보 설정:

```bash
# 이름 설정
git config user.name "minmin"

# 이메일 설정
git config user.email "minmin@dlstibm.com"

# 설정 확인
git config user.name
git config user.email
```

### 전역 설정 (선택사항)

모든 프로젝트에 동일한 설정을 사용하려면:

```bash
git config --global user.name "Your Name"
git config --global user.email "your.email@example.com"
```

---

## 커밋 메시지 가이드

### 커밋 메시지 구조

```
<type>: <subject>

## Major Features (optional)

### 1. <feature title>
- <description>
- <key changes>

### 2. <feature title>
- <description>

## Bug Fixes
- <bug description>

## Testing
- ✅ <test results>

## Files Changed
- <file1>: <description>
- <file2>: <description>

Co-Authored-By: Claude Sonnet 4.6 <noreply@anthropic.com>
```

### 커밋 타입

| 타입 | 설명 | 예시 |
|------|------|------|
| `feat` | 새로운 기능 | feat: Add singleton workflow |
| `fix` | 버그 수정 | fix: Correct TRGT catalog path |
| `docs` | 문서 변경 | docs: Update monitoring guide |
| `style` | 코드 스타일 (기능 변경 없음) | style: Format code with black |
| `refactor` | 리팩토링 | refactor: Simplify channel operators |
| `test` | 테스트 추가/수정 | test: Add unit tests for modules |
| `chore` | 빌드/설정 변경 | chore: Update Docker images |

### 예시: 실제 커밋 메시지

```
feat: Implement singleton HiFi human WGS workflow with monitoring system

## Major Features

### 1. Singleton Workflow Implementation
- Complete HiFi WGS analysis pipeline with 15 processes
- Integration of key analysis tools:
  - PBMM2_ALIGN: HiFi read alignment
  - DeepVariant: Variant calling
  - ParaPhase: Phasing with parental information
  - HiPhase: Haplotype-based phasing
  - TRGT: Repeat expansion genotyping
  - METHYLATION_PILEUP + METHBAT: Methylation analysis
  - PHARMCAT: Pharmacogenomics (DockerHub image)
  - PBSTARPHASE: PB_STAR phasing

### 2. Local Modules
- modules/local/deepvariant/: Google DeepVariant integration
- modules/local/pbmm2/: PacBio BAM mapper
- modules/local/paraphase/: ParaPhase phasing
- modules/local/hiphase/: Haplotype-based phasing
- modules/local/trgt/: Tandem repeat genotyping
- modules/local/methylation_pileup/: Methylation pileup generation
- modules/local/pbstarphase/: PB_STAR integration
- modules/local/methbat/: Methylation analysis
- modules/local/pharmcat/: Pharmacogenomics analysis

### 3. Monitoring System
- scripts/monitor_pipeline.sh: Primary monitor with auto-restart
  - 30-minute interval checks
  - Error classification (Class 1/2/3)
  - Auto-restart (max 3 attempts)
- scripts/monitor_nextflow_process.sh: Backup monitor with auto-fix
  - Process detection (30min + 5min×2 verification)
  - Auto-diagnosis (4 error types)
  - Auto-fix (max 3 attempts)

### 4. Configuration Updates
- nextflow.config: Docker registry, PHARMCAT parameters
- nextflow_schema.json: Complete parameter validation
- conf/modules.config: Process-specific resource settings
- conf/base.config: AMDD cluster profile

### 5. Documentation
- Monitoring system docs (5 guides):
  - MONITORING_INDEX.md: Entry point
  - MONITORING_COMPREHENSIVE.md: Complete overview
  - MONITORING_AUTO_RESPONSE.md: Primary monitor
  - MONITORING_BACKUP_SYSTEM.md: Backup + auto-fix
  - TROUBLESHOOTING_TUPLE_WARNINGS.md: Tuple errors
- REUSE guides (7 documents): Boolean parameters, code change checklist,
  error handling, lint vs test, log usage, modules integration,
  optional modules, workflow debug, real data test
- Project docs: CODE_LOG.md, RUN.md, SINGLETON_WORKFLOW_COMPLETE.md

### 6. Bug Fixes
- Fixed TRGT catalog path (added /trgt/ directory)
- Fixed METHYLATION_PILEUP container image
- Fixed METHBAT tuple format (tuple([meta]) → tuple(meta))
- Fixed PHARMCAT container (quay.io → docker.io)

## Testing
- ✅ Singleton workflow real data test successful (KPP-BLD-240082)
- ✅ 15/15 processes completed successfully
- ✅ PHARMCAT resolved with DockerHub image

## Files Changed
- workflows/hifihumanwgs.nf: Complete singleton workflow
- modules/: 9 local modules + 3 nf-core modules
- scripts/: 2 monitoring scripts
- docs/: 25+ documentation files
- configs: Parameter and resource configurations

Co-Authored-By: Claude Sonnet 4.6 <noreply@anthropic.com>
```

---

## 브랜치 전략

### 현재 브랜치 구조

```
master (main)
└── 현재 개발 브랜치
```

### 브랜치 명명 규칙

| 브랜치 타입 | 명명 패턴 | 예시 |
|------------|----------|------|
| Main branch | `master` 또는 `main` | `master` |
| Feature | `feature/<description>` | `feature/family-workflow` |
| Bugfix | `fix/<issue>` | `fix/pharmcat-container` |
| Release | `release/<version>` | `release/v1.0.0` |

### 브랜치 작업

```bash
# 브랜치 생성
git checkout -b feature/new-feature

# 브랜치 전환
git checkout master

# 브랜치 병합
git merge feature/new-feature

# 브랜치 삭제
git branch -d feature/new-feature
```

---

## Workflow

### 1. 변경 사항 확인

```bash
# 상태 확인
git status

# 변경 내용 확인
git diff

# 통계 확인
git diff --stat
```

### 2. Staging 영역에 추가

```bash
# 특정 파일 추가
git add workflows/hifihumanwgs.nf

# 여러 파일 추가
git add workflows/*.nf

# 모든 변경사항 추가 (.gitignore 제외)
git add .
```

⚠️ **주의**: 결과물 (workspace/, work/, logs/)은 커밋하지 마세요

### 3. 커밋 생성

```bash
# 간단한 커밋
git commit -m "fix: Correct TRGT catalog path"

# 상세한 커밋 (HEREDOC 사용)
git commit -m "$(cat <<'EOF'
feat: Add family workflow implementation

## Major Features
- Family workflow with trio analysis
- Mendelian error detection
- Joint variant calling

## Testing
- ✅ Trio data test successful

Co-Authored-By: Claude Sonnet 4.6 <noreply@anthropic.com>
EOF
)"
```

### 4. 커밋 확인

```bash
# 최근 커밋 확인
git log --oneline -5

# 상세 커밋 확인
git log -1 --stat

# 특정 파일 변경 히스토리
git log --follow -- workflows/hifihumanwgs.nf
```

### 5. 원격 저장소에 푸시

```bash
# 원격 저장소 확인
git remote -v

# 현재 브랜치 푸시
git push origin master

# 특정 브랜치 푸시
git push origin feature/new-feature

# 업스트림 설정 (첫 푸시 시)
git push -u origin master
```

---

## 현재 커밋 히스토리

### 커밋 목록

```bash
git log --oneline --all
```

| Commit Hash | 메시지 | 날짜 |
|-------------|--------|------|
| `c97b27a` | feat: Implement singleton HiFi human WGS workflow with monitoring system | 2026-02-28 |
| `19fcddc` | initial template build from nf-core/tools, version 3.5.2 | 2026-02-19 |

### 주요 커밋 상세

#### Commit c97b27a (2026-02-28)

**통계**:
- 107 files changed
- 21,290 insertions(+)
- 74 deletions(-)

**주요 변경사항**:
- ✅ Singleton workflow 완전 구현
- ✅ 9개 local modules 추가
- ✅ Monitoring system 구축
- ✅ 25+ documentation files
- ✅ Configuration 완료

**파일 분류**:
```
문서: 26개 (docs/*.md)
Local modules: 9개 (modules/local/*)
nf-core modules: 4개 (modules/nf-core/*)
Scripts: 7개 (scripts/*)
Core files: 9개 (workflows/, configs/, schemas)
```

---

## .gitignore 설정

### 현재 .gitignore 설정

```bash
# Nextflow files
.nextflow*
work/

# Data directories
data/
results/

# Session files
SESSION_SUMMARY_*.txt
NEW_SESSION.sh

# Log files
*.log
logs/
log/

# Testing files
samplesheet_*.csv
stub_test_run.log
lint_recheck.log

# Temporary files
tmp/
*.tmp
*.backup
*.backup_*

# Generated assets
assets/genome.fa*
assets/multiqc_config/

# Results directory
workspace/

# IDE files
.claude/

# OS files
.DS_Store
testing/
testing*
*.pyc
null/
```

### .gitignore 추가 방법

```bash
# .gitignore 파일 편집
cat >> .gitignore << 'EOF'
# 새로운 규칙
*.tmp
EOF

# 기존 .gitignore 확인
cat .gitignore
```

---

## 일반적인 작업 시나리오

### 시나리오 1: 새로운 기능 개발

```bash
# 1. 브랜치 생성
git checkout -b feature/new-analysis-tool

# 2. 코드 작성
# ... 파일 수정 ...

# 3. 변경사항 확인
git status
git diff

# 4. Staging
git add modules/local/new_tool/
git add workflows/hifihumanwgs.nf

# 5. 커밋
git commit -m "$(cat <<'EOF'
feat: Add new analysis tool

## Features
- New tool integration
- Configuration updates

## Testing
- ✅ Test successful

Co-Authored-By: Claude Sonnet 4.6 <noreply@anthropic.com>
EOF
)"

# 6. 푸시
git push origin feature/new-analysis-tool
```

### 시나리오 2: 버그 수정

```bash
# 1. 수정 사항 확인
git diff modules/local/pharmcat/main.nf

# 2. Staging
git add modules/local/pharmcat/main.nf

# 3. 커밋
git commit -m "fix: Correct PHARMCAT container image path

- Changed quay.io to docker.io
- Resolves unauthorized access error"

# 4. 푸시
git push origin master
```

### 시나리오 3: 문서 업데이트

```bash
# 1. 문서 수정
# ... docs/UPDATE.md 수정 ...

# 2. Staging
git add docs/UPDATE.md

# 3. 커밋
git commit -m "docs: Update troubleshooting guide

- Added container error resolution
- Updated monitoring section"

# 4. 푸시
git push origin master
```

---

## Git 명령어 참조

### 자주 사용하는 명령어

| 명령어 | 설명 |
|--------|------|
| `git status` | 현재 상태 확인 |
| `git diff` | 변경사항 확인 |
| `git add <file>` | Staging에 추가 |
| `git commit -m "msg"` | 커밋 생성 |
| `git log --oneline` | 커밋 히스토리 (간략) |
| `git log -1 --stat` | 최신 커밋 상세 |
| `git push` | 원격 저장소에 푸시 |
| `git pull` | 원격 저장소에서 풀 |
| `git branch` | 브랜치 목록 |
| `git checkout -b <branch>` | 브랜치 생성 및 전환 |

### 고급 명령어

| 명령어 | 설명 |
|--------|------|
| `git stash` | 변경사항 임시 저장 |
| `git stash pop` | 임시 저장된 변경사항 복원 |
| `git reset --soft HEAD~1` | 최신 커밋 취소 (변경사항 유지) |
| `git reset --hard HEAD~1` | 최신 커밋 취소 (변경사항 삭제) |
| `git rebase -i HEAD~3` | 최근 3개 커밋 재작성 |
| `git cherry-pick <hash>` | 특정 커밋 적용 |

⚠️ **주의**: `reset --hard`, `rebase`, `force push`는 사용자에게 확인 없이 사용하지 마세요

---

## 참고 자료

- [Git 공식 문서](https://git-scm.com/doc)
- [nf-core Git 워크플로우](https://nf-co.re/docs/contributing/git_workflow)
- [Conventional Commits](https://www.conventionalcommits.org/)
- [docs/CODE_LOG.md](CODE_LOG.md) - 프로젝트 코드 변경 로그

---

**관리자**: minmin
**최종 수정**: 2026-02-28
**버전**: 1.0.0
