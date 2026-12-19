# W6 보고서 — 다듬기·3.0.0 준비 (내 땅 사진, README 움직이는 그림, 문서, 업그레이드 확인표, 배포판)

- 작성일: 2026-12-19 · 기준 코드: 2.2.0(`09cf613`) 위 W0~W5 작업본(커밋 안 함) · 승인: Joon "기본안대로 W6 시작"(2026-12-19 17:35 KST, OD-W16 = B 계단·반 블록 뺌)
- 판정: **조건부 완료**. 로드맵 완료 기준(전체 테스트 실패 0, 배포판 SMOKE PASS)은 이 환경에서 통과. Windows 실기·실제 소리·손맛은 Joon 확인 대기(§7).
- 시작 전 사본: `../mind-quest-snapshots/before-W6-2026-12-19.tar.gz`. 커밋·푸시·GitHub Release·외부 배포 안 함.

## 1. 한 일

| 대상 | 내용 | 파일 |
|---|---|---|
| 사진 저장소 | `slot_N/photos/<id>.jpg`, 16:9 가운데 자르기 → 960×540 JPG(0.5MB 이하), 24장, 원자적 쓰기, 임시 파일 치우기, 주인 표시(`owner.json` = 땅 id)·남의 폴더 `photos.stale_N`으로 옮기기, 슬롯 지우기 때 함께 지움 | `scripts/infra/photo_store.gd`, `json_file_repository.gd`, `save_repository.gd` |
| 사진 서비스 | 목록(남의 폴더 가림)·찍기 막는 까닭(프로필·보기만·땅 id·옮기기 실패·24장)·저장·작은 그림 기억·지우기 | `scripts/autoload/studio.gd` |
| 사진 찍기 | 내 땅 평소 패널 "사진 찍기": 화면 층·이 지역 3D 글자·고르기 표시를 두 프레임 숨기고 찍은 뒤 되돌림. 지역을 떠나도 `_exit_tree`에서 되돌림. 시험 실행(헤드리스)에서는 "찍지 못했어요" | `home_region.gd`, `home_ui.gd` |
| 작품 보관함 | "사진 n/24" 칸(보기·지우기 두 번 확인, 망가진 사진 카드), 사진 크게 보기 창 | `creations_panel.gd`, `photo_view_panel.gd`(새) |
| 알림 자리 | 3D 섬·보스 마당에서 알림이 오른쪽 위 버튼 판 뒤에 가려지던 것 → 버튼 판 왼쪽에 띄움(지역이 바뀌면 원래 자리) | `toast_layer.gd`, `island_region.gd`, `island_boss_region.gd` |
| 버전 | 3.0.0(저장 파일·시작 점검), Windows 파일·제품 버전 칸 3.0.0.0 | `project.godot`, `export_presets.cfg` |
| 움직이는 그림 | 05 3D 섬, 06 3D 보스 마당, 07 내 땅 짓기 새로 녹화(01~04도 3.0.0으로 다시). 옛 05_adventure·06_boss는 지우지 않고 README 2.1.0 절에서 링크 | `tools/gif_runner.gd`, `tools/make_gifs.sh`, `docs/gifs/` |
| README | 소개·상태, 미리보기 5~7, "3.0.0에서 생긴 것"(화면 6장), 폴더 구조 | `README.md` |
| 문서 | RELEASE_NOTES 3.0.0, INSTALL_GUIDE(zip 이름·저장 폴더·조작 6줄), 업그레이드 확인표 16단계, 02 §6.4 사진 | `RELEASE_NOTES.md`, `INSTALL_GUIDE.md`, `docs/world3d/UPGRADE_CHECKLIST_3.0.0.md`, `docs/world3d/02_BUILD_WORLD.md` |
| 2.2.0 확인 도구 | 실제 2.2.0 빌드로 사진 폴더 있는 슬롯 읽기·저장·지우기 | `tools/golden/gen_photo220_{fixtures,impl}.gd` |
| 캡처 | 사진 찍기 FHD 4장 + 찍힌 사진 | `tools/capture_w6.gd`(+runner), `docs/world3d/screens/w6/` |
| 빌드·묶음 | Windows·Linux 배포판·디버그판, Windows zip·SHA256SUMS·릴리스 설명 | `../build/3.0.0/`, `../mind-quest-release/3.0.0/` |

## 2. 정한 것 반영

