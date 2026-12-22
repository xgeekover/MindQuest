extends "res://tests/test_case.gd"
## M4 공방 함정·보스 문·순간이동 문 규칙(docs/maker/PLAN_MAKER.md §4·§5): 놓기 규칙, 도달 검사, 안개 공 움직임, 섬 파일.

var types: BlockTypes


func before_all() -> void:
	types = Content.block_types()


func _p(k: int, a: Vector3i, b = null, n: int = 0) -> Dictionary:
	var bb: Vector3i = a if b == null else b
	return {"k": k, "a": [a.x, a.y, a.z], "b": [bb.x, bb.y, bb.z], "n": n}


func _flat() -> MakerMap:
	return MakerMap.blank(32, MakerCatalog.GROUND_FLAT, types)


## 섬 둘(x 0..11 땅, x 12..19 안개 바다, x 20..31 땅)
func _split() -> MakerMap:
	var m := _flat()
	for x in range(12, 20):
		for z in 32:
			m.set_block(Vector3i(x, 1, z), 0)
			m.set_block(Vector3i(x, 0, z), 0)
	m.pieces.append(_p(MakerCatalog.P_START, Vector3i(2, 2, 2)))
	m.pieces.append(_p(MakerCatalog.P_GOAL, Vector3i(28, 2, 28)))
	return m


func test_01_cloud_rules() -> void:
	var m := _split()
	eq(MakerRules.check(m, types, _p(MakerCatalog.P_CLOUD, Vector3i(13, 1, 10))), "", "안개 바다 위 빈 곳에 뜬 구름")
	ok(MakerRules.check(m, types, _p(MakerCatalog.P_CLOUD, Vector3i(5, 1, 10))) != "", "땅 블록 칸에는 안 됨")
	m.set_block(Vector3i(14, 3, 10), types.num_of("stone"))
	ok(MakerRules.check(m, types, _p(MakerCatalog.P_CLOUD, Vector3i(14, 1, 10))) != "", "위 설 자리가 막힘")
	ok(MakerRules.check(m, types, _p(MakerCatalog.P_CLOUD, Vector3i(3, 2, 3))) != "", "시작 자리 가까이 안 됨")
	ok(MakerRules.check(m, types, _p(MakerCatalog.P_CLOUD, Vector3i(13, 23, 10))) != "", "판 꼭대기 넘음")
	m.pieces.append(_p(MakerCatalog.P_CLOUD, Vector3i(13, 1, 10)))
	ok(MakerRules.check(m, types, _p(MakerCatalog.P_CLOUD, Vector3i(13, 2, 10))) != "", "다른 구름 설 자리와 겹침")
	ok(not MakerRules.supports_piece(m, Vector3i(13, 0, 10)), "구름은 받침이 없음")
	eq(MakerRules.check_all(m, types), [], "섬 전체 검사 통과")


func test_02_trap_limit() -> void:
	var m := _flat()
	m.pieces.append(_p(MakerCatalog.P_START, Vector3i(1, 2, 1)))
	var n := 0
	for x in range(8, 30, 2):
		for z in range(8, 30, 3):
			if n < MakerCatalog.TRAP_MAX:
				m.pieces.append(_p(MakerCatalog.P_THORN, Vector3i(x, 2, z)))
				n += 1
	eq(MakerRules.count_traps(m), MakerCatalog.TRAP_MAX)
	ok(MakerRules.check(m, types, _p(MakerCatalog.P_THORN, Vector3i(6, 2, 20))) != "", "가시 한도")
	ok(MakerRules.check(m, types, _p(MakerCatalog.P_CLOUD, Vector3i(6, 3, 20))) != "", "구름도 함정 한도 안")
	ok(MakerRules.check(m, types, _p(MakerCatalog.P_FOG_BALL, Vector3i(6, 2, 20), Vector3i(6, 2, 24))) != "", "안개 공도 함정 한도 안")


