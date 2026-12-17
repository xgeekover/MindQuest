# MIND QUEST 프로젝트 상태

- 기준일: 2026-12-17
- 버전: 1.1.0 (문항 1,304개, 단축키 대신 화면 버튼. 1.0.0은 GitHub 릴리스로 공개됨)
- 엔진: Godot 4.8-stable, GDScript, Compatibility(OpenGL 3.3) 렌더러

## 한눈에 보기

| Phase | 내용 | 판정 | 근거 |
|---|---|---|---|
| 0 | 요구사항·GDD·교육과정·아키텍처·ERD·UI/UX 문서, ADR 6건 | PASS | docs/00~05, docs/adr |
| 1 | 마을·카메라·이동·NPC·시설 진입 | PASS | test_ui_smoke, 스크린샷 05~08 |
| 2 | 학습·미션·난이도·힌트·보상·저장 | PASS | test_rules, test_game_loop, test_save_flow |
| 3 | 수학 아카데미·디지털 센터 + 미니게임 8종 | PASS | test_minigames, test_math_generator, 스크린샷 18~19 |
| 4 | 성장·가방·업적·상점·마을 발전·도감·진도 | PASS | test_josa_shop, test_ui_smoke, 스크린샷 22~27 |
| 5 | 과학·도서관·박물관·공방 + 활동 6종 | PASS | test_content(79주제 전체 풀이), 스크린샷 12~17, 20~21 |
| 6 | UI/UX·애니메이션·사운드·접근성·튜토리얼 | PASS (부분 미검증 1건) | 스크린샷 28~30. 소리 읽어주기(TTS)는 이 환경에 음성 엔진이 없어 실제 발화는 확인 못 함(Q-04) |
| 7 | 통합 테스트·성능·안정화 | PASS | 51개 테스트 2,840검사 실패 0, 드로우콜 177·상점 창 244(목표 300 이하, 1.1.0에서 재확인), TEST_REPORT.md |
| 8 | Windows 빌드·실행 검증·문서·릴리스 준비 | 부분 검증 | Windows exe 생성 완료. 실제 Windows 실행은 미검증(Q-02). 같은 소스의 Linux 빌드는 실행 점검 PASS |

"부분 검증"은 실행으로 확인하지 못한 항목이 남았다는 뜻이다. 확인하지 않은 것을 PASS로 적지 않았다.

## 산출물

| 항목 | 위치 |
|---|---|
| Windows 실행 파일 | `../build/windows/MindQuest.exe` (114,312,552바이트, SHA-256 `e74448a62e2713d7267c9a16dd3921fde89de0bfaaea8b82de145db5e0494f15`) |
| Linux 실행 파일(검증용) | `../build/linux/MindQuest.x86_64` (85,595,752바이트, SHA-256 `12321b12f701b9ef5fe63aa2b81cc87b0b63276212564e868e58fda5b1c5934a`) |
| 소스 | `scripts/`, `scenes/`, `content/`, `assets/`, `project.godot`, `export_presets.cfg` |
| 콘텐츠 원본(작성 스크립트) | `tools/authoring/q_*.py`, `tools/build_static_content.py` |
| 설계 문서 | `docs/00_REQUIREMENTS.md` ~ `docs/05_UI_UX.md`, `docs/adr/` |
| Phase 보고서 | `docs/phase-reports/` |
| 테스트 결과 | `TEST_REPORT.md` |
| 설치 안내 | `INSTALL_GUIDE.md` |
| 릴리스 노트 | `RELEASE_NOTES.md` |
| 결정·질문·백로그 | `DECISION_REGISTER.md`, `OPEN_QUESTIONS.md`, `MVP_FEATURE_BACKLOG.md` |

## 규모

- 시설 6곳, 주제 79개(학년군 1~2 / 3~4 / 5~6), 문항 은행 1,304개(생성기 없는 65주제 × 20문항 등) + 수학 절차 생성 14주제
- 도감 카드 79장, 아이템 30종, 업적 26개, 미션 10개, 주민 10명
- 미니게임 8종 + 학습 활동 3종 + 창작 활동 3종 = 14종
- 코드: GDScript 68파일, 테스트 10파일, 도구(Python·GDScript) 포함 약 1만 3천 줄

## 남은 위험

1. 실제 Windows 10/11 PC에서 실행해 보지 않았다(Q-02). 설치 안내에 직접 점검하는 방법을 적어 두었다.
2. 교사 검수를 받지 않았다(Q-01). 1.1.0에서 작성자·검토자가 두 번 사실 검토해 정답 오류는 찾지 못했지만, 학년 배치 일부는 판단을 보류했다.
3. 실행 파일에 코드 서명이 없어 Windows SmartScreen 경고가 뜰 수 있다(Q-05).

## 지키지 않은 규칙 / 하지 않은 일

- Git push는 사용자가 승인할 때만 함. GitHub 릴리스는 사용자가 웹에서 직접 만듦(이 세션은 릴리스 API 사용이 막혀 있음).
- 외부 배포(스토어·웹 게시) 하지 않음.
- 유료 결제·광고·자유 채팅·확률형 아이템 없음.
