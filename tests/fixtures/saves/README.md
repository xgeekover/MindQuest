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

다시 만드는 법(파일이 바뀌면 변환 테스트 기대값도 다시 봐야 한다):

```
git worktree add /tmp/wt110 c37324f
cp tools/golden/gen_golden.gd tools/golden/gen_impl.gd /tmp/wt110/tools/golden/   # 폴더가 없으면 만든다
godot --headless --path /tmp/wt110 --import
godot --headless --path /tmp/wt110 -s res://tools/golden/gen_golden.gd -- /tmp/out fresh mid complete band_changed corrupt
# 1.0.0: 3c76d34 워크트리에서 시나리오 from100
```

시각·무작위 문항 때문에 다시 만들면 바이트는 달라진다. 테스트는 바이트가 아니라 구조와 값의 보존을 비교한다.
