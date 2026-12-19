# 그래픽 개편 V5 보고서 — 다듬기·2.2.0 준비

- 작성일: 2026-12-19 · 기준 코드: V4 작업본(2.1.0 `a6cd3cc` 위, 커밋 안 함) · 승인: Joon "V5 시작"(2026-12-19)
- 판정: **조건부 완료**. 전체 테스트 실패 0, Linux 배포판·디버그판 SMOKE PASS, 2.2.0 묶음 준비 끝. Windows 실기는 Joon 확인 대기(§7).
- 시작 전 사본: `../mind-quest-snapshots/before-V5-2026-12-19.tar.gz`. 커밋·푸시·외부 배포 안 함.

## 1. 한 일

| 대상 | 내용 | 파일 |
|---|---|---|
| 버전 | 2.2.0으로 올림(저장 파일·시작 점검에 적히는 버전). Windows 내보내기 설정의 파일·제품 버전 칸도 2.2.0.0 | `project.godot`, `export_presets.cfg` |
| 성능 다시 재기 | perf_probe에 `--quality=0/1/2` 인자를 더해 그래픽 품질 낮음·보통·높음을 따로 쟀다(§3) | `tools/perf_probe_runner.gd` |
| 저장 호환 | 실제 2.1.0 소스(`a6cd3cc`)를 돌려 V2 꾸미기 값(새 무늬·장식 3칸)이 든 세이브를 읽고 다시 저장하게 한 고정 세이브를 만들고, 2.2.0이 그 결과를 읽는 시험을 더함 | `tools/golden/gen_look220_*.gd`, `tests/fixtures/saves/v2_look_v2*.json`, `tests/integration/test_save_220.gd` |
| README GIF | 6개 모두 새 그래픽으로 다시 찍음. GIF 1은 추천 모양 → 땋은 머리 → 치마를 고르는 장면. 파일이 커져(01이 11.8MB) 디더링을 끄고 다시 묶음 | `tools/gif_runner.gd`, `tools/make_gifs.sh`, `docs/gifs/` |
| README | 소개 문장, 상태 줄, GIF 1 설명, "2.2.0에서 생긴 것" 그림 4장(V1~V4) | `README.md` |
| 문서 | RELEASE_NOTES 2.2.0, INSTALL_GUIDE(2.2.0 zip 이름, 저장 호환, 꾸미기·그래픽 품질 조작, 그래픽 요구 사항), 업그레이드 확인표 13단계 | `RELEASE_NOTES.md`, `INSTALL_GUIDE.md`, `docs/visual/UPGRADE_CHECKLIST_2.2.0.md` |
| 그림 크기 | V3 확인 그림 PNG를 JPG로(9.4MB → 3.7MB). 저장소가 무거워지지 않게 | `docs/visual/screens/v3/` |
| 빌드·묶음 | Windows·Linux 배포판과 디버그판 4개, Windows zip과 SHA256SUMS, 릴리스 설명 | `../build/2.2.0/`, `../mind-quest-release/2.2.0/` |
| .uid 파일 | V1~V5에서 새로 만든 스크립트의 Godot `.uid` 파일 26개를 작업 폴더에 더함(2.1.0 저장소처럼 스크립트 옆에 둠). 지운 파일 없음 | 각 스크립트 옆 |

GIF 크기(MB): 01 5.46, 02 4.26, 03 0.68, 04 0.46, 05 1.31, 06 0.90.

## 2. 완료 기준 확인 (05 로드맵 V5)

| 기준 | 결과 | 근거 |
|---|---|---|
| 전체 테스트 실패 0 | 통과 | §4 |
| 배포판 SMOKE PASS | 통과(Linux) | §5. Windows exe는 이 환경에서 실행할 수 없다 |
| README GIF·스크린샷 새로 | 통과 | §1, GIF 프레임을 눈으로 확인 |
| RELEASE_NOTES·INSTALL_GUIDE 2.2.0, 업그레이드 확인표 | 통과 | §1 |
| 성능 전체 다시 재기 | 통과(넓게 보기는 일부 표본) | §3 |
| Windows 실기는 Joon 확인 대기로 표시 | 표시함 | §7, 확인표 |

## 3. 성능 (Xvfb·llvmpipe, 1280×720, perf_probe)

| 그래픽 품질 | 기본 확대(14) 최대 드로우콜 | 가장 넓게(30) 최대 드로우콜 | 노드 최대 |
|---|---|---|---|
| 낮음(MSAA 2배) | 165 | — | 782 |
| 보통(기본, MSAA 4배) | 169 | 230 | 782 |
| 높음(MSAA 4배) | 165 | 230 | 782 |