| 결정 | 반영 |
|---|---|
| OD-W16 B | 계단·반 블록 3.0.0에 넣지 않음(릴리스 노트 "알려진 점") |
| OD-W09 A | W6 끝에 3.0.0 한 번(묶음까지 준비, 올리기는 Joon "올리기" 뒤) |
| OD-07 A(내보내기 없음) | 사진도 게임 안 보관함에만. 정적 검사의 예외는 사진 저장소의 `save_jpg_to_buffer` 한 줄(세이브 폴더 안에만 씀) |

## 3. 2.2.0 호환 (실제 2.2.0 `09cf613` 실행)

- 사진 폴더(`owner.json` + JPG 2장)가 있는 슬롯을 2.2.0이 읽고 코인을 받아 저장: 사진 파일 바이트 그대로(`PHOTOS kept true`), 슬롯 목록 정상.
- 2.2.0에서 그 슬롯을 지우면 세이브는 지워지고 `photos/`는 남음(`PHOTOS left after delete true`) → 3.0.0은 그 자리 새 캐릭터에게 옛 사진을 보이지 않고 `photos.stale_1`로 옮김(지우지 않음, 시험 `test_09_new_character_does_not_see_old_photos`).
- 메인 세이브에는 사진 목록을 두지 않음(시험 확인). 세이브 형식 v2 그대로.

## 4. 시험

- 자동 테스트(/tmp 사본, 한 번에): **504개, 11,963검사, 실패 0**(W5 끝 487개 11,772검사 + 새 17개). "SCRIPT ERROR" 없음.
  - unit `test_photo_store`(8개): id·제목, 줄여 저장·새것 먼저·같은 초 다른 이름·임시 파일 없음, 잘못된 입력, 24장 상한, 망가진 파일, 슬롯 지우기, 주인·남의 폴더 옮기기·보기만이면 안 옮김, 4:3·21:9 자르기·임시 파일 치우기·남의 폴더에 안 씀·망가진 주인 표시.
  - integration `test_photo_w6`(9개, 실제 main 장면): "사진 찍기" 버튼, 헤드리스 찍기가 멈추지 않고 층이 모두 돌아옴, **찍는 도중 지역을 떠나도 층이 돌아옴**, 저장 문구·메인 세이브에 없음, 보기만·24장 안내, 보관함 사진 칸(보기 창·두 번 확인 지우기·숫자), 망가진 사진 카드, 슬롯 지우기, 2.2.0이 남긴 폴더.
  - 바꾼 것: `test_static_guards`(사진 저장소 예외 한 줄).
- 첫 전체 실행에서 `test_static_guards` 1개 실패(사진 저장소의 `save_jpg_to_buffer`를 내보내기로 봄) → 예외를 좁게 더하고 다시 전체 실행 실패 0.
- 검증기 PASS·경고 0, 자체 시험 PASS, `gen_islands --check` 같음.
- **배포판 시작 점검(Linux, Xvfb)**: 배포판 `SMOKE adventure version=3.0.0 worlds=3 stages=12 bosses=3 islands=3`, `SMOKE PASS`, `debug=false`, 시험 방 없음. 디버그판 같은 줄, `SMOKE PASS`, `debug=true`. 두 판 모두 끝 코드 0. 로그의 소리 장치 오류 3줄(`ERR_CANT_OPEN`, `synth is null`)은 이 환경에 소리·음성 장치가 없어서이며 2.2.0 배포판도 똑같이 나옴.
- 실제 화면(xvfb, FHD): 찍힌 사진에 패널·HUD·알림·"마을로" 글자 없음(`screens/w6/05_saved_photo.jpg`).

## 5. 빌드·묶음

| 파일 | 크기(바이트) | 비고 |
|---|---|---|
| windows/MindQuest.exe | 120,925,736 | 2.2.0보다 5.6MB 큼(배경음악 OGG) |
| windows-debug/MindQuest.exe | 114,950,696 | |
| linux/MindQuest.x86_64 | 92,208,936 | SMOKE PASS |
| linux-debug/MindQuest.x86_64 | 93,224,744 | SMOKE PASS |

| 묶음(`../mind-quest-release/3.0.0/`) | SHA-256 |
|---|---|
| MindQuest-3.0.0-windows-x64.zip (50.9MB) | `280c5fa371ee5699a0d680fc7013662a670d4826ca9e86efcdd0d32e112447c2` |
| MindQuest.exe | `26ad86f14db2f8362a58ab615feefb5228368dba8011ee3cd6415102c6892def` |

