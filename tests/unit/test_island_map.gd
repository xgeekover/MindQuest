extends "res://tests/test_case.gd"
## W4 섬 지도·도달 검사·보상 규칙(docs/world3d/03 §9). 셈셈 들판 섬(isl_w1)을 실제 콘텐츠로 짓고 길을 본다.
## 걷기만(위로 1칸)으로 모든 빛 조각·흐림이 길·상자·큰 등불·보스 문에 닿는지, 큰 흐림이가 막으면 등불에 못 가는지(보통 점프로도),
## 다리가 없으면 다음 구역에 못 가는지, 도감 카드는 구름 장화(3칸)로만 닿는지.

var t: BlockTypes
var isl: Dictionary
var _keep: Array = []
const MIN_Y := 2
var BOX := [Vector3i(-8, -2, -8), Vector3i(100, 20, 40)]


func before_all() -> void:
	t = Content.block_types()
	isl = Content.adv_island("isl_w1")


func _zone(i: int) -> Dictionary:
	return isl["zones"][i]


func _gate_on(land: LandData, zi: int, on: bool) -> void:
	for e in _zone(zi)["enemies"]:
		if e.has("at"):
			for c in IslandMap.gate_cells(IslandMap.v3(e["at"])):
				if on:
					land.blockers[c] = true
				else:
					land.blockers.erase(c)


func test_content_and_build() -> void:
	ok(not isl.is_empty(), "섬 콘텐츠")
	eq(isl["world"], "w1")
	eq(isl["zones"].size(), 3, "구역 3 = 옆 시점 스테이지 3")
	var ids := []
	for z in isl["zones"]:
		ids.append(z["stage"])
	eq(ids, ["w1_s1", "w1_s2", "w1_s3"])
	var land := IslandMap.build(isl, t)
	eq(land.get_block(Vector3i(5, 1, 5)), t.num_of("grass"), "섬 잔디")
	eq(land.get_block(Vector3i(5, 0, 5)), t.num_of("dirt"), "섬 흙")
	eq(land.get_block(Vector3i(29, 1, 15)), 0, "다리 자리는 비어 있음(구역 1 전)")
	eq(land.get_block(Vector3i(75, 1, 15)), t.num_of("water"), "연못")
	var lit := IslandMap.build(isl, t, [0, 1])
	eq(lit.get_block(Vector3i(29, 1, 15)), t.num_of("plank"), "구역 1을 켜면 다리")
	eq(lit.get_block(Vector3i(61, 1, 28)), t.num_of("plank"), "구역 2 다리")
	IslandMap.set_bridge(lit, _zone(0), false)
	eq(lit.get_block(Vector3i(29, 1, 15)), 0, "다리 거두기")


func test_zone_helpers() -> void:
	eq(IslandMap.zone_at(isl, 3.0), 0)
	eq(IslandMap.zone_at(isl, 29.5), 0, "다리 위는 앞 구역")
	eq(IslandMap.zone_at(isl, 32.0), 1)
	eq(IslandMap.zone_at(isl, 90.0), 2)
	eq(IslandMap.zone_at(isl, -5.0), 0, "서쪽 밖은 첫 구역")
	eq(IslandMap.entry_zone(isl, []), 0)
	eq(IslandMap.entry_zone(isl, ["w1_s1"]), 1, "켠 구역 다음")
	eq(IslandMap.entry_zone(isl, ["w1_s1", "w1_s2", "w1_s3"]), 0, "다 켰으면 처음")
	eq(IslandMap.lit_zones(isl, ["w1_s2", "w9_x"]), [1])
	eq(IslandMap.gate_cells(Vector3i(20, 2, 15)).size(), 8, "큰 흐림이 두 칸 × 울타리 높이 네 칸")


