# 확장판 E1 보고서 — 토대(세이브 v2·구조 정리)

- 날짜: 2026-12-17
- 승인 근거: Joon "기본안대로 E1 시작"(2026-12-17 13:59 KST). OD-02 2.0.0, OD-03 안내만, OD-12 1.1.1 패치 먼저, OD-15 슬롯 3개.
- 판정: **조건부 완료**. 자동 검사·리눅스 실행·되돌림 확인은 통과. Windows 실기 확인(OD-11)과 경로찾기 방식 결정(OD-05)이 남았다.
- Git: 커밋·푸시 안 함. 작업 폴더 `/mnt/project-files/mind-quest/`에만 있다.

## 1. 한 일 (05_ROADMAP T-E1-01 ~ 18)

| 작업 | 결과 | 근거 |
|---|---|---|
| T-E1-14 1.1.1 패치 | E 키·Q·R 키 안내 5곳 수정, 자동 검사 추가. 패키지·패치 파일 준비, **배포 안 함** | `mind-quest-release/1.1.1/`, `mind-quest-patches/1.1.1.patch`, TEST_REPORT §8 |
| T-E1-01 기준 세이브 | 1.0.0·1.1.0 코드로 실제 생성한 v1 세이브 6종(손상본 포함) + 변환기로 만든 v2·v3 문서 2종, 모두 8종 | `tests/fixtures/saves/`, `tools/golden/` |
| T-E1-02~03 세이브 v2 | `SaveMigrations` 체인(순수 함수), `slot_N.v2.json` 별도 파일, v1 원본은 읽기만, 상위 버전은 읽기 전용 | test_save_migration(12개 196검사) |
| T-E1-04~05 상태 슬라이스 | `GameState` + 슬라이스, 서비스·UI의 `Game.data` 직접 접근 제거(`game.gd` 안 별칭만 남음) | test_static_guards |
| T-E1-06 미션 id | `main_index` → `main_done`. 기준 세이브 5종에서 1.1.0과 판정 같음 | test_save_migration::test_mission_judgement_matches_110 |
| T-E1-07 core 시설 | 6개 시설 `core: true`, 등급 계산은 core만 | test_content |
| T-E1-08~09 콘텐츠 팩 | `content/manifest.json`, `ContentRegistry`(id 충돌 오류), 검사기가 manifest를 읽음. 확률·URL·스트릭·문항 id 삭제 검사 | test_content_registry, validator_selftest |
| T-E1-10 퀘스트 엔진 골격 | `ConditionEval`(어휘 13종, 판정 7종), `QuestRules`(행동 11종, 데이터로만 돌려줌) | test_quest_rules(8개 104검사) |
| T-E1-11 지역 전환 | `RegionHost` + `TownRegion` + 시험용 빈 지역(디버그 빌드만) + 출입구 + 페이드 | test_regions(5개 42검사), 아래 §3 |
| T-E1-12 경로찾기 비교 | 보고서 작성. 권장 B(AStarGrid2D) | `docs/expansion/spikes/E1_PATHFINDING_SPIKE.md` |
| T-E1-13 드로우콜 | 상점 창 245 → 199 (창이 열리면 HUD 숨김, 글자 z 묶기) | 아래 §3 |
| T-E1-15 문서 불일치 | ERD(daily `base`, `facility_stage`, v2 스키마), ADR-002(Q/E → 화면 버튼), ADR-003(→ ADR-007), ARCHITECTURE §5 새 시설 절차 | docs |
| T-E1-16 정적 검사 | 네트워크 API·`Game.data`·Domain 금지 규칙 | test_static_guards(4개 8검사) |
| T-E1-17 업데이트 안내 | 버전 2.0.0, 안내 문구 3종(옮김·읽기 전용·예전 버전에서 더 플레이), 옮기기 실패 안내, 슬롯 카드 안내, 지우기 문구 | test_upgrade_notices(5개 31검사) |
| T-E1-18 빌드 | Windows·Linux 2.0.0 내보내기, 리눅스 실행 점검, 되돌림 확인, Windows 확인표 | `docs/expansion/UPGRADE_CHECKLIST_2.0.0.md` |

