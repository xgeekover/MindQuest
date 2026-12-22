extends "res://tests/test_case.gd"
## M2 공방 거리 규칙(MakerRules)·여는 표·땅 모양 틀·내 땅에서 떠 오기(MakerMap).

var types: BlockTypes


func before_all() -> void:
	types = Content.block_types()


func _flat() -> MakerMap:
	return MakerMap.blank(32, MakerCatalog.GROUND_FLAT, types)


func _p(k: int, a: Vector3i, b = null, n: int = 0) -> Dictionary:
	var bb: Vector3i = a if b == null else b
	return {"k": k, "a": [a.x, a.y, a.z], "b": [bb.x, bb.y, bb.z], "n": n}


func test_01_standable() -> void:
	var m := _flat()
	ok(MakerRules.standable(m, types, Vector3i(5, 2, 5)), "잔디 위")
	ok(not MakerRules.standable(m, types, Vector3i(5, 1, 5)), "블록 안")
	ok(not MakerRules.standable(m, types, Vector3i(5, 3, 5)), "공중")
	ok(not MakerRules.standable(m, types, Vector3i(32, 2, 5)), "판 밖")
	m.set_block(Vector3i(5, 3, 5), types.num_of("brick"))
	ok(not MakerRules.standable(m, types, Vector3i(5, 2, 5)), "머리 위가 막힘")
	m.set_block(Vector3i(6, 1, 6), types.num_of("water"))
	ok(not MakerRules.standable(m, types, Vector3i(6, 2, 6)), "물 위는 안 됨")
	ok(not MakerRules.standable(m, types, Vector3i(5, 23, 5)), "맨 위 층")


func test_02_limits_and_overlap() -> void:
	var m := _flat()
	eq(MakerRules.check(m, types, _p(MakerCatalog.P_START, Vector3i(2, 2, 2))), "", "시작")
	m.pieces.append(_p(MakerCatalog.P_START, Vector3i(2, 2, 2)))
	ok(MakerRules.check(m, types, _p(MakerCatalog.P_LAMP, Vector3i(2, 2, 2))) != "", "같은 칸 겹침")
	for i in 4:
		var lp := _p(MakerCatalog.P_LAMP, Vector3i(10 + i * 2, 2, 10))
		eq(MakerRules.check(m, types, lp), "", "등불 %d" % i)
		m.pieces.append(lp)
	ok(MakerRules.check(m, types, _p(MakerCatalog.P_LAMP, Vector3i(20, 2, 20))).contains("4개까지"), "등불 4개 한도")
	ok(MakerRules.check(m, types, _p(MakerCatalog.P_SIGN, Vector3i(20, 2, 20), null, 30)) != "", "모르는 표지판")
	eq(MakerRules.check(m, types, _p(MakerCatalog.P_SIGN, Vector3i(20, 2, 20), null, 29)), "")
	ok(MakerRules.check(m, types, _p(0, Vector3i(20, 2, 20))) != "", "종류 0")
	ok(MakerRules.check(m, types, _p(MakerCatalog.P_ENEMY, Vector3i(20, 2, 20), null, 3)) != "", "모르는 흐림이 모습")
	eq(MakerRules.check_all(m, types), [], "섬 전체 문제 없음")
	m.pieces.append(_p(MakerCatalog.P_START, Vector3i(25, 2, 25)))
	ok(not MakerRules.check_all(m, types).is_empty(), "시작 둘이면 문제")


