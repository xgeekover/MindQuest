# 고정 샘플 세이브 (골든 파일)

세이브 v2 변환을 검사하는 기준 파일이다. **손으로 쓰지 않았다.** 실제 옛 버전 코드로 헤드리스 생성했다(2026-12-17).

| 파일 | 만든 코드 | 내용 |
|---|---|---|
| v1_fresh.json | 1.1.0 (`c37324f`) | 막 만든 캐릭터, 튜토리얼 전 |
| v1_mid.json | 1.1.0 | 튜토리얼 완료, main_index 4, 시설 3곳 1단계, 장식 3개, 강아지 펫·모자 착용, 미니게임·만들기 1회 |
| v1_complete.json | 1.1.0 | main_index 10, 여섯 시설 3단계, answer_log 500건, 아이템 21개, 장식 8자리, 미니게임 14종 |
| v1_band_changed.json | 1.1.0 | 학년군 1에서 시작해 3으로 바꾼 기록 |
| v1_from_100.json | 1.0.0 (`3c76d34`) | v1_mid와 같은 시나리오 |
| v1_corrupt_main.json + .bak.json | 1.1.0 | 본 파일이 쓰다 끊김(파싱 실패), 백업은 정상 |
| v2_future_keys.json | 2.0.0 변환기 | v1_mid를 v2로 바꾼 뒤 모르는 키를 더함 |
| v3_future.json | 2.0.0 변환기 | v2 문서에 `schema_version: 3`, `app.min_reader: 3` |
| v2_200_mid.json | 2.0.0 (`6ce6ed0`) | 2.0.0에서 만든 중간 진행 세이브(모험 키 없음). A4 이음 테스트 기준(2026-12-18) |
| v2_adventure_partial.json | 2.0.0 + A4 모험 키 | v2_200_mid에 `adventure`(w1 열림, 첫 스테이지 별 2개·2번 깸·도감 카드 안 주움, 보스 미완, assist 기본값 null)를 더한 문서 |
| v2_adventure_partial_after_200.json | 2.0.0 (`6ce6ed0`) | 위 문서를 2.0.0이 읽고 코인 5를 더해 저장한 결과. 2.0.0이 모르는 `adventure` 키를 지우지 않는지 확인 |
| v2_look_v1.json | 2.1.0 생성기 | v2_adventure_partial에 블록 캐릭터 새 아바타 키(머리 모양·얼굴·옷 모양·장식 칸, 그래픽 개편 V1)를 더한 문서 |
| v2_look_v1_after_210.json | 2.1.0 (`a6cd3cc`) | 위 문서를 2.1.0이 읽고 코인 5를 더하고 머리색을 바꿔 저장한 결과. 2.1.0이 모르는 새 아바타 키를 지우지 않는지 확인(VT-02) |
| v2_look_v2.json | 2.1.0 생성기 | v2_adventure_partial에 V2 옷 무늬·새 장식(아바타 칸 4개와 가방 물건 4개)을 더한 문서(V5, 2.2.0) |
| v2_build_w2.json | 2.2.0 생성기 | v2_look_v2_after_210에 내 땅 `build` 칸(땅 id·가방(모르는 블록 id 포함)·연 종류·마지막 자리·묘목·모르는 하위 키)을 더한 문서(W2) |
| v2_build_w2_after_220.json | 2.2.0 (`09cf613`) | 위 문서와 `land/` 폴더(../land_w2)를 둔 슬롯을 2.2.0이 읽고 코인 5를 더해 저장한 결과. `build` 칸과 `land/` 파일(md5)이 그대로인지 2.2.0 실행에서 확인. 생성기 `tools/golden/gen_build220_fixtures.gd` |
| v2_look_v2_after_210.json | 2.1.0 (`a6cd3cc`) | 위 문서를 2.1.0이 읽고 코인 5를 더해 저장한 결과. 2.1.0이 모르는 무늬·장식 물건과 칸을 지우지 않는지 확인. 생성기 `tools/golden/gen_look220_fixtures.gd` |

