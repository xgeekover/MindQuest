# MIND QUEST 데이터 모델 (논리 ERD)

저장은 JSON 문서(ADR-003)지만, SQLite 이전에 대비해 논리 모델을 정규화된 엔터티로 정의한다. 괄호 안은 JSON 경로.

```mermaid
erDiagram
    PROFILE ||--|| AVATAR : has
    PROFILE ||--o{ TOPIC_PROGRESS : tracks
    PROFILE ||--o{ ANSWER_LOG : records
    PROFILE ||--o{ INVENTORY_ITEM : owns
    PROFILE ||--o{ ACHIEVEMENT_UNLOCK : earns
    PROFILE ||--o{ CODEX_UNLOCK : collects
    PROFILE ||--o{ MISSION_PROGRESS : pursues
    PROFILE ||--o{ DECOR_PLACEMENT : places
    PROFILE ||--o{ MINIGAME_RECORD : plays
    FACILITY ||--o{ TOPIC : contains
    TOPIC ||--o{ QUESTION : has
    TOPIC ||--o| CODEX_ENTRY : unlocks
    TOPIC ||--o{ TOPIC_PROGRESS : measured_by
    ITEM ||--o{ INVENTORY_ITEM : instance_of
    ITEM ||--o{ DECOR_PLACEMENT : placed_as
    ACHIEVEMENT ||--o{ ACHIEVEMENT_UNLOCK : unlocked_as
    MINIGAME ||--o{ MINIGAME_RECORD : scored_in

    PROFILE { int slot PK; string nickname; int band; int level; int exp; int coins; datetime created_at; datetime updated_at; int play_seconds; int schema_version }
    AVATAR { int slot FK; string skin; string hair; string outfit; string hat; string pet }
    TOPIC_PROGRESS { int slot FK; string topic_id FK; int level; int attempts; int correct; int correct_d2; int correct_d3; int stars; string recent; int wrong_streak; datetime last_played }
    ANSWER_LOG { int slot FK; datetime at; string topic_id; string question_id; int difficulty; bool correct; int hints; int ms }
    INVENTORY_ITEM { int slot FK; string item_id FK; int qty; bool equipped }
    ACHIEVEMENT_UNLOCK { int slot FK; string achievement_id FK; datetime at }
    CODEX_UNLOCK { int slot FK; string codex_id FK; datetime at }
    MISSION_PROGRESS { int slot FK; string mission_id; string day; int count; bool claimed }
    DECOR_PLACEMENT { int slot FK; int plot_index; string item_id FK }
    MINIGAME_RECORD { int slot FK; string minigame_id FK; int best_score; int plays }
    FACILITY { string id PK; string name; string color; float x; float z }
    TOPIC { string id PK; string facility_id FK; int band; string name; string codex_id }
    QUESTION { string id PK; string topic_id FK; int difficulty; string type; string prompt; json choices; json answer; json hints; string explanation; string basis }
    CODEX_ENTRY { string id PK; string title; string body; string facility_id }
    ITEM { string id PK; string kind; string name; int price; json params }
    ACHIEVEMENT { string id PK; string name; string desc; string event; int goal }
    MINIGAME { string id PK; string facility_id; string name }
```

- 정적 데이터(FACILITY, TOPIC, QUESTION, CODEX_ENTRY, ITEM, ACHIEVEMENT, MINIGAME): `res://content/*.json` (읽기 전용)
- 동적 데이터: 2.0.0부터 `user://saves/slot_N.v2.json`(+ `.v2.bak.json`). 1.x가 쓴 `slot_N.json`은 지우거나 이름을 바꾸지 않고 읽기만 한다(ADR-007).

## 저장 파일 스키마 v1 (요약, 1.0.0~1.1.x)

```json
{
  "schema_version": 1,
  "profile": {"nickname":"", "band":1, "level":1, "exp":0, "coins":0,
              "created_at":"", "updated_at":"", "play_seconds":0, "tutorial_done":false},
  "avatar": {"skin":"#f2c8a0", "hair":"#4a3020", "outfit":"#4f8ef7", "hat":"none", "pet":"none"},
  "topics": {"m1_addsub": {"level":1, "attempts":0, "correct":0, "correct_d2":0, "correct_d3":0,
                            "stars":0, "recent":[], "wrong_streak":0, "last_played":""}},
  "answer_log": [{"at":"", "topic":"", "q":"", "d":1, "ok":true, "hints":0, "ms":0}],
  "inventory": {"hat_cap": {"qty":1}},
  "achievements": {"first_answer": "2026-12-16T00:00:00"},
  "codex": {"cx_m1_addsub": "..."},
  "missions": {"main_index":0, "daily_day":"2026-12-16", "daily":{"d_answer10":{"base":0,"claimed":false}}},
  "decor": {"0":"decor_fountain"},
  "minigames": {"mg_calc_rush":{"best":0, "plays":0}},
  "stats": {"answers":0, "correct":0, "sessions":0, "minigames":0, "hints":0, "creations":0,
            "purchases":0, "perfect_sessions":0},
  "facility_stage": {"math": 2}
}
```

