# ADR-010: 퀘스트·조건 엔진 — 선언형 데이터와 제한된 어휘

- 상태: **채택** (2026-12-17, Joon이 Phase 0 기본안을 승인. 제안은 확장판 Phase 0)

## 배경

Quest World(시설·주민·스토리 퀘스트), 주민 부탁, 통합 프로젝트, 시설 발전, 지역 해금은 모두 "어떤 조건을 채우면 어떤 일이 생긴다"는 같은 모양이다. 지금은 메인 미션 판정(`Missions.is_main_done`)이 `match` 분기 5개로 하드코딩돼 있다.

## 검토한 대안

| 대안 | 장점 | 단점 |
|---|---|---|
| A. 기능마다 판정 코드 작성 | 직관적 | 같은 판정이 기능마다 중복, 테스트 분산 |
| B. 콘텐츠에 GDScript 조각(표현식) 허용 | 표현력 최대 | 콘텐츠가 코드를 실행 → 검증·안전성 저하, 아이 대상 제품에 부적합 |
| C. **선언형 조건·행동, 정해진 어휘(화이트리스트)** | 검증기로 전수 검사 가능, 순수 함수로 단위 테스트, 모든 기능이 재사용 | 새 종류 조건이 필요하면 엔진 코드에 어휘 추가 필요 |
| D. 외부 대화·퀘스트 플러그인(Dialogic 등) | 기능 많음 | 서드파티 의존, 저장 형식 종속, 라이선스·업데이트 위험 |

## 결정

C를 채택한다.

1. 조건 어휘(초안): `talk, study, stars, minigame, creation, visit, has_item, flag, facility_stage, td_level, project_done`, 그리고 조합 `all`, `any`.
2. 행동 어휘(초안): `set_flag, give_coins, give_exp, give_item, unlock_codex, unlock_region, unlock_building, add_td, add_heart, start_quest, show_dialogue`.
3. `ConditionEval`과 `QuestRules`는 Domain(순수 함수). 게임 상태는 읽기 전용 `QuestContext`로만 본다.
4. 평가는 관련 EventBus 시그널이 왔을 때만 한다(매 프레임 아님).
5. 진행 저장은 `quests.active.<quest_id> = {step: "<step_id>", counters: {...}}`, 완료는 `quests.done.<quest_id> = <시각>`.
6. 검증기가 모든 조건·행동의 type과 참조 id를 확인한다. 보상에 확률 필드가 있으면 오류(CP-03).

## 결과

- 메인 미션 판정도 E3에서 같은 엔진으로 옮길 수 있다(1장).
- 어휘에 없는 기획 요청이 오면 엔진 변경(테스트 포함)이 필요하다. 이것이 의도된 안전장치다.