func test_03_enemy_path_and_start_clear() -> void:
	var m := _flat()
	m.pieces.append(_p(MakerCatalog.P_START, Vector3i(2, 2, 2)))
	eq(MakerRules.check(m, types, _p(MakerCatalog.P_ENEMY, Vector3i(10, 2, 10), Vector3i(16, 2, 10))), "", "곧은 길")
	ok(MakerRules.check(m, types, _p(MakerCatalog.P_ENEMY, Vector3i(10, 2, 10), Vector3i(12, 2, 12))) != "", "비스듬한 길")
	ok(MakerRules.check(m, types, _p(MakerCatalog.P_ENEMY, Vector3i(10, 2, 10), Vector3i(10, 3, 14))) != "", "높이가 다른 길")
	ok(MakerRules.check(m, types, _p(MakerCatalog.P_ENEMY, Vector3i(10, 2, 10), Vector3i(10, 2, 22))) != "", "12칸 넘는 길")
	eq(MakerRules.check(m, types, _p(MakerCatalog.P_ENEMY, Vector3i(10, 2, 10), Vector3i(10, 2, 21))), "", "12칸 길")
	m.set_block(Vector3i(13, 2, 10), types.num_of("brick"))
	ok(MakerRules.check(m, types, _p(MakerCatalog.P_ENEMY, Vector3i(10, 2, 10), Vector3i(16, 2, 10))) != "", "길 위 벽")
	ok(MakerRules.check(m, types, _p(MakerCatalog.P_ENEMY, Vector3i(4, 2, 4))).contains("시작 자리"), "시작 가까이")
	eq(MakerRules.check(m, types, _p(MakerCatalog.P_ENEMY, Vector3i(6, 2, 6))), "", "4칸 떨어지면 됨")
	m.pieces.append(_p(MakerCatalog.P_ENEMY, Vector3i(20, 2, 20), Vector3i(24, 2, 20)))
	ok(MakerRules.check(m, types, _p(MakerCatalog.P_START, Vector3i(22, 2, 22)), 0).contains("너무 가까워요"), "시작을 흐림이 길 옆으로 못 옮김")
	eq(MakerRules.piece_at(m, Vector3i(24, 2, 20)), 1, "길 끝 칸")
	ok(MakerRules.supports_piece(m, Vector3i(2, 1, 2)), "시작 받침")
	eq(MakerRules.path_cells(m.pieces[1]).size(), 5)


func test_04_gate_gap() -> void:
	var m := _flat()
	var wall := types.num_of("leaves")
	# 남북으로 두 칸 틈: (10, 2, 10)과 (10, 2, 11), 양쪽 벽 (10, 2, 9)·(10, 2, 12)
	ok(MakerRules.check(m, types, _p(MakerCatalog.P_GATE, Vector3i(10, 2, 10))).contains("두 칸 틈"), "벽 없으면 안 됨")
	m.set_block(Vector3i(10, 2, 9), wall)
	m.set_block(Vector3i(10, 2, 12), wall)
	eq(MakerRules.check(m, types, _p(MakerCatalog.P_GATE, Vector3i(10, 2, 10))), "", "틈에 세움")
	ok(MakerRules.check(m, types, _p(MakerCatalog.P_GATE, Vector3i(10, 2, 10), null, 4)) != "", "동서 방향이면 벽이 맞지 않음")
	m.set_block(Vector3i(19, 2, 5), wall)
	m.set_block(Vector3i(22, 2, 5), wall)
	eq(MakerRules.check(m, types, _p(MakerCatalog.P_GATE, Vector3i(20, 2, 5), null, 4 | 2)), "", "동서 방향 잎새 문지기")
	eq(MakerRules.cells_of(_p(MakerCatalog.P_GATE, Vector3i(20, 2, 5), null, 4)), [Vector3i(20, 2, 5), Vector3i(21, 2, 5)])


