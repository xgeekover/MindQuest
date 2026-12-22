# PHASE Y1 — 디자인 바탕 (3.1.8)

- 계획: `docs/visual/PLAN_Y.md` Y1. branch `feat/y1-design-foundation`.
- 바꾼 파일: `scripts/ui/ui_theme.gd`(색 토큰 primary_soft·primary_deep·line·surface·danger·shadow, `lip_box`, 주 버튼 턱, `ghost_button` 연한 채움, `quiet_button`, `set_icon`, `section`, `tab_button`, 창 틀 `_panel_box`, 카드, 스위치 `switch_icon`, 손잡이 `knob_icon`, 진행 막대), 새 `scripts/ui/ui_icons.gd`(직접 그린 SVG 아이콘 44개, 크기·색별 캐시), `scripts/ui/modal_panel.gd`(닫기 = 조용한 버튼 + ✕, 처음 포커스에서 FOCUS_NONE 단추 건너뛰기: 창을 열 때마다 나던 grab_focus 경고 없앰).
- 고대비(`Settings.high_contrast`)는 예전 테두리 모양을 그대로 쓴다.
- 시험: `tests/integration/test_design_y1.gd`(아이콘 전부 그려짐, 주 버튼 턱·눌림 높이 같음, 보조·조용한 버튼 글자 대비 4.5 이상, 스위치·손잡이 그림, 창 그림자, 묶음 제목·탭, 고대비 테두리, 포커스 건너뛰기).
- 견본: `tools/style_sample.gd`, 캡처 `tools/capture_y1.gd` → `docs/visual/screens/y1/`.
- 검증 결과·미검증은 PR과 최종 보고에 적는다.
