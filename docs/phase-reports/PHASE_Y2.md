# PHASE Y2 — HUD·처음 화면 (3.1.9)

- 계획: `docs/visual/PLAN_Y.md` Y2. branch `feat/y2-hud-title`.
- 바꾼 파일: `scripts/ui/screens/hud.gd`(아래 메뉴 그림+글자, 카메라 판 접기·펼치기 `Hud.camera_open`(실행 중에만 기억), 레벨 알약, 코인·등급·목표 그림), `scripts/ui/screens/toast_layer.gd`(알림 띠·종류 그림 `icon_for_kind`), `scripts/world/regions/home_ui.gd`(짓기 알림 띠), `scripts/ui/screens/title_screen.gd`(블록 글자 로고, 설정·끝내기 나란히), `scripts/ui/ui_theme.gd`(`icon_rect`, `pill`, `notice_box`, `block_logo`, 로고 색 6가지).
- 세이브·설정 파일 형식은 바꾸지 않았다. 버튼 글자는 그대로라 기존 시험(버튼 글자로 누르기)이 그대로 돈다.
- 고대비는 예전 테두리 모양(알림은 불투명 + 굵은 테두리, 로고는 검은 블록 + 노란 글자).
- 시험: `tests/integration/test_design_y2.gd`(메뉴 그림·글자·초점 없음·높이, 글자 크기 3단계에서 메뉴 줄이 화면 안·카메라 판과 안 겹침, 카메라 접기·다시 그려도 유지·창 열리면 꺼짐, 위쪽 그림·레벨 알약 대비, 알림 띠 반투명·대비·고대비, 창 아래 알림이 50px 띠 안, 로고 블록 흰 글자 대비 3 이상·처음 화면 판이 화면 안).
- 캡처: `tools/capture_y2.gd` → `docs/visual/screens/y2/`.
