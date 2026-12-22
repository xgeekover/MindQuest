# PHASE Y3 — 설정 화면 탭 (3.1.10)

- 계획: `docs/visual/PLAN_Y.md` Y3. branch `feat/y3-settings`.
- 바꾼 파일: `scripts/ui/panels/settings_panel.gd`(왼쪽 탭 `TABS` 6개, `set_tab`·`current_tab`, `SettingsPanel.last_tab`(실행 중에만 기억), 탭별 `_build_*`, 스위치 이름 + 설명 `_toggle(text, prop, desc)`, 고르기 줄 `_choice_row`(HFlowContainer), 키 표 `KeyGrid`(아주 큰 글자에서 한 줄), 아래 줄 `Footer`(저장·처음 화면), 키 기다리기는 조작 탭으로, 키보드 초점은 고른 탭).
- 설정 파일 항목·이름은 그대로다(새 항목 없음).
- 기존 시험 두 곳은 탭을 고르도록 고쳤다: `test_build_x2.gd`(짓기 탭에서 멀리 짓기, 조작 탭에서 키), `test_explore_x6.gd`(탐험 탭에서 길 안내).
- 새 시험 `tests/integration/test_design_y3.gd`: 탭 이름·그림·바꾸기·다시 열면 마지막 탭, 탭별 스위치, 묶음 제목, 설명 글·저장, 키 표는 조작 탭, 1~2학년 × 글자 3단계 × 고대비 × 탭 6개(36가지)에서 창·탭·아래 줄·내용이 화면 안이고 눌린 글자 없음, 게임 밖에서는 저장 줄·학년 단계 없음.
- 캡처: `tools/capture_y3.gd` → `docs/visual/screens/y3/`.
