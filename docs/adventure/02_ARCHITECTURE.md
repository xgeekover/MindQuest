# 02. 모험 모드 기술 설계

- 작성일: 2026-12-18 · 단계: A0(설계만) · 상태: **제안**
- 기준 코드: 2.0.0 (`6ce6ed0`). 아래 "지금 코드"는 이 커밋에서 직접 읽은 내용이다.
- 확장 원칙: 기존 기능·세이브를 바꾸지 않는다 / 게임 로직·UI·교육 데이터·저장 분리 / 오프라인 / 테스트 가능한 구조

## 1. 지금 코드에서 그대로 쓰는 것

| 쓰는 것 | 지금 코드 | 모험에서 |
|---|---|---|
| 문제 고르기 | `QuestionPicker.pick(bank, level, recent, count, rng)` (domain/question_picker.gd) | 흐림이·보스 문제 |
| 채점 | `AnswerChecker.check(q, given)`: choice·ox·number·text·order·match | 그대로 |
| 적응형 난이도 | `AdaptiveRules.update(state, correct)` (ADR-004) | 그대로. 모험 답도 주제 level을 움직인다 |
| 문제 준비 | `Learning.prepare_question(src)`: 보기 섞기, 순서 문제 섞기 | 그대로 |
| 수학 생성기 | `MathGenerator.generate(topic, level, rng)` | 생성기 주제의 흐림이 |
| 보상 | `RewardRules.answer_exp/answer_coins` + `Progression.grant_*` | 그대로 + 스테이지 보상 함수 추가 |
| 문제 화면 | `QuizPanel`(510줄): 보기·OX·숫자 패드·글자·순서·짝짓기 화면, 힌트, 읽어 주기 | 문제 영역을 떼어 `QuizCard`로 재사용(§5.3) |
| 지역 전환 | `RegionHost.register/switch_to`, `RegionBase`(spawn_point, on_enter/on_exit, set_input_enabled), `main.gd`에서 콘텐츠 데이터로 지역 등록 | 모험 지도·스테이지를 지역으로 등록 |
| 정지 화면 | `ModalPanel.freeze_world` (E6 §9) | 문제 카드가 뜬 동안 |
| 아바타·펫 | `AvatarBuilder.build(avatar)`, 펫 | 스테이지 주인공 모습 |
| 입력 | `Settings`가 코드로 InputMap 등록(`move_left: [KEY_A, KEY_LEFT]` 등) | 같은 방식으로 `adv_*` 동작 추가 |
| 콘텐츠 팩 | `ContentRegistry`(KINDS 17종), 팩 manifest·review, 검증기 | 새 팩 `adventure` |
| 저장 | v2 문서, `fill_missing_v2`가 빠진 키를 채우고 **모르는 키는 그대로 둠** | 새 최상위 키 `adventure`(§6) |
| 소리 | `tools/gen_audio.py`로 만든 자체 효과음·음악 | 모험 음악도 같은 방식으로 새로 만든다 |

## 2. 새로 만드는 것 (계층별)

```
content/packs/adventure/        ← 교육 데이터·스테이지 데이터 (JSON)
  manifest.json  worlds.json  stages/*.json  enemies.json  items.json  codex.json  achievements.json
scripts/domain/adventure/       ← 순수 규칙 (노드 없음, 헤드리스 테스트)
  stage_grid.gd        스테이지 글자 지도 → 칸 배열, 단단한 칸·발판 질의
  platformer_motor.gd  달리기·점프·중력·충돌 한 걸음 계산 (고정 60Hz)
  reachability.gd      도달 검사(모터로 점프 궤적을 시뮬레이션)
  encounter_rules.gd   흐림이·문지기 상태 변화(맞힘·틀림·다시 도전·지나가기·쉬운 문제)
  boss_rules.gd        보스 게이지·구간 전환
  stage_score.gd       별 3개 계산
  adventure_rewards.gd 스테이지·보스 보상(고정값) ← RewardRules 옆
scripts/state/adventure_slice.gd ← 저장 문서의 "adventure" 키만 다룸 (ADR-015 규칙)
scripts/autoload/adventure.gd    ← 서비스: 세계 열림, 스테이지 시작·끝, 기록, 보상
scripts/world/adventure/        ← 화면(노드)
  adventure_map_region.gd  모험 지도(세계·스테이지 고르기)
  stage_region.gd          스테이지 하나 (RegionBase)
  stage_builder.gd         칸 → MultiMesh·배경
  side_camera.gd           옆 시점 카메라
  adv_player.gd            모터 상태를 아바타 노드에 반영
  adv_enemy.gd  adv_boss.gd  adv_pickup.gd  adv_device.gd(발판·꽃·바람 등)
scripts/ui/adventure/           ← UI
  quiz_card.gd         QuizPanel에서 떼어 낸 문제 영역
  encounter_card.gd    흐림이 문제 카드(다시 도전·지나가기)
  boss_hud.gd          안개 게이지, 하트, 멈춤
  touch_controls.gd    ◀ ▶ 점프 화면 버튼
```

