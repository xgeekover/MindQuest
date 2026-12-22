# PHASE Y4 — 대화창·퀴즈 (3.1.11)

- 계획: `docs/visual/PLAN_Y.md` Y4. branch `feat/y4-dialogue-quiz`.
- 바꾼 파일:
  - `scripts/ui/modal_panel.gd`: `dock_bottom`(화면 아래 띠, 좌우 `DOCK_SIDE`, 아래 `DOCK_GAP` = 창 열림 알림 띠 자리), 띠 창은 뒤를 덜 어둡게.
  - `scripts/ui/panels/dialogue_panel.gd`: 아래 띠, 얼굴 150px(`FACE_PX`), 한 글자씩(`visible_ratio` tween, 초당 40자·최대 2초, 움직임 줄이기면 바로), 말풍선 누르면 다 보이기(`finish_typing`), "다음"은 늘 바로 넘김.
  - `scripts/ui/panels/quest_story_panel.gd`: 같은 아래 띠·큰 얼굴.
  - `scripts/ui/game_card.gd`: `speech(..., face_px)`.
  - `scripts/ui/quiz/quiz_card.gd`: 문제 카드 `QuestionCard`(가운데·본문 +12), 보기 묶음 `Choices` 가운데, 보기 카드 88px·번호별 턱 색 `CHOICE_COLORS`, 고른 카드 노란 테두리(`_style_choice`), 고대비는 예전 테두리.
  - `scripts/ui/panels/quiz_panel.gd`: `result_stars()` 별 그림 세 개. `scripts/ui/adventure/stage_result_panel.gd`도 같은 별 그림(글 별 줄 `Stars`는 숨겨 둠, 기존 시험 그대로).
  - `scripts/ui/ui_icons.gd`: `star_fill`(채운 별), 그림 안 `COLOR` 자리를 색으로 바꿈.
- 세이브·설정 형식 바뀜 없음.
- 새 시험 `tests/integration/test_design_y4.gd`: 대화 띠 위치·알림 띠와 안 겹침·덜 어두움·큰 얼굴, 한 글자씩·바로 보기·"다음"은 바로, 글자 3단계 × 고대비 × 1~2학년에서 띠가 화면 안, 이야기 창도 띠, 문제 카드·2×2·턱 색 4가지·고른 표시·지운 보기, 보기 3개는 한 줄, 고대비 모양, 별 그림(채운 별 가운데 차 있음).
- 캡처: `tools/capture_y4.gd` → `docs/visual/screens/y4/`.
