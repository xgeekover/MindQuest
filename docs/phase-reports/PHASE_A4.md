# 모험 모드 A4 보고서 — 모험 지도·저장·보상

- 날짜: 2026-12-18
- 승인 근거: Joon "기본안대로 A4 시작"(2026-12-18 13:49Z). 함께 정해진 것: OD-A03 A(시설 하나를 1단계 복구하면 모험 문이 열림), OD-A10 A(스테이지 첫 클리어 코인 10, 다시 하면 0).
- 판정: **조건부 완료**. 로드맵 A4 완료 기준(04 §4) 4개는 모두 자동 테스트로 통과했다. 손맛·실제 터치·Windows 실행은 이 환경에서 확인할 수 없어 **미검증**으로 남긴다(§7).
- Git: 커밋·푸시 안 함. 작업 폴더에만 있다. 버전 표기는 아직 2.0.0이다.
- 범위: 첫 세계 "셈셈 들판"의 스테이지 1개(`w1_s1` 들판 입구)와 보스 1개(`w1_boss` 뭉게셈 언덕), 마을의 모험 문, 모험 지도, 저장, 보상(코인·경험치·도감 카드 2장·업적 2개·미미 퀘스트 1개·구름 장화). 나머지 스테이지·세계 W2·W3·보스 장식은 A5다.
- 공개 여부: 모험은 아직 **디버그 실행에서만** 보인다(`Adventure.PUBLIC = false`). 배포판에는 모험 문·지도·스테이지가 없다(§6 스모크로 확인). A6에서 이 한 줄을 켜면 공개된다.

## 1. 한 일 (04_ROADMAP T-A4-01 ~ 06)

| 작업 | 결과 | 근거 |
|---|---|---|
| T-A4-01 모험 콘텐츠 팩 | `content/packs/adventure/`에 세계·스테이지·흐림이·도감·업적·아이템·퀘스트 7종. 스테이지는 글자 격자(도감 카드 자리 `C` 새로 추가), 주제는 학년군별 목록. ContentRegistry에 `adv_worlds·adv_stages·adv_enemies` 접근자, 검증기 규칙 ADV-01~09(셀프테스트 13건) | validate_content PASS·경고 0, test_stage_topics_by_band |
| T-A4-02 저장 | `AdventureSlice`, `v2_new_keys()`에 `adventure` 기본값. 고정 세이브 3개 새로 만듦(2.0.0이 저장한 v2_200_mid, 모험 중간 v2_adventure_partial, 그것을 2.0.0이 읽고 다시 쓴 v2_adventure_partial_after_200) | test_fixture_* 3개, test_09_save_roundtrip |
| T-A4-03 `Adventure` 서비스 | 문 열림 검사, 스테이지 잠금 이유, 판 끝 처리(별·빛 조각 최고 기록·클리어 횟수 합치기), 보스 보상, 도움 모드 저장. EventBus 신호 4개 중 `adventure_world_opened` 추가(나머지 3개는 A2·A3에 있음). ConditionEval `adv_stage`·`adv_boss` | test_condition_adv_stage_and_boss, test_slice_* |
| T-A4-04 모험 지도·모험 문 | 마을에 모험 문을 세움. 닫혀 있으면 이유를 말해 주고, 열리면 들어가 지도로 간다. 지도에는 스테이지 자리 2개(잠김·열림·클리어 표시)와 도움 모드 단추, 마을로 돌아가기. 돌아오면 문 앞에 선다 | test_01·02·03·08, 화면 01~03·09·13·15 |
| T-A4-05 보상 | 첫 클리어 경험치 30·코인 10, 다시 경험치 10·코인 0. 보스 처음 60·20, 다시 10·0(OD-A10 A). 도감 카드 2장(스테이지 높은 바위 위 카드·보스), 업적 "첫 반짝이"·"들판 보스와 친구", 미미 퀘스트 "등불 길", 보스를 이기면 구름 장화(2단 점프) | test_reward_table_od_a10, test_04·05·06·07 |
| T-A4-06 경제 시뮬레이션 | economy_sim.py에 모험 표 추가, E2_ECONOMY.md §5 갱신. 모험으로 30일 코인 +36~46%, 한 번만 받는 코인 70 | test_adventure_rewards_match(시뮬 표 = 코드 상수) |

