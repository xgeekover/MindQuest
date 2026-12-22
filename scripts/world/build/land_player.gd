class_name LandPlayer
extends PlayerController
## 내 땅의 캐릭터(W3, ADR-020 4항). 마을 캐릭터(PlayerController)의 모습·펫·상호작용은 그대로 쓰고,
## 움직임만 물리 엔진 대신 칸 격자 걷기 모터(VoxelMotor)로 한다. 부모(지역) 기준 위치 = 땅 칸 좌표.
## - 걷기 키(WASD·방향키) 또는 땅을 누르면 3D 칸 길찾기(VoxelPath)로 걸어간다.
## - 점프·날기·오르내리기는 화면 버튼이 jump()·fly_up()·fly_down()을 부른다.
##   X2(Joon 2026-12-19): 설정의 점프 키(기본 스페이스 바)·날 때 아래로 키(기본 Shift)로도 한다.
## - 블록 짓기 중에는 click_walk를 꺼서 누르기가 블록 놓기에 쓰이게 한다(걷기 키는 그대로).

var land: LandData
var motor: VoxelMotor
## 땅을 눌러 걸어가기(블록 짓기·가구 꾸미기 중에는 끔)
var click_walk := true
## 위층 가리기 높이: 이보다 높은 칸은 누를 때 빈 칸으로 본다(지역이 정한다)
var cut_y := LandTerrain.MAX_Y
var _jump := false
var _last_set := Vector3.INF
var _vpath: Array = []   # 지역 기준 칸 가운데 점들

## X5(Joon 2026-12-20 "캐릭터가 바라보는 방향으로 블록이 배치되지 않는 경우가 있어"): 블록 짓기 중 칸 걷기.
## - 보는 방향은 여덟 방향(대각선 포함). 비스듬한 화면에서 W는 칸의 대각선이라 네 방향으로는 어긋났다.
## - 방향 키를 짧게 누르면 그 자리에서 몸만 돌고, 길게 누르면 그쪽으로 걷는다.
## - 멈추면 칸 가운데로 미끄러져 선다(앞 칸이 가장자리 때문에 한 칸 밀리지 않게).
## - 블록을 들고 있으면 팔을 앞으로 내밀고, 놓을 때 팔을 뻗는다.
const TAP_TIME := 0.16
const CENTER_K := 2.5
var grid_mode := false
var carrying := false
var face8 := Vector2i(0, 1)   # (x, z)
var _rot_written := 0.0
var _hold_t := 0.0
var _reach := 0.0
var _centering := false
## X7(Joon 2026-12-20): 가장자리 멈추기. 켜면(블록 짓기 중) 두 칸 넘게 떨어지는 가장자리 밖으로 걸어 나가지 않는다.
## 점프하거나 날거나 헤엄칠 때는 막지 않는다.
var edge_guard := false
## 가장자리에서 멈춘 걸음 수(시험용)
var edge_stops := 0


func _ready() -> void:
	super._ready()
	motor = VoxelMotor.new(land, position)


func jump() -> void:
	_jump = true


## 방향 벡터(x, z)를 여덟 방향 중 가장 가까운 것으로
static func snap8(v: Vector3) -> Vector2i:
	if Vector2(v.x, v.z).length() < 0.0001:
		return Vector2i(0, 1)
	return snap8_angle(atan2(v.x, v.z))


## 몸 각도(rotation.y, 앞 = (sin, cos))를 여덟 방향 중 가장 가까운 것으로
static func snap8_angle(a: float) -> Vector2i:
	var ang := roundi(a / (PI / 4.0)) * (PI / 4.0)
	return Vector2i(roundi(sin(ang)), roundi(cos(ang)))


## 지금 보는 여덟 방향. 시험·도구가 rotation.y를 직접 바꾸면 그 각도를 따른다.
func current_face() -> Vector2i:
	if absf(angle_difference(rotation.y, _rot_written)) > 0.001:
		face8 = snap8_angle(rotation.y)
		_rot_written = rotation.y
	return face8


## 그 방향을 바로 보게 한다(몸도 바로 돌림)
func face_to(d: Vector2i) -> void:
	if d == Vector2i.ZERO:
		return
	face8 = d
	rotation.y = atan2(float(d.x), float(d.y))
	_rot_written = rotation.y


