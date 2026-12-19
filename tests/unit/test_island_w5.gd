extends "res://tests/test_case.gd"
## W5 섬 2·3·보스 마당·새 블록(docs/world3d/03 §10). 세 섬을 실제 콘텐츠로 짓고 길을 본다(섬 1은 test_island_map).
## 섬마다: 걷기만(위로 1칸)으로 모든 빛 조각·흐림이 길·상자·큰 등불·다리·보스 문, 큰 흐림이·틈 벽이 막음(보통 점프·구름 장화·달리며 뛰기),
## 도감 카드는 그 섬 도구(등불 랜턴·덩굴 장갑)가 있어야만(구름 장화로도 못 감) — 실제 모터로 발판을 올라 본다.
## 블록: 빛·자연·모양 번호와 모양, 모든 탐험·보스 블록을 열 수 있음. 보스 마당 땅·안개 공 계산(무작위 없음, 피할 수 있음).

const DodgeBot := preload("res://tests/fixtures/dodge_bot_3d.gd")

var t: BlockTypes
var _keep: Array = []
const MIN_Y := 2
var BOX := [Vector3i(-8, -2, -8), Vector3i(100, 20, 40)]


func before_all() -> void:
	t = Content.block_types()


func _isl(w: String) -> Dictionary:
	return Content.adv_island_for_world(w)


func _gate_on(land: LandData, isl: Dictionary, zi: int, on: bool) -> void:
	for e in isl["zones"][zi]["enemies"]:
		if e.has("at"):
			for c in IslandMap.gate_cells(IslandMap.v3(e["at"])):
				if on:
					land.blockers[c] = true
				else:
					land.blockers.erase(c)


func test_three_islands_content() -> void:
	eq(Content.adv_islands().size(), 3, "섬 셋")
	for w in ["w1", "w2", "w3"]:
		var isl := _isl(w)
		ok(not isl.is_empty(), "세계 %s 섬" % w)
		var ids := []
		for z in isl["zones"]:
			ids.append(z["stage"])
		eq(ids, ["%s_s1" % w, "%s_s2" % w, "%s_s3" % w], "구역 = 옆 시점 스테이지 " + w)
		eq(String(isl["boss_door"]["stage"]), "%s_boss" % w)
		eq((isl.get("boss_blocks", []) as Array).size(), 3, "보스 모양 블록 셋 " + w)
	eq(String(_isl("w2")["block_group"]), "light")
	eq(String(_isl("w3")["block_group"]), "nature")
	var land := IslandMap.build(_isl("w2"), t)
	eq(land.get_block(Vector3i(5, 1, 5)), t.num_of("gray"), "회로 동굴 바닥")
	eq(land.get_block(Vector3i(10, 1, 6)), 0, "구름 구덩이")
	eq(land.get_block(Vector3i(10, 1, 10)), t.num_of("white"), "구름 다리")
	var l3 := IslandMap.build(_isl("w3"), t)
	eq(l3.get_block(Vector3i(16, 2, 22)), t.num_of("flower_pink"), "숲 꽃(십자 장식)")


