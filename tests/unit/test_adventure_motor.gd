extends "res://tests/test_case.gd"
## 모험 모드 A1: 글자 지도(StageGrid)와 달리기·점프 모터(PlatformerMotor) (T-A1-01·02·07).
## 기준 값은 docs/adventure/02 §3.1의 등가속도 계산이다. 허용 오차 ±0.1칸(완료 기준).

const TOL := 0.1
const R := PlatformerMotor.IN_RIGHT
const L := PlatformerMotor.IN_LEFT
const HELD := PlatformerMotor.IN_JUMP_HELD
const PRESS := PlatformerMotor.IN_JUMP_PRESSED | PlatformerMotor.IN_JUMP_HELD


## 넓은 평지(윗면 y=1)
func _flat(w: int = 60) -> StageGrid:
	var rows: Array = []
	for i in 8:
		rows.append(".".repeat(w))
	rows.append("#".repeat(w))
	return StageGrid.parse(rows)


func _motor(g: StageGrid, x: float, y: float, assist: bool = false) -> PlatformerMotor:
	var m := PlatformerMotor.new(g, Vector2(x, y))
	m.assist = assist
	return m


## 점프를 누른 걸음부터 다시 땅에 닿을 때까지 돌린다. {dist, peak, frames}
func _jump(m: PlatformerMotor, dir: int, hold_frames: int = 1000) -> Dictionary:
	var x0 := m.pos.x
	var y0 := m.pos.y
	var peak := y0
	var k := 0
	while k < 300:
		var b := dir
		if k == 0:
			b |= PRESS
		elif k < hold_frames:
			b |= HELD
		m.step(b)
		peak = maxf(peak, m.pos.y)
		k += 1
		if m.on_ground:
			break
	return {"dist": absf(m.pos.x - x0), "peak": peak - y0, "frames": k}


func test_grid_parse_and_queries() -> void:
	var g := StageGrid.parse(["..o..", "..=.L", "#^#E#"])
	ok(g.is_valid(), "정상 지도: %s" % str(g.errors))
	eq(g.width, 5)
	eq(g.height, 3)
	ok(g.is_solid(0, 0), "아래 줄 #은 y=0")
	ok(g.is_hazard(1, 0), "^ 가시덤불")
	ok(g.is_oneway(2, 1), "= 얇은 발판")
	ok(not g.is_solid(2, 1), "얇은 발판은 단단하지 않음")
	ok(g.is_standable_top(2, 1) and g.is_standable_top(0, 0), "얇은 발판·땅 위에 설 수 있음")
	ok(g.is_solid(-1, 1) and g.is_solid(5, 1), "지도 밖 왼쪽·오른쪽은 벽")
	ok(not g.is_solid(1, -1), "지도 아래는 낭떠러지(빈칸)")
	eq(g.marks.size(), 3, "o·L·E 표시 3개")
	eq(g.tile_at(3, 0), StageGrid.EMPTY, "E 자리는 칸으로는 빈칸")
	eq(g.cell_to_feet(1, 1), Vector2(1.5, 1.0), "[열 1, 줄 1] → 발 (1.5, 1)")
	eq(g.feet_to_cell(Vector2(1.5, 1.0)), Vector2i(1, 1), "거꾸로도 같음")
	eq(g.count(StageGrid.SOLID), 3, "단단한 칸 3개(가시덤불·E 자리는 따로 셈)")


func test_grid_errors() -> void:
	var g := StageGrid.parse(["...", "..", "#X#"])
	ok(not g.is_valid(), "줄 길이가 다르고 모르는 글자")
	eq(g.errors.size(), 2, str(g.errors))
	var big := StageGrid.parse([".".repeat(241)])
	ok(not big.is_valid(), "폭 241은 한도(240)를 넘음")
	ok(not StageGrid.parse([]).is_valid(), "빈 지도")


func test_run_speed() -> void:
	var g := _flat()
	var m := _motor(g, 5.5, 1.0)
	ok(m.on_ground, "평지 위에서 시작하면 땅")
	for i in 60:
		m.step(R)
	ok(absf(m.pos.x - 10.5) < 0.001, "1초에 5칸: %.4f" % m.pos.x)
	ok(m.on_ground and absf(m.pos.y - 1.0) < 0.0001, "평지를 달리는 동안 땅에 붙어 있음")
	var a := _motor(g, 5.5, 1.0, true)
	for i in 60:
		a.step(R)
	ok(absf(a.pos.x - 9.5) < 0.001, "도움 모드 1초에 4칸(80%%): %.4f" % a.pos.x)
	var s := _motor(g, 5.5, 1.0)
	for i in 30:
		s.step(L | R)
	ok(absf(s.pos.x - 5.5) < 0.0001, "왼쪽·오른쪽을 같이 누르면 멈춤")