func test_reach_each_zone_walk_only() -> void:
	# 다리를 모두 놓고(모두 켠 섬), 구역마다 큰 흐림이가 열린 뒤 걷기만으로 닿아야 할 것
	var land := IslandMap.build(isl, t, [0, 1, 2])
	for zi in 3:
		var z := _zone(zi)
		var seen := IslandReach.reach(land, IslandMap.v3(z["start"]), 1, MIN_Y, BOX)
		ok(seen.size() > 200, "구역 %d 시작에서 걸을 수 있는 칸 %d" % [zi, seen.size()])
		ok(IslandReach.near(seen, IslandMap.v3(z["lantern"]), 1, 0), "구역 %d 큰 등불" % zi)
		for s in z["shards"]:
			ok(IslandReach.near(seen, IslandMap.v3(s), 0, 0), "구역 %d 빛 조각 %s" % [zi, s])
		for e in z["enemies"]:
			for k in ["a", "b"]:
				if e.has(k):
					ok(IslandReach.near(seen, IslandMap.v3(e[k]), 0, 0), "흐림이 %s 길 %s" % [e["id"], k])
			if e.has("at"):
				ok(IslandReach.near(seen, IslandMap.v3(e["at"]) + Vector3i(-1, 0, 0), 0, 0), "큰 흐림이 앞")
		ok(IslandReach.near(seen, IslandMap.v3(z["chest"]["at"]), 1, 0), "구역 %d 상자" % zi)
		if zi < 2:
			ok(seen.has(IslandMap.v3(_zone(zi + 1)["start"])), "구역 %d에서 다리로 다음 구역" % zi)
	var last := IslandReach.reach(land, IslandMap.v3(_zone(2)["start"]), 1, MIN_Y, BOX)
	ok(IslandReach.near(last, IslandMap.v3(isl["boss_door"]["at"]), 1, 0), "보스 문")


func test_gate_and_bridge_block() -> void:
	var land := IslandMap.build(isl, t)
	for zi in 3:
		_gate_on(land, zi, true)
	for zi in 3:
		var z := _zone(zi)
		for up in [1, 2, 3]:
			var seen := IslandReach.reach(land, IslandMap.v3(z["start"]), up, MIN_Y, BOX)
			ok(not IslandReach.near(seen, IslandMap.v3(z["lantern"]), 1, 0), "구역 %d: 큰 흐림이가 막으면 등불에 못 감(위로 %d칸)" % [zi, up])
	# 다리가 없으면 다음 구역에 못 감(구역 1 큰 흐림이를 열어도)
	_gate_on(land, 0, false)
	var s0 := IslandReach.reach(land, IslandMap.v3(_zone(0)["start"]), 3, MIN_Y, BOX)
	ok(IslandReach.near(s0, IslandMap.v3(_zone(0)["lantern"]), 1, 0), "큰 흐림이가 열리면 등불")
	ok(not s0.has(IslandMap.v3(_zone(1)["start"])), "다리 없으면 구역 2에 못 감")


func _run_motor(land: LandData, from: Vector3, wish: Vector3, jv: float, frames: int = 180) -> Vector3:
	var m := VoxelMotor.new(land, from)
	m.jump_v = jv
	for i in frames:
		m.tick(wish, true, VoxelMotor.DT)
	return m.pos


func test_review_no_jump_over_gap_or_hedge_end() -> void:
	# 리뷰 H1·M1: 실제 모터로 달리며 계속 뛰어도 켜지 않은 틈·울타리 끝·섬 둘레를 넘지 못한다(구름 장화 세기로도)
	var land := IslandMap.build(isl, t)
	for jv in [VoxelMotor.JUMP_V, IslandRegion.BOOTS_JUMP_V]:
		var p := _run_motor(land, Vector3(26.5, 2, 15.5), Vector3(1, 0, 0), jv)
		ok(p.x < 28.0, "틈 앞 벽(%.1f, 뛰기 %.1f)" % [p.x, jv])
		p = _run_motor(land, Vector3(18.5, 2, 0.5), Vector3(1, 0, -1).normalized(), jv)
		ok(p.x < 20.0 and p.z > -1.0, "울타리 끝을 공중으로 돌지 못함(%s)" % p)
		p = _run_motor(land, Vector3(10.5, 2, 30.5), Vector3(0, 0, 1), jv)
		ok(p.z < 32.0 and p.y >= 1.99, "섬 둘레 벽(%s)" % p)
	# 켜면 벽이 걷히고 다리로 건넌다
	IslandMap.open_zone(land, isl, 0)
	var q := _run_motor(land, Vector3(26.5, 2, 15.5), Vector3(1, 0, 0), VoxelMotor.JUMP_V)
	ok(q.x > 32.0, "다리로 건넘(%.1f)" % q.x)