func test_new_blocks() -> void:
	for id in ["lamp_warm", "star_lamp"]:
		ok(t.glow[t.num_of(id)] > 0.5, id + " 빛남")
	eq(t.shape[t.num_of("flower_pink")], BlockTypes.SHAPE_CROSS)
	eq(t.look[t.num_of("flower_pink")], BlockTypes.LOOK_FLOWER)
	eq(t.look[t.num_of("mushroom")], BlockTypes.LOOK_MUSHROOM)
	eq(t.solid[t.num_of("flower_pink")], 0, "꽃은 지나감")
	eq(t.transparent[t.num_of("ice")], 1, "얼음은 비침")
	eq(t.solid[t.num_of("ice")], 1, "얼음은 단단함")
	for id in ["pillar_white", "fence_wood", "window_wood", "lattice_white"]:
		var n := t.num_of(id)
		eq(t.shape[n], BlockTypes.SHAPE_DECO, id + " 모양 블록")
		eq(t.solid[n], 1, id + " 단단함(칸 하나)")
		eq(t.opaque[n], 0, id + " 옆 블록 면을 가리지 않음")
	eq(t.look[t.num_of("fence_wood")], BlockTypes.LOOK_FENCE)
	eq(t.look[t.num_of("window_white")], BlockTypes.LOOK_WINDOW)
	eq(t.look[t.num_of("lattice_wood")], BlockTypes.LOOK_LATTICE)
	eq(t.look[t.num_of("pillar_stone")], BlockTypes.LOOK_PILLAR)
	# 모양 블록이 있는 덩어리 메시(작은 상자들)
	var land := LandData.new(t)
	for i in 9:
		land.set_block(Vector3i(i * 2, 0, 0), t.num_of(["pillar_white", "fence_wood", "window_wood", "pillar_stone", "fence_white",
			"lattice_white", "pillar_wood", "window_white", "lattice_wood"][i]))
	land.set_block(Vector3i(0, 0, 3), t.num_of("flower_pink"))
	land.set_block(Vector3i(2, 0, 3), t.num_of("mushroom"))
	var m := LandMesher.build_chunk(land, Vector3i(0, 0, 0))
	ok(m != null and m.get_surface_count() > 0, "모양 블록 메시")


func test_every_explore_and_boss_block_obtainable() -> void:
	# 블록 종류 모두 열 수 있음(로드맵 W5 기준): 탐험 블록은 어느 섬의 조각 차례나 상자, 보스 블록은 어느 섬 boss_blocks
	var reachable := {}
	for isl in Content.adv_islands():
		for b in isl.get("piece_order", []):
			reachable[String(b)] = true
		for z in isl["zones"]:
			if z.get("chest"):
				reachable[String(z["chest"]["block"])] = true
		for b in isl.get("boss_blocks", []):
			reachable[String(b)] = true
	for b in Content.build_blocks():
		var u := String(b.get("unlock", ""))
		if u == "explore" or u == "boss":
			ok(reachable.has(String(b["id"])), "열 수 있음: " + String(b["id"]))


func test_reach_each_island_walk_only() -> void:
	for w in ["w2", "w3"]:
		var isl := _isl(w)
		var land := IslandMap.build(isl, t, [0, 1, 2])
		for zi in 3:
			var z: Dictionary = isl["zones"][zi]
			var seen := IslandReach.reach(land, IslandMap.v3(z["start"]), 1, MIN_Y, BOX)
			ok(seen.size() > 200, "%s 구역 %d 걷는 칸 %d" % [w, zi, seen.size()])
			ok(IslandReach.near(seen, IslandMap.v3(z["lantern"]), 1, 0), "%s 구역 %d 큰 등불" % [w, zi])
			for s in z["shards"]:
				ok(IslandReach.near(seen, IslandMap.v3(s), 0, 0), "%s 구역 %d 빛 조각 %s" % [w, zi, s])
			for e in z["enemies"]:
				for k in ["a", "b"]:
					if e.has(k):
						ok(IslandReach.near(seen, IslandMap.v3(e[k]), 0, 0), "흐림이 %s 길 %s" % [e["id"], k])
				if e.has("at"):
					ok(IslandReach.near(seen, IslandMap.v3(e["at"]) + Vector3i(-1, 0, 0), 0, 0), "큰 흐림이 앞 " + String(e["id"]))
			ok(IslandReach.near(seen, IslandMap.v3(z["chest"]["at"]), 1, 0), "%s 구역 %d 상자" % [w, zi])
			if zi < 2:
				ok(seen.has(IslandMap.v3(isl["zones"][zi + 1]["start"])), "%s 구역 %d에서 다리로 다음 구역" % [w, zi])
		var last := IslandReach.reach(land, IslandMap.v3(isl["zones"][2]["start"]), 1, MIN_Y, BOX)
		ok(IslandReach.near(last, IslandMap.v3(isl["boss_door"]["at"]), 1, 0), w + " 보스 문")