func test_flat_jump_matches_calculation() -> void:
	var g := _flat()
	var j := _jump(_motor(g, 5.5, 1.0), R)
	ok(absf(j["peak"] - 2.0167) <= TOL, "최고 높이 2.02칸 ±0.1: %.4f" % j["peak"])
	ok(absf(j["dist"] - 3.6667) <= TOL, "평지 점프 거리 3.67칸 ±0.1: %.4f" % j["dist"])
	eq(j["frames"], 44, "체공 0.73초 = 44걸음")
	var a := _jump(_motor(g, 5.5, 1.0, true), R)
	ok(absf(a["dist"] - 2.9333) <= TOL, "도움 모드 점프 거리 2.93칸 ±0.1: %.4f" % a["dist"])
	ok(absf(a["peak"] - 2.0167) <= TOL, "도움 모드도 높이는 같음")


func test_jump_onto_higher_step_distance() -> void:
	# 1칸 높은 곳으로 뛰면 3.14칸 근처에서 그 높이를 다시 지난다(02 §3.1)
	var g := _flat()
	var m := _motor(g, 5.5, 1.0)
	var x0 := m.pos.x
	var k := 0
	var passed := -1.0
	var prev_y := m.pos.y
	while k < 60:
		m.step(R | (PRESS if k == 0 else HELD))
		if m.vel.y < 0.0 and prev_y >= 2.0 and m.pos.y < 2.0:
			passed = m.pos.x - x0
			break
		prev_y = m.pos.y
		k += 1
	ok(absf(passed - 3.14) <= TOL, "+1칸 높이를 내려오며 지나는 거리 3.14 ±0.1: %.4f" % passed)


func test_short_jump_is_lower() -> void:
	var g := _flat()
	var tall := _jump(_motor(g, 5.5, 1.0), 0)
	var short := _jump(_motor(g, 5.5, 1.0), 0, 4)
	ok(short["peak"] < tall["peak"] * 0.6, "일찍 떼면 낮게: %.3f < %.3f" % [short["peak"], tall["peak"]])
	ok(short["peak"] > 0.3, "그래도 조금은 뜀: %.3f" % short["peak"])


## 1칸 높은 단에서 오른쪽 끝으로 걸어 나가며 k번째 공중 걸음에 누른다.
func _coyote_try(k: int) -> bool:
	var g := StageGrid.parse([".".repeat(30), ".".repeat(30), "#".repeat(10) + ".".repeat(20), "#".repeat(30)])
	var m := _motor(g, 8.5, 2.0)
	var air := 0
	for i in 200:
		var b := R
		if not m.on_ground:
			air += 1
		if air == k and k > 0:
			b |= PRESS
		m.step(b)
		if "jump" in m.events:
			return true
		if air > k + 1:
			return false
	return false


func test_coyote_boundary() -> void:
	eq(PlatformerMotor.COYOTE_FRAMES, roundi(0.10 * 60), "코요테 0.10초")
	ok(_coyote_try(1), "떨어진 첫 걸음에 누르면 점프")
	ok(_coyote_try(PlatformerMotor.COYOTE_FRAMES), "6번째 공중 걸음까지 점프")
	ok(not _coyote_try(PlatformerMotor.COYOTE_FRAMES + 1), "7번째 공중 걸음에는 점프 안 됨")


## 높은 곳에서 떨어지다 착지 n걸음 전에 누른다. 땅에 닿은 다음 걸음에 점프가 나오면 true.
func _buffer_try(before: int) -> bool:
	var g := _flat()
	# 먼저 아무것도 안 누르고 몇 걸음 만에 닿는지 잰다
	var probe := _motor(g, 5.5, 4.0)
	var land := 0
	for i in 200:
		probe.step(0)
		if probe.on_ground:
			land = probe.frame
			break
	var m := _motor(g, 5.5, 4.0)
	var press_at := land + 1 - before
	for i in land + 3:
		var b := HELD
		if m.frame + 1 == press_at:
			b = PRESS
		m.step(b)
		if "jump" in m.events:
			return true
	return false


func test_jump_buffer_boundary() -> void:
	eq(PlatformerMotor.BUFFER_FRAMES, floori(0.12 * 60), "미리 누르기 0.12초")
	ok(_buffer_try(0), "땅에 닿은 다음 걸음에 누르면 점프")
	ok(_buffer_try(PlatformerMotor.BUFFER_FRAMES), "7걸음 전에 누른 것도 인정")
	ok(not _buffer_try(PlatformerMotor.BUFFER_FRAMES + 1), "8걸음 전에 누른 것은 인정 안 함")


func test_no_double_jump_without_tool() -> void:
	var g := _flat()
	var m := _motor(g, 5.5, 1.0)
	m.step(PRESS)
	for i in 10:
		m.step(HELD)
	m.step(PRESS)
	ok(not ("double_jump" in m.events), "구름 장화 없이는 공중 점프 없음")
	var d := _motor(g, 5.5, 1.0)
	d.double_jump = true
	d.step(PRESS)
	for i in 10:
		d.step(HELD)
	d.step(PRESS)
	ok("double_jump" in d.events, "구름 장화를 켜면 공중에서 한 번 더")
	d.step(0)
	d.step(PRESS)
	ok(not ("double_jump" in d.events), "공중 점프는 한 번만")