의존 방향(기존 규칙 유지, 02_SYSTEM_ARCHITECTURE §7): world·ui → autoload 서비스 → domain·state. domain은 노드·autoload를 부르지 않는다.

## 3. 핵심 결정: 물리 엔진 대신 칸 기반 자체 모터 (ADR-016)

| 방법 | 장점 | 단점 |
|---|---|---|
| A Godot `CharacterBody3D` + 충돌 모양 | 빨리 만듦 | 프레임·엔진 버전에 따라 결과가 조금씩 달라 **헤드리스 재생 테스트와 도달 검사가 어려움**, 발판 끝 걸림 같은 미세 문제 |
| **B 칸 기반 자체 모터(순수 GDScript)** | 같은 입력이면 같은 결과 → 입력 녹화 재생 테스트, 검증기가 같은 코드로 도달 검사. 지금 `grid_path`(E2·E5 격자 A*)와 같은 방식 | 직접 만들 코드가 늘어남(약 300줄 예상) |

**B를 제안한다.** 플레이어는 상자(폭 0.7칸, 높이 1.4칸), 지형은 칸, 축을 하나씩 움직여 충돌을 푼다. 노드는 모터 결과를 그리기만 한다. 적·발판도 같은 칸 세계에서 움직인다.

### 3.1 모터 수치 (A1에서 실제로 조정)

| 값 | 제안 | 결과(계산) | A1 실측 |
|---|---|---|---|
| 달리기 | 5칸/초 (도움 모드 4) | | 5 / 4 |
| 중력 | 30칸/초² | | |
| 점프 속도 | 11칸/초 | 최고 높이 2.02칸, 평지 체공 0.73초 | 2.0167칸, 44걸음 |
| 평지 점프 거리 | | 3.67칸(도움 모드 2.93칸) → 필수 구멍 ≤2칸 | 3.667 / 2.933 |
| 1칸 높은 곳으로 점프 거리 | | 3.14칸 | 3.14 |
| 짧게 누르기 | 위로 가는 속도를 반으로 | 낮은 점프 | 확인 |
| 코요테 시간 | 0.10초 | 발판 끝에서 늦게 눌러도 점프 | 6걸음 |
| 점프 미리 누르기 | 0.12초 | 땅에 닿기 직전 누른 것도 인정 | 7걸음 |
| 최대 낙하 속도 | 15칸/초 | | |
| 구름 장화 2단 점프 | 9칸/초 | +1.35칸 | 도구 있을 때 공중 1번(A1에서는 끔) |

위 계산은 등가속도 공식으로 얻은 값이며 실제 손맛은 A1에서 Xvfb 화면과 Joon의 Windows 실기로 확인한다(이 환경에서 손맛은 **미검증**).

A1 구현 메모(2026-12-18): 모터는 세로 이동을 `dy = v·dt − ½·g·dt²`로 정확히 적분해서 걸음 결과가 위 계산과 0.003칸 안에서 같다. 2칸 계단은 달려서 뛰면 상자 앞 0.33칸(도움 모드 0.27칸)만 걸쳐 내려서므로 아슬아슬하다(PHASE_A1 §2). `Reachability`는 칸 가운데에서 출발하는 동작 묶음만 써서 실제보다 **보수적**이다(통과라고 하면 실제로 갈 수 있고, 막혔다고 해도 사람은 갈 수도 있다).

### 3.2 고정 시간 걸음

`_physics_process`를 60Hz로 두고 모터는 `step(state, input, dt=1/60)`만 받는다. 입력은 `{left, right, jump_pressed, jump_held}` 네 값. 테스트는 입력 목록을 넣어 같은 결과가 나오는지 본다.

## 4. 스테이지 데이터 형식 (초안)

글자 지도: 사람이 읽고 비교(diff)하기 쉽고, 검증기가 바로 검사할 수 있다.