func test_gate_and_gap_block_w2_w3() -> void:
	for w in ["w2", "w3"]:
		var isl := _isl(w)
		var land := IslandMap.build(isl, t)
		for zi in 3:
			_gate_on(land, isl, zi, true)
		for zi in 3:
			var z: Dictionary = isl["zones"][zi]
			for up in [1, 2, 3]:
				var seen := IslandReach.reach(land, IslandMap.v3(z["start"]), up, MIN_Y, BOX)
				ok(not IslandReach.near(seen, IslandMap.v3(z["lantern"]), 1, 0), "%s 구역 %d: 큰 흐림이가 막으면 등불에 못 감(위로 %d)" % [w, zi, up])
		_gate_on(land, isl, 0, false)
		var s0 := IslandReach.reach(land, IslandMap.v3(isl["zones"][0]["start"]), 3, MIN_Y, BOX)
		ok(not s0.has(IslandMap.v3(isl["zones"][1]["start"])), w + " 다리 없으면 구역 2에 못 감")
		# 실제 모터: 달리며 뛰어도(구름 장화) 켜지 않은 틈을 넘지 못함
		for jv in [VoxelMotor.JUMP_V, IslandRegion.BOOTS_JUMP_V]:
			var m := VoxelMotor.new(land, Vector3(26.5, 2, 15.5))
			m.jump_v = jv
			for i in 180:
				m.tick(Vector3(1, 0, 0), true, VoxelMotor.DT)
			ok(m.pos.x < 28.0, "%s 틈 앞 벽(%.1f)" % [w, m.pos.x])


func test_codex_needs_island_tool() -> void:
	for w in ["w2", "w3"]:
		var isl := _isl(w)
		var tool := String(isl["tool_cells"][0]["tool"])
		var without := IslandMap.build(isl, t, [0, 1, 2], [Adventure.BOOTS])
		var with := IslandMap.build(isl, t, [0, 1, 2], [tool])
		for zi in 3:
			var z: Dictionary = isl["zones"][zi]
			eq(String(Content.adv_stage(String(z["stage"])).get("codex_needs_tool", "")), tool, "옆 시점과 같은 도구 " + String(z["stage"]))
			var card := IslandMap.v3(z["codex_at"])
			var boots := IslandReach.reach(without, IslandMap.v3(z["start"]), 3, MIN_Y, BOX)
			ok(not boots.has(card), "%s 구역 %d 도감 카드는 구름 장화만으로 못 감" % [w, zi])
			var walk := IslandReach.reach(with, IslandMap.v3(z["start"]), 2, MIN_Y, BOX)
			ok(walk.has(card), "%s 구역 %d 도감 카드는 %s 발판으로 보통 점프" % [w, zi, tool])
		# 실제 모터: 기둥 쪽으로 걸으며 뛰면 발판 둘을 지나 기둥 위(서 있는 높이 7)
		var z0: Dictionary = isl["zones"][0]
		var card0 := IslandMap.v3(z0["codex_at"])
		for case in [[with, true], [without, false]]:
			var m := VoxelMotor.new(case[0], Vector3(card0.x + 4.5, 2, card0.z + 0.5))
			var top := false
			for i in 360:
				m.tick(Vector3(-1, 0, 0), i % 25 == 0, VoxelMotor.DT)
				if m.pos.y >= 6.99:
					top = true
			eq(top, case[1], "%s 모터로 기둥 위(%s)" % [w, "도구 있음" if case[1] else "구름 장화 세기 아님·도구 없음"])
		# 도구를 받은 뒤 칸 놓기·거두기
		IslandMap.set_tool_cells(without, isl, [tool])
		for c in IslandMap.tool_cell_list(isl, tool):
			ok(without.get_block(c) != 0, "도구 칸 놓임 %s" % c)
		IslandMap.set_tool_cells(without, isl, [])
		for c in IslandMap.tool_cell_list(isl, tool):
			eq(without.get_block(c), 0, "도구 없으면 빈 칸")