func test_03_fog_ball_path() -> void:
	var m := _flat()
	eq(MakerRules.check(m, types, _p(MakerCatalog.P_FOG_BALL, Vector3i(10, 2, 10), Vector3i(16, 2, 10))), "", "곧은 길")
	ok(MakerRules.check(m, types, _p(MakerCatalog.P_FOG_BALL, Vector3i(10, 2, 10), Vector3i(16, 2, 12))) != "", "비스듬한 길")
	ok(MakerRules.check(m, types, _p(MakerCatalog.P_FOG_BALL, Vector3i(2, 2, 10), Vector3i(20, 2, 10))) != "", "너무 긴 길")


func test_04_goal_or_boss_door() -> void:
	var m := _flat()
	m.pieces.append(_p(MakerCatalog.P_GOAL, Vector3i(20, 2, 20)))
	ok(MakerRules.check(m, types, _p(MakerCatalog.P_BOSS_DOOR, Vector3i(10, 2, 10))) != "", "도착이 있으면 보스 문 안 됨")
	m.pieces.clear()
	m.pieces.append(_p(MakerCatalog.P_BOSS_DOOR, Vector3i(10, 2, 10), null, 1))
	ok(MakerRules.check(m, types, _p(MakerCatalog.P_GOAL, Vector3i(20, 2, 20))) != "", "보스 문이 있으면 도착 안 됨")
	eq(MakerRules.check(m, types, m.pieces[0], 0), "", "자기 자신은 괜찮음")
	ok(MakerRules.check(m, types, _p(MakerCatalog.P_BOSS_DOOR, Vector3i(12, 2, 12), null, 3), 0) != "", "모르는 보스")
	m.pieces.append(_p(MakerCatalog.P_START, Vector3i(2, 2, 2)))
	ok(MakerReach.analyze(m, types)["ok"], "보스 문이 섬의 끝")


func test_05_portal_rules() -> void:
	var m := _flat()
	ok(MakerRules.check(m, types, _p(MakerCatalog.P_PORTAL, Vector3i(10, 2, 10))) != "", "같은 칸 두 문")
	ok(MakerRules.check(m, types, _p(MakerCatalog.P_PORTAL, Vector3i(10, 2, 10), Vector3i(11, 2, 10))) != "", "바로 옆 두 문")
	eq(MakerRules.check(m, types, _p(MakerCatalog.P_PORTAL, Vector3i(10, 2, 10), Vector3i(20, 2, 20))), "")
	ok(MakerRules.check(m, types, _p(MakerCatalog.P_PORTAL, Vector3i(10, 2, 10), Vector3i(20, 1, 20))) != "", "둘째 문도 설 자리")
	for i in 3:
		m.pieces.append(_p(MakerCatalog.P_PORTAL, Vector3i(4 + i * 3, 2, 4), Vector3i(4 + i * 3, 2, 20)))
	ok(MakerRules.check(m, types, _p(MakerCatalog.P_PORTAL, Vector3i(20, 2, 8), Vector3i(26, 2, 8))) != "", "세 쌍까지")
	eq(MakerRules.piece_at(m, Vector3i(7, 2, 20)), 1, "둘째 문 칸도 차지")


func test_06_reach_cloud_portal_thorn() -> void:
	var m := _split()
	var r := MakerReach.analyze(m, types)
	ok(not r["ok"], "안개 바다가 가름")
	# 구름 다리(구름 위가 걷는 높이 2)
	var b := m.copy()
	for x in range(12, 20):
		b.pieces.append(_p(MakerCatalog.P_CLOUD, Vector3i(x, 1, 16)))
	eq(MakerRules.check_all(b, types), [], "구름 다리 규칙")
	ok(MakerReach.analyze(b, types)["ok"], "구름 발판으로 건넘")
	# 순간이동 문
	var c := m.copy()
	c.pieces.append(_p(MakerCatalog.P_PORTAL, Vector3i(8, 2, 8), Vector3i(24, 2, 8)))
	ok(MakerReach.analyze(c, types)["ok"], "순간이동 문으로 건넘")
	# 순간이동 문 반대쪽이 갇혀도 끝없이 돌지 않음
	var d := m.copy()
	d.pieces.append(_p(MakerCatalog.P_PORTAL, Vector3i(8, 2, 8), Vector3i(24, 2, 8)))
	var stone := types.num_of("stone")
	for x in range(20, 32):
		for y in range(2, 6):
			d.set_block(Vector3i(x, y, 12), stone)
	ok(not MakerReach.analyze(d, types)["ok"], "문 너머 벽이 막음")
	# 가시는 길을 막지 않음(하트만)
	var e := _flat()
	e.pieces.append(_p(MakerCatalog.P_START, Vector3i(2, 2, 2)))
	e.pieces.append(_p(MakerCatalog.P_GOAL, Vector3i(28, 2, 28)))
	for z in 32:
		e.pieces.append(_p(MakerCatalog.P_THORN, Vector3i(16, 2, z)))
	ok(MakerReach.analyze(e, types)["ok"], "가시 줄은 막지 않음")


