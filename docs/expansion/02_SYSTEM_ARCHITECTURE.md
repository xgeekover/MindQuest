# MIND QUEST 확장판 시스템 아키텍처 설계서

- 작성일: 2026-12-17 · 상태: 설계안(Phase 0, 승인 전)
- 기준: `docs/03_ARCHITECTURE.md`(1.1.0)와 실제 코드(`c37324f`). 근거가 된 현재 구현은 `00_CURRENT_STATE_REPORT.md`에 있다.

## 1. 설계 목표

| 목표 | 기준 |
|---|---|
| 분리 | 게임 규칙(Domain) · 상태(State) · 서비스(Application) · 화면(UI/World) · 교육 데이터(Content) · 저장(Infra)이 서로 구현을 모른다 |
| 독립 확장 | 시설·지역·퀘스트·프로젝트·미니게임·건물·펫은 **데이터 파일 추가만으로** 늘어난다. 하드코딩 목록 0개 |
| 호환 | 1.0.0/1.1.0 세이브(v1)를 잃지 않고 v2로 올린다. 오프라인 유지 |
| 테스트 가능 | 새 규칙은 모두 RefCounted 순수 함수, 새 서비스는 헤드리스로 구동, 새 콘텐츠는 검증기 통과 |
| 성능 | 지역 하나당 1.1.0과 같은 예산(드로우콜 ≤300, 노드 ≤1,500, 메모리 ≤300MB) |

## 2. 계층 구조 (확장판)

```
┌─────────────────────────────── Presentation ───────────────────────────────┐
│ UI: screens / panels(+Quest, Project, Studio, Wardrobe, Pet, Map, Board)     │
│     minigames / activities                                                  │
│ World: RegionHost → TownRegion(기존 TownWorld) · HomeRegion · ForestRegion…  │
│        PlayerController(+경로찾기) · CameraRig · Npc · FacilitySite · Placeable│
└──────────────▲──────────────────────────────────────────▲──────────────────┘
               │ 서비스 API 호출 / EventBus 시그널            │
┌──────────────┴──────────────── Application (Autoload) ────┴──────────────────┐
│ 기존: Game Learning Progression Missions Achievements Settings Audio Tts     │
│ 신규: Quests  Town  World  Studio  Pets  Projects                             │
│       (모두 State 슬라이스를 통해서만 저장 데이터에 접근)                       │
└──────────────▲───────────────────────▲──────────────────────▲───────────────┘
               │ 순수 규칙                │ 상태 슬라이스            │ 콘텐츠 조회
┌──────────────┴──────── Domain ───┐ ┌──┴──── State ──────────┐ ┌┴──── Content ─────────┐
│ 기존 규칙 + ConditionEval        │ │ GameState(문서 소유)     │ │ ContentRegistry        │
│ QuestRules TownDevRules          │ │  ├ ProfileSlice          │ │  ├ core pack(기존 파일) │
│ PlacementRules PetRules          │ │  ├ LearningSlice         │ │  └ packs/<id>/          │
│ ProjectRules RegionRules         │ │  ├ QuestSlice …          │ │ ContentValidator(공통)  │
│ SaveMigrations(v1→v2 …)          │ │  └ dirty·save 스케줄     │ └────────────────────────┘
└──────────────────────────────────┘ └──────────▲─────────────┘
                                                │ SaveRepository
                                     ┌──────────┴───────────────┐
                                     │ Infra: JsonFileRepository │
                                     │  + CreationStore(창작물)  │
                                     └───────────────────────────┘
```

### 2.1 기존 구조에서 바뀌는 점

| 항목 | 1.1.0 | 확장판 | 근거 |
|---|---|---|---|
| 저장 데이터 접근 | 각 서비스가 `Game.data[...]` 직접 수정 | `GameState`가 문서를 소유하고, 영역별 슬라이스(`ProfileSlice` 등)가 읽기·쓰기 API 제공. 서비스는 슬라이스만 씀 | ADR-015, R-05 |
| 콘텐츠 로딩 | `Content`가 고정 파일 목록 로드 | `ContentRegistry`가 팩 목록(manifest)을 읽어 로드. 기존 `Content` API는 그대로 두고 내부만 레지스트리로 | ADR-009, R-03 |
| 진행 단위 | 위치 번호(`main_index`) | 항목 id 집합 | ADR-008, R-01 |
| 월드 | `TownWorld` 하나 | `RegionHost`가 지역 장면 하나를 들고 있고 문으로 교체 | ADR-011, R-06 |
| 마이그레이션 | 단일 `migrate()` | `SaveMigrations` 단계 체인 + 버전별 파일 | ADR-007, R-04 |

