# MIND QUEST 아키텍처

## 1. 계층 구조

```
┌──────────────────────────── Presentation ────────────────────────────┐
│ scenes/main.tscn  · scripts/ui/*  (화면·패널·미니게임·활동, Control)      │
│ scripts/world/*   (3D 마을, 플레이어, 카메라, NPC, 시설)                  │
└───────────────▲───────────────────────────────▲──────────────────────┘
                │ 시그널(EventBus) / 서비스 호출    │
┌───────────────┴──────────── Application (Autoload) ───────────────────┐
│ Game(GameState) · Learning(세션 진행) · Progression · Missions          │
│ Achievements · Settings · Audio · Tts · EventBus (상점은 Progression)   │
└───────────────▲───────────────────────────────▲──────────────────────┘
                │ 순수 로직 호출                    │ 저장소 인터페이스
┌───────────────┴──── Domain (RefCounted, 엔진 비의존) ───┐ ┌──── Infrastructure ────┐
│ MathGenerator · AnswerChecker · AdaptiveRules            │ │ SaveRepository         │
│ LevelCurve · RewardRules · StarRules · SaveSchema        │ │ └ JsonFileRepository   │
│ QuestionPicker · DailyMissions · NicknamePolicy          │ │ ContentDB(JSON 로더)   │
└──────────────────────────────────────────────────────────┘ └────────────────────────┘
                                   ▲
                       content/*.json (교육 콘텐츠·아이템·업적·미션·대사)
```

- **게임 로직**: Domain 클래스는 노드에 의존하지 않아 헤드리스 단위 테스트가 가능하다.
- **교육 콘텐츠**: `content/`의 JSON과 `MathGenerator`. 코드 수정 없이 문항 추가.
- **UI**: `scripts/ui/`는 서비스 API와 EventBus 시그널만 사용하고 저장 형식을 모른다.
- **저장**: `SaveRepository` 인터페이스 뒤에 숨긴다(ADR-003).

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
- 원자적 쓰기와 백업 복구(ADR-003)

## 4. 디렉터리

```
mind-quest/
  project.godot, export_presets.cfg, icon.svg
  assets/fonts, assets/audio(생성물)
  content/  facilities.json items.json achievements.json missions.json npcs.json codex.json
            questions/{math,science,library,museum,digital,workshop}.json
  scenes/main.tscn
  scripts/autoload/  scripts/domain/  scripts/world/  scripts/ui/{,minigames,activities}
  tests/unit/ tests/integration/ tests/run_tests.gd
  tools/ validate_content.py, build_static_content.py, authoring/q_*.py, gen_audio.py, capture.gd, perf_probe.gd, run_tests.sh
  docs/ (설계 문서·ADR·Phase 보고서)
```

## 5. 확장 포인트
- 새 시설: `facilities.json`에 항목 추가 + 문항 파일. 마을 배치는 좌표만 지정.
- 새 미니게임: `MinigameBase`를 상속한 스크립트 + `minigames.json` 등록.
- 저장소 교체: `SaveRepository` 구현 추가 후 `Game`의 생성 지점 1곳만 변경.
- 적응형 모델 교체: `AdaptiveRules`와 같은 시그니처(`update(state, correct) -> state`) 유지.

## 6. 구현 메모 (2026-12-16 리뷰)

- 그림의 Infrastructure 계층(`SaveRepository`, `JsonFileRepository`)은 파일 위치로는 `scripts/domain/`에 있다. 의존 방향(도메인 규칙이 저장 구현을 모름)은 지켜지지만 폴더가 계층을 드러내지 못한다. 다음 정리 때 `scripts/infra/`로 옮긴다(동작 변경 없음).
- 상점은 별도 서비스 없이 `Progression.buy_item()`이 처리한다. 코인 차감과 인벤토리 추가를 한 곳에서 하기 위해서다.
- 3D 소품은 `MeshKit`이 단순 도형으로 만들고, 많이 반복되는 것은 MultiMesh·메시 굽기로 묶는다(ADR-006).
- 종료 경로는 `Game.request_quit()` 하나다(창 닫기·끝내기 버튼 공통): 저장 → 소리 정지 → 종료.