- `missions.daily`의 값은 `{base, claimed}`다. `base`는 그날 미션을 받은 시점의 통계 값이고, 진행도는 "지금 통계 − base"로 계산한다(1.1.0 문서는 `count`라고 잘못 적었다).
- `facility_stage`는 시설별로 이미 도달한 단계(1~3)다. 단계는 내려가지 않는다(학년군을 바꿔도 유지).

## 저장 파일 스키마 v2 (2.0.0, ADR-007)

v1 키는 값 그대로 옮기고, 아래만 바뀌거나 더해진다. 자세한 규칙은 `docs/expansion/04_SAVE_MIGRATION.md`.

```json
{
  "schema_version": 2,
  "app": {"written_by":"2.0.0", "min_reader":2, "migrated_from":1, "migrated_at":"2026-12-17T15:00:00"},
  "missions": {"main_done":["main_tutorial","main_math"], "legacy_main_index":2, "daily_day":"", "daily":{}},
  "flags": {"ch1_done": false},
  "quests": {"active":{}, "done":{}, "tracked":""},
  "town": {"td_points":0, "td_seeded":false, "facility_upgrades":{}, "hearts":{}, "requests":{"day":"", "list":{}}},
  "world": {"region":"town", "unlocked":["town"], "visited_spots":{}, "buildings":[]},
  "studio": {"home":{"cells":{}}, "creations":[]},
  "pets": {}, "projects": {"active":{}, "done":{}}, "wardrobe": {"sets":[]},
  "avatar": {"...": "v1 값", "accessory":"none", "shoes":"none"},
  "stats": {"...": "v1 값", "quests":0, "requests":0, "projects":0, "creations_saved":0, "spots":0}
}
```

- `missions.main_index`(순서 번호)는 `main_done`(완료한 미션 id 목록)으로 바뀐다. 원래 값은 `legacy_main_index`로 남긴다.
- `schema_version`이 2보다 크거나 `app.min_reader`가 2보다 크면 이 버전은 읽기 전용으로 연다(저장하지 않음).
- 모르는 키는 지우지 않고 그대로 저장한다.
- `world.resume`(3.13.0, 이어 하기): `{"region": 지역 id, "pos": [x, y, z], "face": 몸 각도}`. 자리는 지역 기준 m. 걸어 다니는 곳(마을·내 집·숲·바닷가)만 적고, 없거나 형식이 이상하면 마을 광장에서 시작한다. 3.12.4까지는 이 키가 없고, 있어도 그대로 둔다. `world.region`은 지금 있는 지역 이름(퀘스트 조건용)이고 불러올 때 자리를 정하지 않는다.
- `world.visited_spots`(E7부터 사용): `{지역 id: [찾은 표식 id]}`. 예 `{"forest": ["fm_acorn"], "seashore": ["sm_shell"]}`. 키가 없거나 형식이 이상하면 빈 목록으로 읽는다. E1부터 기본값 `{}`로 있던 칸이라 마이그레이션은 바뀌지 않았다. 지역이 열렸는지는 저장하지 않고 마을 발전도에서 매번 계산한다.
- `town`(E2, ADR-008·013): 값은 더하거나 켜기만 하고 줄이지 않는다. `td_points` 마을 발전도 점수, `td_seeded` 기존 기록 첫 계산 여부, `facility_upgrades` `{시설 id: 4|5}`(한 번 열리면 닫히지 않음), `hearts` `{주민 id: {pts, talk_day}}`(`talk_day`는 하루 한 번 대화 점수용 날짜), `requests` `{day, list{부탁 id: {counters, done, claimed}}}`(날짜가 바뀌면 새 목록으로 바꾼다. 지난 부탁은 불이익 없이 사라짐). 연속 일수(streak)는 저장하지 않는다.
- `quests`·`flags`(E3, ADR-010): `quests.active` `{퀘스트 id: {step: 단계 id, counters: {조건 키: 횟수}}}`, `quests.done` `{퀘스트 id: 끝낸 시각}`, `quests.tracked` 화면 위 추적 칸에 보일 퀘스트 id(없으면 ""). 콘텐츠에서 정의가 사라진 퀘스트의 진행도 지우지 않는다. `flags`는 켠 이름만 `true`로 남는다. 1장(메인 미션)은 `missions.main_done`에 그대로 두고, 끝낸 미션마다 `mission_done:<미션 id>`, 1장을 다 끝내면 `ch1_done` 깃발을 켠다(T-E3-02, 이전하지 않음). 퀘스트 보상의 `done_<퀘스트 id>` 깃발은 다음 퀘스트의 시작 조건이 된다.
- `world.buildings`(E3): 보상 행동 `unlock_building`으로 열린 건물 id 목록(더하기만 함). E4부터 `b_garden`·`b_newspaper`·`b_festival`은 마을에 실제로 보인다.
- `projects`(E4, OD-08): `projects.active` `{프로젝트 id: {step: 단계 id, counters: {조건 키: 횟수}, started: 시작 시각}}`(퀘스트와 같은 진행 형식), `projects.done` `{프로젝트 id: {at: 끝낸 시각, self: 0~3}}`. `self`는 아이가 고른 별이고 0은 고르지 않음이다. 보상·점수·마을 발전도 계산에 쓰지 않는다. 예전 형식(`done`의 값이 시각 문자열)도 `{at, self: 0}`으로 읽는다. 발표하면 깃발 `presented:<프로젝트 id>`, 끝내면 `done_<프로젝트 id>`를 켠다. 통계 `projects`(끝낸 수), `projects_started`, `project_makes`가 더해진다. 정의가 사라진 프로젝트의 진행은 지우지 않는다.

