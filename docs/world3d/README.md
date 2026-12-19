# MIND QUEST 3D 탐험·블록 짓기·배경음악 설계 문서 (W0)

- 작성일: 2026-12-19
- 기준 코드: 2.2.0 (커밋 `09cf613`). 이 폴더와 ADR-020·021 제안은 **설계와 계획만** 담는다. 게임 코드·콘텐츠는 바꾸지 않았다. 시안 도구만 `tools/spikes/world3d/`에 더했다.
- 요청(Joon, 2026-12-19): 옆으로 움직이는 탐험 대신 마을처럼 3D 탐험, 탐험에서 얻은 것으로 거의 무한한 내 집 공간에 블록을 쌓아 짓기, 레트로가 아닌 부드러운 배경음악을 활동마다 다르게, 배경음악 몇 가지를 들어 보고 고르기.
- 상태: W0 설계 끝. 2026-12-19 Joon이 정할 것에 답함(06 §3, OD-W06도 정함). W1 배경음악 조건부 완료(보고 `docs/phase-reports/PHASE_W1.md`, 공개 음원 후보 `MUSIC_CANDIDATES_W1.md`). W2 블록 땅 기반 조건부 완료(보고 `docs/phase-reports/PHASE_W2.md`, 그림 `screens/w2/`). W3 내 땅 짓기 화면·이동 도구·시점·블록 가게 조건부 완료(Joon "기본안대로 W3 시작", 보고 `docs/phase-reports/PHASE_W3.md`, 그림 `screens/w3/`). W4 셈셈 들판 3D 섬 조건부 완료(Joon "W4 시작", 보고 `docs/phase-reports/PHASE_W4.md`, 그림 `screens/w4/`, 03 §9). W5 섬 2·3·3D 보스 마당·새 블록 25종 조건부 완료(Joon "기본안대로 W5 시작", 보고 `docs/phase-reports/PHASE_W5.md`, 그림 `screens/w5/`, 03 §10). W6 다듬기·3.0.0 준비 조건부 완료(Joon "기본안대로 W6 시작", OD-W16 B, 보고 `docs/phase-reports/PHASE_W6.md`, 그림 `screens/w6/`, 02 §6.4 사진, 확인표 `UPGRADE_CHECKLIST_3.0.0.md`). 3.0.0 묶음은 `../mind-quest-release/3.0.0/`, 커밋·푸시는 Joon "올리기" 뒤.

## 읽는 순서

| 순서 | 문서 | 내용 |
|---|---|---|
| 1 | [W0_REPORT.md](W0_REPORT.md) | 최종 보고: 결론, 시안 결과, 미리 듣기, 정할 것 |
| 2 | [01_GDD.md](01_GDD.md) | 콘셉트·원칙·핵심 루프 |
| 3 | [02_BUILD_WORLD.md](02_BUILD_WORLD.md) | 내 땅: 크기·땅속, 그리기(측정값), 저장(build 칸·땅 파일), 블록 종류·가방 경제표·블록 가게, 조작·이동 도구·시점·집 터(W3 구현), 걷기 |
| 4 | [03_EXPLORE_3D.md](03_EXPLORE_3D.md) | 3D 탐험: 시점, 섬, 움직임, 흐림이 문제, 옆 시점 모험 처리, W4 구현(§9), W5 구현(§10) |
| 5 | [04_MUSIC.md](04_MUSIC.md) | 장면별 배경음악, 미리 듣기 3가지, 음원 출처, 기술 설계 |
| 6 | [05_ROADMAP.md](05_ROADMAP.md) | W1~W6 단계와 완료 기준 |
| 7 | [06_OPEN_DECISIONS.md](06_OPEN_DECISIONS.md) | ADR-020·021, 정할 것 OD-W01~W13(정함)·OD-W14~W15(W4, Joon 기본안 A)·OD-W16(W5, 답 대기) |
| 8 | [07_ORIGINALITY_GUIDE.md](07_ORIGINALITY_GUIDE.md) | 참고 게임과 닮지 않게 하는 지침 |

## 번호 체계

| 접두어 | 뜻 |
|---|---|
| WR-xx | 짓기·탐험 원칙(01 §2) |
| MR-xx | 음악 원칙(04 §2) |
| RW-xx | 위험(W0_REPORT §5) |
| OD-Wxx | 정할 것(06) |
| W1~W6 | 단계 |

## 시안 도구 (게임 코드와 따로)

| 파일 | 하는 일 |
|---|---|
| `tools/spikes/world3d/voxel_spike.gd`, `block_voxel.gdshader` | 블록 땅을 덩어리로 그려 드로우콜·삼각형·메시 시간을 재고 FHD로 찍는다 |
| `tools/spikes/world3d/gen_music_samples.py` | 분위기 3 × 장면 4 배경음악 시안을 만든다(numpy, 외부 음원 없음) |
