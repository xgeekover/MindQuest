# 세이브 호환성 및 마이그레이션 설계서

- 작성일: 2026-12-17 · 상태: 설계안(Phase 0)
- 관련: ADR-003(기존 저장), ADR-007(v2 파일·체인), ADR-008(id 기반 진행)
- 원칙: **아이가 1.0.0·1.1.0에서 쌓은 기록은 하나도 잃지 않는다.** 변환에 실패하면 원본을 그대로 둔 채 알리고, 원본 위에 덮어쓰지 않는다.

## 1. 현재 상태 (v1)

### 1.1 배포된 세이브

- 1.0.0과 1.1.0 모두 스키마 v1, 경로 `%APPDATA%\Godot\app_userdata\MIND QUEST\saves\slot_{1..3}.json` (+ `.bak.json`, 손상 시 `.corrupt.json`).
- 최상위 키 13개: `schema_version, profile, avatar, topics, answer_log, inventory, achievements, codex, missions, decor, minigames, stats, facility_stage`.

### 1.2 현재 마이그레이션 동작의 문제

`SaveSchema.migrate()`(scripts/domain/save_schema.gd):

1. 빠진 최상위 키를 기본값으로 채운다.
2. `profile, avatar, stats, missions`의 빠진 하위 키만 보충한다.
3. `schema_version`을 무조건 `VERSION`(=1)으로 덮어쓴다.

그래서 생기는 일:

| 상황 | 결과 | 위험 |
|---|---|---|
| v2 세이브를 1.1.0이 연다 | 검증(필수 키 10개)은 통과, 모르는 키는 보존되지만 `schema_version`이 1로 낮아져 저장된다. `missions.main_index`가 없으면 0으로 다시 생긴다 | 다시 2.x로 열 때 v1→v2 변환이 **두 번** 돌아 진행이 엉킬 수 있다 |
| 버전별 변환이 필요한 변경 | 끼워 넣을 자리가 없다 | 키 이름 변경·구조 변경 불가 |

1.1.0은 이미 배포됐으므로 이 동작을 고칠 수 없다. 그래서 v2는 **다른 파일 이름**을 쓴다(§2).

## 2. v2 파일 배치 (ADR-007)

```
saves/
  slot_1.json            ← v1 원본. 2.x는 읽기만 하고 절대 쓰지 않는다
  slot_1.bak.json        ← v1 백업(1.1.0이 만든 것, 그대로 둠)
  slot_1.v2.json         ← v2 본 파일 (2.x가 읽고 씀)
  slot_1.v2.bak.json     ← v2 직전 정상본
  slot_1.v2.tmp.json     ← 원자적 쓰기용 임시 파일
  slot_1/creations/*.json ← 창작물(ADR-012, E5부터)
```

- 1.1.0은 `slot_N.json`만 알기 때문에 v2 파일을 보지도 망가뜨리지도 못한다.
- 2.x가 처음 실행되면 v1 파일에서 v2 파일을 **만든다**. v1 파일은 그대로 남아 1.1.0으로 되돌아가도 업그레이드 직전 상태로 이어서 할 수 있다.
- 앞으로 v3이 필요하면 같은 방식(`slot_N.v3.json`)을 쓸지, v2 안에서 체인으로 올릴지 정한다. **v2부터는 `app.min_reader` 검사가 있으므로 같은 파일 안 체인으로 충분하다**(§5).

## 3. 불러오기 알고리즘

```
load_slot(n):
  1. slot_n.v2.json 이 유효하면:
       doc.schema_version > CURRENT  → 읽기 전용으로 열고 "더 새로운 버전에서 저장했어요" 안내, 저장 금지
       doc.app.min_reader > CURRENT → 위와 같음
       doc.schema_version < CURRENT  → 체인 실행(v2→v3 …) 후 사용
       그 밖에                        → 사용
  2. 아니면 slot_n.v2.bak.json 이 유효하면: 1과 같이 처리 + recovered = true,
       손상 본 파일은 slot_n.v2.corrupt.json 으로 격리
  3. 아니면 v1 원본 slot_n.json(실패 시 slot_n.bak.json)이 유효하면:
       a. 원본을 깊은 복사
       b. SaveMigrations.run(copy, from=1, to=CURRENT)
       c. v2 검증 통과 → slot_n.v2.json 원자적 쓰기, migrated = true
       d. 검증 실패 → v2 파일을 만들지 않고 실패 반환(원본 그대로), 오류 문구를 로그에 남김
  4. 모두 실패 → 실패 반환(기존 "손상된 저장" 표시 흐름)
```

