extends "res://tests/test_case.gd"
## 모험 모드 A4: 저장 칸(AdventureSlice)·퀘스트 조건(adv_stage·adv_boss)·보상 표·구름 장화 도달 검사·보스 게이지 데이터.
## 화면 없이 규칙만 본다. 실제 화면 흐름은 tests/integration/test_adventure_a4.gd.

const FIX := "res://tests/fixtures/saves"


func _fixture(name: String) -> Dictionary:
	return JsonUtil.normalize(JSON.parse_string(FileAccess.get_file_as_string("%s/%s.json" % [FIX, name])))


func test_slice_reads_do_not_create_keys() -> void:
	var st := GameState.new({"schema_version": 2})
	var a := st.adventure
	eq(a.worlds(), [], "빈 세계 목록")
	ok(not a.is_world_open("w1"))
	eq(a.stage("w1_s1"), {}, "기록 없음")
	ok(not a.is_cleared("w1_s1"))
	eq(a.stars_of("w1_s1"), [false, false, false])
	eq(a.cleared_ids(), [])
	eq(a.bosses(), [])
	eq(a.assist_setting(), null, "도움 모드 설정 없음 → 학년군 기본값")
	ok(not st.doc.has("adventure"), "읽기만 해서는 adventure 키를 만들지 않음")


func test_slice_record_merges_stars_and_counts() -> void:
	var st := GameState.new({"schema_version": 2})
	var a := st.adventure
	ok(a.open_world("w1"), "처음 열면 true")
	ok(not a.open_world("w1"), "두 번째는 false")
	eq(a.worlds(), ["w1"])
	var first := a.record_clear("w1_s1", {"goal": true, "shards": false, "friends": true, "shards_got": 9})
	ok(first, "처음 깸")
	eq(a.stars_of("w1_s1"), [true, false, true])
	var again := a.record_clear("w1_s1", {"goal": true, "shards": true, "friends": false, "shards_got": 6})
	ok(not again, "두 번째는 처음이 아님")
	eq(a.stars_of("w1_s1"), [true, true, true], "별은 한 번 받으면 남고 합쳐짐")
	eq(a.star_count("w1_s1"), 3)
	var rec := a.stage("w1_s1")
	eq(int(rec["clears"]), 2, "깬 횟수")
	eq(int(rec["best_shards"]), 9, "최고 빛 조각은 줄지 않음")
	eq(bool(rec["codex"]), false, "카드는 아직")
	eq(a.cleared_ids(), ["w1_s1"])
	ok(a.take_codex("w1_s1"), "카드 처음 줍기")
	ok(not a.take_codex("w1_s1"), "두 번은 안 됨")
	ok(a.take_codex("w1_s2"), "깨기 전에 주운 카드도 기록")
	ok(not a.is_cleared("w1_s2"), "카드만 주웠다고 깬 것은 아님")
	ok(a.mark_boss("w1"))
	ok(not a.mark_boss("w1"))
	ok(a.boss_done("w1"))
	a.set_assist(true)
	eq(a.assist_setting(), true)
	# 저장 문서 모양(docs/adventure/02 A4 메모)
	var doc: Dictionary = st.doc["adventure"]
	eq(doc.keys().size(), 4, "worlds·stages·bosses·assist 네 키")
	for k in ["worlds", "stages", "bosses", "assist"]:
		ok(doc.has(k), "키 %s" % k)


func test_condition_adv_stage_and_boss() -> void:
	ok(ConditionEval.IMPLEMENTED.has("adv_stage") and ConditionEval.IMPLEMENTED.has("adv_boss"), "새 조건 둘 구현")
	var st := GameState.new({"schema_version": 2})
	var c1 := {"type": "adv_stage", "id": "w1_s1"}
	var c2 := {"type": "adv_boss", "world": "w1"}
	ok(not ConditionEval.evaluate(c1, st.quest_context(), {}), "안 깼으면 거짓")
	ok(not ConditionEval.evaluate(c2, st.quest_context(), {}))
	st.adventure.record_clear("w1_s1", {"goal": true})
	st.adventure.mark_boss("w1")
	ok(ConditionEval.evaluate(c1, st.quest_context(), {}), "깨면 참")
	ok(ConditionEval.evaluate(c2, st.quest_context(), {}), "보스와 친구면 참")
	ok(not ConditionEval.evaluate({"type": "adv_stage", "id": "w1_boss"}, st.quest_context(), {}), "다른 스테이지는 거짓")


func test_reward_table_od_a10() -> void:
	# OD-A10 A: 처음 깨면 코인 10, 다시 깨면 코인 0(경험치만)
	eq(AdventureRewards.stage(true), {"exp": 30, "coins": 10})
	eq(AdventureRewards.stage(false), {"exp": 10, "coins": 0})
	eq(AdventureRewards.boss(true), {"exp": 60, "coins": 20})
	eq(AdventureRewards.boss(false), {"exp": 10, "coins": 0})


func test_boss_gauge_data_matches_rules() -> void:
	var e := Content.adv_enemy("mungesem")
	ok(not e.is_empty(), "보스 정의")
	for band in [1, 2, 3]:
		eq(int(e["boss"]["gauge"][str(band)]), BossRules.gauge_for(band),
			"학년군 %d 게이지 = 규칙 값" % band)


func _cell(grid: StageGrid, col: int, row: int) -> Vector2i:
	var f := grid.cell_to_feet(col, row)
	return Vector2i(floori(f.x), roundi(f.y))