zip 안: MindQuest.exe, RELEASE_NOTES.md, INSTALL_GUIDE.md, UPGRADE_CHECKLIST_3.0.0.md, THIRD_PARTY_NOTICES.md(공개 곡 2개 출처 포함), licenses/OFL-nanumgothic.txt, licenses/OFL-jua.txt. `릴리스_설명.md`는 GitHub Release 본문용. exe 파일 속성 버전 칸은 2.2.0처럼 비어 있음(rcedit 없음).

## 6. 코드 리뷰(별도 에이전트) 고친 것

| 번호 | 내용 | 처리 |
|---|---|---|
| H1 | 찍는 도중 지역을 떠나 노드가 없어지면 화면 층이 숨은 채로 남음, 창이 내려가 그리기가 멈추면 기다림이 끝나지 않음 | 고침: 숨긴 것을 멤버에 두고 `_exit_tree`에서 되돌림, 기다림은 프레임 두 번 + 시험 |
| M2 | 남의 사진 폴더를 옮기지 못하면(파일 잠김) 그 폴더에 저장됨 | 고침: 찍기 막고 안내, 저장소도 주인이 다른 폴더에는 안 씀 + 시험 |
| M3 | 16:9가 아닌 창이면 사진이 늘어남 | 고침: 가운데 16:9로 자른 뒤 줄임 + 시험 |
| M4 | 보관함을 열 때마다 JPG 24장을 다시 풂 | 고침: Studio가 작은 그림을 실행 동안 기억(지우기·프로필 바꿈 때 비움) |
| M5 | 망가진 주인 표시를 남의 것으로 봄(땅과 다름) | 고침: 내 것으로 삼음(땅 meta.json과 같음) + 시험 |
| L6 | 일광 절약 시간에 이름 시각이 한 시간 어긋날 수 있음 | 고침: PC 시계 날짜·시각 그대로 |
| L7 | 쓰다 꺼진 임시 파일이 남음 | 고침: 저장 때 치움 + 시험 |
| L8 | 주인 표시 이름 바꾸기 전 지우기(Windows) | 고침 |
| L9 | 사진에 3D 글자("마을로")가 찍힘 | 고침: 이 지역 3D 글자도 숨김(별명 포함) |
| L10 | 찍는 중 버튼이 꺼져 보이지 않음 | 그대로(화면이 숨겨진 두 프레임 동안이라 보이지 않음, 두 번 눌러도 막힘) |
| L11 | 알림 자리 250px 고정 | 그대로(섬·마당 버튼 판 너비 234 + 여백에 맞춤), 지역 바뀜에 따라 자리 되돌림을 더함 |
| L12 | 사진 보기 창 크기 | 고침: 다른 창과 같은 높이 620 |
| L13 | 첫 사진 전에 땅 id가 세이브에 없을 수 있음 | 고침: 첫 사진 전에 세이브 저장 |

## 7. 확인하지 못한 것 (PASS로 적지 않음)

- Windows exe 실행(이 환경은 Linux). 업그레이드 확인표 16단계는 Joon 몫.
- 새 곡·효과음의 실제 소리(W1부터 Joon 듣기 확인 기다림), 섬·마당·짓기의 손맛과 터치, 내장 그래픽에서의 색.
- 창을 내렸을 때 사진(두 프레임만 기다리므로, 그리지 않는 동안 찍으면 그 전 화면일 수 있음).

## 8. 설계와 다른 점

- 사진은 작품 파일(`creations/`)이 아니라 따로 `photos/`: 2.2.0이 모르는 작품 종류를 "망가진 작품"으로 보이는 것을 피함. 그래서 사진은 이름 바꾸기·마을 게시판·전시 가구 걸기가 없음.
- 옛 GIF 05·06(옆 시점)은 지우지 않음.

## 9. 다음 단계

- 3.0.0 커밋·푸시는 Joon "올리기" 뒤. GitHub Release(v3.0.0)는 Joon이 `../mind-quest-release/3.0.0/`로.
- 아직 기다리는 것: 배경음악 듣기 확인(W1), Windows 실기(확인표), GitHub Release v2.1.0·v2.2.0(Joon).
