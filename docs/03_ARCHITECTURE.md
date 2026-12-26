# MIND QUEST 아키텍처

## 1. 계층 구조

```
┌──────────────────────────── Presentation ────────────────────────────┐
│ scenes/main.tscn  · scripts/ui/*  (화면·패널·미니게임·활동, Control)      │
│ scripts/world/*   (3D 마을, 플레이어, 카메라, NPC, 시설)                  │
│ scripts/world/region_host.gd · regions/* (지역 전환, ADR-011)            │
└───────────────▲───────────────────────────────▲──────────────────────┘
                │ 시그널(EventBus) / 서비스 호출    │
┌───────────────┴──────────── Application (Autoload) ───────────────────┐
│ Game(GameState + 슬라이스) · Learning · Progression · Missions          │
│ Achievements · TownLife · Quests · Projects · Settings · Audio · Tts    │
│ EventBus                                                               │
└───────────────▲───────────────────────────────▲──────────────────────┘
                │ 순수 로직 호출                    │ 저장소 인터페이스
┌───────────────┴──── Domain (RefCounted, 엔진 비의존) ───┐ ┌──── Infrastructure ────┐
│ MathGenerator · AnswerChecker · AdaptiveRules            │ │ scripts/infra/         │
│ LevelCurve · RewardRules · StarRules · SaveSchema        │ │ SaveRepository         │
│ SaveMigrations · ConditionEval · QuestRules              │ │ └ JsonFileRepository   │
│ QuestionPicker · DailyMissions · NicknamePolicy          │ │ ContentRegistry(팩)    │
└──────────────────────────────────────────────────────────┘ └────────────────────────┘
          scripts/state/ (GameState와 슬라이스: 저장 문서 한 벌을 나눠 읽고 쓴다, ADR-015)
                                   ▲
            content/manifest.json → content/*.json (교육 콘텐츠·아이템·업적·미션·대사)
```

- **게임 로직**: Domain 클래스는 노드에 의존하지 않아 헤드리스 단위 테스트가 가능하다.
- **교육 콘텐츠**: `content/`의 JSON과 `MathGenerator`. 코드 수정 없이 문항 추가.
- **UI**: `scripts/ui/`는 서비스 API와 EventBus 시그널만 사용하고 저장 형식을 모른다.
- **저장**: `SaveRepository` 인터페이스 뒤에 숨긴다(ADR-003). 2.0.0부터 형식 변환은 `SaveMigrations` 체인(ADR-007)이고, 게임 코드는 저장 딕셔너리를 직접 고치지 않고 `GameState` 슬라이스 API를 쓴다(ADR-015). `Game.data`는 호환용 별칭으로만 남는다.

## 2. Autoload 서비스