func test_walls_ceiling_and_oneway() -> void:
	# 벽: 오른쪽으로 달려도 벽 앞에서 멈춤
	var g := StageGrid.parse(["..........", "......#...", "......#...", "##########"])
	var m := _motor(g, 2.5, 1.0)
	for i in 120:
		m.step(R)
	ok(absf(m.pos.x - (6.0 - PlatformerMotor.HALF_W)) < 0.0001, "벽 앞 %.4f" % m.pos.x)
	# 천장: 머리 위 2칸에 천장이 있으면 최고 높이가 0.6칸으로 막힘
	var c := StageGrid.parse(["#####", ".....", ".....", "#####"])
	var cm := _motor(c, 2.5, 1.0)
	var j := _jump(cm, 0)
	ok(absf(j["peak"] - (2.0 - PlatformerMotor.BODY_H)) < 0.001, "천장에 머리 부딪힘: %.4f" % j["peak"])
	# 얇은 발판: 아래에서 뛰어 통과하고 위에 내려앉는다(높이 +2)
	var o := StageGrid.parse([".....", ".....", "..=..", ".....", "#####"])
	var om := _motor(o, 2.5, 1.0)
	_jump(om, 0)
	ok(om.on_ground and absf(om.pos.y - 3.0) < 0.0001, "얇은 발판 위에 섬: y=%.4f" % om.pos.y)
	# 얇은 발판 옆으로는 막히지 않는다
	var side := StageGrid.parse(["......", "..===.", "######"])
	var sm := _motor(side, 0.5, 1.0)
	for i in 60:
		sm.step(R)
	ok(sm.pos.x > 5.0, "얇은 발판은 옆으로 지나감: %.3f" % sm.pos.x)


func test_two_tile_step_reachable() -> void:
	# 설계 규칙: 한 번에 오르는 높이 ≤2칸. 바로 옆에서 오른쪽을 누르고 길게 뛰면 2칸 단 위에 선다.
	for assist in [false, true]:
		var g := StageGrid.parse([".........", ".........", ".........", "....#####", "....#####", "#########"])
		var m := _motor(g, 3.5, 1.0, assist)
		var j := _jump(m, R)
		ok(m.on_ground and absf(m.pos.y - 3.0) < 0.0001 and m.pos.x + PlatformerMotor.HALF_W > 4.2,
			"2칸 단 위 (도움 %s): x=%.3f y=%.3f" % [assist, m.pos.x, m.pos.y])


func test_pit_and_assist_bubble() -> void:
	var g := StageGrid.parse(["..........", "..........", "#####.....", "#####....."])
	var m := _motor(g, 2.5, 2.0)
	var got := []
	for i in 200:
		m.step(R)
		got.append_array(m.events)
		if "pit" in m.events:
			break
	ok("pit" in got, "낭떠러지에 빠짐")
	ok(m.on_ground and absf(m.pos.x - 4.5) < 0.0001 and absf(m.pos.y - 2.0) < 0.0001,
		"직전 발판(마지막 땅 칸 가운데)으로 돌아옴: %s" % str(m.pos))
	var a := _motor(g, 2.5, 2.0, true)
	var got2 := []
	for i in 200:
		a.step(R)
		got2.append_array(a.events)
		if "bubble" in a.events:
			break
	ok("bubble" in got2 and not ("pit" in got2), "도움 모드는 거품(하트 안 잃음, 하트는 A2)")
	ok(a.on_ground and absf(a.pos.x - 4.5) < 0.0001, "도움 모드도 직전 발판으로")


func test_thorn_contact_event() -> void:
	var g := StageGrid.parse(["........", "........", "##^^####"])
	var m := _motor(g, 0.5, 1.0)
	var touched := false
	for i in 60:
		m.step(R)
		if "thorn" in m.events:
			touched = true
			break
	ok(touched, "가시덤불 위로 걸어가면 닿음(결과는 A2에서 하트)")
	ok(m.on_ground, "가시덤불은 밟히는 칸(빠지지 않음)")
	# 뛰어넘으면 닿지 않음
	var j := _motor(g, 1.5, 1.0)
	var hit := false
	for i in 50:
		j.step(R | (PRESS if i == 0 else HELD))
		if "thorn" in j.events:
			hit = true
		if i > 2 and j.on_ground:
			break
	ok(not hit and j.pos.x > 4.0, "2칸 가시덤불을 뛰어넘음: x=%.3f" % j.pos.x)


func test_bits_helper() -> void:
	eq(PlatformerMotor.bits(true, false, false, false), PlatformerMotor.IN_LEFT)
	eq(PlatformerMotor.bits(false, true, true, false), R | PRESS, "새로 누르면 누름+누르고 있음")
	eq(PlatformerMotor.bits(false, false, false, true), HELD)