- 3단계에서는 v1 파일에 아무것도 쓰지 않는다. 1.1.0 로더처럼 손상된 v1 본 파일을 `.corrupt.json`으로 이름 바꾸는 일도 하지 않는다(원본 불변).
- 3-c 이후 첫 진입 때 "새 버전으로 기록을 옮겼어요. 예전 기록도 그대로 남아 있어요." 알림을 한 번 띄운다.
- `list_slots()`는 v2가 있으면 v2 요약, 없으면 v1 요약에 "새 버전으로 옮겨질 기록" 표시.
- `delete_slot()`(기존 2단계 확인 유지)은 v1·v2·창작물 파일을 모두 지운다. 지우기 전 확인 문구에 "예전 버전 기록도 함께 지워져요"를 더한다.

## 4. v1 → v2 변환 규칙

### 4.1 그대로 옮기는 키

`profile, avatar, topics, answer_log, inventory, achievements, codex, decor, minigames, stats, facility_stage` — 값을 바꾸지 않는다. 변환 후 테스트로 "옮기기 전과 같음"을 검사한다(§7).

### 4.2 바꾸는 키

| v1 | v2 | 규칙 |
|---|---|---|
| `missions.main_index` (정수) | `missions.main_done` (id 배열) + `missions.legacy_main_index` | `V1_MAIN_ORDER[0 : clamp(main_index, 0, 10)]`. 원래 값은 보존 |
| `missions.daily_day`, `missions.daily` | 그대로 | 오늘의 미션 형식 유지 |
| `schema_version: 1` | `schema_version: 2` | |

`V1_MAIN_ORDER`는 1.1.0 `missions.json` main 순서를 **코드 상수로 고정**한다. 실행 중 콘텐츠를 읽어 계산하지 않는다(콘텐츠가 바뀌어도 변환 결과가 같아야 하므로).

```
V1_MAIN_ORDER = ["main_tutorial", "main_math", "main_digital", "main_science", "main_library",
                 "main_museum", "main_workshop", "main_all2", "main_shining", "main_city"]
```

### 4.3 새로 생기는 키 (기본값)

```jsonc
"app":      {"written_by": "<게임 버전>", "min_reader": 2, "migrated_from": 1, "migrated_at": "<시각>"},
"flags":    {"ch1_done": true},          // main_done이 10개면 true, 아니면 키 없음
"quests":   {"active": {}, "done": {}, "tracked": ""},
"town":     {"td_points": <초기값>, "facility_upgrades": {}, "hearts": {}, "requests": {"day": "", "list": {}}},
"world":    {"region": "town", "unlocked": ["town"], "visited_spots": {}},
"studio":   {"home": {"cells": {}}, "creations": []},
"pets":     {},
"projects": {"active": {}, "done": {}},
"wardrobe": {"sets": []}
```

- `avatar`에 `accessory: "none"`, `shoes: "none"`를 더한다(E6에서 쓰기 시작해도 키는 v2에 미리 둔다).
- `stats`에 새 집계 키(`quests`, `requests`, `projects`, `creations_saved`, `spots`)를 0으로 더한다.
- `town.td_points` 초기값: 기존 아이가 이미 해 둔 일을 인정해 `TownDevRules.initial_points(facility_stage, codex 수, 업적 수)`로 계산한다. 이 함수도 변환 시점 규칙을 고정 상수로 둔다. 구체 수치는 E2 설계에서 정하고, E1의 v2 변환에서는 **0으로 두고 E2 첫 로드 때 한 번 계산**한다(E2 규칙이 확정되기 전 값을 저장하지 않기 위해, `town.td_seeded: false` 표시).
- E1 시점에 쓰지 않는 키(pets, wardrobe 등)를 미리 만드는 이유: E3~E7에서 v3 변환 없이 같은 v2 안에서 채워 넣을 수 있게. 새 키를 더할 때는 §5의 "빠진 키 보충" 규칙으로 충분하다.

### 4.4 모르는 키

v2 문서 안의 모르는 최상위·하위 키는 **지우지 않고 그대로 저장**한다. 더 새로운 2.x 버전이 넣은 키를 이전 2.x가 지우지 않기 위해서다.

### 4.5 멱등성

`run(run(x)) == run(x)`가 성립해야 한다. 규칙:
- `main_done`이 이미 있으면 덮어쓰지 않고 합집합.
- 새 키는 없을 때만 만든다.
- `legacy_main_index`는 없을 때만 기록.

## 5. v2 이후 버전 관리

```
SaveMigrations
  STEPS = {1: _v1_to_v2, 2: _v2_to_v3, …}   # 단계 함수는 순수 함수(입력 복사본 → 출력)
  run(doc, from, to): for v in range(from, to): doc = STEPS[v].call(doc); validate_step(doc, v+1)
```

