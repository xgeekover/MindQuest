class_name VoxelMotor
extends RefCounted
## 블록 땅 칸 격자 걷기 모터(W2, ADR-020 4항, docs/world3d/02 §7).
## 물리 엔진 없이 캐릭터 상자(폭 0.6, 키 1.7)와 단단한 칸을 축마다 직접 비교한다.
## 1/60초 고정 걸음(tick)이라 같은 입력이면 같은 결과(시험으로 확인).
## - 걷기 6m/s, 한 칸 턱은 저절로 오름(땅 위·물속), 점프 두 칸 높이, 중력 25m/s².
## - 물속: 걷기 절반, 천천히 가라앉고 점프로 떠오름.
## - 땅 끝(가로·세로)과 −32층 아래는 벽. 블록 속에 끼면 unstuck.
## pos = 발 가운데(상자 바닥 가운데).

const HALF := 0.3
const HEIGHT := 1.7
const SPEED := 6.0
const GRAVITY := 25.0
const JUMP_V := 10.6         # 최고 높이 약 2.25칸
const SWIM_UP := 3.2
const SINK := -1.4
const MAX_FALL := -30.0
const DT := 1.0 / 60.0
const EPS := 0.0005
const SUB := 0.4             # 한 번에 움직이는 최대 거리(칸 건너뛰기 막기)

var land: LandData
var pos := Vector3.ZERO
var vel := Vector3.ZERO
var on_floor := false
var in_water := false
## 마지막 걸음에서 턱을 오른 횟수(시험·발소리용)
var stepped := 0
## 날기(W3, OD-W03): 중력 없이 fly_target_y 높이로 천천히 오르내린다.
var flying := false
## 점프 세기(W4: 구름 장화가 있으면 섬에서 세 칸)
var jump_v := JUMP_V
var fly_target_y := 0.0
const FLY_SPEED := 8.0
const FLY_VSPEED := 6.0


func _init(l: LandData = null, start: Vector3 = Vector3.ZERO) -> void:
	land = l
	pos = start


func solid_cell(c: Vector3i) -> bool:
	if c.y < LandTerrain.MIN_Y:
		return true
	if c.y > LandTerrain.MAX_Y:
		return false
	if c.x < LandTerrain.MIN_X or c.x > LandTerrain.MAX_X or c.z < LandTerrain.MIN_Z or c.z > LandTerrain.MAX_Z:
		return true
	if land.blockers.has(c):
		return true
	var b := land.get_block(c)
	return b != 0 and land.types.solid[b] == 1


func liquid_cell(c: Vector3i) -> bool:
	if not LandTerrain.in_bounds(c):
		return false
	var b := land.get_block(c)
	return b != 0 and land.types.liquid[b] == 1


## p에 상자를 두면 단단한 칸과 겹치는가
func collides(p: Vector3) -> bool:
	var x0 := floori(p.x - HALF + EPS)
	var x1 := floori(p.x + HALF - EPS)
	var y0 := floori(p.y + EPS)
	var y1 := floori(p.y + HEIGHT - EPS)
	var z0 := floori(p.z - HALF + EPS)
	var z1 := floori(p.z + HALF - EPS)
	for y in range(y0, y1 + 1):
		for z in range(z0, z1 + 1):
			for x in range(x0, x1 + 1):
				if solid_cell(Vector3i(x, y, z)):
					return true
	return false


## 한 걸음. wish = 가고 싶은 방향(x, z, 길이 1 이하), jump = 점프 버튼.
func tick(wish: Vector3, jump: bool, dt: float = DT) -> void:
	stepped = 0
	in_water = liquid_cell(Vector3i(floori(pos.x), floori(pos.y + 0.5), floori(pos.z)))
	var w := Vector3(wish.x, 0, wish.z)
	if w.length() > 1.0:
		w = w.normalized()
	var spd := FLY_SPEED if flying else SPEED * (0.5 if in_water else 1.0)
	vel.x = w.x * spd
	vel.z = w.z * spd
	if flying:
		fly_target_y = clampf(fly_target_y, LandTerrain.MIN_Y + 1.0, LandTerrain.MAX_Y + 2.0)
		vel.y = clampf((fly_target_y - pos.y) * 5.0, -FLY_VSPEED, FLY_VSPEED)
	elif in_water:
		vel.y = move_toward(vel.y, SINK, 8.0 * dt)
		if jump:
			vel.y = SWIM_UP
	else:
		vel.y = maxf(vel.y - GRAVITY * dt, MAX_FALL)
		if jump and on_floor:
			vel.y = jump_v
	var can_step := on_floor or in_water or flying
	_move_h(0, vel.x * dt, can_step)
	_move_h(2, vel.z * dt, can_step)
	_move_v(vel.y * dt)


