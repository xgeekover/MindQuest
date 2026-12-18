# ADR-009: 콘텐츠 팩과 레지스트리 — 데이터만으로 시설·지역·퀘스트 추가

- 상태: **채택** (2026-12-17, Joon이 Phase 0 기본안을 승인. 제안은 확장판 Phase 0)
- 보완 대상: ADR-004(콘텐츠 형식), docs/03_ARCHITECTURE §5 "확장 포인트"

## 배경

시설 id 6개가 `content.gd`(`FACILITY_FILES`)와 `validate_content.py`(`FAC`)에 하드코딩돼 있어, 아키텍처 문서의 "facilities.json에 추가하면 된다"는 설명이 실제와 다르다(R-03). 확장판은 지역·퀘스트·프로젝트·가구·펫 등 데이터 종류가 크게 늘어난다.

## 검토한 대안

| 대안 | 장점 | 단점 |
|---|---|---|
| A. 기존처럼 파일을 계속 추가하고 목록 상수를 늘림 | 변경 적음 | 하드코딩 지점 증가, 기능별 묶음이 없어 검수·배포 단위 구분 어려움 |
| B. **팩 단위 폴더 + manifest, 레지스트리가 로드** | 기둥별로 독립 추가·검증, id 충돌 자동 검출, 교사 검수 단위를 팩으로 나눌 수 있음 | 로더·검증기 재작성(E1) |
| C. Godot Resource(.tres)로 콘텐츠 작성 | 에디터 지원 | 이 환경은 에디터 없이 작업, Resource 로드는 코드 실행 위험(ADR-003에서 이미 배제) |

## 결정

B를 채택한다.

1. `content/manifest.json`이 팩 목록과 순서를 가진다. 기존 파일들은 이동하지 않고 `core` 팩으로 등록한다(경로 그대로).
2. 새 팩은 `content/packs/<id>/manifest.json` + 데이터 파일. `requires`로 의존 팩을 적는다.
3. 레지스트리는 id 충돌을 오류로 처리하고(덮어쓰기 금지), 참조 무결성(퀘스트→주제·NPC·아이템·지역)을 로드 시 확인한다.
4. `Content` autoload의 공개 API는 유지하고 내부만 레지스트리를 쓴다.
5. `validate_content.py`도 같은 manifest를 읽는다. 파이썬·GDScript 어느 쪽에도 시설 목록을 하드코딩하지 않는다.
6. 콘텐츠의 `script` 필드는 `res://scripts/ui/minigames/`, `res://scripts/ui/activities/` 아래만 허용한다.

## 결과

- 기존 문항 id·파일 경로가 바뀌지 않아 세이브의 `answer_log`, `topics`와 그대로 맞는다.
- 팩마다 "검수 상태"(작성됨/내부 검토/교사 검수) 필드를 manifest에 두어 OD-09 정책을 데이터로 표시할 수 있다.
