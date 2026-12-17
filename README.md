# MIND QUEST

초등 1~6학년을 위한 Windows용 3D 아이소메트릭 교육 어드벤처. 꺼진 마을 MIND TOWN을 돌아다니며 수학·과학·국어·사회·디지털·예술 시설을 공부로 다시 밝힌다.

- 엔진: Godot 4.8-stable, GDScript, Compatibility(OpenGL 3.3) 렌더러
- 오프라인 전용. 광고·채팅·현금 결제·확률형 아이템 없음
- 상태: 1.1.0 (문항 1,304개로 확대, 단축키 대신 화면 버튼). 자세한 판정은 [PROJECT_STATUS.md](PROJECT_STATUS.md)

## 화면 미리보기

실제 게임을 실행해 녹화한 화면이다(Linux, OpenGL 3.3 렌더러, 1280×720을 줄여 저장. Windows 빌드와 같은 프로젝트). 마우스 커서는 녹화용으로 그려 넣은 것이다.

### 1. 시작하기: 이름·학년·옷 색을 고르고 마을로

![새로 시작하기](docs/gifs/01_start.gif)

### 2. 마을 돌아다니기: 땅 클릭이나 WASD·방향키로 이동, 왼쪽 카메라 버튼으로 회전

![마을 탐험](docs/gifs/02_town.gif)

### 3. 공부하기: 과학 연구소에서 문제 풀기(맞힐 때와 틀릴 때)

틀려도 코인을 빼앗지 않고, 해설을 보여 준다.

![문제 풀기](docs/gifs/03_study.gif)

### 4. 시설 복구: 별을 모으면 꺼진 수학 아카데미에 불이 켜지고 꾸며진다

녹화를 짧게 하려고 별을 스크립트로 채웠다. 실제 게임에서는 문제를 풀어 별을 모은다.

![시설 복구](docs/gifs/04_restore.gif)

## 폴더 구조

```
mind-quest/
├─ project.godot, export_presets.cfg
├─ scenes/main.tscn            진입 장면
├─ scripts/
│  ├─ domain/                  게임 규칙(순수 로직): 채점, 난이도, 보상, 수학 생성기
│  │                           + 저장소 인터페이스(save_repository)와 JSON 구현(json_file_repository: 원자적 쓰기, 백업)
│  ├─ autoload/                서비스: Game(저장), Content, Learning, Missions, Progression, Achievements, Settings, Audio, Tts, EventBus
│  ├─ world/                   3D 마을, 플레이어, 카메라, NPC, 시설
│  ├─ ui/                      화면, 메뉴 창, 미니게임·활동 UI, 테마
│  └─ main.gd                  화면 전환
├─ content/                    교육 콘텐츠·아이템·미션 JSON (게임이 읽는 파일)
├─ assets/                     글꼴(OFL), 소리(코드로 합성한 WAV)
├─ tests/                      헤드리스 단위·통합 테스트
├─ tools/                      콘텐츠 작성·검증, 소리 생성, 화면 캡처, 성능 측정
└─ docs/                       요구사항, 기획, 교육과정, 아키텍처, ERD, UI/UX, ADR, Phase 보고서
```

## 개발

Godot 4.8 실행 파일이 `godot`라는 이름으로 PATH에 있어야 한다.

```bash
# 테스트(콘텐츠 검증 + 헤드리스 테스트 전체)
bash tools/run_tests.sh
bash tools/run_tests.sh ui_smoke      # 이름에 ui_smoke가 들어간 테스트만

# 문항 수정: tools/authoring/q_<시설>.py 를 고친 뒤
cd tools/authoring && python3 q_math.py <프로젝트 경로>
python3 tools/validate_content.py --build   # 도감 병합 + 검증

# 화면 캡처(30장), 성능 측정 (Linux는 Xvfb 필요)
xvfb-run -s "-screen 0 1280x720x24" godot --rendering-driver opengl3 --path . -s res://tools/capture.gd -- /tmp/shots
xvfb-run -s "-screen 0 1280x720x24" godot --rendering-driver opengl3 --path . -s res://tools/perf_probe.gd

# README용 GIF 다시 만들기 (xvfb-run, ffmpeg 필요) → docs/gifs/
bash tools/make_gifs.sh

# Windows 빌드(내보내기 템플릿 4.8.stable 필요)
godot --headless --path . --export-release "Windows Desktop" ../build/windows/MindQuest.exe
```

## 문서

| 문서 | 내용 |
|---|---|
| [docs/00_REQUIREMENTS.md](docs/00_REQUIREMENTS.md) | 기능·비기능 요구사항, 품질 게이트 |
| [docs/01_GDD.md](docs/01_GDD.md) | 게임 기획 |
| [docs/02_CURRICULUM.md](docs/02_CURRICULUM.md) | 시설·학년군별 주제, 내용 검토 결과 |
| [docs/03_ARCHITECTURE.md](docs/03_ARCHITECTURE.md) | 계층 구조 |
| [docs/04_ERD.md](docs/04_ERD.md) | 저장 데이터 구조 |
| [docs/05_UI_UX.md](docs/05_UI_UX.md) | 화면 설계, 접근성 |
| [docs/adr/](docs/adr) | 결정 기록 6건(엔진, 렌더러, 저장, 콘텐츠·난이도, 아동 안전, 조명·드로우콜) |
| [docs/phase-reports/](docs/phase-reports) | Phase 0~8 보고서 |
| [TEST_REPORT.md](TEST_REPORT.md) | 테스트·성능·빌드 결과 |
| [INSTALL_GUIDE.md](INSTALL_GUIDE.md) | Windows 설치와 실행 점검 |
| [RELEASE_NOTES.md](RELEASE_NOTES.md) | 1.1.0·1.0.0 변경 내용, 알려진 문제 |
| [DECISION_REGISTER.md](DECISION_REGISTER.md), [OPEN_QUESTIONS.md](OPEN_QUESTIONS.md), [MVP_FEATURE_BACKLOG.md](MVP_FEATURE_BACKLOG.md) | 결정, 열린 질문, 백로그 |
| [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md) | 라이선스 고지(배포 시 함께 전달) |
