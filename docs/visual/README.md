# MIND QUEST 그래픽 개편 설계 문서 (V0)

- 작성일: 2026-12-18
- 기준 코드: 2.1.0 (커밋 `a6cd3cc`). 이 폴더와 ADR-019 제안은 **설계와 계획만** 담는다. 게임 코드·콘텐츠·기존 문서는 바꾸지 않았다. 시험용 도구만 `tools/capture_hd*.gd`, `tools/spikes/visual/`에 더했다.
- 요청(Joon, 2026-12-18): 캐릭터와 배경을 더 높은 해상도로 다시 디자인. 블록 장난감 느낌(로블록스·마인크래프트·레고 모형 참고), FHD에서 깨져 보이지 않게, 머리 모양·옷·악세서리 꾸미기 확대, 여성 캐릭터를 다양하게.
- 상태: V0 설계 끝. 2026-12-19 Joon 승인("기본안대로 V1 시작", OD-V01~V09 A, ADR-019 채택). V1 블록 캐릭터 기반 조건부 완료(보고 `docs/phase-reports/PHASE_V1.md`, 그림 `screens/v1/`). Joon "V2 시작(넓은 화면은 V3에서)"(OD-V10 A) → V2 꾸미기 화면 조건부 완료(보고 `docs/phase-reports/PHASE_V2.md`, 그림 `screens/v2/`). Joon "V3 시작" → V3 마을 배경 조건부 완료(보고 `docs/phase-reports/PHASE_V3.md`, 그림 `screens/v3/`, OD-V10 해결). Joon "V4 시작" → V4 지역·모험 배경 조건부 완료(보고 `docs/phase-reports/PHASE_V4.md`, 그림 `screens/v4/`). Joon "V5 시작" → V5 다듬기·2.2.0 준비 조건부 완료(보고 `docs/phase-reports/PHASE_V5.md`, 확인표 `UPGRADE_CHECKLIST_2.2.0.md`). 그래픽 개편 로드맵 끝.

## 읽는 순서

| 순서 | 문서 | 내용 |
|---|---|---|
| 1 | [V0_REPORT.md](V0_REPORT.md) | 최종 보고: 지금 화면이 왜 흐려 보이는지, 시안 결과, 정할 것 |
| 2 | [01_ART_DIRECTION.md](01_ART_DIRECTION.md) | 스타일 방향과 FHD 선명도 전략(카메라·얼굴 그림·안티에일리어싱·재질) |
| 3 | [02_CHARACTER_CUSTOMIZATION.md](02_CHARACTER_CUSTOMIZATION.md) | 캐릭터 몸·부품, 머리·얼굴·옷·장식 꾸미기, 저장 호환, 화면 |
| 4 | [03_ENVIRONMENT.md](03_ENVIRONMENT.md) | 마을·건물·지역·모험 스테이지 배경 개편 |
| 5 | [04_PERFORMANCE_AND_TESTS.md](04_PERFORMANCE_AND_TESTS.md) | 성능 예산(측정값 포함)과 테스트·검증 방법 |
| 6 | [05_ROADMAP.md](05_ROADMAP.md) | V1~V5 단계와 완료 기준 |
| 7 | [06_OPEN_DECISIONS.md](06_OPEN_DECISIONS.md) | ADR-019 제안, 정할 것 OD-V01~V09 |
| 8 | [07_ORIGINALITY_GUIDE.md](07_ORIGINALITY_GUIDE.md) | 참고 게임과 닮지 않게 하는 지침 |

## 번호 체계

| 접두어 | 뜻 |
|---|---|
| VR-xx | 그래픽 개편 요구(01~03) |
| VP-xx | 성능 예산 항목(04 §2) |
| VT-xx | 그래픽 테스트·검증(04 §4) |
| RV-xx | 위험(V0_REPORT §6) |
| OD-Vxx | 정할 것(06) |
| V1~V5 | 그래픽 개편 단계 |

## 시험 도구 (게임 코드와 따로)

| 파일 | 하는 일 |
|---|---|
| `tools/capture_hd.gd`, `tools/capture_hd_runner.gd` | 지금 게임을 1920x1080으로 찍는다(마을·가까이·가방·모험 지도·스테이지 둘) |
| `tools/spikes/visual/gen_faces.py` | 얼굴 그림 5종을 2048에서 그려 512 크기 투명 PNG로 줄인다(4배 슈퍼샘플) |
| `tools/spikes/visual/visual_spike.gd` | 둥근 블록 캐릭터 8명, 지금 아바타와 비교, 블록 마을 시점 시안 |
| `tools/spikes/visual/visual_perf.gd` | 같은 장면을 그대로/줄여서 그릴 때 삼각형 수·드로우콜 측정 |

실행 방법은 각 파일 첫 줄 주석에 있다. 그림은 `screens/v0/`, 측정값은 `screens/v0/perf_v0.json`.

## Y. 그래픽·디자인 품질 올리기(2026-12-22 계획)

- 계획: [PLAN_Y.md](PLAN_Y.md)(G0·G1·Y1~Y6, 가정 A1~A7, 개발 채널 지침 17항목 반영). 지금 화면·시험 렌더는 `screens/y0/`(한눈에 보기 `y0_overview.jpg`).
- 찍는 도구: `tools/capture_y0.gd`(지금 화면 18장), `tools/capture_y0_spike.gd`(빛·하늘·안개 시험 렌더, 게임 코드는 그대로, `gentle`을 주면 약한 값만).