새 코드: `scripts/state/adventure_slice.gd`, `scripts/domain/adventure/adventure_rewards.gd`, `scripts/world/adventure/adventure_map_region.gd`, `content/packs/adventure/`(8파일), 도구 `tools/golden/gen_adv_fixtures.gd`·`gen_adv_impl.gd`·`tools/adventure/capture_a4`·`capture_a4_runner`, 테스트 `tests/unit/test_adventure_a4_rules.gd`(11개)·`tests/integration/test_adventure_a4.gd`(9개).
바꾼 코드: `adventure.gd`, `event_bus.gd`, `game_state.gd`, `save_migrations.gd`, `condition_eval.gd`, `stage_grid.gd`, `stage_region.gd`, `stage_props.gd`, `boss_region.gd`, `stage_result_panel.gd`, `boss_win_panel.gd`, `reachability.gd`(2단 점프), `quests.gd`·`quest_text.gd`, `town_world.gd`·`town_region.gd`(모험 문), `main.gd`, `codex_panel.gd`(모험 기록 탭), `achievements.gd`·`achievements_panel.gd`, `avatar_builder.gd`(장화 모양), `validate_content.py`·`validator_selftest.py`, `economy_sim.py`, `test_regions.gd`·`test_economy.gd`(기대값 추가). 기존 동작은 그대로다(전체 테스트로 확인).

## 2. 완료 기준 확인 (04 §4)

| 기준 | 결과 |
|---|---|
| 1.x·2.0.0 고정 세이브가 그대로 열리고 `adventure` 기본값이 채워짐 | **통과.** 1.x 고정 세이브 5개(v1_fresh·v1_mid·v1_complete·v1_band_changed·v1_from_100)를 이전 규칙으로 올렸을 때, 실제 2.0.0(6ce6ed0)이 저장한 v2_200_mid를 열었을 때 모두 `adventure` 기본값이 생기고 다른 값은 그대로(test_fixture_v1_saves_get_adventure, test_fixture_200_save_gets_adventure) |
| 2.1 세이브를 2.0.0 규칙으로 읽고 다시 써도 `adventure` 유지 | **통과.** 2.0.0 코드(6ce6ed0을 따로 풀어서 실행)가 모험 중간 세이브를 읽고 코인 5개를 더해 저장한 파일을 고정 세이브로 남겼다. 그 파일에 모험 기록이 그대로 있고, 지금 코드로 다시 열어도 같다(test_fixture_partial_survives_200) |
| 보상 고정값 테스트 | **통과.** 처음·다시 코인과 경험치, 보스 게이지 칸 수가 표와 같고, 다시 하면 코인 0(test_reward_table_od_a10, test_boss_gauge_data_matches_rules, test_adventure_rewards_match) |
| W1-1을 마을에서 들어가 끝내고 저장·다시 불러오기 | **통과.** 새 프로필 → 문 닫힘 → 수학 시설 1단계 → 문 열림 → 지도 → 들판 입구 클리어 → 결과 창 → 지도 → 보스 → 마을 → 저장 → 다시 불러오기에서 별·최고 기록·클리어 횟수·도감·보스·장화가 그대로(test_adventure_a4 01~09) |
| CP-11 오답으로 잃는 것 없음, 개인정보 추가 없음 | **통과.** 저장에 더한 것은 세계·스테이지 기록·보스·도움 모드 설정뿐 |
| 기존 테스트 실패 0 | **통과.** 전체 302개 6,393검사 실패 0(A3 끝 281개), 콘텐츠 검증 PASS·경고 0 |

