# PHASE Y6 — 장소 꾸미기·성능·3.2.0

- 계획: `docs/visual/PLAN_Y.md` Y6. branch `feat/y6-places-polish`.
- 바꾼 파일: `scripts/world/adventure/adventure_map_region.gd`(`_decor`: 바닥 무늬 판·꽃 무더기·작은 돌, 품질별 수 `DECOR_BY_QUALITY` 0·22·34, `PATCH_BY_QUALITY` 0·10·16, 길·스테이지 자리 2칸 안에는 두지 않음 `_near_path`, 들판 모형과 함께 한 메시로 굽기), 버전 3.2.0.
- 하지 않은 것: 섬 소품 밀도 늘리기(섬 맵 데이터·충돌과 엮여 있어 이번 범위에서 뺌), 풀 장식, 카메라 모드별 먼 안개, 해 그림자(Y5 참고).
- 시험: `tests/integration/test_design_y6.gd`(품질별 꾸밈 수, 길 가까이 없음, 한 메시로 굽기, 버전).
- 캡처·성능: `tools/capture_y6.gd` → `docs/visual/screens/y6/`. 아래 값은 이 클라우드 컴퓨터의 소프트웨어 렌더(llvmpipe, 1920×1080)라 실제 PC 속도가 아니라 품질·장소끼리 비교용이다. 모험 지도 그리기 호출은 꾸밈 전후 34로 같고, "높음"은 빛 번짐·MSAA로 느려진다.

```
town q0  543.7 ms/frame  draw 156  prims 151598
island q0  241.1 ms/frame  draw 59  prims 12892
boss q0  230.0 ms/frame  draw 73  prims 13586
home q0  207.4 ms/frame  draw 116  prims 21302
adv_map q0  159.2 ms/frame  draw 34  prims 6640
town q1  557.0 ms/frame  draw 156  prims 151598
island q1  256.5 ms/frame  draw 59  prims 15268
boss q1  236.4 ms/frame  draw 73  prims 15962
home q1  197.7 ms/frame  draw 116  prims 25406
adv_map q1  146.6 ms/frame  draw 34  prims 20140
town q2  658.1 ms/frame  draw 145  prims 150732
island q2  324.1 ms/frame  draw 59  prims 18772
boss q2  309.9 ms/frame  draw 73  prims 19466
home q2  270.7 ms/frame  draw 116  prims 31226
adv_map q2  254.7 ms/frame  draw 34  prims 26836
```