```json
{
 "id": "w1_s1", "world": "w1", "title": "들판 입구", "order": 1,
 "rows": [
  "..........................................",
  "....................o.o...................",
  "..............===.........................",
  ".....o.o.....................E......L.....",
  "#########...########....############^^####",
  "#########...########....##################"
 ],
 "legend_extra": {},
 "spawn": [2, 3],
 "goal": [40, 3],
 "entities": [
  {"kind": "enemy", "id": "e1", "at": [20, 3], "enemy": "fuzz_num", "role": "normal"},
  {"kind": "enemy", "id": "g1", "at": [30, 3], "enemy": "fuzz_num_big", "role": "gate"},
  {"kind": "item", "id": "i1", "at": [14, 1], "item": "hint_feather"},
  {"kind": "codex", "id": "c1", "at": [8, 0], "codex": "cx_adv_w1_s1", "needs_tool": ""}
 ],
 "topics": {"1": ["m1_addsub"], "2": ["m2_fraction"], "3": ["m3_fracops"]},
 "music": "adv_field"
}
```

| 글자 | 뜻 |
|---|---|
| `.` | 빈칸 |
| `#` | 단단한 땅 |
| `=` | 얇은 발판(아래에서 통과) |
| `^` | 가시덤불 |
| `o` | 빛 조각 |
| `E` | 적 자리 표시(실제 정보는 entities) |
| `L` | 등불 기둥 |
| `~` | 물(느려짐, A5) |

움직이는 장치·통통 꽃·저울 등은 `entities`에 `{"kind": "device", "device": "book_platform", "path": [[x,y],[x,y]], "speed": 1.5}`처럼 적는다.

`worlds.json`: `{id, title, order, facility, unlock: {조건}, boss_stage, reward_tool}`. 열림 조건은 기존 ConditionEval(ADR-010) 형식을 그대로 쓴다(예: `{"type": "any", "of": [{"type": "facility_stage", "id": "math", "n": 1}, …]}`). 새 조건 종류 `adv_boss`(["world"])를 TYPES에 하나 더한다.

`enemies.json`: `{id, look: {mesh_kit 모양·색}, role: normal|gate|boss, boss: {gauge: {"1":5,"2":6,"3":7}, attack: "puff_slow"}}`.

## 5. 서비스와 화면 흐름

### 5.1 `Adventure` 서비스 (autoload)

| 함수 | 하는 일 |
|---|---|
| `world_open(id)`, `check_unlocks()` | 조건 확인, 열리면 `EventBus.adventure_world_opened` |
| `start_stage(id) -> Dictionary` | 학년군으로 주제 목록 결정, 런 상태(메모리) 생성 |
| `next_question(enemy_id) -> Dictionary` | `Learning.ask_one(topic, exclude_ids)` 호출 |
| `answer(enemy_id, given, hints) -> Dictionary` | `Learning.submit_one(...)` + `EncounterRules` |
| `boss_answer(...)` | 같은 채점 + `BossRules` |
| `finish_stage(result)` | 별·빛 조각 최고 기록 저장, `AdventureRewards`, 도감·업적·퀘스트 이벤트 |

### 5.2 `Learning`에 한 문제 API 추가 (기존 동작 유지)

지금 `submit()`은 세션 안에서만 채점·기록·적응형 갱신·보상을 한다. 이 몸통을 `_grade_and_record(topic_id, q, answer, hints, ms)`로 떼고, 세션 `submit()`과 새 `submit_one()`이 같이 부른다. `ask_one(topic_id, exclude_ids)`는 `build_questions(topic, level, 1)`에 제외 목록을 더한 것. **세션 동작은 그대로**이며 기존 테스트(192개)가 이를 지킨다.

### 5.3 `QuizCard` 떼어 내기

`QuizPanel`의 `_build_question`·`_build_choice/_ox/_number/_text/_order/_match`·힌트·읽어 주기를 `QuizCard`(Control)로 옮기고 `QuizPanel`은 그것을 쓴다. 화면 결과가 같아야 하므로 기존 UI 스모크 테스트(tests/integration)와 tools/capture.gd 스크린숏을 떼기 전·후로 비교해 확인한다.

### 5.4 스테이지 안 흐름

```
StageRegion.on_enter → StageBuilder가 칸을 MultiMesh로 → AdvPlayer 생성(AvatarBuilder)
_physics_process: 입력 → PlatformerMotor.step → 충돌·아이템·장치 → 노드 위치 반영
흐림이와 겹침 → freeze_world → EncounterCard(QuizCard) → Adventure.answer → 결과 연출
큰 등불 → StageScore → Adventure.finish_stage → 결과 창 → 모험 지도로
```