## 3. 만들면서 고친 것

- **학년군별 주제 목록에서 스테이지 시작이 멈춤.** 콘텐츠 스테이지의 주제를 학년군별 사전으로 바꾸자 예전 코드가 목록만 기대해 오류가 났다. `Adventure.topics_for()`로 한곳에서 고름.
- **모험 지도에서 목록 창이 오른쪽 위 알림을 가림, 땅 가장자리와 하늘 띠가 보임.** 목록 창을 왼쪽으로 옮기고 땅을 넓히고 카메라를 옮김(화면 03·09·13).
- **도감 카드 알림이 두 번 뜸.** 모험 쪽 알림을 지우고 기존 "새 도감 카드" 알림 하나만 남김.
- **보스 방에 스테이지 표시("빛 조각 0/0 흐림이 0/0")가 게이지와 겹침.** 보스 방에서는 스테이지 표시를 숨김(화면 10).
- **구름 장화 설명이 어색함.** "모험 스테이지에서 뛰어오른 뒤 한 번 더 뛸 수 있어 높은 곳에 닿아요."로 고침.
- 캡처 도구가 결과 창의 단추 대신 안쪽 함수를 바로 불러 창이 남아 보였다. 실제 단추 경로로 바꾸고, 테스트도 "단추를 누르면 창이 닫힌다"를 확인하도록 고침(게임 자체 문제는 아니었음).

## 4. 화면 (`docs/adventure/screens/a4/`, 1280×720)

01 닫힌 모험 문, 02 열린 모험 문(수학 시설 1단계 뒤), 03 처음 지도, 04 들판 입구 시작, 05 흐림이 만남, 06 장화 없이 높은 바위 앞, 07 첫 클리어 결과(코인 10), 08 다시 클리어 결과(코인 0), 09 클리어 뒤 지도, 10 보스 시작, 11 보스 이김·보상, 12 장화로 도감 카드 줍기, 13 보스까지 끝난 지도, 14 도감 "모험 기록" 탭, 15 문 앞으로 돌아온 마을.
캡처: `xvfb-run -a -s "-screen 0 1280x720x24" godot --rendering-driver opengl3 --path . -s res://tools/adventure/capture_a4.gd -- docs/adventure/screens/a4`

## 5. 성능·메모리 (Xvfb, llvmpipe, `screens/a4/perf.txt`)

| 장면 | 드로우콜 | 노드 | 정적 메모리 | 짓는 시간 |
|---|---|---|---|---|
| 마을(처음) | 187 | 559 | 101.9MB | - |
| 모험 지도 | 28 | 585 | 103.5MB | 11.5ms |
| 들판 입구 시작 / 흐림이 만남 | 37 / 39 | 678 / 700 | 106.2MB | 8.4ms |
| 뭉게셈 언덕(보스) | 55 | 638 | 112.1MB | 7.0ms |
| 마을(왕복 5번 뒤) | 193 | 556 | 111.8MB | 5.6ms |

- 지도 → 스테이지 → 보스 → 마을 왕복을 5번 했을 때 마을 메모리가 111.83MB로 5번 모두 같았다. 처음 한 번 문제 카드·글꼴·스테이지 그림을 읽는 데 약 10MB가 든다(A3의 101 → 109MB와 같은 모양). 떠도는 노드 0, 마을 노드 559 → 556.
- 예산(02 §7): 스테이지 ≤150, 보스 ≤180, 노드 ≤800 모두 안쪽. 마을 193은 알림이 떠 있던 때로, 기존 마을 범위(183~193)다.

## 6. 빌드와 스모크 (`../build/a4/`, A1~A3·2.0.0 빌드는 그대로 둠)