func set_grid_mode(on: bool) -> void:
	if on == grid_mode:
		return
	grid_mode = on
	_hold_t = 0.0
	if on:
		face_to(snap8_angle(rotation.y))


## 블록을 놓거나 팔 때 팔을 뻗는다
func reach() -> void:
	_reach = 1.0


func set_flying(on: bool) -> void:
	if motor == null:
		return
	if on and not motor.flying:
		motor.fly_target_y = floorf(motor.pos.y) + 3.0
	motor.flying = on


func fly_up() -> void:
	if motor and motor.flying:
		motor.fly_target_y = floorf(motor.fly_target_y) + 3.0


func fly_down() -> void:
	if motor and motor.flying:
		motor.fly_target_y = floorf(motor.fly_target_y) - 3.0


func is_flying() -> bool:
	return motor != null and motor.flying


## 바로 그 자리로 옮긴다(멀리 보기 눌러 가기·순간이동 문·처음 자리로). 지역 기준 위치.
func teleport_local(p: Vector3) -> void:
	position = p
	_sync_from_node()
	if motor.flying:
		motor.fly_target_y = p.y


func _sync_from_node() -> void:
	motor.pos = position
	motor.vel = Vector3.ZERO
	motor.unstuck()
	position = motor.pos
	_last_set = position
	_vpath.clear()
	_move_target = null


## 걷던 길을 멈춘다(X7: 블록 짓기를 켜면 눌러 걷던 길을 지운다)
func stop_walking() -> void:
	_vpath.clear()
	_move_target = null
	_pending_interact = null


func walk_to(target: Vector3, interact_with: Node = null) -> void:
	_pending_interact = interact_with
	_vpath.clear()
	var parent := get_parent() as Node3D
	var local := parent.to_local(target) if parent else target
	_move_target = local
	if land == null:
		return
	var from := Vector3i(floori(position.x), floori(position.y + 0.01), floori(position.z))
	var goal = _standable_near(Vector3i(floori(local.x), floori(local.y + 0.01), floori(local.z)))
	if goal == null:
		return
	if not VoxelPath.standable(land, from):
		from = Vector3i(floori(motor.pos.x), roundi(motor.pos.y), floori(motor.pos.z))
	for c in VoxelPath.find(land, from, goal as Vector3i, 4000):
		_vpath.append(Vector3(c.x + 0.5, c.y, c.z + 0.5))
	if not _vpath.is_empty():
		_vpath.pop_front()   # 서 있는 칸
		if interact_with == null:
			var g: Vector3i = goal
			_move_target = Vector3(g.x + 0.5, g.y, g.z + 0.5)


func _standable_near(c: Vector3i):
	for dy in [0, 1, -1, 2, -2, 3]:
		var q: Vector3i = c + Vector3i(0, dy, 0)
		if VoxelPath.standable(land, q):
			return q
	return null


func _unhandled_input(event: InputEvent) -> void:
	if not click_walk:
		return
	super._unhandled_input(event)


## 누른 곳: 칸 광선으로 맞은 블록의 윗면 가운데(전역 위치).
func _ground_point(screen_pos: Vector2):
	if rig == null or rig.camera == null or land == null:
		return null
	var cam := rig.camera
	var parent := get_parent() as Node3D
	var from := parent.to_local(cam.project_ray_origin(screen_pos))
	var dir := parent.global_transform.basis.inverse() * cam.project_ray_normal(screen_pos)
	from = rig.ray_start(from, dir, position + Vector3(0, 1.5, 0))   # X9: 뒤에서 보기로 잡았으면 눈에서
	var r := VoxelRay.cast(land, from, dir, 220.0, cut_y, true)
	if not r["hit"]:
		return null
	var c: Vector3i = r["cell"]
	var top := Vector3(c.x + 0.5, c.y + 1, c.z + 0.5)
	return parent.to_global(top)


