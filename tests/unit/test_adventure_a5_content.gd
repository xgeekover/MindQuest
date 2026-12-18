extends "res://tests/test_case.gd"
## 모험 모드 A5: 세 세계 12스테이지 콘텐츠(T-A5-01~04).
## 세계 열림 차례·보상 도구·보스 모습, 스테이지마다 큰 등불·흐림이까지 닿는지(도움 모드 켜고 끄고),
## 도감 카드는 그 세계 보상 도구가 있어야만 닿는지(앞 세계 도구만으로는 못 닿음)를 지도만으로 본다.

const STAGES := ["w1_s1", "w1_s2", "w1_s3", "w2_s1", "w2_s2", "w2_s3", "w3_s1", "w3_s2", "w3_s3"]


func _cell(grid: StageGrid, col: int, row: int) -> Vector2i:
	var f := grid.cell_to_feet(col, row)
	return Vector2i(floori(f.x), roundi(f.y))


## 그 세계에 처음 들어올 때 가진 도구: 세계 1은 없음, 세계 2는 구름 장화, 세계 3은 장화·랜턴.
func _tools_on_entry(world: String) -> Dictionary:
	return {"boots": world != "w1", "lantern": world == "w3", "gloves": false}


func _grid(st: Dictionary, lantern: bool) -> StageGrid:
	var g := StageGrid.parse(st["rows"])
	g.reveal_hidden(lantern)
	return g


func _marks(st: Dictionary, letters: String) -> Array:
	var out := []
	for row in st["rows"].size():
		var line := String(st["rows"][row])
		for col in line.length():
			if letters.contains(line[col]):
				out.append([line[col], col, row])
	return out


func test_01_worlds_chain_and_tools() -> void:
	var ws := Content.adv_worlds()
	eq(ws.size(), 3, "세계 3개(OD-A08 A)")
	var want := [["w1", "math", Adventure.BOOTS], ["w2", "digital", Adventure.LANTERN], ["w3", "science", Adventure.GLOVES]]
	for i in want.size():
		var w: Dictionary = ws[i]
		eq(String(w["id"]), want[i][0], "세계 차례 %d" % (i + 1))
		eq(String(w["facility"]), want[i][1], "%s 시설" % w["id"])
		eq(String(w["reward_tool"]), want[i][2], "%s 보상 도구" % w["id"])
		var item := Content.item(String(w["reward_tool"]))
		eq(String(item.get("kind", "")), "tool", "%s는 도구" % w["reward_tool"])
		eq(int(item.get("price", -1)), 0, "%s 가격 0(파는 물건 아님)" % w["reward_tool"])
		var stages := Content.adv_stages_for(String(w["id"]))
		eq(stages.size(), 4, "%s 스테이지 3개 + 보스 방" % w["id"])
		eq(String(stages[-1]["kind"]), "boss", "%s 보스가 마지막" % w["id"])
		eq(String(stages[-1]["id"]), String(w["boss_stage"]), "%s 보스 방 이름" % w["id"])
		ok(Content.codex_entry(String(w["boss_codex"])).get("facility", "") == "adventure", "%s 보스 도감" % w["id"])
	eq(ws[1]["unlock"], {"type": "adv_boss", "world": "w1"}, "세계 2는 뭉게셈과 친구가 되면")
	eq(ws[2]["unlock"], {"type": "adv_boss", "world": "w2"}, "세계 3은 얽힘이와 친구가 되면")
	var codex := 0
	for c in Content.codex_entries():
		if String(c.get("facility", "")) == "adventure":
			codex += 1
	eq(codex, 12, "모험 도감 카드 12장")