- 삼각형 최대: 기본 확대 약 24.2만, 가장 넓게 약 27.1만. 정적 메모리 최대 141MB.
- **가장 넓게(30) 측정은 일부 표본이다.** 세 품질을 동시에 돌리다 시간 제한에 걸려, 보통·높음은 37개 장면 중 20개까지만 잰 값이고 낮음은 재지 못했다. 드로우콜은 품질(안티에일리어싱)과 거의 상관이 없어서 V3에서 전체를 잰 최대 228과 같은 수준으로 본다.
- 소프트웨어 렌더러에서 잰 값이라 실제 그래픽 카드의 프레임 속도는 알 수 없다. 드로우콜·노드는 예산(300·800) 안이다.

## 4. 테스트

- 자동 테스트(/tmp 사본): **356개, 9,926검사, 실패 0.** 검증기 PASS, 경고 0.
- 새 테스트 `tests/integration/test_save_220.gd`(1개 10검사): 실제 2.1.0이 V2 꾸미기 값이 든 세이브를 읽고 코인을 바꿔 다시 저장한 파일(`v2_look_v2_after_210.json`)을 2.2.0이 읽으면, 머리 모양·옷 모양·무늬·장식 3칸·새 물건이 그대로이고 코인 변화(1175 → 1180)도 들어와 있다.
- 빌드는 테스트를 통과한 소스 그대로다(빌드 뒤 바뀐 것은 문서와 `.uid` 파일뿐, 스크립트·콘텐츠·에셋 변경 없음을 비교로 확인).

## 5. 빌드와 시작 점검

| 빌드 | 크기(바이트) | 시작 점검 |
|---|---|---|
| windows/MindQuest.exe | 115,309,096 | 이 환경에서 실행 불가 |
| windows-debug/MindQuest.exe | 109,334,056 | 이 환경에서 실행 불가 |
| linux/MindQuest.x86_64 | 86,592,296 | `SMOKE adventure version=2.2.0 worlds=3 stages=12 bosses=3`, `SMOKE PASS`, `debug=false`, 시험 방 없음 |
| linux-debug/MindQuest.x86_64 | 87,608,104 | 같은 줄, `SMOKE PASS`, `debug=true` |

두 빌드 모두 시설 8, 주제 87, 문제 1,464, 콘텐츠 팩 8개.

묶음 `../mind-quest-release/2.2.0/`:

| 파일 | SHA-256 |
|---|---|
| MindQuest.exe | `407343ac25a9cbcc81cfbf189d022a553443cd8659b728420d0512797287578e` |
| MindQuest-2.2.0-windows-x64.zip | `c3c17fc675aa673cf8f1d0a991cdb470d031e27327868921e1bb9f6ddc214583` |

zip 안: MindQuest.exe, RELEASE_NOTES.md, INSTALL_GUIDE.md, UPGRADE_CHECKLIST_2.2.0.md, THIRD_PARTY_NOTICES.md, licenses/OFL-nanumgothic.txt, licenses/OFL-jua.txt(2.1.0 묶음과 같은 구성). `릴리스_설명.md`는 GitHub Release 본문용.

## 6. 그래픽 개편 전체 정리 (V0~V5)

- 블록 캐릭터(V1), 꾸미기 화면과 상점 새 물건 8개(V2), 마을 블록 배경(V3), 지역·모험 블록 배경(V4), 2.2.0 준비(V5).
- 저장 형식 v2 그대로. 2.1.0 ↔ 2.2.0 양쪽으로 열고 다시 저장해도 새 값이 지워지지 않음(고정 세이브 시험 2쌍).
- 꾸미기는 성별 칸이 없고 머리 모양·피부색·옷 모양은 모두 무료. 광고·채팅·현금 결제·확률형 보상 없음, 인터넷 쓰지 않음.
- 고유 디자인 점검(docs/visual/07): 도트 그림 텍스처·풀 블록 옆면 무늬·블록 위 돌기·원통 머리·C자 손·다른 게임 기본 비율과 색을 쓰지 않음. 검증기에 다른 제품 이름 없음.

## 7. 미검증 (Joon 확인 대기)

- 실제 Windows 10/11 PC와 그래픽 카드에서 실행·모습·속도(확인 순서는 `UPGRADE_CHECKLIST_2.2.0.md`).
- 터치 화면, 고른 부품 이름을 읽어 주는 실제 소리(TTS).
- 아이들이 새 얼굴·머리 비율, 이름표가 보이는 거리, 새 땅 색을 어떻게 느끼는지.
- `MindQuest.exe` 파일 속성의 버전 칸은 비어 있다. 이 환경에는 exe 속성을 고치는 도구(rcedit)가 없어 내보내기에서 그 칸을 쓰지 않는다(2.1.0과 같음).
- 가장 넓게 본 마을 성능은 일부 표본(§3).

## 8. 다음

- Joon이 "올리기"라고 하면 2.2.0을 main에 커밋·푸시한다. GitHub Release v2.2.0은 Joon이 웹에서 `../mind-quest-release/2.2.0/` 파일로 만든다.
- 그래픽 개편 로드맵(V1~V5)은 여기서 끝난다.
