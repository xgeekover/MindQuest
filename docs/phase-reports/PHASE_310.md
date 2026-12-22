# 3.1.0 마무리 보고서 — X1~X4 묶기

- 작성일: 2026-12-20 · 기준 코드: 3.0.0(`e9c0c0b`) 위 X1~X4 작업본(커밋 안 함)
- 요청: Joon 2026-12-20 07:31 KST "3.1.0 마무리 시작"
- 판정: **조건부 완료**. 시험·빌드·시작 점검·3.0.0 오가기는 통과. Windows exe 실행과 손맛은 Joon 확인 대기.
- 시작 전 사본: `../mind-quest-snapshots/before-3.1.0-2026-12-20.tar.gz`.
- 올림: Joon "올리기"(2026-12-20 07:55 KST) → main `0e1a78c`(145개 파일, 빠졌던 37개 포함, GitHub에서 build 폴더 파일 확인). GitHub Release v3.1.0은 Joon.

## 1. 한 일

| 항목 | 내용 | 파일 |
|---|---|---|
| 버전 | 3.1.0(저장 파일·시작 점검), Windows 파일·제품 버전 칸 3.1.0.0 | `project.godot`, `export_presets.cfg` |
| 움직이는 그림 | 08 들고 쌓기, 09 물건 그림, 10 카드 모양 창 새로 녹화. 01~07도 3.1.0으로 다시(용량은 3.0.0과 거의 같음, 10개 합 19MB) | `tools/gif_runner.gd`, `tools/make_gifs.sh`, `docs/gifs/` |
| 문서 | README 3.1.0 절·GIF 8~10, 릴리스 노트 3.1.0, 설치 안내(3.1.0 zip·설정 파일), 확인표 14단계, PROJECT_STATUS | `README.md`, `RELEASE_NOTES.md`, `INSTALL_GUIDE.md`, `docs/world3d/UPGRADE_CHECKLIST_3.1.0.md` |
| 저장소 빠진 파일 | `.gitignore`의 `build/`가 이름이 build인 모든 폴더를 빼서, 3.0.0 커밋에 `scripts/world/build`·`scripts/domain/build`·`content/packs/build`·`tools/build`(37개 파일)가 없었다. 맨 위 빌드 폴더만 빼도록 `/build/`로 고침. 시험 `test_gitignore_keeps_source_dirs`를 더함(옛 규칙으로 되돌리면 실패함을 확인) | `.gitignore`, `tests/unit/test_static_guards.gd` |
| 배포 묶음 | Windows zip(실행 파일·릴리스 노트·설치 안내·확인표·라이선스), SHA256SUMS, GitHub Release 본문 | `../mind-quest-release/3.1.0/` |

## 2. 3.0.0과 호환

- 세이브: 3.0.0 대비 저장·불러오기·세이브 이전 코드와 콘텐츠가 바뀌지 않음(소스 비교: 바뀐 것은 UI·설정·지역 화면·`main.gd`의 창 다시 칠하기 두 줄). 세이브 형식 v2 그대로.
- 설정 파일: 3.0.0 배포판(`../build/3.0.0/linux/`)이 3.1.0 설정 파일(`[keys]`·`[build]` 칸 포함)로 시작 점검 PASS, 파일을 건드리지 않음. 3.1.0 배포판이 3.0.0 설정 파일(읽어 주기 값 포함)로 시작 점검 PASS.
- 알려진 점: 3.0.0은 설정을 저장할 때 자기 칸만 쓴다. 3.0.0에서 설정을 바꾸면 3.1.0의 키 설정·멀리 짓기가 처음 값으로 돌아간다(게임 기록은 그대로). 확인표·릴리스 노트에 적음.

## 3. 확인

| 항목 | 결과 | 근거 |
|---|---|---|
| 전체 시험 | 530개 12,348검사 실패 0 | /tmp 사본 `run_tests.gd`. 첫 실행에서 새 시험이 `__pycache__/`(어디서든 빼는 캐시)를 잡아 1개 실패 → 캐시 폴더는 건너뛰게 고치고 다시 전체 실패 0 |
| 콘텐츠 검사 | PASS · 경고 0 | `tools/validate_content.py` |
| 올릴 파일만으로 | 다음 커밋이 될 파일(37개 더해짐, 실행 파일·zip 없음)만 따로 꺼내 가져오기: 스크립트 오류 없음 | 버리는 사본 `/tmp/repocheck`(진짜 저장소 사본은 그대로) |
| Linux 배포판 | SMOKE PASS, `version=3.1.0 ... islands=3`, debug=false | `../build/3.1.0/linux/` |
| Linux 디버그판 | SMOKE PASS, debug=true | `../build/3.1.0/linux-debug/` |
| Windows 배포판·디버그판 | 만들기만 함(이 환경에서 실행 못 함) | `../build/3.1.0/windows*/` |
| GIF | 10개 녹화 모두 버튼 찾음, 새 3개 프레임 눈으로 확인 | `docs/gifs/` |

## 4. 배포 묶음

| 파일 | SHA-256 |
|---|---|
| MindQuest.exe | `e48deae288c8690629aa860bc4f9d5d7548ca40c842d762dfbd460e8710c6574` |
| MindQuest-3.1.0-windows-x64.zip | `29e406a2f6bf6de4608ebd71dcaafb35b934ab0dfd05c440a43819f6262d4b0b` |

zip 안: MindQuest.exe, RELEASE_NOTES.md, INSTALL_GUIDE.md, UPGRADE_CHECKLIST_3.1.0.md, THIRD_PARTY_NOTICES.md, licenses/OFL-nanumgothic.txt, licenses/OFL-jua.txt. `릴리스_설명.md`는 GitHub Release 본문용. exe 파일 속성 버전 칸은 비어 있음(3.0.0과 같음).

## 5. 다음 (Joon 몫·승인)

- "올리기"를 주시면 3.1.0을 main에 커밋·푸시(이때 3.0.0에서 빠진 37개 파일이 함께 들어감). GitHub Release v3.1.0은 Joon이 `../mind-quest-release/3.1.0/`로.
- Windows에서 확인표 14단계(특히 내 집 화면 깨짐이 고쳐졌는지).