func test_boss_blocks_reward_and_shop() -> void:
	var gs := GameState.new({"profile": {}})
	_keep.append(gs)
	var isl := _isl("w2")
	var got := IslandRewards.on_boss(isl, gs.explore3d, gs.build)
	eq(got.size(), 3, "보스 모양 블록 셋")
	for g in got:
		eq(int(g["give"]), 16)
		ok(gs.build.is_unlocked(String(g["opened"])), "얻은 종류 " + String(g["opened"]))
	eq(IslandRewards.on_boss(isl, gs.explore3d, gs.build), [], "두 번째는 없음")
	eq(IslandRewards.next_piece_block(isl, gs.explore3d), "lamp_white", "보스 블록은 조각 차례와 따로")
	var rows := BuildShop.entries(Content.build_shop(), t, gs.build.unlocked())
	var ids := rows.map(func(e): return String(e.get("block", "")))
	ok(ids.has("pillar_stone"), "가게에 보스로 연 모양 블록(OD-W14 A)")
	ok(not ids.has("pillar_white"), "안 연 모양 블록은 없음")
	var rows2 := BuildShop.entries(Content.build_shop(), t, ["lamp_mint", "moss"])
	var ids2 := rows2.map(func(e): return String(e.get("block", "")))
	ok(ids2.has("lamp_mint") and ids2.has("moss"), "연 빛·자연 블록도 가게에")


func test_boss_yard_map() -> void:
	var isl := _isl("w1")
	var land := BossYardMap.build(isl["boss_yard"], t)
	var sp := BossYardMap.spawn()
	ok(IslandReach.standable(land, Vector3i(floori(sp.x), int(sp.y), floori(sp.z)), MIN_Y), "시작 자리에 섬")
	var seen := IslandReach.reach(land, Vector3i(floori(sp.x), int(sp.y), floori(sp.z)), 3, MIN_Y,
		[Vector3i(-6, -2, -6), Vector3i(30, 20, 30)])
	ok(seen.size() > 150, "마당 걷는 칸 %d" % seen.size())
	for c in seen:
		ok(Vector2(c.x + 0.5, c.z + 0.5).distance_to(BossYardMap.center_xz()) < BossYardMap.R + 1.0, "마당 밖으로 못 감 %s" % c)
		if Vector2(c.x + 0.5, c.z + 0.5).distance_to(BossYardMap.center_xz()) >= BossYardMap.R + 1.0:
			break
	# 실제 모터: 바깥으로 달리며 뛰어도 담을 넘지 못함(구름 장화 세기로도)
	var m := VoxelMotor.new(land, sp)
	m.jump_v = IslandRegion.BOOTS_JUMP_V
	for i in 300:
		m.tick(Vector3(0, 0, 1), true, VoxelMotor.DT)
	ok(Vector2(m.pos.x, m.pos.z).distance_to(BossYardMap.center_xz()) < BossYardMap.R + 1.0, "담 안(%s)" % m.pos)


func test_boss_body_blocks_close_approach() -> void:
	# 리뷰 M1: 보스 몸에 붙어 서면 굴러오는 공이 나타나자마자 닿는다 → 보이지 않는 벽으로 가까이 못 감
	var land := BossYardMap.build(_isl("w1")["boss_yard"], t)
	var bxz := BossYardMap.boss_xz()
	for start in [BossYardMap.spawn(), Vector3(bxz.x - 4.0, 2, bxz.y), Vector3(bxz.x + 4.0, 2, bxz.y + 1.0)]:
		var m := VoxelMotor.new(land, start)
		var best := 99.0
		for i in 240:
			var to := Vector2(bxz.x - m.pos.x, bxz.y - m.pos.z)
			m.tick(Vector3(to.x, 0, to.y).normalized(), i % 20 == 0, VoxelMotor.DT)
			best = minf(best, Vector2(m.pos.x, m.pos.z).distance_to(bxz))
		ok(best > 2.4, "보스에 %.2f칸보다 가까이 못 감(%s에서)" % [best, start])
	# 굴러오는 공이 나타나는 자리(보스에서 1.6칸)는 그 벽 안
	ok(1.6 + BossArena.ROLL_R + VoxelMotor.HALF < 2.4, "공이 나타나는 자리에 주인공이 겹치지 않음")