func test_codex_ledge_needs_boots() -> void:
	var st := Content.adv_stage("w1_s1")
	var grid := StageGrid.parse(st["rows"])
	var start := _cell(grid, int(st["spawn"][0]), int(st["spawn"][1]))
	var goal := _cell(grid, int(st["goal"][0]), int(st["goal"][1]))
	var card := Vector2i(-1, -1)
	for row in st["rows"].size():
		var col := String(st["rows"][row]).find("C")
		if col >= 0:
			card = _cell(grid, col, row)
	ok(card.x >= 0, "카드 칸 %s" % card)
	for assist in [false, true]:
		var t0 := Time.get_ticks_msec()
		ok(Reachability.check(grid, start, goal, assist, 1, false)["ok"], "장화 없이 큰 등불까지 감(도움 %s)" % assist)
		ok(Reachability.check(grid, start, goal, assist, 1, true)["ok"], "장화 신고도 큰 등불까지 감(도움 %s)" % assist)
		ok(not Reachability.check(grid, start, card, assist, 0, false)["ok"], "장화 없이는 카드 턱에 못 오름(도움 %s)" % assist)
		var r := Reachability.check(grid, start, card, assist, 0, true)
		ok(r["ok"], "구름 장화로 카드 턱에 오름(도움 %s, %dms)" % [assist, Time.get_ticks_msec() - t0])


func test_double_jump_macros_only_with_boots() -> void:
	var n0 := Reachability.macros(false).size()
	var n1 := Reachability.macros(false, true).size()
	ok(n1 > n0, "장화가 있으면 묶음이 늘어남 %d → %d" % [n0, n1])
	var m: Dictionary = Reachability.macros(false, true)[-1]
	var j2 := int(m["jump2"])
	ok(Reachability.macro_input(m, 0) & PlatformerMotor.IN_JUMP_PRESSED, "첫 걸음에 누름")
	ok(not (Reachability.macro_input(m, j2 - 1) & PlatformerMotor.IN_JUMP_HELD), "두 번째 누르기 바로 앞은 뗌")
	ok(Reachability.macro_input(m, j2) & PlatformerMotor.IN_JUMP_PRESSED, "공중에서 한 번 더 누름")
	# 같은 땅에서 장화 높이: 3칸 턱(장화 없이 못 오르는 높이)
	var ledge := StageGrid.parse(["........", "....###.", "........", "........", "########"])
	ok(not Reachability.check(ledge, Vector2i(1, 1), Vector2i(5, 4), false, 0, false)["ok"], "3칸 턱은 장화 없이 막힘")
	ok(Reachability.check(ledge, Vector2i(1, 1), Vector2i(5, 4), false, 0, true)["ok"], "구름 장화로 3칸 턱에 오름")


func test_fixture_200_save_gets_adventure() -> void:
	var v2 := _fixture("v2_200_mid")
	ok(not v2.has("adventure"), "2.0.0이 쓴 실제 세이브에는 모험 키 없음")
	var d := v2.duplicate(true)
	SaveMigrations.fill_missing_v2(d)
	ok(d.has("adventure"), "새 코드가 읽으면 빈 모험 기록을 채움")
	eq(d["adventure"], {"worlds": [], "stages": {}, "bosses": [], "assist": null})
	for k in v2.keys():
		eq(d[k], v2[k], "다른 키 %s 그대로" % k)


## 완료 기준(04 §4): 1.x 고정 세이브도 변환하면 빈 모험 기록이 채워진다
func test_fixture_v1_saves_get_adventure() -> void:
	for name in ["v1_fresh", "v1_mid", "v1_complete", "v1_band_changed", "v1_from_100"]:
		var res := SaveMigrations.run(SaveSchema.fill_missing_v1(_fixture(name)), 1, 2, "2.1.0-test", "2026-12-18T00:00:00Z")
		ok(bool(res.get("ok", false)), "%s 변환" % name)
		var doc: Dictionary = res.get("doc", {})
		eq(doc.get("adventure"), {"worlds": [], "stages": {}, "bosses": [], "assist": null}, "%s: 모험 기본값" % name)


func test_fixture_partial_survives_200() -> void:
	var part := _fixture("v2_adventure_partial")
	var after := _fixture("v2_adventure_partial_after_200")
	eq(after["adventure"], part["adventure"], "2.0.0 코드가 읽고 저장해도 모험 기록 그대로")
	eq(int(after["profile"]["coins"]), int(part["profile"]["coins"]) + 5, "2.0.0에서 받은 코인 5는 반영")
	var d := after.duplicate(true)
	SaveMigrations.fill_missing_v2(d)
	eq(d["adventure"], part["adventure"], "새 코드가 다시 읽어도 기존 모험 기록을 덮지 않음")
	var st := GameState.new(d)
	ok(st.adventure.is_world_open("w1"))
	eq(st.adventure.stars_of("w1_s1"), [true, false, true])
	ok(not st.adventure.boss_done("w1"))


func test_stage_topics_by_band() -> void:
	var st := Content.adv_stage("w1_s1")
	for band in [1, 2, 3]:
		var t := Adventure.topics_for(st["topics"], band)
		ok(t.size() >= 1, "학년군 %d 주제 %s" % [band, t])
		for id in t:
			ok(not Content.topic(String(id)).is_empty(), "있는 주제 %s" % id)
	eq(Adventure.topics_for(["a", "b"], 2), ["a", "b"], "목록이면 그대로")
	eq(Adventure.topics_for(null, 2), [], "없으면 빈 목록")