A2 구현 메모(2026-12-18): 문제 카드는 freeze_world 대신 스테이지 입력을 끄고(`StageRegion.set_input_enabled`) 스테이지 화면 층(제목·HUD·화면 버튼)을 숨긴다. 스테이지 그림이 가벼워(드로우콜 34~49) 멈춘 화면으로 바꿀 필요가 없었다. 판 기록(빛 조각·하트)은 저장하지 않고 답만 바로 저장한다(최고 기록 저장은 A4). 책 발판은 위·아래 끝에서 잠깐 멈추고 꼭대기가 옆 턱과 같은 높이여야 올라탄 채 턱으로 건너갈 수 있다. 보고 PHASE_A2.

A3 구현 메모(2026-12-18): 보스는 `BossRegion`(StageRegion 상속)이 맡고, 규칙은 `BossRules`(게이지·구간·도움 사다리·문제 고르기), 안개 공은 `BossArena`(걸음 단위, 무작위 없음)로 나눴다. 두 가지 공이 한꺼번에 주인공에게 오지 않게 다음 공을 미룬다. 특별 문제는 `Adventure.boss_question()`이 후보 6개를 모아 고르고 채점은 `Learning.submit_one`을 같이 쓴다. 보스 상태(`Adventure.boss`)는 판 기록처럼 저장하지 않는다(A4에서 `AdventureSlice`). 이긴 신호는 `EventBus.adventure_boss_cleared(world_id)`. 보고 PHASE_A3.

A4 구현 메모(2026-12-18): 콘텐츠 팩 `content/packs/adventure`(스테이지 격자에 도감 카드 자리 `C`, 주제는 학년군별 사전이라 `Adventure.topics_for()`로 고름). 판 기록은 `AdventureSlice`에 판이 끝날 때만 합친다(별은 OR, 빛 조각은 최고값, 클리어 횟수는 더함). 보상 상수는 `AdventureRewards` 한곳, economy_sim.py 표와 테스트로 맞춘다. 모험 지도는 `AdventureMapRegion`(ID `adv_map`), 마을 모험 문은 E7 지역 문 방식. 조건 `adv_stage`·`adv_boss`. 모험 전체는 `Adventure.PUBLIC` 한 줄로 켜고, 꺼져 있으면 디버그 실행에서만 등록된다. 보스 이긴 뒤 마을 장식은 A5. 보고 PHASE_A4.

A5 구현 메모(2026-12-18): 새 장치는 모두 `StageGrid`(칸)·`PlatformerMotor`(걸음)·`Reachability`(도달 검사)의 같은 규칙 하나로 움직인다. 구름은 칸 상태(밟은 뒤 60걸음에 사라지고 180걸음 뒤 돌아옴), 벨트·바람은 칸이 주는 힘, 덩굴은 `can_climb`일 때만 붙잡힘, 숨은 발판은 랜턴이 있으면 스테이지를 지을 때 드러남. 저울 두 접시는 책 발판 뒤에 붙은 움직이는 발판이다. 도구는 `StageRegion._apply_tools`가 장화·장갑을 모터 설정으로 넘긴다. 한 번 깬 스테이지는 늘 열려 있고(`stage_open`), 보스를 이겨 새 세계가 열리면 `map_world`가 새 세계를 가리킨다. 스테이지를 나갈 때 떠 있는 문제 카드를 닫는다. 스테이지 지도는 `tools/adventure/gen_a5_stages.py`가 만든다. 보고 PHASE_A5.

### 5.5 EventBus 추가 신호

`adventure_world_opened(world_id)`, `adventure_stage_cleared(stage_id, stars)`, `adventure_enemy_cleared(stage_id, enemy_id)`, `adventure_boss_cleared(world_id)`. 퀘스트·업적·도감은 이 신호로만 연결한다(서비스끼리 직접 부르지 않음).

## 6. 저장 (ADR-018)

새 최상위 키 하나. 스키마 버전은 **올리지 않는다**(v2 그대로).

```json
"adventure": {
 "worlds": ["w1"],
 "stages": {"w1_s1": {"clear": true, "stars": [1, 1, 0], "best_shards": 34, "codex": ["c1"]}},
 "tools": ["cloud_boots"],
 "assist": null
}
```

