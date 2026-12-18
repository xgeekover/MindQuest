# ADR-015: 상태 슬라이스와 서비스 경계

- 상태: **채택** (2026-12-17, Joon이 Phase 0 기본안을 승인. 제안은 확장판 Phase 0)
- 보완 대상: docs/03_ARCHITECTURE §1~2

## 배경

Autoload 서비스 4개(achievements, learning, missions, progression)가 `Game.data`를 20곳에서 직접 읽고 쓰고, UI 한 곳(`facility_panel.gd`)도 3곳에서 직접 읽는다(R-05). 확장판에서 서비스가 6개 늘고 저장 키가 9개 늘면, 스키마 변경 하나가 여러 파일을 건드리게 된다.

## 결정

1. `GameState`가 저장 문서를 소유한다. 영역별 슬라이스(Profile, Learning, Inventory, Missions, Quests, Town, World, Studio, Pets, Projects)가 자기 하위 키에 대한 읽기·쓰기 API를 가진다.
2. 서비스는 슬라이스 API만 쓴다. UI·World는 서비스 API와 EventBus만 쓴다. `Game.data` 직접 접근은 `GameState`·슬라이스·`SaveMigrations` 안에서만 허용한다.
3. `Game` autoload의 기존 공개 API는 이름·동작을 유지하고 안쪽에서 슬라이스로 위임한다(기존 UI·테스트 보호).
4. EventBus 시그널은 기존 30개를 그대로 두고, 신규는 영역 접두어로 구분한다. 80개를 넘으면 영역별 버스 분리를 다시 검토한다.
5. 정적 검사로 규칙을 강제한다: `scripts/ui`, `scripts/world`에서 `Game.data` 금지, `scripts/domain`에서 Autoload·Node·파일 입출력 금지.

## 결과

- E1 작업량: 기존 23곳의 직접 접근을 슬라이스 호출로 바꾸는 리팩터링. 동작 변경 없음을 기존 테스트 51개로 확인한다.
- 이후 단계에서 저장 키가 바뀌어도 슬라이스 한 곳만 고치면 된다.
