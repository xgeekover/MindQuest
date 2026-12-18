# 확장판 Phase 0 · 현재 프로젝트 상태 분석 보고서

- 작성일: 2026-12-17
- 기준 커밋: `c37324f` (MIND QUEST 1.1.0, `origin/main`과 같음)
- 범위: 저장소 전체 읽기, 기존 문서·ADR·테스트 조사, 기존 테스트 재실행. 코드는 바꾸지 않았다.

## 1. 요약

MIND QUEST 1.1.0은 Godot 4.8 + GDScript로 만든 오프라인 3D 아이소메트릭 교육 게임이다. 마을 하나(반지름 38m 원형)에 시설 6곳, 주제 79개, 문항 1,304개, 미니게임 8종과 활동 6종이 있고, 진행은 "문제를 풀어 별을 모음 → 시설 복구 단계 → 마을 등급"이라는 한 줄짜리 고리다.

계층 분리(Domain 순수 규칙 / Autoload 서비스 / UI·월드)와 데이터 주도 콘텐츠는 잘 되어 있어 확장의 바탕으로 쓸 만하다. 다만 확장판이 기대는 네 군데가 지금 구조로는 버티기 어렵다.

1. **진행 상태가 위치(인덱스)와 "시설 6개"라는 가정에 묶여 있다.** 메인 미션은 `missions.main_index` 숫자 하나로 저장되고, 마을 등급 기준(최대 18)과 `all_stage` 미션은 시설 6곳을 전제로 한다(R-01, R-02).
2. **세이브 마이그레이션이 한 단계짜리다.** `SaveSchema.migrate()`는 빠진 키를 채우고 `schema_version`을 덮어쓸 뿐, 버전별 변환 체인이 없고 상위 버전 파일을 열면 버전을 1로 되돌린다(R-04). ADR-003은 "마이그레이션 함수 체인"을 약속했지만 구현되지 않았다.
3. **월드가 코드로 한 번에 만든 원형 맵 하나다.** 지역 구분, 장면 전환, 경로찾기(navmesh)가 없다(R-06).
4. **창작 활동 결과가 저장되지 않는다.** 그림·음악·플립북은 끝나면 보상만 주고 사라진다(R-07).

그 밖에 1.1.0에서 단축키를 없앴는데 "E 키를 누르세요" 안내가 4곳에 남은 결함을 찾았다(R-09). 다음 Phase에서 손볼 수 있도록 기록만 했다.

## 2. 저장소 상태

| 항목 | 값 |
|---|---|
| 브랜치 | `main`, `origin/main`과 같음 (`git status` 변경 없음) |
| 작업 폴더 | `/mnt/project-files/mind-quest/` — Git 작업본과 파일 차이 없음(`.godot`, `build` 제외 비교) |
| 최근 커밋 | `c37324f` 1.1.0 · `93d2ed6` 릴리스 준비 · `5542560` 품질 개선 · `3c76d34` 1.0.0 |
| 버전 | `project.godot` 1.1.0, export preset 1.1.0.0 |
| 규모 | GDScript 약 70개 파일, 콘텐츠 JSON 13개, 테스트 10개 파일(51개 테스트) |

## 3. 엔진·런타임

| 항목 | 현재 | 확장 시 의미 |
|---|---|---|
| 엔진 | Godot 4.8-stable, GDScript (ADR-001) | 유지. 확장 범위에 엔진 교체 사유 없음 |
| 렌더러 | Compatibility(OpenGL 3.3), 직교 아이소메트릭 카메라 (ADR-002) | 유지. 새 지역도 같은 예산 안에서 설계 |
| 조명 | 실시간 그림자 끔, 원판 그림자 (ADR-006) | 유지 |
| 3D 형상 | 모두 코드 생성(`MeshKit`, `AvatarBuilder`, `FacilitySite`), MultiMesh·메시 굽기 | 새 건물·펫·지역 소품도 같은 방식이면 외부 에셋 라이선스 문제 없음(OD-13) |
| 소리 | `tools/gen_audio.py`가 만든 WAV 13개 | 확장 효과음도 같은 생성기로 |
| 글꼴 | 나눔고딕 보통·굵게, 주아 (OFL) | 유지 |
| 해상도 | 1280×720 기준, 최소 1024×600, `canvas_items` 늘이기 | 새 HUD 버튼도 이 범위에서 검증 |

## 4. 코드 구조

### 4.1 계층