- `studio`(E5, ADR-011·012): `studio.creations` `[{id, kind, title, created_at}]` 작품 목록(내용은 아래 작품 파일), `studio.counters` `{kind: 지금까지 저장에 성공한 수}`(기본 제목 "그림 3"과 id `paint_003`에 쓰고, 지워도 줄지 않는다), `studio.home.cells` 내 집 배치 `{"o:x,z": {item, rot 0~3, show: 걸어 둔 작품 id}, "f:x,z": {item}}`(f 바닥 층, o 물건 층, x·z는 0~11, 물건은 40개까지), `studio.gallery` 마을 작품 게시판에 건 작품 id(3개까지). E1 모양(`counters`·`gallery` 없음)도 빈 값으로 채워 읽는다. 광장 장식 `decor`와 따로 저장하고, 같은 아이템은 두 곳 합계가 가진 수를 넘지 않는다(R-12). 통계 `creations_saved`가 더해진다.

- `pets`(E6, ADR-013): `pets.<펫 아이템 id>` `{pts, stage 0~2, affinity 0~30, places {장소 id: 1}}`. `pts`는 그 펫을 데리고 한 공부(3)·놀이(1)·작품 만들기(1)·처음 가 본 시설과 지역(2, 장소마다 한 번)으로만 오르고 내려가지 않는다. `stage`는 점수로 계산한 단계와 저장된 단계 중 큰 쪽(0 아기, 1 어린이 30점, 2 어른 90점, 단계표는 `content/packs/character/pets.json`). `affinity`는 돌보기(쓰다듬기·놀아 주기·간식 주기, 무료)로만 오르며 성장·보상에 쓰지 않는다(OD-06 A). 시각·날짜는 저장하지 않는다. 데리고 다니는 펫은 예전처럼 `avatar.pet`이다. 기록이 없거나 망가진 펫은 0점 아기로 읽는다.
- `wardrobe`(E6): `wardrobe.sets` 세트 3칸 `[{skin, hair, outfit, hat, accessory, shoes} 또는 {}]`. 이름은 "세트 1~3"으로 정해져 있다(자유 입력 없음). 세트를 입을 때 지금 가지고 있지 않은 물건 칸은 건너뛴다. 펫은 세트에 넣지 않는다.
- `avatar.accessory`·`avatar.shoes`(E6): 액세서리·신발 아이템 id 또는 `"none"`(E1부터 키만 있었고 E6에서 실제로 쓴다). 탐험 도구(`kind: tool`, 지도·채집통·돋보기)는 `inventory`에 들어가고 퀘스트로만 받는다(상점에서 팔지 않음).

## 작품 파일 (E5, ADR-012)

`user://saves/slot_N/creations/<id>.json`, 작품 하나에 파일 하나, 64KB 이하, 원자적 쓰기(임시 파일 → 확인 → 바꾸기). 종류마다 12개까지. 슬롯을 지우면 폴더째 지운다. 망가진 파일은 그 작품만 "열 수 없는 작품"으로 보인다.

```json
{"v":1, "kind":"paint", "strokes":[{"c":"#43a047", "w":6, "p":[100,100, 400,300]}]}
{"v":1, "kind":"music", "rows":["도","레","미"], "steps":8, "notes":[[0,0],[2,4]]}
{"v":1, "kind":"flipbook", "fps":4.0, "frames":[[{"c":"#43a047", "w":6, "p":[100,100, 400,300]}], []]}
```

- 그림 좌표는 캔버스 크기와 상관없이 0~1000 정수로 맞춘다. 작품 하나의 점 합계는 5,000개까지(움직이는 그림은 모든 장 합계).
- 음악 `notes`는 `[줄 번호, 칸 번호]` 목록이다.

## 인덱스·보존 정책
- answer_log는 최근 500건 유지(초과분 삭제 전 topics 집계에 반영되어 있음).
- 저장 파일 예상 크기: 최대 약 120KB.