func _move_h(axis: int, d: float, can_step: bool) -> void:
	var left := d
	while absf(left) > 0.0:
		var s := clampf(left, -SUB, SUB)
		left -= s
		var np := pos
		np[axis] += s
		if not collides(np):
			pos = np
			continue
		# 한 칸 턱 오르기: 다음 정수 높이로, 지금 자리 머리 위도 비어 있어야 함
		if can_step:
			var lifted := floorf(pos.y + EPS) + 1.0
			if lifted - pos.y <= 1.0 + EPS:
				var up := pos
				up.y = lifted
				var up_np := np
				up_np.y = lifted
				if not collides(up) and not collides(up_np):
					pos = up_np
					stepped += 1
					continue
		# 막힘: 막은 칸 경계까지 붙인다
		if s > 0.0:
			pos[axis] = floorf(np[axis] + HALF - EPS) - HALF - EPS
		else:
			pos[axis] = floorf(np[axis] - HALF + EPS) + 1.0 + HALF + EPS
		if collides(pos):
			pos[axis] = np[axis] - s   # 붙인 자리도 막히면 움직이지 않음
		if axis == 0:
			vel.x = 0.0
		else:
			vel.z = 0.0
		return


func _move_v(d: float) -> void:
	on_floor = false
	var left := d
	while absf(left) > 0.0:
		var s := clampf(left, -SUB, SUB)
		left -= s
		var np := pos
		np.y += s
		if not collides(np):
			pos = np
			continue
		if s < 0.0:
			pos.y = floorf(np.y + EPS) + 1.0
			on_floor = true
		else:
			pos.y = floorf(np.y + HEIGHT - EPS) - HEIGHT - EPS
		if collides(pos):
			pos.y = np.y - s
		vel.y = 0.0
		return
	# 움직이지 않았어도 발밑이 단단하면 바닥 위
	if d == 0.0 or not on_floor:
		var below := pos
		below.y -= 0.01
		on_floor = collides(below) and absf(pos.y - roundf(pos.y)) < 0.002


## 블록 속에 끼었으면 풀어 준다. 바로 위 3칸 안 빈 자리 → 둘레 8칸 안 가장 가까운 설 자리 → 위로 끝까지.
## 움직였으면 true.
func unstuck() -> bool:
	if not collides(pos):
		return false
	var base := Vector3(pos.x, floorf(pos.y), pos.z)
	for dy in range(0, 4):
		var p := base + Vector3(0, dy, 0)
		if not collides(p):
			pos = p
			vel = Vector3.ZERO
			return true
	var cx := floori(pos.x)
	var cz := floori(pos.z)
	var cy := floori(pos.y)
	var best := Vector3.INF
	var best_d := INF
	for r in range(1, 9):
		for dx in range(-r, r + 1):
			for dz in range(-r, r + 1):
				if maxi(absi(dx), absi(dz)) != r:
					continue
				for dy in range(-2, 4):
					var c := Vector3i(cx + dx, cy + dy, cz + dz)
					var p := Vector3(c.x + 0.5, c.y, c.z + 0.5)
					if not collides(p) and solid_cell(c + Vector3i.DOWN):
						var dist := p.distance_squared_to(pos)
						if dist < best_d:
							best_d = dist
							best = p
		if best_d < INF:
			pos = best
			vel = Vector3.ZERO
			return true
	var p2 := base
	while collides(p2) and p2.y <= LandTerrain.MAX_Y + 1:
		p2.y += 1.0
	pos = p2
	vel = Vector3.ZERO
	return true
