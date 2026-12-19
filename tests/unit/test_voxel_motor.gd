extends "res://tests/test_case.gd"
## W2 칸 격자 걷기 모터(ADR-020 4항, docs/world3d/02 §7): 평지 걷기, 한 칸 턱 오르기, 두 칸은 점프로만,
## 세 칸은 못 오름, 천장, 물, 땅 끝, 끼임 풀기, 같은 입력 같은 결과.

var t: BlockTypes


func before_all() -> void:
	t = Content.block_types()


func _run(m: VoxelMotor, wish: Vector3, ticks: int, jump_at: Array = []) -> void:
	for i in ticks:
		m.tick(wish, jump_at.has(i))


func test_stand_and_walk() -> void:
	var land := LandData.new(t)
	var m := VoxelMotor.new(land, Vector3(0.5, 2.0, 0.5))
	_run(m, Vector3.ZERO, 60)
	eq(m.pos.y, 0.0, "땅에 내려섬")
	ok(m.on_floor, "바닥 위")
	_run(m, Vector3(1, 0, 0), 60)
	ok(absf(m.pos.x - 6.5) < 0.05, "1초에 6칸(%.2f)" % m.pos.x)
	eq(m.pos.y, 0.0)


func test_step_up_one() -> void:
	var land := LandData.new(t)
	for x in range(3, 12):
		for z in range(-2, 3):
			land.set_block(Vector3i(x, 0, z), 6)
	var m := VoxelMotor.new(land, Vector3(0.5, 0.0, 0.5))
	_run(m, Vector3.ZERO, 5)
	_run(m, Vector3(1, 0, 0), 60)
	eq(m.pos.y, 1.0, "한 칸 턱은 저절로 오름")
	ok(m.pos.x > 4.0, "계속 걸어감")


func test_two_needs_jump_three_blocked() -> void:
	var land := LandData.new(t)
	for x in range(3, 12):
		for z in range(-2, 3):
			land.set_block(Vector3i(x, 0, z), 6)
			land.set_block(Vector3i(x, 1, z), 6)
	var m := VoxelMotor.new(land, Vector3(0.5, 0.0, 0.5))
	_run(m, Vector3.ZERO, 5)
	_run(m, Vector3(1, 0, 0), 60)
	ok(m.pos.x < 2.75, "두 칸 벽에 막힘(%.2f)" % m.pos.x)
	ok(absf(m.pos.x - (3.0 - VoxelMotor.HALF)) < 0.01, "벽에 붙음")
	eq(m.pos.y, 0.0)
	_run(m, Vector3(1, 0, 0), 60, [0])
	eq(m.pos.y, 2.0, "점프하면 두 칸 위로")
	var land3 := LandData.new(t)
	for y in 3:
		for z in range(-2, 3):
			land3.set_block(Vector3i(3, y, z), 6)
	var m3 := VoxelMotor.new(land3, Vector3(0.5, 0.0, 0.5))
	_run(m3, Vector3.ZERO, 5)
	_run(m3, Vector3(1, 0, 0), 90, [0, 40])
	ok(m3.pos.x < 3.0 and m3.pos.y < 0.01, "세 칸은 못 오름")


func test_ceiling_and_low_gap() -> void:
	var land := LandData.new(t)
	for x in range(-2, 3):
		for z in range(-2, 3):
			land.set_block(Vector3i(x, 2, z), 6)
	var m := VoxelMotor.new(land, Vector3(0.5, 0.0, 0.5))
	_run(m, Vector3.ZERO, 5)
	_run(m, Vector3.ZERO, 30, [0])
	ok(m.pos.y + VoxelMotor.HEIGHT <= 2.0 + 0.001, "천장에 머리가 막힘")
	_run(m, Vector3.ZERO, 60)
	eq(m.pos.y, 0.0, "다시 바닥")
	# 한 칸 높이 틈(머리가 닿음)은 지나가지 못함
	var land2 := LandData.new(t)
	for z in range(-2, 3):
		land2.set_block(Vector3i(3, 1, z), 6)
	var m2 := VoxelMotor.new(land2, Vector3(0.5, 0.0, 0.5))
	_run(m2, Vector3.ZERO, 5)
	_run(m2, Vector3(1, 0, 0), 60)
	ok(m2.pos.x < 3.0, "1칸 틈은 막힘")