func test_codex_needs_boots() -> void:
	var land := IslandMap.build(isl, t, [0, 1, 2])
	for zi in 3:
		var z := _zone(zi)
		var card := IslandMap.v3(z["codex_at"])
		var walk := IslandReach.reach(land, IslandMap.v3(z["start"]), 2, MIN_Y, BOX)
		ok(not walk.has(card), "구역 %d 도감 카드는 보통 점프로 못 감" % zi)
		var boots := IslandReach.reach(land, IslandMap.v3(z["start"]), 3, MIN_Y, BOX)
		ok(boots.has(card), "구역 %d 도감 카드는 구름 장화로 감" % zi)


func test_motor_jump_heights() -> void:
	# 실제 모터: 보통 점프로 두 칸, 구름 장화로 세 칸 단에 오른다(섬 돌기둥과 같은 높이)
	for case in [[VoxelMotor.JUMP_V, 2, true], [VoxelMotor.JUMP_V, 3, false], [IslandRegion.BOOTS_JUMP_V, 3, true]]:
		var land := LandData.new(t)
		for y in range(0, int(case[1])):
			for z in range(0, 3):
				land.set_block(Vector3i(3, y, z), t.num_of("stone"))
				land.set_block(Vector3i(4, y, z), t.num_of("stone"))
		var m := VoxelMotor.new(land, Vector3(1.5, 0, 1.5))
		m.jump_v = float(case[0])
		var up := false
		for i in 240:
			m.tick(Vector3(1, 0, 0), i % 30 == 0, VoxelMotor.DT)
			if m.pos.y >= float(case[1]) - 0.01:
				up = true
		eq(up, case[2], "점프 세기 %.1f로 %d칸 단" % [case[0], case[1]])


func test_rewards_pieces_and_chest() -> void:
	var gs := GameState.new({"profile": {}})
	_keep.append(gs)
	var ex := gs.explore3d
	eq(gs.doc.has("explore3d"), false, "읽기만으로 칸을 만들지 않음")
	eq(ex.pieces("isl_w1"), 0)
	var r := IslandRewards.on_friend(isl, ex, gs.build)
	eq(r["pieces"], 1)
	eq(r["opened"], "")
	IslandRewards.on_friend(isl, ex, gs.build)
	r = IslandRewards.on_friend(isl, ex, gs.build)
	eq(r["opened"], isl["piece_order"][0], "조각 3개 → 첫 색 블록")
	eq(r["give"], 16)
	eq(gs.build.count(String(isl["piece_order"][0])), 16, "가방에 16개")
	ok(gs.build.is_unlocked(String(isl["piece_order"][0])), "얻은 종류")
	eq(ex.pieces("isl_w1"), 0)
	eq(IslandRewards.next_piece_block(isl, ex), isl["piece_order"][1], "다음은 정해진 차례(무작위 없음)")
	var ch: Dictionary = _zone(0)["chest"]
	var c := IslandRewards.open_chest(isl, ch, ex, gs.build)
	eq(c["opened"], ch["block"])
	eq(gs.build.count(String(ch["block"])), 16)
	eq(IslandRewards.open_chest(isl, ch, ex, gs.build), {}, "상자는 한 번만")
	eq(IslandRewards.opened_blocks(isl, ex).size(), 2)
	# 다 열면 조각은 코인
	for b in isl["piece_order"]:
		ex.add_opened("isl_w1", String(b))
	r = IslandRewards.on_friend(isl, ex, gs.build)
	eq(r["opened"], "")
	eq(r["coins"], int(isl["piece_coins"]), "다 열었으면 코인")


func test_shop_sells_opened_colors() -> void:
	var shop := Content.build_shop()
	var none := BuildShop.entries(shop, t, ["plank"])
	for e in none:
		ok(String(e["kind"]) != "explored_colors", "펼치기 줄은 그대로 보이지 않음")
	eq(none.size(), shop.size() - 1, "연 색이 없으면 색 줄 없음")
	var some := BuildShop.entries(shop, t, ["c_red", "c_blue", "plank"])
	var colors := some.filter(func(e): return String(e.get("block", "")).begins_with("c_"))
	eq(colors.size(), 2, "연 색 두 가지만")
	eq(int(colors[0]["price"]), 10)
	eq(int(colors[0]["count"]), 16)