ADR-007~015는 "채택"으로 바꿨다.

## 2. 고친 기존 테스트와 이유

| 테스트 | 바꾼 점 | 이유 |
|---|---|---|
| test_save_flow | 손상본 경로를 `repo.corrupt_path_for(2)`로 물음 | v2 파일 이름이 `slot_N.v2.corrupt.json`으로 바뀜. 검사 의도(손상본 보존)는 같음 |
| test_ui_smoke test_05b | "카메라 버튼 꺼짐"에 더해 "HUD 숨김", "닫으면 다시 보임·켜짐" 확인 | 드로우콜 때문에 창이 열리면 HUD를 숨기도록 바꿈 |
| test_ui_smoke test_08 | 문항 출제 시드 고정 | 무작위 출제라 1.1.0에서도 6번 중 1번 꼴로 실패. 시드를 고정해 늘 같은 문항 |

`tools/run_tests.sh`가 실패해도 0으로 끝나던 문제를 고쳤다(이제 실패 시 1).

## 3. 측정

- 자동 테스트: 88개, 3,269검사, 실패 0 (1.1.1 기준 52개 2,848검사).
- 드로우콜(Xvfb, llvmpipe, 2회 같음): 타이틀 149, 마을 시작 151, 마을 전부 복구 178, **상점 창 199**(목표 200 이하, 여유 1). 상점의 장식 탭은 그림이 더 많아 캔버스 69~73으로 측정되어, 장식 탭을 연 상태는 200을 넘을 가능성이 크다(합계는 재지 않음).
- 지역 전환(페이드 0.25초 × 2 포함): 마을 → 시험 지역 454~476ms, 돌아오기 587~613ms. 지역 생성은 4ms 안팎. 목표 1초 이하 충족.
- 메모리(정적): 상점 창 93.9MB(목표 300MB 이하).

## 4. 1.1.0과 화면 비교

같은 캡처 스크립트로 1.1.0과 2.0.0의 화면 30장을 찍어 비교했다. 차이는 의도한 것뿐이었다.

- 첫 안내 문구(E 키 → 클릭, 1.1.1 수정).
- 창이 열린 동안 HUD가 숨음(상점·가방·미션 등).
- 문제 화면의 문항 내용(출제가 무작위라 매번 다름).

비교 그림: `docs/phase-reports/E1_screens/`.

## 5. 확인하지 못한 것

- **Windows 실기 실행**(OD-11, Q-02): 1.1.0도 2.0.0도 실제 Windows에서 실행해 보지 못했다. 확인표를 준비했다.
- 소리 읽어주기(TTS) 실제 발화: 이 환경에 음성 엔진 없음(Q-04, 1.x와 같음).
- 경로찾기 방식은 정하지 않았다. 다듬기·움직이는 장애물은 측정하지 않았다.
- 상점 장식 탭을 연 상태의 드로우콜 합계.

## 6. 설계와 다르게 한 점

- ADR-011 "한 번에 지역 하나만 트리에": 마을은 지우지 않고 숨김 + 멈춤으로 남긴다. 다른 지역만 들어갈 때 만들고 나올 때 지운다. ADR-011 구현 메모에 기록.
- 배포 빌드에는 시험용 빈 지역 스크립트 파일이 들어 있지만 등록되지 않는다(스모크 테스트에서 `regions=["town"]`).

## 7. Joon에게 물을 것

1. OD-05 경로찾기: B(AStarGrid2D + 경로 다듬기)를 권장. 결정해 주시면 E2 계획에 넣는다.
2. 1.1.1 배포와 GitHub 올리기: 준비만 되어 있다.
3. E2 착수 여부: Windows 실기 확인 없이 진행할지.
