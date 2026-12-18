extends "res://tests/test_case.gd"
## 모험 모드 A5: 새 칸(무너지는 구름·데이터 벨트·바람 구멍·숨은 발판·덩굴 벽)과 모터·도달 검사 (T-A5-01·03).
## 무너지는 시간·저울 발판은 지역(StageRegion)이 정하므로 통합 시험(test_adventure_a5.gd)에서 본다.

const R := PlatformerMotor.IN_RIGHT
const L := PlatformerMotor.IN_LEFT
const PRESS := PlatformerMotor.IN_JUMP_PRESSED | PlatformerMotor.IN_JUMP_HELD


func _run(m: PlatformerMotor, bits: int, n: int) -> void:
	for i in n:
		m.step(bits)


func test_01_parse_new_tiles() -> void:
	var g := StageGrid.parse(["..h..", ".w.|.", "%<>|#"])
	ok(g.is_valid(), "새 글자 읽음: %s" % str(g.errors))
	eq(g.tile_at(0, 0), StageGrid.CLOUD)
	eq(g.tile_at(1, 0), StageGrid.BELT_L)
	eq(g.tile_at(2, 0), StageGrid.BELT_R)
	eq(g.tile_at(3, 0), StageGrid.VINE)
	eq(g.tile_at(1, 1), StageGrid.WIND)
	eq(g.tile_at(2, 2), StageGrid.HIDDEN)
	eq(g.hidden_cells, [Vector2i(2, 2)], "숨은 발판 자리 기억")
	ok(g.is_standable_top(0, 0) and g.is_standable_top(1, 0) and g.is_standable_top(3, 0), "구름·벨트·덩굴 위에 설 수 있음")
	ok(not g.is_standable_top(2, 2), "숨은 발판은 랜턴 없이 못 밟음")
	ok(g.is_solid(1, 0) and g.is_solid(3, 1) and not g.is_solid(0, 0), "벨트·덩굴은 단단, 구름은 얇은 발판")
	ok(not g.is_solid(1, 1) and g.is_wind(1, 1), "바람 구멍은 빈칸")
	g.reveal_hidden(true)
	ok(g.is_standable_top(2, 2) and g.hidden_revealed(), "랜턴을 켜면 숨은 발판이 얇은 발판")
	var c := g.copy()
	g.reveal_hidden(false)
	ok(not g.is_standable_top(2, 2) and c.is_standable_top(2, 2), "복사본은 따로, 다시 숨김")
	eq(c.hidden_cells.size(), 1, "복사본도 숨은 발판 목록을 가짐")


func test_02_cloud_lands_like_oneway() -> void:
	# 구름은 위에서만 밟힌다: 아래에서 뛰어 지나가고, 위에서 내려오면 선다.
	var g := StageGrid.parse(["......", "......", "..%%..", "......", "######"])
	var m := PlatformerMotor.new(g, Vector2(2.5, 1.0))
	m.step(PRESS)
	var top := 0.0
	for i in 80:
		m.step(PlatformerMotor.IN_JUMP_HELD)
		top = maxf(top, m.pos.y)
		if m.on_ground and i > 5:
			break
	ok(top > 3.0, "구름을 아래에서 뚫고 올라감(최고 %.2f)" % top)
	ok(m.on_ground and is_equal_approx(m.pos.y, 3.0), "구름 위에 내려섬(y %.3f)" % m.pos.y)
	m.last_safe = Vector2(0.5, 1.0)
	m._remember_safe()
	eq(m.last_safe, Vector2(0.5, 1.0), "구름 위는 돌아올 자리로 기억하지 않음")


func test_03_belt_pushes() -> void:
	var g := StageGrid.parse(["..........", "..........", "###>>>>###"])
	var m := PlatformerMotor.new(g, Vector2(3.5, 1.0))
	_run(m, 0, 60)
	ok(absf(m.pos.x - 5.5) < 0.05 or m.pos.x > 5.4, "가만히 서 있으면 1초에 약 2칸 밀림(%.2f)" % m.pos.x)
	var a := PlatformerMotor.new(g, Vector2(3.5, 1.0))
	a.assist = true
	_run(a, 0, 60)
	ok(absf(a.pos.x - (3.5 + PlatformerMotor.BELT_SPEED * PlatformerMotor.ASSIST_BELT_RATE)) < 0.05, "도움 모드는 70%%(%.2f)" % a.pos.x)
	var b := PlatformerMotor.new(g, Vector2(6.5, 1.0))
	_run(b, L, 30)
	ok(absf(b.pos.x - (6.5 - 1.5)) < 0.05, "거슬러 걸으면 느려짐: 반 초에 1.5칸(%.2f)" % b.pos.x)
	var c := PlatformerMotor.new(g, Vector2(1.5, 1.0))
	_run(c, 0, 30)
	eq(c.pos.x, 1.5, "보통 땅에서는 밀리지 않음")