| 이름 | 책임 |
|---|---|
| EventBus | 전역 시그널(정답, 보상, 레벨업, 시설 복구, 저장, 토스트) |
| Content | JSON 로딩·검증, 시설/주제/문항/아이템/업적 조회 |
| Settings | 음량·접근성·글자 크기 설정(user://settings.cfg) |
| Game | 현재 슬롯 프로필 상태 보유, 변경 API, 자동 저장 스케줄 |
| Learning | 학습 세션 생성(문항 선택·생성), 채점, 적응형 상태 갱신 |
| Progression | EXP/레벨/코인/별/시설 단계/마을 등급 계산·지급 |
| Missions | 메인·오늘의 미션 진행 카운트 |
| Achievements | 이벤트 기반 업적 판정 |
| TownLife | 마을 발전도·친밀도·주민 부탁·시설 발전(E2). 규칙은 Domain의 `TownDevRules`·`BondRules`·`RequestRules`, 콘텐츠는 `content/packs/town_life/` |
| Quests | 퀘스트 받기·진행·완료·보상 행동(E3). EventBus 사건(대화·공부·놀이·만들기·방문)과 상태 변화(별·복구·TD·물건·하트)가 올 때만 판정한다. 규칙은 Domain의 `QuestRules`·`ConditionEval`·`QuestText`(목표 문장), 저장은 `QuestSlice`, 콘텐츠는 `content/packs/quest_world/`. 보상은 다른 서비스의 공개 함수로만 반영한다. 1장은 Missions에 두고 깃발로만 잇는다 |
| Projects | 통합 프로젝트 시작·단계 진행·만들기 결과·발표·완성 보상·자기 평가 기록(E4). 진행 판정은 퀘스트와 같은 `QuestRules`·`ConditionEval`을 쓰고, Quests가 받은 사건을 `EventBus.progress_event`로 넘겨받는다. 단계 이름·자기 평가 범위·콘텐츠 검사는 Domain `ProjectRules`, 저장은 `ProjectSlice`, 콘텐츠는 `content/packs/projects/`(매니페스트 `review`가 화면의 교사 검수 표시). 보상은 `Quests.apply_action`으로만 반영하고 자기 평가는 읽지 않는다 |
| Studio | 창작 스튜디오(E5): 작품 저장·불러오기·제목 바꾸기·지우기(종류마다 12개, 제목은 `NicknamePolicy.validate_title`), 마을 게시판(3개), 내 집 배치(놓기·돌리기·옮기기·치우기·되돌리기 20번, 전시 가구에 작품 걸기). 규칙은 Domain의 `HomeRules`(12×12 격자·층·겹침·문 앞 칸·개수)·`CreationCodec`(작품 형식 검사)·`GridPath`(방 안 격자 A*), 저장은 `StudioSlice`(메인 세이브)와 Infra `CreationStore`(작품 파일), 콘텐츠는 `content/packs/studio/`. 화면은 지역 `HomeRegion`(+`HomeUI`·`HomeDisplay`), 마을 `GalleryBoard`, 창 `CreationsPanel`·`CreationViewPanel`. 작품을 게임 밖 파일로 내보내는 API는 쓰지 않는다(OD-07 A, 정적 검사) |
| Character | 캐릭터 생활(E6): 펫 성장(데리고 다니는 펫만, `EventBus`의 공부·놀이·만들기·시설 들어가기·지역 바꾸기 사건으로만 점수), 돌보기(무료, 친밀도만), 옷장 세트 3칸 담기·입기, 탐험 도구(가졌는지·채집통 요약). 규칙은 Domain의 `PetRules`(시간 함수 없음), 저장은 `PetSlice`·`WardrobeSlice`, 콘텐츠는 `content/packs/character/`(액세서리 6·신발 5·도구 3·펫 단계표·업적 2·도구 퀘스트 3). 화면은 가방 창(색깔·입기·옷장 세트·펫·도구 칸)과 `AvatarPreview`(작은 3D 미리보기, 한 번만 그림), `MapPanel`(마을 지도). 읽기 전용 기록에서는 아무것도 바꾸지 않는다 |
| Explore | 지식 세계(E7): 지역 해금(`regions.json`의 `unlock` 조건을 `ConditionEval`로 판정, 마을 발전 단계가 오를 때 확인)과 숨은 표식 기록(돋보기가 있을 때만, `WorldSlice.visited_spots`에 저장, 보상 없음). 지역 3D는 `KnowledgeRegion`(지역 정의 하나로 숲·바닷가를 짓는 공용 지역, 들어갈 때 짓고 나올 때 없앰), 마을 입구는 `TownWorld`의 `RegionGate`(닫히면 이유를 알려 줌), 창은 `MarkerCardPanel`. 지역 학습소는 core가 아닌 시설(`region` ≠ town)이라 마을 등급·단계 합에 들어가지 않는다(ADR-008) |
| Audio | 절차 합성 WAV 재생, 버스 음량 |
| Tts | 소리 읽어주기(DisplayServer.tts_*), 미지원 시 무시 |

## 3. 주요 흐름

### 학습 세션
1. 시설 패널에서 주제 선택 → `Learning.start_session(facility, topic)`
2. 주제의 적응형 level로 `QuestionPicker`가 문항 은행/생성기에서 N문항 구성(최근 출제 제외)
3. 문항 화면이 답 제출 → `Learning.submit(answer, hints_used)` → `AnswerChecker` 채점 → `AdaptiveRules` 갱신 → `Progression.grant_answer` → EventBus `answer_checked`
4. 세션 종료 → 보너스·별·도감 해금·시설 단계 재계산 → `Game.save_now()`

### 자동 저장
- 즉시 저장: 세션 종료, 미니게임 종료, 구매, 장식 배치, 프로필 변경, 종료 요청(NOTIFICATION_WM_CLOSE_REQUEST)
- 주기 저장: 변경 플래그가 있으면 60초마다
- 원자적 쓰기와 백업 복구(ADR-003). 파일 이름과 1.x 기록 처리는 ADR-007

## 4. 디렉터리

```
mind-quest/
  project.godot, export_presets.cfg, icon.svg
  assets/fonts, assets/audio(생성물)
  content/  manifest.json(팩 목록) facilities.json items.json achievements.json missions.json npcs.json codex.json
            questions/{math,science,library,museum,digital,workshop}.json
  scenes/main.tscn
  scripts/autoload/  scripts/domain/  scripts/infra/  scripts/state/  scripts/world/{,regions}  scripts/ui/{,minigames,activities}
  tests/unit/ tests/integration/ tests/fixtures/saves/ tests/run_tests.gd
  tools/ validate_content.py, validator_selftest.py, build_static_content.py, authoring/q_*.py, gen_audio.py, capture.gd, perf_probe.gd, run_tests.sh
  docs/ (설계 문서·ADR·Phase 보고서)
```

## 5. 확장 포인트
- 새 시설(2.0.0 기준): ① `facilities.json`(또는 새 팩의 facilities 파일)에 항목 추가(`id`, `pos`, `topics`, 기본 시설이면 `core: true`), ② 문항 파일을 만들고 `content/manifest.json`의 팩 `files.questions`에 등록, ③ `python3 tools/validate_content.py`로 id 충돌·참조 검사. 코드의 시설 id 목록은 더 이상 없다(R-03 해소). 마을 배치는 `pos` 좌표만 지정. 마을 등급·"모든 시설" 미션은 `core: true` 시설만 센다(ADR-008).
- 새 콘텐츠 팩: `content/packs/<id>/manifest.json`을 만들고 루트 manifest의 `load_order`에 추가. 다른 팩과 id가 겹치면 덮어쓰지 않고 오류(ADR-009).
- 새 지역: `RegionBase`를 상속한 스크립트를 만들고 `main.gd`에서 `regions.register(id, 만드는 함수)`로 등록. 출입구는 `RegionGate`(ADR-011). 마을은 상주 지역이라 다른 지역에 있는 동안 숨기고 멈춘다.
- 마을 소품·부탁·시설 발전·주민 대사(E2): `content/packs/town_life/`의 JSON만 고친다. 부탁에는 보상 금액을 적지 않는다(보상은 종류별 고정, ADR-014). 부딪히는 소품은 길과 시설을 막지 않게 검사기가 확인. 점수표를 바꾸면 `python3 tools/economy_sim.py --write`로 경제표를 다시 만든다.
- 새 퀘스트: 조건·보상은 데이터로 적고 `ConditionEval`·`QuestRules`의 어휘 안에서만 쓴다(ADR-010). 확률 키는 검증에서 막는다.
- 새 미니게임: `MinigameBase`를 상속한 스크립트 + `minigames.json` 등록.
- 저장소 교체: `SaveRepository` 구현 추가 후 `Game`의 생성 지점 1곳만 변경.
- 저장 형식 변경: `SaveMigrations`에 `vN_to_vN+1` 순수 함수와 `validate_version`을 더하고 `CURRENT`를 올린다. 기준 세이브(`tests/fixtures/saves/`)로 검사(ADR-007).
- 적응형 모델 교체: `AdaptiveRules`와 같은 시그니처(`update(state, correct) -> state`) 유지.

## 6. 구현 메모 (2026-12-16 리뷰)

- (2.0.0에서 해소) `SaveRepository`·`JsonFileRepository`를 `scripts/domain/`에서 `scripts/infra/`로 옮겼다.
- 상점은 별도 서비스 없이 `Progression.buy_item()`이 처리한다. 코인 차감과 인벤토리 추가를 한 곳에서 하기 위해서다.
- 3D 소품은 `MeshKit`이 단순 도형으로 만들고, 많이 반복되는 것은 MultiMesh·메시 굽기로 묶는다(ADR-006).
- 종료 경로는 `Game.request_quit()` 하나다(창 닫기·끝내기 버튼 공통): 저장 → 소리 정지 → 종료.

## 7. 2.0.0 구조 메모 (확장판 E1, 2026-12-17)

- **정적 안전 검사**(`tests/unit/test_static_guards.gd`): `scripts/` 전체에서 네트워크 API 금지(CP-01, 3.14.0부터 `update_service.gd`의 `HTTPRequest`만 예외: ADR-027), `game.gd` 밖의 `Game.data` 금지, Domain에서 노드·Autoload·파일 입출력·`get_tree()` 금지. 주석 줄은 건너뛴다.
- **테스트 실행 결과 코드**: `tools/run_tests.sh`는 이제 테스트 실패 시 0이 아닌 코드로 끝난다(1.1.0까지는 늘 0이었다).
- **지역 전환**: `RegionHost`가 지역 하나를 화면에 두고 페이드로 바꾼다. 마을은 처음부터 끝까지 메모리에 남고(숨김 + 처리 멈춤), 다른 지역은 들어갈 때 만들고 나올 때 지운다. 시험용 빈 지역(`test_empty`)은 디버그 빌드에서만 등록된다.
- **창이 열린 동안 HUD 숨김**: 어두운 막 뒤의 HUD는 쓸 수 없어서 그리지 않는다(드로우콜 줄이기, R-15).
- **큰 창 뒤 마을 정지 화면(E6)**: `ModalPanel.freeze_world`가 켜진 창(가방·상점)이 열리면 `main.gd`가 3D 화면을 한 장 찍어 `FrozenWorld`에 깔고 `Viewport.disable_3d`로 3D 그리기를 멈춘다. 그런 창이 모두 닫히면 되돌린다. 창에서 바꾼 것이 마을에 바로 보여야 하는 창은 켜지 않는다(R-15).
- **내 집 지역(E5)**: `RegionHost`에 `home`이 등록되어 마을 동쪽 문으로 들어간다. 지역에 들어가고 나올 때 플레이어의 상호작용 대상을 지워(`PlayerController.forget_target`) 앞 지역의 안내가 남지 않게 한다. 집 가구는 `HomeKit`이 굽고(MeshKit.bake), 글자(Label3D)는 구운 뒤에 붙인다(굽기가 Label3D를 버린다).
- **작품 저장소(E5)**: `JsonFileRepository.creation_store()`가 `CreationStore`를 주고, `delete_slot`은 작품 폴더까지 지운다. `Studio.save_creation`은 파일 쓰기에 성공한 뒤에만 번호(`counters`)를 올린다.