func _physics_process(delta: float) -> void:
	if motor == null or land == null:
		return
	if position.distance_squared_to(_last_set) > 0.000001:
		_sync_from_node()   # 지역이 자리를 정해 줌(들어오기·문)
	var wish := Vector3.ZERO
	_centering = false
	if not input_enabled or move_locked:
		_hold_t = 0.0   # 창이 열린 동안 누른 키는 닫힌 뒤 돌기부터
	if input_enabled and not move_locked:
		var v := Input.get_vector("move_left", "move_right", "move_up", "move_down")
		if v.length() > 0.05:
			_move_target = null
			_pending_interact = null
			_vpath.clear()
			var yaw := rig.yaw_radians() if rig else 0.0
			wish = Vector3(v.x, 0, v.y).rotated(Vector3.UP, yaw)
			if grid_mode and not _first_person():
				wish = _grid_wish(wish, delta)
		elif _move_target != null:
			_hold_t = 0.0
			wish = _follow()
		else:
			_hold_t = 0.0
			if grid_mode and not _first_person():
				wish = _center_wish()
				_centering = wish != Vector3.ZERO
	if input_enabled and not move_locked:
		if motor.flying:
			if Input.is_action_just_pressed("key_jump"):
				fly_up()
			if Input.is_action_just_pressed("key_fly_down"):
				fly_down()
		elif Input.is_action_pressed("key_jump"):
			_jump = true   # 누르고 있으면 땅에 닿을 때마다 다시 뛴다
	var jumping := _jump and input_enabled
	_jump = false
	var prev := motor.pos
	var guard := edge_guard and motor.on_floor and not motor.flying and not motor.in_water and not jumping
	motor.tick(wish, jumping, delta)
	if guard and not supported(motor.pos) and supported(prev):   # 발밑이 이미 비었으면 붙잡지 않고 떨어진다
		_hold_edge(prev)
	position = motor.pos
	_last_set = position
	if grid_mode:
		current_face()   # 시험·도구가 바꾼 각도를 먼저 받는다
		rotation.y = lerp_angle(rotation.y, atan2(float(face8.x), float(face8.y)), clampf(delta * 18.0, 0.0, 1.0))
		_rot_written = rotation.y
	elif wish.length() > 0.01:
		rotation.y = lerp_angle(rotation.y, atan2(wish.x, wish.z), clampf(delta * 12.0, 0.0, 1.0))
		_rot_written = rotation.y
	if _avatar:
		_avatar.visible = not (rig != null and rig.current_mode() == "first")
	# 칸 가운데로 미끄러지는 것은 걷기가 아니다(걷는 모습·발소리 없음)
	_animate(delta, 0.0 if _centering else Vector2(motor.vel.x, motor.vel.z).length())
	_update_target()


## X7 가장자리 멈추기: 이 자리에 서면 발밑(한 칸 아래까지)에 디딜 블록이 있는가.
## 한 칸 내려가기는 되고, 두 칸 넘게 떨어지는 가장자리에서는 멈춘다(마인크래프트 웅크리기처럼).
func supported(p: Vector3) -> bool:
	var y := floori(p.y + 0.01) - 1
	var h := VoxelMotor.HALF - 0.02
	for cx in [p.x - h, p.x + h]:
		for cz in [p.z - h, p.z + h]:
			for dy in [0, -1]:
				var c := Vector3i(floori(cx), y + dy, floori(cz))
				if motor.solid_cell(c) or motor.liquid_cell(c):
					return true
	return false


## 떨어지려던 걸음: x·z를 하나씩만 해 보고 디딜 곳이 있는 쪽으로만 간다(가장자리를 따라 미끄러지듯).
func _hold_edge(prev: Vector3) -> void:
	var np := prev
	var tx := Vector3(motor.pos.x, prev.y, prev.z)
	if supported(tx) and not motor.collides(tx):
		np = tx
	var tz := Vector3(np.x, prev.y, motor.pos.z)
	if supported(tz) and not motor.collides(tz):
		np = tz
	if np.x == prev.x:
		motor.vel.x = 0.0
	if np.z == prev.z:
		motor.vel.z = 0.0
	motor.vel.y = 0.0
	motor.pos = np
	motor.on_floor = true
	edge_stops += 1


## 칸 걷기: 누른 방향을 여덟 방향으로 맞춰 보고, 짧게 누르는 동안은 돌기만 한다.
func _grid_wish(raw: Vector3, delta: float) -> Vector3:
	var d := snap8(raw)
	if d != face8:
		face8 = d
		if _hold_t > 0.0 and _hold_t >= TAP_TIME:
			_hold_t = TAP_TIME   # 걷는 중에 방향만 바꾸면 계속 걷는다
		else:
			_hold_t = 0.0
	_hold_t += delta
	if _hold_t < TAP_TIME:
		return Vector3.ZERO
	return Vector3(d.x, 0, d.y).normalized()