func test_water_swim() -> void:
	var land := LandData.new(t)
	var water := t.num_of("water")
	for x in range(0, 8):
		for z in range(-3, 4):
			for y in [-3, -2, -1]:
				land.set_block(Vector3i(x, y, z), water)
	var m := VoxelMotor.new(land, Vector3(3.5, 0.0, 0.5))
	_run(m, Vector3.ZERO, 120)
	ok(m.in_water, "물속")
	ok(m.pos.y < 0.0 and m.pos.y > -3.01, "가라앉음(%.2f)" % m.pos.y)
	var y0 := m.pos.y
	_run(m, Vector3.ZERO, 20, range(20))
	ok(m.pos.y > y0, "점프 버튼으로 떠오름")
	var x0 := m.pos.x
	_run(m, Vector3(1, 0, 0), 30)
	ok(absf((m.pos.x - x0) - 1.5) < 0.2, "물속 걷기는 절반(%.2f)" % (m.pos.x - x0))
	# 물가로 나가기: 턱 오르기
	var mm := VoxelMotor.new(land, Vector3(6.5, -1.0, 0.5))
	_run(mm, Vector3(1, 0, 0), 60, range(0, 60, 10))
	_run(mm, Vector3(1, 0, 0), 60)
	eq(mm.pos.y, 0.0, "물에서 땅으로 올라옴")
	ok(mm.pos.x > 8.0)


func test_world_edge_and_fall_through_hole() -> void:
	var land := LandData.new(t)
	var m := VoxelMotor.new(land, Vector3(2046.5, 0.0, 0.5))
	_run(m, Vector3(1, 0, 0), 60)
	ok(m.pos.x <= 2048.0 - VoxelMotor.HALF + 0.001, "땅 끝은 벽(%.3f)" % m.pos.x)
	land.set_block(Vector3i(10, -1, 0), 0)
	land.set_block(Vector3i(10, -2, 0), 0)
	var m2 := VoxelMotor.new(land, Vector3(10.5, 0.0, 0.5))
	_run(m2, Vector3.ZERO, 60)
	eq(m2.pos.y, -2.0, "판 구멍으로 떨어짐")


func test_unstuck() -> void:
	var land := LandData.new(t)
	land.set_block(Vector3i(0, 0, 0), 6)
	land.set_block(Vector3i(0, 1, 0), 6)
	var m := VoxelMotor.new(land, Vector3(0.5, 0.0, 0.5))
	ok(m.collides(m.pos), "블록 속")
	ok(m.unstuck(), "풀어 줌")
	ok(not m.collides(m.pos), "빈 자리")
	eq(m.pos.y, 2.0, "바로 위로")
	var land2 := LandData.new(t)
	for x in range(-3, 4):
		for z in range(-3, 4):
			for y in range(0, 10):
				land2.set_block(Vector3i(x, y, z), 6)
	var m2 := VoxelMotor.new(land2, Vector3(0.5, 3.0, 0.5))
	ok(m2.unstuck())
	ok(not m2.collides(m2.pos), "둘레 가장 가까운 설 자리")
	ok(absf(m2.pos.x - 0.5) + absf(m2.pos.z - 0.5) <= 8.0)
	ok(not m.unstuck(), "끼지 않았으면 그대로")


func test_deterministic() -> void:
	var land := LandData.new(t)
	for i in 6:
		land.set_block(Vector3i(2 + i, i % 2, i), 6)
	var a := VoxelMotor.new(land, Vector3(0.5, 0.0, 0.5))
	var b := VoxelMotor.new(land, Vector3(0.5, 0.0, 0.5))
	var wish := Vector3(0.8, 0, 0.6)
	_run(a, wish, 200, [30, 90])
	_run(b, wish, 200, [30, 90])
	eq(a.pos, b.pos, "같은 입력이면 같은 자리")
