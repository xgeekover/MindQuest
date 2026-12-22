extends "res://tests/test_case.gd"
## M3 공방 섬 도달 검사(MakerReach, docs/maker/PLAN_MAKER.md §5.4).

var types: BlockTypes


func before_all() -> void:
	types = Content.block_types()


func _p(k: int, a: Vector3i, n: int = 0) -> Dictionary:
	return {"k": k, "a": [a.x, a.y, a.z], "b": [a.x, a.y, a.z], "n": n}


func _flat() -> MakerMap:
	return MakerMap.blank(32, MakerCatalog.GROUND_FLAT, types)


func test_01_missing() -> void:
	var m := _flat()
	var r := MakerReach.analyze(m, types)
	ok(not r["ok"])
	eq(r["problems"].size(), 2, "시작·도착 없음")
	m.pieces.append(_p(MakerCatalog.P_START, Vector3i(2, 2, 2)))
	m.pieces.append(_p(MakerCatalog.P_GOAL, Vector3i(28, 2, 28)))
	ok(MakerReach.analyze(m, types)["ok"], "평평한 풀밭은 바로 갈 수 있음")


func test_02_wall_and_gate() -> void:
	var m := _flat()
	m.pieces.append(_p(MakerCatalog.P_START, Vector3i(2, 2, 2)))
	m.pieces.append(_p(MakerCatalog.P_GOAL, Vector3i(28, 2, 28)))
	var wall := types.num_of("leaves")
	for z in 32:
		for y in range(2, 6):
			m.set_block(Vector3i(16, y, z), wall)
	var r := MakerReach.analyze(m, types)
	ok(not r["ok"], "벽이 막음")
	ok(r["unreach"].has(Vector3i(28, 2, 28)), "도착 표시")
	# 틈 두 칸을 내고 큰 흐림이
	for y in range(2, 6):
		m.set_block(Vector3i(16, y, 10), 0)
		m.set_block(Vector3i(16, y, 11), 0)
	ok(MakerReach.analyze(m, types)["ok"], "틈이 있으면 감")
	m.pieces.append(_p(MakerCatalog.P_GATE, Vector3i(16, 2, 10)))
	eq(MakerRules.check_all(m, types), [], "큰 흐림이가 틈에 맞음")
	ok(MakerReach.analyze(m, types)["ok"], "큰 흐림이는 맞히면 비켜섬")
	# 도착을 벽 안쪽 갇힌 곳으로
	m.pieces[1] = _p(MakerCatalog.P_GOAL, Vector3i(25, 2, 25))
	for c in [Vector3i(24, 2, 25), Vector3i(26, 2, 25), Vector3i(25, 2, 24), Vector3i(25, 2, 26)]:
		for y in range(0, 4):
			m.set_block(c + Vector3i(0, y, 0), wall)
	ok(not MakerReach.analyze(m, types)["ok"], "벽에 둘러싸인 도착")


func test_03_jump_and_sea() -> void:
	var m := MakerMap.blank(32, MakerCatalog.GROUND_SEA, types)   # 가운데 8×8 풀밭(12..19)
	m.pieces.append(_p(MakerCatalog.P_START, Vector3i(13, 2, 13)))
	m.pieces.append(_p(MakerCatalog.P_GOAL, Vector3i(25, 2, 16)))
	var plank := types.num_of("plank")
	m.set_block(Vector3i(25, 1, 16), plank)
	ok(not MakerReach.analyze(m, types)["ok"], "바다 건너 섬은 못 감")
	for x in range(20, 25):
		m.set_block(Vector3i(x, 1, 16), plank)
	ok(MakerReach.analyze(m, types)["ok"], "다리를 놓으면 감")
	# 세 칸 높이 단 위 도착: 보통 점프(두 칸)로는 못 오름
	var m2 := _flat()
	m2.pieces.append(_p(MakerCatalog.P_START, Vector3i(2, 2, 2)))
	for y in range(2, 5):
		for z in range(20, 23):
			for x in range(20, 23):
				m2.set_block(Vector3i(x, y, z), plank)
	m2.pieces.append(_p(MakerCatalog.P_GOAL, Vector3i(21, 5, 21)))
	ok(not MakerReach.analyze(m2, types)["ok"], "세 칸 높이는 못 오름")
	m2.set_block(Vector3i(19, 2, 21), plank)
	m2.set_block(Vector3i(19, 3, 21), plank)
	ok(MakerReach.analyze(m2, types)["ok"], "두 칸 계단이면 오름")


func test_04_lamps_chests() -> void:
	var m := _flat()
	m.pieces.append(_p(MakerCatalog.P_START, Vector3i(2, 2, 2)))
	m.pieces.append(_p(MakerCatalog.P_GOAL, Vector3i(10, 2, 10)))
	var plank := types.num_of("plank")
	for y in range(2, 7):
		for z in range(25, 28):
			for x in range(25, 28):
				m.set_block(Vector3i(x, y, z), plank)
	m.pieces.append(_p(MakerCatalog.P_CHEST, Vector3i(26, 7, 26)))
	var r := MakerReach.analyze(m, types)
	ok(not r["ok"], "못 가는 상자")
	eq(r["unreach"], [Vector3i(26, 7, 26)])
	eq(MakerReach.gate_cells(_p(MakerCatalog.P_GATE, Vector3i(3, 2, 3))).size(), 2 * IslandMap.GATE_H)
