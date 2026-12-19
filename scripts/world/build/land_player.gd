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


func _ready() -> void:
	super._ready()
	motor = VoxelMotor.new(land, position)


func jump() -> void:
	_jump = true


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
	if input_enabled and not move_locked:
		var v := Input.get_vector("move_left", "move_right", "move_up", "move_down")
		if v.length() > 0.05:
			_move_target = null
			_pending_interact = null
			_vpath.clear()
			var yaw := rig.yaw_radians() if rig else 0.0
			wish = Vector3(v.x, 0, v.y).rotated(Vector3.UP, yaw)
		elif _move_target != null:
			wish = _follow()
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
	motor.tick(wish, jumping, delta)
	position = motor.pos
	_last_set = position
	if wish.length() > 0.01:
		rotation.y = lerp_angle(rotation.y, atan2(wish.x, wish.z), clampf(delta * 12.0, 0.0, 1.0))
	if _avatar:
		_avatar.visible = not (rig != null and rig.current_mode() == "first")
	_animate(delta, Vector2(motor.vel.x, motor.vel.z).length())
	_update_target()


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