| v2_330_mid.json | 3.3.0 (`88717a4`) | 3.3.0에서 만든 중간 진행(퀴즈 4문제, 탐험 w1 첫 스테이지, 공방 섬 목록 1개). 학년·복습 상자·설계 과제·공방 주제 없음(Q7) |
| v2_340_new.json | 3.4.0 코드 | 위 문서를 지금 코드가 읽고 학년 4·복습 항목 3개·복습 숲 날짜·설계 과제(고름 fence16, 끝냄 area12)·공방 연습 주제(m2_muldiv)를 더해 저장 |
| v2_340_after_330.json | 3.3.0 (`88717a4`) | 위 문서를 3.3.0이 읽고 코인 5를 더해 저장한 결과. 3.3.0이 새 키를 지우지 않는지 확인. 생성기 `tools/golden/gen_340_fixtures.gd` |

다시 만드는 법(파일이 바뀌면 변환 테스트 기대값도 다시 봐야 한다):

```
git worktree add /tmp/wt110 c37324f
cp tools/golden/gen_golden.gd tools/golden/gen_impl.gd /tmp/wt110/tools/golden/   # 폴더가 없으면 만든다
godot --headless --path /tmp/wt110 --import
godot --headless --path /tmp/wt110 -s res://tools/golden/gen_golden.gd -- /tmp/out fresh mid complete band_changed corrupt
# 1.0.0: 3c76d34 워크트리에서 시나리오 from100
```

시각·무작위 문항 때문에 다시 만들면 바이트는 달라진다. 테스트는 바이트가 아니라 구조와 값의 보존을 비교한다.

A4 모험 세이브 3개(2026-12-18)는 2.0.0 코드로 만든다:

```
mkdir -p /tmp/wt200 && git -C <저장소 사본> archive 6ce6ed0 | tar -x -C /tmp/wt200
cp tools/golden/gen_impl.gd tools/golden/gen_adv_fixtures.gd tools/golden/gen_adv_impl.gd /tmp/wt200/tools/golden/
godot --headless --path /tmp/wt200 --import
godot --headless --path /tmp/wt200 -s res://tools/golden/gen_adv_fixtures.gd -- /tmp/advfx
```


V1 블록 캐릭터 세이브 2개(2026-12-19)는 2.1.0 코드로 만든다:

```
mkdir -p /tmp/wt210 && git -C <저장소 사본> archive a6cd3cc | tar -x -C /tmp/wt210
cp tools/golden/gen_look_fixtures.gd tools/golden/gen_look_impl.gd /tmp/wt210/tools/golden/
cp tests/fixtures/saves/v2_adventure_partial.json /tmp/lookfx_in.json
godot --headless --path /tmp/wt210 --import
godot --headless --path /tmp/wt210 -s res://tools/golden/gen_look_fixtures.gd -- /tmp/lookfx /tmp/lookfx_in.json
```


W2 내 땅 세이브 2개와 땅 폴더(2026-12-19):

```
# 1) 지금 코드로 땅 폴더(../land_w2: meta.json·기둥 파일 2개·land_blocks.json 기대값)
godot --headless --path . -s res://tools/golden/gen_build_land.gd -- /tmp/w2fx
# 2) 2.2.0 코드로 build 칸 세이브와 다시 저장한 결과
mkdir -p /tmp/wt220 && git -C <저장소 사본> archive 09cf613 | tar -x -C /tmp/wt220
cp tools/golden/gen_build220_fixtures.gd tools/golden/gen_build220_impl.gd /tmp/wt220/tools/golden/
godot --headless --path /tmp/wt220 --import
godot --headless --path /tmp/wt220 -s res://tools/golden/gen_build220_fixtures.gd -- /tmp/w2fx220 tests/fixtures/saves/v2_look_v2_after_210.json /tmp/w2fx/land
```

2026-12-19 실행 결과: `BUILD written_by 2.2.0 build kept true LAND kept true files 3 coins 1180->1185`.
같은 날 2.2.0의 `delete_slot`으로 그 슬롯을 지우면 세이브 파일은 지워지고 `land/` 폴더는 남는 것도 확인했다(`land after 2.2.0 delete: true`) — 그래서 지금 코드는 `land/meta.json`의 땅 id를 세이브와 맞춰 본다(test_build_save).