func test_02_enemy_looks_and_bosses() -> void:
	var looks := {"w1": "number", "w2": "dots", "w3": "leaf"}
	var boss_looks := {"w1": "mungesem", "w2": "eolkimi", "w3": "owl"}
	for sid in STAGES + ["w1_boss", "w2_boss", "w3_boss"]:
		var st := Content.adv_stage(sid)
		var w := String(st["world"])
		if String(st["kind"]) == "boss":
			var b := Content.adv_enemy(String(st["boss_enemy"]))
			eq(String(b.get("look", "")), boss_looks[w], "%s 보스 모습" % sid)
			eq(int(b["boss"]["gauge"]["3"]), BossRules.gauge_for(3), "%s 게이지는 규칙 값" % sid)
			ok(String(b["boss"].get("win_line", "")) != "", "%s 이긴 말" % sid)
			ok(AdvBoss.LOOKS.has(String(b["look"])), "%s 모습이 AdvBoss에 있음" % sid)
			continue
		for letter in st["enemies"]:
			eq(Adventure.enemy_look(String(st["enemies"][letter])), looks[w], "%s %s 무늬" % [sid, letter])


func test_03_stages_reach_goal_and_enemies() -> void:
	for sid in STAGES:
		var st := Content.adv_stage(sid)
		var tools := _tools_on_entry(String(st["world"]))
		var g := _grid(st, tools["lantern"])
		var start := _cell(g, int(st["spawn"][0]), int(st["spawn"][1]))
		var goal := _cell(g, int(st["goal"][0]), int(st["goal"][1]))
		var t0 := Time.get_ticks_msec()
		for assist in [false, true]:
			ok(Reachability.check(g, start, goal, assist, 1, tools["boots"])["ok"], "%s 큰 등불까지(도움 %s)" % [sid, assist])
		# 장화가 없어도(세계 1은 원래 없음, 다른 세계도 장화 없이 길은 이어짐)
		ok(Reachability.check(g, start, goal, false, 1, false)["ok"], "%s 장화 없이도 큰 등불까지" % sid)
		var en := 0
		for mk in _marks(st, "EG"):
			en += 1
			var c := _cell(g, mk[1], mk[2])
			ok(Reachability.check(g, start, c, false, 0, tools["boots"])["ok"], "%s %s(%d열)까지 감" % [sid, mk[0], mk[1]])
		ok(en >= 4, "%s 흐림이 %d(4 이상)" % [sid, en])
		ok(_marks(st, "G").size() == 1, "%s 문지기 하나" % sid)
		ok(_marks(st, "L").size() >= 2, "%s 등불 2개 이상" % sid)
		print("    %s: 도달 검사 %dms" % [sid, Time.get_ticks_msec() - t0])


func test_04_codex_needs_world_tool() -> void:
	for sid in STAGES:
		var st := Content.adv_stage(sid)
		var w := String(st["world"])
		var need := String(st["codex_needs_tool"])
		var card_mk: Array = _marks(st, "C")[0]
		var have := _tools_on_entry(w)
		var g := _grid(st, have["lantern"])
		var start := _cell(g, int(st["spawn"][0]), int(st["spawn"][1]))
		var card := _cell(g, card_mk[1], card_mk[2])
		ok(not Reachability.check(g, start, card, false, 0, have["boots"], false)["ok"], "%s 카드는 처음 도구만으로 못 닿음" % sid)
		match need:
			Adventure.BOOTS:
				ok(Reachability.check(g, start, card, false, 0, true)["ok"], "%s 구름 장화로 카드" % sid)
			Adventure.LANTERN:
				eq(w, "w2", "%s 랜턴 카드는 세계 2" % sid)
				ok(Reachability.check(_grid(st, true), start, card, false, 0, true)["ok"], "%s 등불 랜턴으로 카드" % sid)
			Adventure.GLOVES:
				eq(w, "w3", "%s 장갑 카드는 세계 3" % sid)
				ok(Reachability.check(g, start, card, false, 0, true, true)["ok"], "%s 덩굴 장갑으로 카드" % sid)
			_:
				fail("%s 모르는 도구 %s" % [sid, need])


func test_05_topics_by_world() -> void:
	var fac := {"w1": "math", "w2": "digital", "w3": "science"}
	for sid in STAGES + ["w1_boss", "w2_boss", "w3_boss"]:
		var st := Content.adv_stage(sid)
		for band in ["1", "2", "3"]:
			for tid in st["topics"][band]:
				var t := Content.topic(String(tid))
				eq(String(t.get("facility", "")), fac[String(st["world"])], "%s %s 주제 %s의 시설" % [sid, band, tid])
				eq(str(int(t.get("band", 0))), band, "%s 주제 %s 학년군" % [sid, tid])