`Game` autoload의 공개 API(`coins()`, `add_item()`, `topic_progress()` 등)는 **이름과 동작을 유지**하고 안쪽에서 슬라이스로 위임한다. 기존 UI·테스트를 한꺼번에 고치지 않기 위해서다.

## 3. 모듈 설계

### 3.1 State 계층 (E1)

```
GameState (RefCounted, Game autoload가 하나 보유)
  doc: Dictionary              # 저장 문서 v2 전체
  slices: {profile, learning, inventory, missions, quests, town, world, studio, pets, projects}
  mark_dirty(), snapshot() -> Dictionary(깊은 복사), apply(doc)
```

- 슬라이스는 자기 하위 키만 만진다. 예: `QuestSlice`는 `doc["quests"]`와 `doc["flags"]`만.
- 슬라이스 메서드는 값 검증(음수 코인 금지 등)을 한다. 검증 실패는 `false`를 돌려주고 `push_warning`.
- 테스트는 `GameState.new()`에 가짜 문서를 넣어 슬라이스만 단독 검증한다.

### 3.2 ContentRegistry (E1)

```
content/
  manifest.json                 # 신규. 팩 목록과 로드 순서
  facilities.json … (기존 파일 그대로, "core" 팩)
  packs/
    living_town/   manifest.json, npcs.json, requests.json, buildings.json
    quest_world/   quests.json, dialogues.json
    projects/      projects.json
    studio/        furniture.json
    character/     wardrobe.json, pets.json
    forest/        region.json, facilities.json(선택), questions/*.json, codex.json, minigames.json
```

- 팩 manifest 예: `{"id":"forest","version":1,"requires":["core"],"files":{"questions":["questions/forest.json"],"codex":"codex.json","region":"region.json"}}`
- 레지스트리는 팩을 순서대로 읽어 **id 충돌을 오류로** 처리한다(덮어쓰기 금지).
- `Content.facilities()`, `questions_for()` 등 기존 API는 레지스트리 결과를 그대로 돌려준다. 시설 목록은 데이터에서 나오므로 `FACILITY_FILES` 상수를 없앤다.
- `tools/validate_content.py`도 manifest를 읽어 같은 규칙으로 검사한다(파이썬·GDScript 양쪽 하드코딩 제거).

### 3.3 Quests 서비스 + ConditionEval (E1 골격, E3 본격)

```
Domain/ConditionEval.evaluate(cond: Dictionary, ctx: QuestContext) -> bool
Domain/QuestRules.advance(quest_def, quest_state, ctx) -> {state, actions[]}
Application/Quests
  start(quest_id), active() -> Array, track(quest_id)
  _on_event(...)  # EventBus 시그널을 받아 조건 재평가
  _apply(actions) # 행동을 각 서비스 API로 실행
```

- `QuestContext`는 읽기 전용 질의 인터페이스다(`stars(topic)`, `flag(name)`, `facility_stage(id)` …). 테스트에서는 가짜 구현을 넣는다.
- 행동 실행은 Quests가 다른 서비스의 **공개 API**를 부른다(예: `give_item` → `Game.add_item`). 슬라이스를 직접 만지지 않는다.
- 평가 시점: 관련 시그널(`session_finished`, `minigame_finished`, `talk_to_npc`, `region_entered`, `item_acquired`, `facility_stage_changed` …)이 올 때만. 매 프레임 평가하지 않는다.
- 기존 `Missions`(메인 10개·오늘의 미션)는 E1에서 그대로 두되 진행 저장만 id 기반으로 바꾼다. E3에서 메인 미션을 퀘스트 "1장"으로 옮길지 결정(OD 아님, E3 작업 T-E3-02에서 설계 검토).

### 3.4 Town 서비스 (E2)

- 마을 발전도(TD), 시설 발전 단계, 주민 친밀도, 주민 부탁을 맡는다.
- 규칙은 `TownDevRules`(TD 점수 → 단계, 고정 점수표), 부탁 선택은 `DailyMissions`처럼 날짜 시드.
- 기존 `Progression.town_grade()`는 건드리지 않는다.

### 3.5 World 서비스 + RegionHost (E1 골격, E5·E7 본격)

```
Application/World
  current_region() -> String, travel(region_id, gate_id), unlocked(region_id) -> bool
World/RegionHost (Node3D, main.gd가 소유)
  load_region(id): 이전 지역 노드 해제(queue_free) → 새 지역 빌더 실행 → 플레이어 배치
World/Region (기반 클래스)
  build(def), spawn_point(gate_id), interactables()
  TownRegion(기존 TownWorld를 감싸는 형태), HomeRegion, NatureRegion(데이터로 소품 배치)
```