```
Presentation  scenes/main.tscn, scripts/ui/* (screens, panels, minigames, activities), scripts/world/*
Application   Autoload 10개: EventBus, Settings, Content, Game, Progression, Learning,
              Missions, Achievements, Audio, Tts
Domain        scripts/domain/* (RefCounted 순수 함수): AdaptiveRules, AnswerChecker, DailyMissions,
              Josa, LevelCurve, MathGenerator, NicknamePolicy, QuestionPicker, RewardRules,
              StarRules, SaveSchema
Infra         SaveRepository(인터페이스) + JsonFileRepository, JsonUtil (폴더는 domain/에 있음, B-13)
```

### 4.2 잘 되어 있는 점 (확장에서 그대로 쓸 것)

- **Domain 순수 규칙**: 별·단계·등급·보상·적응형 규칙이 노드 없이 테스트된다(`test_rules.gd` 12개).
- **데이터 주도 콘텐츠**: 시설·주제·문항·도감·아이템·업적·미션·NPC·미니게임이 모두 JSON. 문항은 `tools/authoring/q_*.py`에서 생성하고 `validate_content.py`가 검사한다.
- **미니게임 플러그인 구조**: `MinigameBase`를 상속한 스크립트를 `minigames.json`에 등록하면 시설 패널에 붙는다. `auto_play_for_test()`로 자동 검증된다.
- **저장 안전성**: 임시 파일 → 다시 읽어 검증 → `.bak` 교체 → 이름 바꾸기, 손상 시 백업 복구와 `.corrupt.json` 격리.
- **아동 안전 원칙**: 네트워크 코드 없음, 자유 채팅·광고·확률형·현금 결제 없음, 오답 벌점 없음(ADR-005).
- **EventBus**: UI와 월드가 서로를 직접 부르지 않는다.

### 4.3 구조상 약점

| ID | 위치 | 내용 | 심각도 |
|---|---|---|---|
| R-05 | `progression.gd`, `learning.gd`, `missions.gd`, `achievements.gd`(20곳), `facility_panel.gd`(3곳) | 서비스와 UI 한 곳이 `Game.data["profile"]["coins"]`처럼 저장 딕셔너리를 직접 읽고 쓴다. 스키마를 바꾸면 수정 지점이 퍼진다 | 중간 |
| R-03 | `content.gd` `FACILITY_FILES`, `validate_content.py` `FAC`, `test_content.gd` | 시설 6개 id가 세 곳에 하드코딩. 새 시설·지역을 데이터만으로 추가할 수 없다 | 중간 |
| R-06 | `town_world.gd`, `player_controller.gd` | 마을 전체를 `_ready()`에서 한 번에 생성, 이동 범위는 반지름 38m로 잘라 냄, 클릭 이동은 직선이고 막히면 멈춤(경로찾기 없음) | 중간 |
| R-12 | `town_world.gd` `PLOT_COUNT := 8`, `decor` 키 `"0"`~`"7"` | 장식 자리 8개 고정. 꾸미기 확장 시 자리 체계를 바꿔야 함 | 낮음 |
| — | `EventBus` | 시그널 30개가 한 곳에. 확장으로 두세 배가 되면 추적이 어려움 | 낮음 |

## 5. 데이터 구조

### 5.1 정적 콘텐츠 (`res://content/`)