func test_05_unlocks() -> void:
	for k in [MakerCatalog.P_START, MakerCatalog.P_GOAL, MakerCatalog.P_LAMP, MakerCatalog.P_CHEST, MakerCatalog.P_SIGN]:
		ok(MakerCatalog.piece_open(k, 0, [], [], false), "처음부터: %d" % k)
	ok(not MakerCatalog.piece_open(MakerCatalog.P_ENEMY, 0, [], [], false))
	ok(MakerCatalog.piece_open(MakerCatalog.P_ENEMY, 0, ["w1_s1"], [], false), "섬 1 첫 등불")
	ok(not MakerCatalog.piece_open(MakerCatalog.P_ENEMY, 1, ["w1_s1"], [], false), "깜빡 흐림이는 섬 2")
	ok(MakerCatalog.piece_open(MakerCatalog.P_GATE, 4 | 2, ["w3_s3"], [], false), "잎새 문지기")
	ok(not MakerCatalog.piece_open(MakerCatalog.P_GATE, 0, ["w1_s1", "w1_s2"], [], false))
	ok(MakerCatalog.piece_open(MakerCatalog.P_THORN, 0, [], ["w1"], false))
	ok(MakerCatalog.piece_open(MakerCatalog.P_BOSS_DOOR, 2, [], ["w3"], false))
	ok(not MakerCatalog.piece_open(MakerCatalog.P_BOSS_DOOR, 0, [], ["w3"], false))
	ok(MakerCatalog.piece_open(MakerCatalog.P_PORTAL, 0, [], [], true))
	ok(MakerCatalog.piece_hint(MakerCatalog.P_ENEMY, 1).contains("반짝 회로 동굴"))
	eq(MakerCatalog.SIGNS.size(), 30)
	for t in MakerCatalog.SIGNS:
		ok(not NicknamePolicy.has_long_number(String(t)), "표지판에 긴 숫자 없음")


func test_06_stamps() -> void:
	var at := Vector3i(10, 2, 10)
	var hill := MakerMap.stamp_cells("hill", at, Vector3i(1, 0, 0), types)
	eq(hill.get(Vector3i(10, 3, 10)), types.num_of("grass"), "언덕 꼭대기")
	eq(hill.get(Vector3i(10, 2, 10)), types.num_of("dirt"))
	var pond := MakerMap.stamp_cells("pond", at, Vector3i(1, 0, 0), types)
	eq(pond.get(Vector3i(10, 1, 10)), types.num_of("water"), "연못")
	eq(pond.get(Vector3i(13, 1, 10)), types.num_of("sand"), "모래 둘레")
	var st := MakerMap.stamp_cells("stairs", at, Vector3i(0, 0, -1), types)
	eq(st.size(), 10, "계단 4단")
	eq(st.get(Vector3i(10, 5, 7)), types.num_of("plank"), "꼭대기 계단")
	var br := MakerMap.stamp_cells("bridge", at, Vector3i(1, 0, 0), types)
	eq(br.size(), 7)
	ok(br.has(Vector3i(16, 1, 10)), "다리 끝")
	eq(MakerMap.stamp_cells("nope", at, Vector3i(1, 0, 0), types), {})


func test_07_from_land() -> void:
	var land := LandData.new(types)
	land.set_block(Vector3i(100, 0, 200), types.num_of("brick"))
	land.set_block(Vector3i(100, 5, 200), types.num_of("portal"))
	land.set_block(Vector3i(90, -1, 190), 0)   # 판 땅
	var m := MakerMap.from_land(land, Vector2i(100, 200), 32, types)
	eq(m.ground, MakerCatalog.GROUND_LAND)
	eq(m.get_block(Vector3i(16, 2, 16)), types.num_of("brick"), "내 땅 0층 = 섬 2층")
	eq(m.get_block(Vector3i(16, 7, 16)), 0, "순간이동 문 블록은 빼고")
	eq(m.get_block(Vector3i(0, 1, 0)), types.num_of("grass"), "잔디")
	eq(m.get_block(Vector3i(0, 0, 0)), types.num_of("dirt"), "흙")
	eq(m.get_block(Vector3i(6, 1, 6)), 0, "판 구덩이")
	eq(land.get_block(Vector3i(100, 0, 200)), types.num_of("brick"), "내 땅은 그대로")
	ok(MakerCodec.decode(MakerCodec.encode(m), types)["ok"], "떠 온 섬도 저장됨")