func _first_person() -> bool:
	return rig != null and rig.current_mode() == "first"


## 칸 걷기: 키를 떼면 칸 가운데로 미끄러져 선다(땅 위에서만).
## 가장자리에 서서 몸 가운데가 구덩이·낭떠러지 위에 있으면, 발을 디딘 옆 칸의 가운데로 간다(떨어지지 않게).
func _center_wish() -> Vector3:
	if motor == null or motor.flying or not motor.on_floor:
		return Vector3.ZERO
	var target = _center_cell()
	if target == null:
		return Vector3.ZERO
	var tc: Vector3i = target
	var c := Vector3(tc.x + 0.5, motor.pos.y, tc.z + 0.5)
	var off := Vector3(c.x - motor.pos.x, 0, c.z - motor.pos.z)
	if off.length() < 0.02:
		if off.length() > 0.0:
			var np := Vector3(c.x, motor.pos.y, c.z)
			if not motor.collides(np):
				motor.pos = np
		return Vector3.ZERO
	var w := off * CENTER_K
	return w.limit_length(1.0)


## 설 칸: 몸 가운데 칸을 딛고 설 수 있으면 그 칸, 아니면 몸이 걸친 칸 중 설 수 있는 가장 가까운 칸. 없으면 null.
func _center_cell():
	var y := floori(motor.pos.y + 0.01)
	var best = null
	var best_d := INF
	for x in range(floori(motor.pos.x - VoxelMotor.HALF), floori(motor.pos.x + VoxelMotor.HALF - 0.001) + 1):
		for z in range(floori(motor.pos.z - VoxelMotor.HALF), floori(motor.pos.z + VoxelMotor.HALF - 0.001) + 1):
			var c := Vector3i(x, y, z)
			if not motor.solid_cell(c + Vector3i.DOWN) or motor.solid_cell(c):
				continue
			var d := Vector2(x + 0.5 - motor.pos.x, z + 0.5 - motor.pos.z).length()
			if d < best_d:
				best_d = d
				best = c
	return best


## 블록을 들고 있으면 팔을 앞으로, 놓을 때 더 뻗는다(걷기 흔들림 위에 덮어씀).
func _animate(delta: float, speed: float) -> void:
	super._animate(delta, speed)
	_reach = move_toward(_reach, 0.0, delta * 5.0)
	if _avatar == null:
		return
	var arm := _avatar.get_node_or_null("Body/ArmR") as Node3D
	if arm == null:
		return
	var r := 0.0 if Settings.reduce_motion else _reach
	if carrying:
		arm.rotation.x = -1.1 - r * 0.6
	elif r > 0.0:
		arm.rotation.x = -r * 1.4


## 길을 따라가기. 다음 점으로 가는 방향을 돌려준다(도착하면 0).
func _follow() -> Vector3:
	var target: Vector3 = _move_target
	while not _vpath.is_empty():
		var wp: Vector3 = _vpath[0]
		var d := Vector2(wp.x - position.x, wp.z - position.z)
		if d.length() < 0.2 and absf(wp.y - position.y) < 1.1:
			_vpath.pop_front()
			continue
		return Vector3(d.x, 0, d.y).normalized()
	var to := Vector2(target.x - position.x, target.z - position.z)
	var arrive := CLICK_ARRIVE
	if _pending_interact and is_instance_valid(_pending_interact):
		arrive = maxf(CLICK_ARRIVE, _pending_interact.interact_radius() * 0.6)
		var gp: Vector3 = (_pending_interact as Node3D).global_position
		var parent := get_parent() as Node3D
		var lp := parent.to_local(gp) if parent else gp
		to = Vector2(lp.x - position.x, lp.z - position.z)
	if to.length() <= arrive:
		_move_target = null
		if _pending_interact and is_instance_valid(_pending_interact):
			var p := _pending_interact
			_pending_interact = null
			_do_interact(p)
		return Vector3.ZERO
	return Vector3(to.x, 0, to.y).normalized()


## 서 있는 칸(시험·저장용)
func cell() -> Vector3i:
	return Vector3i(floori(position.x), floori(position.y + 0.01), floori(position.z))
