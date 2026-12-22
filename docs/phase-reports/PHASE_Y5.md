# PHASE Y5 — 3D 빛·재질 (3.1.12)

- 계획: `docs/visual/PLAN_Y.md` Y5. branch `feat/y5-3d-light-material`. 결정: `docs/adr/ADR-022-seamless-tops-and-sky.md`.
- 바꾼 파일: `scripts/world/build/land_mesher.gd`(윗면 이음 비트 `_seams`·`seams_of`·`SEAM_ALL`, 처음 땅 한 장은 모두 이음),
  `assets/shaders/block_voxel.gdshader`(이음 쪽 모서리 안 그림, 윗면 칸 밝기 `cell_vary` 0.05),
  `scripts/world/town_world.gd`(하늘 그라데이션, 등급에 따라 하늘 위 색, 빛 번짐은 "높음"만 `apply_env_quality`),
  `scripts/world/facility_site.gd`(꺼진 시설 "잠든" 색 `sleep_color`, `SLEEP_*`).
- 하지 않은 것(계획에 있던 것): 해 그림자(4.8에서도 하얗게 뜸, ADR-006 유지), 풀 장식, 카메라 모드별 먼 안개(Y0 시험에서 차이가 작고 위에서 보기를 하얗게 띄움). Y6에서 장소 꾸미기와 함께 본다.
- 블록 수·충돌·세이브 형식 바뀜 없음.
- 시험: `tests/unit/test_seams_y5.gd`(혼자인 블록은 네 모서리, 네 방향 이음 비트, 다른 종류·위가 막힘·높이가 다르면 모서리, 옆면·비침 면 그대로, 처음 땅 한 장 이음, 셰이더 값, 잠든 색, 하늘·주변광·톤 매핑·그림자 끔·품질별 빛 번짐).
- 캡처: `tools/capture_y5.gd` → `docs/visual/screens/y5/`(Y0와 같은 자리).
- 독립 리뷰: PR에 결과를 적는다(작성과 다른 세션).
- 독립 리뷰(별도 세션, 2026-12-22): 막는 문제 없음. 실제 GLES3 렌더로 이음 비트·모서리 확인, 전체 시험 625개 실패 0. 지적 1(옆면·십자 모양 색 알파를 1로 고정)은 반영, 나머지는 작은 모양 차이(파낸 땅 가장자리, 칸 해시 머리카락 선 가능성, 대각선 이웃)로 그대로 둠.