- 지역 정의(`region.json`): 크기, 바닥 색, 길, 소품 목록(종류·좌표), 문(gate) 위치와 연결 지역, NPC, 숨은 표식, 경로찾기용 장애물.
- 경로찾기는 지역 로드 시 `NavigationRegion3D`를 코드로 굽는 방식과 격자 A* 중에서 E1 스파이크로 정한다(OD-05). 마을(원형 평지, 장애물 적음)은 지금 방식(직선 + 멈춤)을 유지해도 된다.
- 지역 전환 중에는 입력을 막고 짧은 페이드(움직임 줄이기 설정이면 즉시 전환).

### 3.6 Studio 서비스 + CreationStore (E5)

- 격자 배치 규칙은 `PlacementRules`(칸 점유, 회전, 겹침 검사)로 분리해 단위 테스트한다.
- 창작물은 메인 세이브와 분리한 파일에 저장(ADR-012): `user://saves/slot_N/creations/<id>.json` + 메인 세이브에는 목록(id, 종류, 제목, 만든 날)만.
- 기존 활동 스크립트(`paint_pad.gd`, `music_pad.gd`, `flipbook.gd`)에 `export_data() -> Dictionary`와 `load_data(d)`를 더한다. 형식은 격자 색 인덱스·음표 배열처럼 작고 결정적인 데이터(이미지 파일 아님).

### 3.7 Pets 서비스 (E6)

- `PetRules`: 성장 점수 → 단계, 성장 점수는 "펫을 데리고 한 학습 세션·탐험" 이벤트로만 오른다. 시간 함수가 없다(CP-04).
- 기존 `avatar.pet`(펫 아이템 id 문자열)은 그대로 "지금 데리고 다니는 펫"을 뜻한다. 성장 정보는 새 키 `pets.<item_id>`.
- 구현(E6): 서비스 이름은 `Character` autoload(펫·옷장 세트·탐험 도구를 함께 맡는다). 규칙 `PetRules`, 저장 `PetSlice`·`WardrobeSlice`, 콘텐츠 `content/packs/character/`. 시그널 `pet_grew(item_id, stage)`·`pets_changed`·`wardrobe_changed`.

### 3.8 Projects 서비스 (E4)

- 프로젝트 정의 = 조사 단계(주제 목록과 기준) + 만들기 단계(활동 id) + 발표 단계(대화 id). 실행은 Quests 엔진의 조건·행동 어휘를 재사용한다(별도 엔진을 만들지 않음).

## 4. EventBus 확장

- 기존 시그널 30개는 이름·인자를 바꾸지 않는다.
- 신규 시그널은 영역 접두어를 붙인다: `quest_started(id)`, `quest_step_done(id, step)`, `quest_completed(id)`, `region_entered(id)`, `town_level_changed(level)`, `heart_changed(npc, hearts)`, `placeable_changed(region)`, `creation_saved(id)`, `pet_grew(item_id, stage)`, `project_completed(id)`.
- 시그널 목록은 `event_bus.gd` 한 파일에 두되 영역별 주석 구획으로 나눈다. 시그널 수가 80을 넘으면 영역별 버스로 나누는 것을 다시 검토한다(ADR-015).

## 5. 콘텐츠 데이터 스키마 (신규, 초안)

```jsonc
// packs/quest_world/quests.json
{"id":"q_lamp_ch2","title":"등불의 비밀 2장","giver":"npc_mimi","band":[1,2,3],
 "requires":[{"type":"flag","name":"main_ch1_done"}],
 "steps":[
   {"id":"s1","text":"과학 박사에게 물어보기","cond":{"type":"talk","npc":"npc_science"}},
   {"id":"s2","text":"전기 회로 공부하기","cond":{"type":"study","topic":"s3_electric","sessions":1,"min_correct":3},
    "band_alt":{"1":{"topic":"s1_materials"},"2":{"topic":"s2_magnet"}}}
 ],
 "rewards":[{"type":"give_exp","amount":80},{"type":"set_flag","name":"q_lamp_ch2_done"}]}

// packs/forest/region.json
{"id":"forest","name":"초록 숲","size":[60,60],"ground":"#7cb342",
 "gates":[{"id":"to_town","pos":[0,28],"to":"town","to_gate":"north"}],
 "props":[{"kind":"tree_round","pos":[4,6]}], "spots":[{"id":"f_spot_01","pos":[10,-3],"codex":"cx_forest_moss"}],
 "npcs":["npc_ranger"], "unlock":{"type":"td_level","n":3}}

// packs/character/pets.json
{"id":"pet_cat","stages":[{"stage":0,"need":0},{"stage":1,"need":30},{"stage":2,"need":90}]}
```

