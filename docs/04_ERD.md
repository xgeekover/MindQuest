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
- 동적 데이터: `user://saves/slot_N.json`

## 저장 파일 스키마 v1 (요약)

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
  "missions": {"main_index":0, "daily_day":"2026-12-16", "daily":{"d_answer10":{"count":0,"claimed":false}}},
  "decor": {"0":"decor_fountain"},
  "minigames": {"mg_calc_rush":{"best":0, "plays":0}},
  "stats": {"answers":0, "correct":0, "sessions":0, "minigames":0, "hints":0, "creations":0}
}
```

## 인덱스·보존 정책
- answer_log는 최근 500건 유지(초과분 삭제 전 topics 집계에 반영되어 있음).
- 저장 파일 예상 크기: 최대 약 120KB.