- `SaveMigrations.v2_new_keys()`에 `adventure` 기본값을 더하면 `fill_missing_v2`가 2.0.0 세이브에 빈 값을 채운다. 2.0.0 세이브를 그대로 연다.
- 거꾸로 2.1 세이브를 2.0.0으로 열어도 `fill_missing_v2`는 "모르는 키는 그대로 둔다". 2.0.0이 다시 저장해도 `adventure`가 남는지 A4에서 **테스트로 확인**한다(지금은 코드 주석 근거만 있음).
- `assist`: null이면 학년군 기본값(1~2학년 켜짐)을 따른다. 사람이 바꾸면 true/false로 저장.
- 스테이지 중간 상태는 저장하지 않는다(스테이지 3~5분). 문제 답·경험치·코인은 지금처럼 풀 때마다 반영된다.
- 개인정보 추가 없음(CP-07): 위 값 말고 아무것도 더하지 않는다.
- 크기: 스테이지 12개 × 약 80바이트 ≈ 1KB 증가(메인 세이브 18.8KB 기준).
- **A4에서 실제로 만든 모양(2026-12-18)**: 위 설계와 다른 점이 있다.
  ```json
  "adventure": {"worlds": ["w1"], "stages": {"w1_s1": {"clear": true, "clears": 2, "stars": [true, false, true], "best_shards": 14, "codex": false}}, "bosses": [], "assist": null}
  ```
  `tools` 목록은 없다(구름 장화는 가방에 들어감). `bosses` 목록을 더했다. 도감 카드는 스테이지마다 1장이라 주웠는지 여부(bool) 하나. `clears`(클리어 횟수)를 더했다. `adventure`는 저장 검사의 필수 키가 아니다(없으면 기본값이 채워짐). 2.0.0이 읽고 다시 써도 남는 것은 고정 세이브 `v2_adventure_partial_after_200.json`으로 확인했다.

## 7. 성능 설계

| 항목 | 예산 | 방법 |
|---|---|---|
| 드로우콜 | 스테이지 ≤150, 보스 ≤180 (전체 한도 300) | 칸 종류마다 MultiMesh 1개, 빛 조각 MultiMesh 1개, 배경 3겹 굽기, 화면 밖 적 숨김 |
| 노드 | ≤800 | 칸은 노드를 만들지 않음(MultiMesh 인스턴스) |
| 충돌 | 엔진 물리 안 씀 | 모터가 칸 배열을 직접 봄 |
| 메모리 | 지역 하나만(ADR-011 그대로) | 스테이지를 나가면 해제 |
| 스테이지 크기 | 폭 ≤240칸, 높이 ≤24칸 | 검증기 |

지금 가장 무거운 화면은 마을 290/300이다. 모험은 마을과 따로 불러오는 지역이라 마을 예산을 쓰지 않는다. 실제 수치는 A1·A3·A6에서 `perf_probe`로 잰다.

## 8. 입력 설계

- `Settings`에 `adv_left [A, ←]`, `adv_right [D, →]`, `adv_jump [Space, W, ↑]`를 더한다. 마을 이동 동작과 같은 "이동 키" 분류다. 다른 단축키는 만들지 않는다.
- `TouchControls`: 화면 버튼이 `Input.action_press/release`로 같은 동작을 낸다. 마우스로 누를 때와 터치 여러 개(`InputEventScreenTouch`의 index)를 함께 받는다.
- 문제 카드가 열리면 모험 입력을 끈다(기존 `ui_modal_changed` 신호).

## 9. 아동 보호를 위한 구조 장치

- 네트워크 API 금지 검사(CP-01, tests/unit/test_static_guards.gd)는 `res://scripts` 아래를 모두 훑으므로 새 모험 폴더도 덮는다. A1 테스트 결과로 실제 확인한다.
- `AdventureRewards`는 고정 상수만 쓰고 rng를 받지 않는다(CP-03). 단위 테스트로 같은 입력 같은 출력.
- 응답 시간(ms)은 기록만 하고 보상 함수에 넘기지 않는다(CP-12).
- 검증기 금지어 목록(07 §4)에 다른 회사 게임 이름·캐릭터 이름을 넣는다(CP-15).

## 10. 기존 문서와의 관계

- docs/expansion/02_SYSTEM_ARCHITECTURE의 계층·의존 규칙·성능 예산을 그대로 따른다.
- 새 ADR: ADR-016(칸 기반 모터와 옆 시점 지역), ADR-017(퀴즈 전투 규칙), ADR-018(모험 저장 키). 모두 제안 상태.