| 파일 | 용도 | 확인 |
|---|---|---|
| `linux/MindQuest.x86_64` (86,283,792B, sha256 359d53cf…e7db) | 배포판 확인용 | `SMOKE PASS`, 지역 `town, home, forest, seashore`, debug=false → **모험 없음** |
| `linux-debug/MindQuest.x86_64` (87,299,600B, 66100b10…9bab) | 디버그 | `SMOKE PASS`, 지역에 `adv_map`·`w1_s1`·`w1_boss`(+ 시험 방 3개), 팩에 adventure |
| `windows-debug/MindQuest.exe` (109,025,552B, 74f793e5…512a) | 손맛 확인용(배포하지 않음) | 내보내기만 함, 실행 못 함 |

빌드 뒤 바뀐 것은 테스트 파일 하나(test_adventure_a4_rules에 1.x 세이브 검사 추가)뿐이라 빌드는 다시 하지 않았다.

## 7. 미검증

- **손맛**: 들판 입구 길이와 난이도, 2단 점프(구름 장화)의 느낌, 지도에서 문까지 걷는 거리. Windows 디버그 exe로 확인할 수 있다. 수학 시설을 1단계 복구하면 마을의 모험 문이 열린다.
- **실제 터치**: 지도 단추·결과 창 단추는 가짜 입력으로만 시험했다.
- **Windows 실행**: exe를 내보내기만 했다(OD-11).
- **교사 검수**: 새 문항은 없다(이미 검수한 문항 은행을 씀). 새로 쓴 글(도감 설명·업적 이름·미미 퀘스트·장화 설명)은 A5에서 다른 새 글과 함께 AI 교사 2인 검수로 볼 계획이다.

## 8. A4에서 정한 것 (기본안, 바꿀 수 있음)

1. **저장 모양이 설계(02 §6)와 조금 다르다.** `tools` 목록 대신 구름 장화는 가방(인벤토리)에 들어간다. 보스 기록용 `bosses` 목록을 더했다. 스테이지의 도감 카드는 목록이 아니라 주웠는지 여부 하나(스테이지마다 카드 1장). `assist` 기본값은 null(학년군 기본을 따름). `adventure`는 저장 검사의 필수 키에 넣지 않았다(없어도 열리고 기본값이 채워짐).
2. 모험은 `Adventure.PUBLIC` 한 줄로 켠다. 지금은 꺼져 있어 디버그 실행에서만 보인다.
3. 다시 깨면 코인 0이지만 경험치 10은 준다(OD-A10 A의 "반복 사냥 방지"는 코인에만 적용).
4. 도감 카드 2장이 생겨서 기존 업적 "도감 10장·30장"이 조금 쉬워진다(모험 카드도 센다).
5. 보스를 이긴 뒤 마을 장식은 A5로 미뤘다(보스가 3종이 될 때 함께).
6. 지도 카메라를 왼쪽으로 옮겨서, A5에서 스테이지 자리를 4개 넘게 놓으면 오른쪽 끝이 화면 밖으로 나간다. A5에서 지도 배치를 다시 본다. 알림이 잠깐 보스 언덕 그림을 가릴 때가 있다.
7. 찾아낸 것(게임에는 영향 없음): `main.gd`가 EventBus에 연결하는 람다 6개가 main이 사라져도 연결된 채 남는다. 게임에는 main이 하나뿐이라 문제가 없지만, 테스트에서 main을 여러 번 만들면 알림이 겹쳐 셀 수 있다. 테스트를 이 영향에 흔들리지 않게 고쳤고, 코드는 범위 밖이라 그대로 두었다.

## 9. 다음 (A5 세 세계 콘텐츠)

선행: A4 승인, OD-A07·OD-A08 결정.
- OD-A07 그림체: 기본안 **A** 지금 마을처럼 단순 도형 3D.
- OD-A08 첫 범위: 기본안 **A** 세 세계(수학·디지털·과학) 12스테이지. B를 고르면 W1만 먼저 채우고 반응을 본다.