- 학년군 차이는 `band_alt`로 단계 안에서 주제를 바꾼다(퀘스트를 학년군마다 따로 쓰지 않는다).
- 모든 id는 전역 유일, 접두어 규칙: `q_` 퀘스트, `p_` 프로젝트, `r_`/지역 id, `b_` 건물, `f_` 가구, `npc_` 주민, `cx_` 도감.
- 검증기 규칙 추가: 참조 무결성(퀘스트가 가리키는 topic·npc·item·region이 실제 있음), 조건·행동 type 화이트리스트, 보상에 확률 필드 금지(CP-03), URL 금지(CP-08).

## 6. 저장 구조 (요약)

자세한 설계는 `04_SAVE_MIGRATION.md`. 핵심만:

- 스키마 v2 파일은 `slot_N.v2.json`(+`.bak`), v1 원본 `slot_N.json`은 **지우지 않고 남긴다**(ADR-007).
- v2 신규 최상위 키: `app` (마지막으로 쓴 게임 버전, 최소 필요 버전), `flags`, `quests`, `town`, `world`, `studio`, `pets`, `projects`, `wardrobe`.
- `missions.main_index` → `missions.main_done`(id 배열)로 변환, 원래 값은 `missions.legacy_main_index`로 보존.

## 7. 모듈 의존 규칙

| 규칙 | 검사 방법 |
|---|---|
| Domain은 Node·Autoload·파일 입출력을 쓰지 않는다 | `test_compile`에 정적 검사 추가: `scripts/domain/*.gd`에서 `get_tree`, `Engine.get_singleton`, Autoload 이름, `FileAccess` 금지 |
| UI·World는 저장 문서 구조를 모른다 | `scripts/ui`, `scripts/world`에서 `Game.data` 문자열 금지. 2026-12-17 조사 결과 위반 3곳(`facility_panel.gd` 74·85·130줄, 미니게임 기록·주제 진행 읽기). Autoload 쪽은 4개 파일(achievements, learning, missions, progression)에서 20곳 |
| 서비스끼리는 공개 API와 시그널로만 | 리뷰 체크리스트 |
| 콘텐츠는 코드를 실행하지 않는다 | 검증기: `script` 필드는 `res://scripts/ui/minigames/`·`activities/` 아래만 허용 |

## 8. 성능 설계

| 항목 | 예산 | 방법 |
|---|---|---|
| 드로우콜 | 지역마다 ≤300(창 열린 상태 포함) | 소품 MultiMesh·굽기(ADR-006 유지), 지역 하나만 메모리에 |
| 노드 | ≤1,500 | 지역 해제 시 `queue_free`, 숨은 표식은 영역 트리거 하나로 묶음 |
| 메모리 | ≤300MB | 콘텐츠 JSON은 지금 정적 메모리 92MB 중 문항이 수 MB. 지역 팩이 늘면 질문 은행을 지역 입장 시 로드하는 지연 로딩을 E7에서 검토 |
| 지역 전환 | 1초 이내(소프트웨어 렌더러 기준 2초 이내) | 빌더 코드 프로파일링, 전환 중 입력 차단 |
| 저장 | 메인 세이브 ≤300KB, 한 번 저장 ≤100ms | 창작물 분리, answer_log 500건 상한 유지 |
| 측정 | `tools/perf_probe.gd`를 지역별로 확장 | 06_TEST_STRATEGY §5 |

현재 여유(상점 창 244/300)가 작으므로, HUD 추가 버튼은 E1에서 UI 드로우콜을 먼저 줄이는 작업(패널 테마 공유, 레이블 묶기)과 함께 검토한다.

## 9. 아동 보호를 위한 구조 장치

- 네트워크 관련 클래스 사용 금지를 정적 테스트로 강제(CP-01).
- 자유 텍스트 입력은 `NicknamePolicy` 계열 필터를 거치는 단일 입력 위젯으로만(CP-02).
- 시간 함수는 `DailyMissions.today()`와 기록용 타임스탬프에만 쓰고, 상태 감소 규칙에서 시간 입력을 받지 않는다(CP-04).
- 확률은 문항 순서·보기 섞기·주민 부탁 선택처럼 **보상과 무관한 곳**에만 쓴다(CP-03).

## 10. 기존 문서와의 관계

- `docs/03_ARCHITECTURE.md`는 1.1.0 기준 문서로 남긴다. E1 완료 시 이 설계 중 구현된 부분을 반영해 갱신한다(E1 완료 기준에 포함).
- ADR-001(엔진)·002(렌더러)·005(아동 안전)·006(조명)은 유지. ADR-003(저장)은 ADR-007이, ADR-004의 "진행·마을 등급" 부분은 ADR-008이 보완한다.
