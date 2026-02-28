# Code Change Checklist

**Purpose**: 모든 코드 변경 후 반드시 작성하는 표준 체크리스트

---

## 필수 체크리스트 템플릿

**모든 코드 변경 응답 끝에 아래 체크리스트를 반드시 작성하십시오.**

```markdown
## 변경 후 체크리스트

- [ ] **변경 파일**:
  - 파일1: (변경 내용 요약)
  - 파일2: (변경 내용 요약)

- [ ] **변경 이유**:
  - (어떤 문제를 해결하기 위해 변경했는지)

- [ ] **영향 받는 process/workflow**:
  - PROCESS1: (영향 내용)
  - PROCESS2: (영향 내용)
  - WORKFLOW: (영향 내용)

- [ ] **테스트 명령어**:
  ```bash
  # Stub-run 또는 test profile
  nextflow run . -profile test,docker ...
  ```

- [ ] **nextflow 실행 명령어**:
  ```bash
  # 실제 실행 명령어 (real data)
  nextflow run . -profile amdtb,docker ...
  ```

- [ ] **lint 통과 여부**:
  - 통과 / 실패 / 보류 / 실행 안 함
  - 실패 시 에러 메시지:

- [ ] **schema 동기화 필요 여부**:
  - 필요 / 불필요
  - 필요 시 nextflow_schema.json 변경 내용:
```

---

## 변경 유형별 주의사항

### 1. Module 추가/수정

- [ ] `modules/local/` 또는 `modules/nf-core/` 확인
- [ ] Module TOML 파일 작성 (`modules.toml`)
- [ ] Container 이미지 버전 고정 (SHA256 권장)
- [ ] Resource label 설정 (process_low/medium/high/very_high)

### 2. Workflow 수정

- [ ] Input/output 채널 타입 검증
- [ ] Emit 선언 확인
- [ ] Null-safe operator 사용 (`?:`, `channel.empty()`)
- [ ] Stub-run 호환성 확인

### 3. Config 수정

- [ ] `nextflow.config` vs `conf/*.config` 구분
- [ ] Process별 설정은 `conf/modules.config`
- [ ] Resource 설정은 `conf/base.config`
- [ ] Profile 설정은 `conf/<profile>.config`

### 4. Schema 수정

- [ ] `nextflow_schema.json` 유효성 검사
- [ ] Type, default, description 확인
- [ ] Required/optional 구분
- [ ] Schema 변경 시 문서 업데이트 필요

### 5. 문서 수정

- [ ] README.md: 사용자 가이드
- [ ] docs/usage.md: 파라미터 설명
- [ ] docs/output.md: 출력 파일 설명
- [ ] CITATIONS.md: 도구 인용 정보

---

## 참고 자료

- nf-core 문서: https://nf-co.re/docs
- nf-core DSL2 tutorial: https://nf-co.re/docs/contributing/modules
- Nextflow 문서: https://www.nextflow.io/docs/latest/

---

**작성일**: 2026-02-26
**버전**: 1.0
