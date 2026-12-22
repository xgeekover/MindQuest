# PHASE M1 — 모험 섬 공방 바탕

- 계획: `docs/maker/PLAN_MAKER.md` M1. branch `feat/m1-maker-base`. 결정: ADR-023.
- 요청: Joon "네 진행해주세요. 다만 기존 기능에 영향이 없어야 해."(2026-12-22 17:36 KST, "M1을 기본안대로 시작할까요?"에 대한 답)

## 한 것

| 항목 | 내용 | 파일 |
|---|---|---|
| 공방 표 | 크기 32·48·64(높이 24), 시작 땅 3, 과목 4, 제목 낱말 40·40·10, 거리 종류 번호 12, 한도(섬 12개·채우기 4,096칸·되돌리기 20번), 공방 블록 판(처음 땅·기본 + 내 땅에서 연 블록, 단단한 바닥·묘목·순간이동 문 블록 뺌) | `scripts/domain/maker/maker_catalog.gd` |
| 섬 데이터 | 칸 바이트·시작 땅(빈 바다·평평한 풀밭·정해진 언덕 셋과 연못), 블록 땅으로 짓기 | `scripts/domain/maker/maker_map.gd` |
| 섬 파일 | .mqisle: 번호만 있는 형식, SHA-256, 길이-값 묶음, 엄격한 검사(ADR-023) | `scripts/domain/maker/maker_codec.gd` |
| 저장소 | `slot_N/maker/<id>.mqisle`, 원자적 쓰기·.old 되살리기·망가진 섬 하나만, 슬롯 지우기 | `scripts/infra/maker_store.gd`, `json_file_repository.gd`(두 줄), `save_repository.gd` |
| 세이브 | `maker` 칸(목록·번호), 읽기만으로 키를 만들지 않음 | `scripts/state/maker_slice.gd`, `game_state.gd`(두 줄) |
| 서비스 | 자동 로드 `Maker`: 문 열림(셈셈 들판 구역 1 등불), 목록·만들기·열기·저장·지우기 | `scripts/autoload/maker.gd`, `project.godot` |
| 지역·화면 | `MakerRegion`(맨 뒤에 등록): 목록 → 새 섬 → 만드는 판(카메라만, 놓기·빼기·채우기·비우기·되돌리기·저장, 오른쪽 누르면 빼기, 방향 단추·화살표 키·돌리기·확대·전체 보기). 나갈 때 바뀐 것은 저장. 마을 HUD는 숨김 | `scripts/world/maker/maker_region.gd`, `maker_ui.gd`, `main.gd`(세 줄) |
| 마을 | 공방 문 (-12, 24)(블록 장난감 모양 새 문, 닫히면 밧줄과 "섬에서 첫 등불을 켜면 열려요"), 돌아오면 문 앞에 섬 | `scripts/world/town_world.gd`, `town_region.gd` |

## 기존 기능 영향

- 섬 탐험·보스 마당·내 땅·내 집·작품 보관함 코드는 바꾸지 않았다. 내 땅 가방·블록·코인을 쓰지 않는다(시험으로 확인).
- 바꾼 기존 파일은 연결부만: `main.gd`(지역 등록 1줄, HUD 숨김 조건 1개), `town_world.gd`(공방 문, 나무·덤불이 문 자리를 비움), `town_region.gd`(돌아오는 자리), `game_state.gd`·저장소(새 칸·새 저장소), `project.godot`(자동 로드 1줄).
- 마을 그리기 호출: 156 → 158(공방 문·이름표). 같은 자리에서 잰 값, llvmpipe.
- 기존 시험 하나를 고쳤다: `test_regions`의 "보이는 지역 목록"에 공방(`maker`)을 맨 뒤에 더함(지역이 하나 늘었기 때문).

## 시험

| 시험 | 내용 |
|---|---|
| `tests/unit/test_maker_codec.gd` | 표(낱말 수·숫자/주소 없음·제목·블록 판), 시작 땅 셋(크기별·무작위 없음), 블록 땅과 같음, 왕복(크기 3 × 땅 3, 거리 포함), 거절 19가지(짧음·앞뒤 표·확인값·너무 큼·크기·높이·메타·제목·표시·막는 블록·모르는 블록·거리 종류 0/99·판 밖·남는 바이트·칸 수·묶음 개수 0/넘침), 무작위 바이트 300개·잘린 파일·한 바이트 바뀐 파일 모두 거절 |
| `tests/unit/test_maker_store.gd` | id 규칙, 쓰기·읽기·목록·지우기, 덮어쓰기, .old 되살리기, 망가진 파일은 그 섬만·지우지 않음, 받은 섬 폴더까지 슬롯 지우기 |
| `tests/integration/test_maker_m1.gd` | 실제 main.tscn: 문 닫힘 → 첫 등불 → 열림, 들어가면 HUD 숨김·목록·새 섬·연 블록만 판에, 놓기·빼기·채우기·비우기·판 밖·너무 큰 상자·되돌리기 20번·화면 누르기(채우기 두 칸), 저장·목록으로 가면 저장·다시 열기, 12개 한도·망가진 섬·두 번 확인 지우기, 마을로·문 앞, 다시 불러오기, maker 키 없는 프로필, 슬롯 지우기 |

## 검증

- `bash tools/run_tests.sh`와 같은 전체 실행(`godot --headless -s res://tests/run_tests.gd`): **644개 테스트 · 13,780 검사 · 실패 0**.
- 캡처: `tools/capture_m1.gd` → `docs/maker/screens/m1/`(마을 문·목록·새 섬·만드는 판·전체 보기, perf_m1.txt).

## 미검증

- Windows 실기(손맛·마우스·터치). llvmpipe 측정값은 비교용.
- 블록 판 이름이 긴 블록은 단추에서 잘려 보일 수 있다(판을 넓힘, M6에서 다시 봄).