| 파일 | 수량 | 핵심 필드 | 참조 방식 |
|---|---|---|---|
| facilities.json | 시설 6, 주제 79 | id, name, color, pos[x,z], teacher, topics[{id, band, name, generator, goal}] | id |
| questions/*.json | 1,304 (주제당 20, 수학은 생성기 14주제 + 은행 24) | id(`주제_순번`), topic, difficulty, type, prompt, choices/answer, hints, explanation, basis | id — **순번이 위치 기반이라 삭제·재정렬 금지**(R-08) |
| codex.json | 79 | id, topic, facility, title, body | id, 주제와 1:1 |
| items.json | 30 (장식 10, 모자 7, 옷 6, 펫 4, 머리 3) | id, kind, name, price, params, level | id |
| achievements.json | 26 | id, kind(stat/level/codex/items/facility_stage/stage_sum/minigame_kinds/stars3), goal, coins | id |
| missions.json | main 10, daily_pool 7 | main: id, check{type...}, exp, coins, target / daily: stat, goal | **main은 배열 위치로 진행**(R-01) |
| npcs.json | 10 | id, role, kind, pos, wander, lines{"1","2","3"} | id |
| minigames.json | 14 (minigame 11, creation 3) | id, facility, kind, script, bands | id |

### 5.2 저장 문서 (`user://saves/slot_N.json`, 스키마 v1)

실제 코드(`SaveSchema.default_save`) 기준 최상위 키 13개:

`schema_version, profile, avatar, topics, answer_log, inventory, achievements, codex, missions, decor, minigames, stats, facility_stage`

- `answer_log`는 최근 500건만 유지(`ANSWER_LOG_MAX`). 문항 무작위 출제(1.1.0)가 이 기록을 읽는다.
- `facility_stage`는 한 번 오르면 내려가지 않는다.
- 설정은 `user://settings.cfg`로 슬롯과 분리.
- 1.0.0과 1.1.0은 같은 스키마 v1을 쓴다. 지금 배포된 세이브는 모두 v1이다.

### 5.3 진행 규칙 (GDD §4, `StarRules`)

- 주제 별: 정답 5 → ★1, 12(+보통 이상 4) → ★2, 20(+어려움 5) → ★3
- 시설 단계: 현재 학년군 주제 별 합 2/6/10 → 단계 1/2/3
- 마을 등급: 시설 단계 합 0/3/7/12/18 → 5등급("지식의 도시"는 18 = 6시설 × 3)
- EXP: 레벨 최대 50, 다음 레벨까지 100 + 50×(레벨−1)
- 코인: 정답 5(힌트 3), 세션 보너스 10(만점 20), 레벨업 20+5×레벨, 미니게임 4~20, 창작 10, 업적 10~

## 6. 저장 시스템 분석

| 항목 | 현재 동작 | 확장 관점 |
|---|---|---|
| 쓰기 | 문서 전체를 JSON으로 직렬화해 원자적으로 교체 | 문서가 커지면 매 저장 비용이 늘어난다. 창작물처럼 큰 데이터는 분리해야 한다 |
| 읽기 검증 | 필수 키 10개 존재·타입, profile 필수 필드, coins ≥ 0, band 1~3 | v2에서 새 키 검증 추가 필요 |
| 마이그레이션 | `migrate()`: 빠진 최상위 키를 기본값으로 채우고 profile/avatar/stats/missions 하위 키만 보충, `schema_version = 1`로 덮어씀 | 버전별 변환 체인 없음. **상위 버전 파일을 열면 버전을 1로 낮춰 다시 저장**(R-04) |
| 백업 | 직전 정상본 1개(`.bak`) | 마이그레이션 직전 원본 보관 장치 없음 |
| 테스트 | 왕복·손상 복구·검증·삭제 4개 | **예전 버전 세이브 샘플 파일로 하는 테스트 없음**(R-11) |

## 7. 콘텐츠 파이프라인

- 원본: `tools/authoring/q_<시설>.py` + `qlib.py` → `content/questions/<시설>.json`
- 정적: `tools/authoring/build_static_content.py` → facilities·codex·items 등
- 검증: `tools/validate_content.py` (주제당 20문항, 난이도별 6문항 이상, 힌트·해설 필수, 보기 중복 등) — 이번 실행 PASS, 경고 0
- 수학은 `MathGenerator`(579줄)가 정답을 코드로 계산
- 교사 검수(Q-01)는 아직 안 됐다. 1.1.0에서 작성자·별도 검토자 두 번 사실 검토만 했다(R-14)

## 8. 기존 문서·ADR·미완성 기능

### 8.1 문서와 구현의 차이 (R-10)

| 문서 | 차이 |
|---|---|
| docs/04_ERD.md | `facility_stage` 키가 스키마 요약에 없다. `missions.daily` 값을 `{count, claimed}`로 적었지만 실제는 `{base, claimed}`(시작 시점 통계 스냅숏) |
| ADR-002 | "Q/E로 90°씩 회전"이라고 적혀 있으나 1.1.0에서 키를 없애고 화면 버튼으로 바꿨다 |
| ADR-003 | "마이그레이션 함수 체인으로 상위 버전 변환"이라고 했지만 구현은 단일 `migrate()` |
| docs/03_ARCHITECTURE §5 | "새 시설: facilities.json에 항목 추가 + 문항 파일"이라고 했지만 실제로는 하드코딩 3곳도 고쳐야 한다(R-03) |

### 8.2 1.1.0 결함 (R-09)

단축키를 없앤 뒤에도 E 키 안내가 남아 있다. 아이가 없는 키를 찾게 된다.

| 파일 | 줄 | 문구 |
|---|---|---|
| content/npcs.json | 17 | "건물 앞에서 E 키를 누르거나 건물을 클릭하면 들어갈 수 있어." (미미, 1~2학년) |
| scripts/main.gd | 156 | "…미미에게 다가가 E 키를 눌러 보세요." (튜토리얼 알림) |
| scripts/ui/panels/bag_panel.gd | 116 | "장식은 광장 둘레의 둥근 자리로 가서 E 키를 눌러 놓아요." |
| scripts/ui/panels/dialogue_panel.gd | 10 | "…E 키를 누르거나 화면 아래 버튼을 누르면…" (튜토리얼 대사) |

`test_05b_no_shortcuts_and_camera_buttons`는 키 입력이 동작하지 않는지만 보고 문구는 보지 않아 놓쳤다. 고치는 시점은 OD-12에서 정한다.

### 8.3 백로그에 남은 일 (MVP_FEATURE_BACKLOG.md)

B-01 Windows 실기 점검(P1), B-02 교사 검수(P1), B-03 국악 주제(P1), B-04 코딩 미니게임(P2), B-05 시각 지문(P2), B-06 단어 입력 문항(P2), B-08 보호자 내보내기(P2), B-09 휴대용 모드(P3), B-10 다국어(P3), B-12 코드 서명(P3), B-13 infra 폴더 이동(P3). B-07(문항 확대)은 1.1.0에서 해결.

### 8.4 열린 질문 (OPEN_QUESTIONS.md)

미검증으로 남은 것: Q-01 교사 검수, Q-02 Windows 실행, Q-03 실제 GPU 색, Q-04 TTS 실제 발화, Q-06 학교 PC 저장 유지. 결정 대기: Q-05 코드 서명, Q-07 보호자 내보내기.

## 9. 테스트·품질 현황 (이번 재실행)

| 검사 | 결과 |
|---|---|
| `python3 tools/validate_content.py` | PASS · 경고 0 · 시설 6, 주제 79, 문항 1,304, 도감 79, 아이템 30, 미니게임/활동 14 |
| `bash tools/run_tests.sh` | 51 테스트 · 2,842 검사 · 실패 0 (검사 수는 생성 문항 무작위 추출로 실행마다 조금 다름, Q-11) |
| 성능(1.1.0 TEST_REPORT 기록값, 이번에 다시 재지 않음) | 드로우콜 153/150/177/244(상점), 노드 최대 551, 정적 메모리 92.3MB. 목표 300/1,500/300MB |

확장 관점에서 성능 여유는 드로우콜 약 56(상점 창 기준)이다. 새 HUD·패널·지역 소품을 넣으면 이 여유부터 줄어든다(R-15).

## 10. 위험 목록 (전체)

| ID | 위험 | 심각도 | 대응 문서 |
|---|---|---|---|
| R-01 | 메인 미션 진행이 배열 위치(`main_index`). 미션을 끼워 넣거나 순서를 바꾸면 기존 세이브의 진행이 엉킨다 | 높음 | ADR-008, 04_SAVE_MIGRATION |
| R-02 | 마을 등급 기준(18)과 `all_stage` 미션이 시설 6개 전제. 시설을 늘리면 등급이 튀거나 미션이 어려워진다 | 높음 | ADR-008 |
| R-03 | 시설 id 하드코딩 3곳 | 중간 | ADR-009 |
| R-04 | 마이그레이션 체인 없음, 상위 버전 파일을 1.1.0이 열면 버전을 낮춰 저장 | 높음 | ADR-007 |
| R-05 | 서비스가 저장 딕셔너리를 직접 수정 | 중간 | ADR-015 |
| R-06 | 단일 원형 맵, 코드 일괄 생성, 경로찾기 없음 | 중간 | ADR-011 |
| R-07 | 창작물 저장 안 됨 | 중간 | ADR-012 |
| R-08 | 문항 id가 주제 안 순번 | 중간 | 기존 작성 규칙 유지 + 검증기 보강 |
| R-09 | 1.1.0 E 키 안내 문구 4곳 | 중간 | OD-12, 05_ROADMAP E1 |
| R-10 | 문서-구현 불일치 4건 | 낮음 | 05_ROADMAP E1 |
| R-11 | 예전 버전 세이브 샘플 테스트 없음 | 중간 | 06_TEST_STRATEGY |
| R-12 | 장식 자리 8개 고정 | 낮음 | 01_EXPANSION_GDD Creative Studio |
| R-13 | 업적 `items`가 인벤토리 종류 수를 센다. 새 아이템 종류가 늘면 쉽게 달성 | 낮음 | 03_FEATURE_MAPPING |
| R-14 | 교사 검수 전 콘텐츠 대량 확장 | 높음(교육) | OD-09 |
| R-15 | 드로우콜 여유 약 56 | 중간 | 02_SYSTEM_ARCHITECTURE §8 |
| R-16 | Windows 실기 미검증 상태에서 기능 누적 | 중간 | OD-11 |
| R-17 | 시설 별 합계가 현재 학년군 주제만 센다. 학년군을 바꾸면 같은 시설의 별 합계가 달라 보인다(단계는 안 내려감) | 낮음 | 03_FEATURE_MAPPING |