- 단계 함수마다 고정 샘플(§7)로 단위 테스트.
- 같은 v2 안에서 새 키만 더하는 변경(예: E6이 `pets` 하위 구조 확장)은 버전을 올리지 않고 "빠진 키 보충"으로 처리하되, **키 의미를 바꾸거나 이름을 바꾸면 반드시 버전을 올린다.**
- 저장할 때마다 `app.written_by`를 현재 버전으로, `app.min_reader`는 "이 문서를 안전하게 읽으려면 필요한 최소 스키마"로 기록한다.

## 6. 실패·예외 처리

| 상황 | 처리 | 아이에게 보이는 것 |
|---|---|---|
| v1 원본 손상, v1 백업 정상 | 백업에서 변환 | "기록 일부를 백업에서 되살렸어요"(기존 문구) |
| 변환 결과가 v2 검증 실패 | v2 파일 만들지 않음, 원본 유지, 오류 로그 `user://logs/migration.log` | "이 기록은 새 버전으로 옮기지 못했어요. 예전 기록은 안전하게 남아 있어요." 슬롯은 열지 않음 |
| 더 새로운 버전의 v2 파일 | 읽기 전용(저장 끔) | "더 새로운 MIND QUEST에서 저장한 기록이에요. 최신 버전으로 열어 주세요." |
| 디스크 쓰기 실패 | 기존 원자적 쓰기 규칙(임시 파일 → 검증 → 교체), 실패 시 이전 파일 유지 | 기존 저장 실패 알림 |
| 1.1.0으로 돌아갔다가 다시 2.x | 2.x는 v2 파일을 쓴다. 1.1.0에서 그 사이 진행한 내용은 반영되지 않는다 | 슬롯 화면에서 v1 파일의 `profile.updated_at`이 v2의 `app.migrated_at`보다 늦으면(두 값 모두 `Time.get_datetime_string_from_system()` 같은 형식으로 기록해야 문자열 비교가 맞다) "예전 버전에서 더 플레이한 기록이 있어요" 안내. 처리 방식은 OD-03 |

## 7. 테스트 계획

### 7.1 고정 샘플(골든 파일)

`tests/fixtures/saves/`에 실제 1.1.0 빌드로 만든 세이브를 둔다. 손으로 쓴 JSON이 아니라 **커밋 `c37324f`의 코드로 헤드리스 생성**해 실제 형식과 같게 한다.

| 파일 | 내용 |
|---|---|
| v1_fresh.json | 막 만든 캐릭터(튜토리얼 전) |
| v1_mid.json | 튜토리얼 완료, main_index 4, 일부 주제 별, 장식 3개, 펫 착용 |
| v1_complete.json | main_index 10, 모든 시설 단계 3, 아이템 다수, answer_log 500건 |
| v1_band_changed.json | 학년군을 1→3으로 바꾼 기록 |
| v1_from_100.json | 1.0.0(커밋 `3c76d34`) 빌드로 만든 기록 |
| v1_corrupt_main.json + .bak | 본 파일 손상, 백업 정상 |
| v2_future_keys.json | v2 + 모르는 키(`future_feature: {...}`) |
| v3_future.json | `schema_version: 3`, `app.min_reader: 3` |

### 7.2 검사 항목

| 검사 | 기대 |
|---|---|
| 보존 | 4.1의 키 값이 변환 전후 깊은 비교로 같음 |
| 미션 변환 | main_index 0/4/10 → main_done 길이 0/4/10, 순서·id 일치 |
| 멱등 | `run(run(x)) == run(x)` |
| 원본 불변 | 변환 뒤 `slot_N.json` 바이트가 같음(해시 비교) |
| 다운그레이드 | v2 파일이 있어도 v1 파일 내용이 그대로(1.1.0 로더로 읽기 성공) |
| 미래 버전 | v3_future 읽기 전용, 저장 시도 시 파일 변화 없음 |
| 모르는 키 보존 | v2_future_keys 저장 후 키 유지 |
| 크기 | v1_complete 변환 결과 ≤ 300KB |
| 실행 흐름 | 슬롯 화면 → 이어하기 → 마을 진입까지 UI 스모크(기존 test_12 확장) |

### 7.3 수동 확인 (Windows 실기, OD-11과 함께)

1.1.0에서 세이브 만들기 → 2.x 설치·실행 → 진행 유지 확인 → 1.1.0 다시 실행 → 예전 기록 열림 확인.

## 8. 개인정보·안전 점검

- v2에 추가되는 키는 모두 게임 진행 정보다. 실명·나이·학교·위치·사진·음성 필드가 없다(CP-07).
- 마이그레이션 로그(`migration.log`)에는 키 이름과 오류 종류만 쓰고 닉네임을 쓰지 않는다.
- 창작물 제목은 닉네임과 같은 필터를 거친다(CP-02).