func _dodge_run(look: String, bot: bool, band: int = 1) -> Dictionary:
	var land := BossYardMap.build(_isl("w1")["boss_yard"], t)
	var a := BossYardArena.new(band, 2.0, BossYardMap.center_xz(), float(BossYardMap.R) + 0.4, BossYardMap.boss_xz(), look)
	var m := VoxelMotor.new(land, BossYardMap.spawn())
	var throws := {"throw_roll": 0, "throw_drop": 0}
	var max_drops := 0
	for i in BossRules.dodge_steps(band) * 3:
		var inp := DodgeBot.input(a, m) if bot else {"wish": Vector3.ZERO, "jump": false}
		m.tick(inp["wish"], inp["jump"], VoxelMotor.DT)
		for e in a.step(m.pos):
			if throws.has(e):
				throws[e] += 1
		max_drops = maxi(max_drops, a.drop_targets().size())
	return {"hits": a.hits, "throws": throws, "max_drops": max_drops, "frame": a.frame}


func test_yard_arena_deterministic_and_fair() -> void:
	var still := _dodge_run("mungesem", false)
	var again := _dodge_run("mungesem", false)
	eq(still, again, "같은 입력 → 같은 결과(무작위 없음)")
	ok(int(still["hits"]) > 0, "가만히 있으면 맞음(%d)" % int(still["hits"]))
	ok(int(still["throws"]["throw_roll"]) > 0 and int(still["throws"]["throw_drop"]) > 0, "두 가지 공")
	eq(int(still["max_drops"]), 1, "떨어지는 공은 하나씩")
	for look in ["mungesem", "eolkimi", "owl"]:
		for band in [1, 2, 3]:
			var b := _dodge_run(look, true, band)
			ok(int(b["hits"]) <= 1, "%s 학년군 %d: 잘 피하는 봇은 거의 안 맞음(%d번, 던짐 %s)" % [look, band, int(b["hits"]), b["throws"]])
			print("    3D 피하기 봇 %s 학년군 %d: 맞음 %d, 던짐 %s" % [look, band, int(b["hits"]), b["throws"]])
	# 보스마다 던지는 차례(옆 시점과 같음)
	var e := _dodge_run("eolkimi", false)
	ok(int(e["throws"]["throw_roll"]) > int(e["throws"]["throw_drop"]), "얽힘이는 굴러오는 공이 많음")
	var o := _dodge_run("owl", false)
	ok(int(o["throws"]["throw_drop"]) >= int(o["throws"]["throw_roll"]), "부엉이는 떨어지는 공이 많음")


func test_yard_arena_hit_and_invuln() -> void:
	var a := BossYardArena.new(1, 2.0, Vector2(12.5, 12.5), 9.4, Vector2(12.5, 7.5))
	a.balls.append({"kind": "drop", "p": Vector3(12.5, 2.6, 17.5), "v": Vector3(0, -3, 0), "r": 0.5})
	var ev := a.step(Vector3(12.5, 2.0, 17.5))
	ok(ev.has("hit"), "머리 위 공에 맞음")
	a.balls.append({"kind": "drop", "p": Vector3(12.5, 2.6, 17.5), "v": Vector3(0, -3, 0), "r": 0.5})
	ok(not a.step(Vector3(12.5, 2.0, 17.5)).has("hit"), "맞은 뒤 잠깐은 안 맞음")
	eq(a.hits, 1)