func test_04_wind_lifts_to_cap() -> void:
	# 바람 구멍 3칸 위에 얇은 발판 뚜껑. 걸어 들어가면 떠올라 뚜껑 위에 선다.
	var rows := [
		"........",
		"........",
		"...==...",
		"...ww...",
		"...ww...",
		"...ww...",
		"...ww...",
		"########",
	]
	var g := StageGrid.parse(rows)
	var m := PlatformerMotor.new(g, Vector2(1.5, 1.0))
	_run(m, R, 30)       # 바람 칸 안으로
	var saw_wind := false
	for i in 120:
		m.step(0)
		if "wind" in m.events:
			saw_wind = true
		if m.on_ground and m.pos.y > 2.0:
			break
	ok(saw_wind, "바람에 실림")
	ok(m.on_ground and is_equal_approx(m.pos.y, 6.0), "뚜껑(윗면 6) 위에 섬: y %.3f" % m.pos.y)
	ok(m.vel.y <= 0.0, "섰을 때 위로 가지 않음")


func test_05_vine_climb_needs_gloves() -> void:
	var rows := [
		"..........",
		"......|###",
		"......|...",
		"......|...",
		"......|...",
		"......|...",
		"##########",
	]
	var g := StageGrid.parse(rows)
	var no := PlatformerMotor.new(g, Vector2(4.5, 1.0))
	no.double_jump = true
	_run(no, R, 30)
	no.step(R | PRESS)
	for i in 14:
		no.step(R | PlatformerMotor.IN_JUMP_HELD)
	no.step(R)
	no.step(R | PRESS)
	for i in 100:
		no.step(R | PlatformerMotor.IN_JUMP_HELD)
		if no.on_ground and i > 5:
			break
	ok(no.pos.y < 2.0, "장갑 없으면 5칸 덩굴 벽(2단 점프로도) 못 오름: y %.2f" % no.pos.y)
	var yes := PlatformerMotor.new(g, Vector2(4.5, 1.0))
	yes.can_climb = true
	var saw := false
	for i in 200:
		yes.step(R)
		if "climb" in yes.events:
			saw = true
		if yes.on_ground and yes.pos.y > 4.0:
			break
	ok(saw, "덩굴에 붙으면 climb")
	ok(yes.on_ground and is_equal_approx(yes.pos.y, 6.0) and yes.pos.x > 6.5, "장갑이 있으면 올라가 선반 위에 섬: %s" % str(yes.pos))


func test_06_reachability_with_abilities() -> void:
	# 덩굴 벽 너머 높은 선반의 카드: 장갑이 있어야 닿는다.
	var rows := [
		"...........",
		"......|####",
		"......|....",
		"......|....",
		"......|....",
		"......|....",
		"###########",
	]
	var g := StageGrid.parse(rows)
	var start := Vector2i(1, 1)
	var goal := Vector2i(9, 6)
	ok(not Reachability.check(g, start, goal, false, 0, true)["ok"], "장갑 없이는 닿지 않음(장화가 있어도)")
	ok(Reachability.check(g, start, goal, false, 0, false, true)["ok"], "장갑이 있으면 닿음")
	# 숨은 발판 계단: 랜턴을 켜야 닿는다
	var rows2 := [
		"..........",
		"........##",
		"......hh..",
		"..........",
		"...hh.....",
		"..........",
		"##########",
	]
	var h := StageGrid.parse(rows2)
	var goal2 := Vector2i(9, 6)
	ok(not Reachability.check(h, start, goal2, false, 0, true)["ok"], "랜턴 없이는 닿지 않음")
	h.reveal_hidden(true)
	ok(Reachability.check(h, start, goal2, false, 0, false)["ok"], "랜턴이 있으면 닿음")
	# 바람 구멍으로 높은 선반
	var rows3 := [
		"..........",
		"...==#####",
		"...ww.....",
		"...ww.....",
		"...ww.....",
		"...ww.....",
		"##########",
	]
	var w := StageGrid.parse(rows3)
	ok(Reachability.check(w, start, Vector2i(8, 6), false, 0)["ok"], "바람 구멍으로 5칸 위 선반에 닿음")
	ok(Reachability.check(w, start, Vector2i(8, 6), true, 0)["ok"], "도움 모드에서도")
	# 벨트를 거슬러 건너기
	var rows4 := [
		"............",
		"............",
		"###<<<<<<###",
	]
	var b := StageGrid.parse(rows4)
	ok(Reachability.check(b, Vector2i(1, 1), Vector2i(10, 1), false, 0)["ok"], "왼쪽으로 미는 벨트를 거슬러 건넘")
	ok(Reachability.check(b, Vector2i(1, 1), Vector2i(10, 1), true, 0)["ok"], "도움 모드에서도")