func test_07_ball_motion() -> void:
	var b := {"a": Vector3(10.5, 2, 10.5), "d": Vector3(4, 0, 0), "len": 4.0, "t": 0.0}
	eq(MakerPlay.ball_offset(b), Vector3.ZERO, "처음은 a")
	b["t"] = 4.0 / MakerPlay.BALL_SPEED
	ok(MakerPlay.ball_offset(b).is_equal_approx(Vector3(4, 0, 0)), "끝 b")
	b["t"] = 6.0 / MakerPlay.BALL_SPEED
	ok(MakerPlay.ball_offset(b).is_equal_approx(Vector3(2, 0, 0)), "돌아오는 길")
	b["t"] = 8.0 / MakerPlay.BALL_SPEED
	ok(MakerPlay.ball_offset(b).length() < 0.001, "다시 a")
	var still := {"a": Vector3.ZERO, "d": Vector3.ZERO, "len": 0.0, "t": 3.0}
	eq(MakerPlay.ball_offset(still), Vector3.ZERO, "제자리 공")
	ok(MakerPlay.touches_thorn(Vector3(5.5, 2, 5.5), Vector3(5.9, 2, 5.5)))
	ok(not MakerPlay.touches_thorn(Vector3(5.5, 2, 5.5), Vector3(5.5, 3.2, 5.5)), "가시 위로 뛰면 안 닿음")


func test_08_codec_round_trip() -> void:
	var m := _split()
	m.pieces[1] = _p(MakerCatalog.P_BOSS_DOOR, Vector3i(28, 2, 28), null, 2)
	m.pieces.append(_p(MakerCatalog.P_CLOUD, Vector3i(13, 1, 16)))
	m.pieces.append(_p(MakerCatalog.P_THORN, Vector3i(8, 2, 20)))
	m.pieces.append(_p(MakerCatalog.P_FOG_BALL, Vector3i(25, 2, 4), Vector3i(25, 2, 12)))
	m.pieces.append(_p(MakerCatalog.P_PORTAL, Vector3i(8, 2, 8), Vector3i(24, 2, 8)))
	eq(MakerRules.check_all(m, types), [])
	var back := MakerCodec.decode(MakerCodec.encode(m), types)
	ok(back.get("ok", false), "다시 읽기")
	ok((back["map"] as MakerMap).same_as(m), "거리 그대로")


## 피하기 봇: 안개 공 길을 가로지르는 봇. 같은 입력이면 같은 결과, 공이 먼 끝에 갈 때를 기다리면 안 맞는다.
func _cross(wait_far: bool) -> int:
	var b := {"a": Vector3(10.5, 2, 10.5), "d": Vector3(6, 0, 0), "len": 6.0, "t": 0.0}
	var p := Vector3(11.5, 2, 6.5)
	var hits := 0
	var cool := 0.0
	var go := not wait_far
	for step in 60 * 12:
		var dt := 1.0 / 60.0
		b["t"] = float(b["t"]) + dt
		cool = maxf(0.0, cool - dt)
		if not go and MakerPlay.ball_offset(b).x > 5.0:
			go = true
		if go and p.z < 15.0:
			p.z += 4.0 * dt
		if cool <= 0.0 and MakerPlay.touches_ball(b, p):
			hits += 1
			cool = MakerPlay.HURT_COOL
	return hits


func test_09_dodge_bot() -> void:
	eq(_cross(true), 0, "기다렸다 건너면 안 맞음")
	eq(_cross(true), _cross(true), "같은 입력 같은 결과")
	eq(_cross(false), _cross(false), "같은 입력 같은 결과(바로 건넘)")
	ok(_cross(false) >= 0)
