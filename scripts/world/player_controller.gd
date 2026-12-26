class_name PlayerController
extends CharacterBody3D
## 플레이어. WASD/방향키 이동(카메라 기준), 마우스 클릭 이동, 클릭 또는 HUD 버튼으로 상호작용.
## 가장 가까운 상호작용 대상(group "interactable")을 찾아 EventBus.interact_target_changed로 알린다.

const SPEED := 6.0
const CLICK_ARRIVE := 0.35

var rig: CameraRig
var input_enabled := true
## 움직일 수 있는 범위(원). 마을 값이 기본이다.
var bounds_center := Vector3.ZERO
var bounds_radius := 38.0
## 클릭 이동 길찾기(선택). from, to(전역 위치) → 지나갈 점 [Vector3](마지막이 도착점). 비어 있으면 곧장 간다.
## 내 집처럼 가구가 많은 지역만 쓴다(OD-05 B). 마을은 지금처럼 직선 이동이다.
var path_provider: Callable
## 꾸미기 중에는 클릭·키보드로 움직이지 않는다(클릭은 물건 놓기에 쓴다).
var move_locked := false
var _path: Array = []
var _avatar: Node3D
var _pet: Node3D
var _pet_hop: Array = [160.0, 0.12]
## X8 블록 친구(작품 보관함에서 고른 한 명). 펫 반대쪽(왼쪽 뒤)에서 따라온다.
var _friend: Node3D
var _friend_walk := 0.0
var _friend_dash = null         # Vector3(전역) 또는 null: 빛 조각 줍기처럼 잠깐 달려갈 곳
var _friend_dash_cb: Callable
const FRIEND_SIDE := 1.0
const FRIEND_BACK := 1.1
const FRIEND_DASH_SPEED := 9.0
var _move_target = null            # Vector3 또는 null
var _pending_interact: Node = null # 클릭으로 고른 대상(도착하면 상호작용)
var _current_target: Node = null
var _walk_t := 0.0
var _walk_amp := 0.0
var _step_t := 0.0
var _marker: MeshInstance3D


func _ready() -> void:
	add_to_group("player")
	name = "Player"
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.35
	cap.height = 1.5
	cs.shape = cap
	cs.position = Vector3(0, 0.75, 0)
	add_child(cs)
	_marker = _make_marker()
	add_child(_marker)
	rebuild_avatar()
	EventBus.avatar_changed.connect(rebuild_avatar)
	EventBus.pet_grew.connect(func(_p, _s): _rebuild_pet())
	EventBus.companion_changed.connect(func(_id): _rebuild_friend())
	EventBus.ui_modal_changed.connect(func(open: bool): set_input_enabled(not open))


func set_input_enabled(on: bool) -> void:
	input_enabled = on
	if not on:
		_move_target = null
		_pending_interact = null
		_path.clear()
		velocity = Vector3.ZERO


## 클릭 이동 목표를 정한다. 길찾기가 있으면 길을 만들고, 도착점이 막혀 있으면 가장 가까운 빈 곳으로 간다.
func walk_to(target: Vector3, interact_with: Node = null) -> void:
	_pending_interact = interact_with
	_move_target = target
	_path.clear()
	if path_provider.is_valid():
		_path = path_provider.call(global_position, target)
		if not _path.is_empty() and interact_with == null:
			_move_target = _path[_path.size() - 1]


## 이 자리(전역)에 몸이 들어가면 그 자리, 막혔으면 3m 안의 가까운 빈 자리. 없으면 null(이어 하기, 3.13.0).
## 지역 가운데 쪽 반원만 찾는다(바닷가 물가 벽처럼 막힌 것 너머 바깥쪽에 서지 않게).
func free_spot_near(at: Vector3):
	if _body_fits(at):
		return at
	var inward := Vector3(bounds_center.x - at.x, 0, bounds_center.z - at.z).normalized()
	if inward == Vector3.ZERO:
		inward = Vector3.BACK
	for ring in range(1, 7):
		for deg in [0, 30, -30, 60, -60, 90, -90]:
			var q := at + inward.rotated(Vector3.UP, deg_to_rad(deg)) * 0.5 * ring
			if _body_fits(q):
				return q
	return null


## 캡슐 몸이 이 자리에서 아무것도 뚫지 않는가(바닥에 닿는 것은 빼려고 5cm 띄우고 조금 가늘게 본다).
func _body_fits(at: Vector3) -> bool:
	var cap := CapsuleShape3D.new()
	cap.radius = 0.3
	cap.height = 1.4
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = cap
	q.transform = Transform3D(Basis.IDENTITY, at + Vector3(0, 0.75, 0))
	q.collision_mask = collision_mask
	q.exclude = [get_rid()]
	return get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()


## 바로 그 자리에 세우고 펫도 곁으로 데려온다.
func place_at(at: Vector3, face: float) -> void:
	global_position = at
	velocity = Vector3.ZERO
	rotation.y = face
	_bring_pet()


func _bring_pet() -> void:
	if _pet and is_instance_valid(_pet) and _pet.is_inside_tree():
		_pet.global_position = global_position - transform.basis.z * 1.2 + transform.basis.x * 0.8


func avatar_node() -> Node3D:
	return _avatar


func rebuild_avatar() -> void:
	if _avatar:
		_avatar.queue_free()
	var av := Game.avatar() if Game.has_profile() else {}
	_avatar = AvatarBuilder.build(av)
	add_child(_avatar)
	_rebuild_pet()
	_rebuild_friend()


## 펫만 다시 만든다(E6: 자라면 단계 모양으로 바뀐다). 자리는 이어받는다.
func _rebuild_pet() -> void:
	var at := global_position + Vector3(1, 0, 1) if is_inside_tree() else Vector3(1, 0, 1)
	if _pet:
		if is_instance_valid(_pet) and _pet.is_inside_tree():
			at = _pet.global_position
		_pet.queue_free()
		_pet = null
	var av := Game.avatar() if Game.has_profile() else {}
	var pet_id := String(av.get("pet", "none"))
	if pet_id != "none" and pet_id != "":
		var stage := Character.pet_stage(pet_id)
		_pet = AvatarBuilder.pet_model(pet_id, stage)
		if _pet:
			_pet_hop = [[130.0, 0.1], [160.0, 0.12], [210.0, 0.15]][clampi(stage, 0, 2)]
			_pet.top_level = true
			add_child(_pet)
			_pet.global_position = Vector3(at.x, 0.0, at.z)


## X8: 같이 다니는 블록 친구를 다시 만든다(고르거나 바꾸거나 그만둘 때). 자리는 이어받는다.
func _rebuild_friend() -> void:
	var at := global_position - transform.basis.x * FRIEND_SIDE if is_inside_tree() else Vector3(-1, 0, 0)
	if _friend:
		if is_instance_valid(_friend) and _friend.is_inside_tree():
			at = _friend.global_position
		_friend.queue_free()
		_friend = null
	_friend_dash = null
	var cells := Studio.companion_cells() if Game.has_profile() else PackedByteArray()
	if cells.is_empty() or FigureData.block_count(cells) == 0:
		return
	_friend = FigureModel.build(cells)
	_friend.name = "Friend"
	_friend.top_level = true
	add_child(_friend)
	_friend.global_position = at


## 같이 다니는 블록 친구 노드(없으면 null).
func friend_node() -> Node3D:
	return _friend if _friend and is_instance_valid(_friend) else null


## 블록 친구가 잠깐 target(전역 위치)으로 달려가서 done을 부르고 돌아온다. 친구가 없으면 false.
func friend_dash(target: Vector3, done_cb: Callable = Callable()) -> bool:
	if friend_node() == null or _friend_dash != null:
		return false
	_friend_dash = target
	_friend_dash_cb = done_cb
	return true


func friend_busy() -> bool:
	return _friend_dash != null


func _follow_friend(delta: float, speed: float) -> void:
	if friend_node() == null:
		return
	var f := _friend
	var goal: Vector3
	var moving := speed > 0.5
	if _friend_dash != null:
		goal = _friend_dash
		var to: Vector3 = goal - f.global_position
		var step := FRIEND_DASH_SPEED * delta
		if to.length() <= maxf(step, 0.15):
			f.global_position = goal
			_friend_dash = null
			var cb := _friend_dash_cb
			_friend_dash_cb = Callable()
			if cb.is_valid():
				cb.call()
		else:
			f.global_position += to.normalized() * step
			if Vector2(to.x, to.z).length() > 0.05:
				f.rotation.y = atan2(to.x, to.z)
		moving = true
	else:
		goal = global_position - transform.basis.z * FRIEND_BACK - transform.basis.x * FRIEND_SIDE
		# 멀리 떨어졌으면(순간이동 문·지역 이동) 바로 옆으로 데려온다
		if f.global_position.distance_to(goal) > 8.0:
			f.global_position = goal
		f.global_position = f.global_position.lerp(goal, clampf(delta * 3.0, 0.0, 1.0))
		var d := global_position - f.global_position
		if Vector2(d.x, d.z).length() > 0.1:
			f.rotation.y = lerp_angle(f.rotation.y, atan2(d.x, d.z) if moving or Vector2(d.x, d.z).length() > 1.8 else rotation.y, clampf(delta * 6.0, 0.0, 1.0))
	var body := f.get_node_or_null("Mesh") as Node3D
	if body == null:
		return
	if Settings.reduce_motion:
		body.position.y = 0.0
		body.rotation.z = 0.0
		return
	if moving:
		_friend_walk += delta * 9.0
	var amp := 1.0 if moving else 0.0
	body.position.y = absf(sin(_friend_walk)) * 0.07 * amp
	body.rotation.z = sin(_friend_walk) * 0.06 * amp


func _unhandled_input(event: InputEvent) -> void:
	if not input_enabled or move_locked:
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		# X9: 마우스를 잡아 둘러보는 중이면 화면 가운데(조준점)가 누른 곳
		var hit = _ground_point(rig.aim(event.position) if rig else event.position)
		if hit != null:
			var picked := _interactable_near(hit, 1.8)
			if picked:
				walk_to(picked.interact_point(), picked)
			else:
				walk_to(hit)
			get_viewport().set_input_as_handled()


func _ground_point(screen_pos: Vector2):
	if rig == null or rig.camera == null:
		return null
	var cam := rig.camera
	var from := cam.project_ray_origin(screen_pos)
	var dir := cam.project_ray_normal(screen_pos)
	if absf(dir.y) < 0.0001:
		return null
	var t := -from.y / dir.y
	if t < 0:
		return null
	return from + dir * t


func _interactable_near(point: Vector3, radius: float) -> Node:
	var best: Node = null
	var best_d := radius
	for n in get_tree().get_nodes_in_group("interactable"):
		if not (n as Node3D).is_visible_in_tree():
			continue   # 숨겨 둔 지역(마을 허브)의 대상은 고르지 않는다
		var d: float = (n.interact_point() as Vector3).distance_to(point)
		# 건물을 직접 클릭한 경우도 잡는다
		if n is FacilitySite:
			d = minf(d, (n as Node3D).global_position.distance_to(point) - 3.5)
		if d < best_d:
			best_d = d
			best = n
	return best


func _physics_process(delta: float) -> void:
	var dir := Vector3.ZERO
	if input_enabled and not move_locked:
		var v := Input.get_vector("move_left", "move_right", "move_up", "move_down")
		if v.length() > 0.05:
			_move_target = null
			_pending_interact = null
			_path.clear()
			var yaw := rig.yaw_radians() if rig else 0.0
			dir = Vector3(v.x, 0, v.y).rotated(Vector3.UP, yaw)
		elif _move_target != null:
			var to: Vector3 = (_move_target as Vector3) - global_position
			to.y = 0
			# 길찾기 점을 차례로 지난다(마지막 점은 도착 판정에 맡긴다).
			var steer := to
			while _path.size() > 1:
				var wp: Vector3 = _path[0] - global_position
				wp.y = 0
				if wp.length() < 0.3:
					_path.pop_front()
					continue
				steer = wp
				break
			var arrive := CLICK_ARRIVE
			if _pending_interact and is_instance_valid(_pending_interact):
				arrive = maxf(CLICK_ARRIVE, _pending_interact.interact_radius() * 0.6)
			if to.length() <= arrive:
				_move_target = null
				_path.clear()
				if _pending_interact and is_instance_valid(_pending_interact):
					var p := _pending_interact
					_pending_interact = null
					_do_interact(p)
			else:
				dir = steer.normalized()
	if dir.length() > 0.01:
		dir = dir.normalized()
		velocity.x = dir.x * SPEED
		velocity.z = dir.z * SPEED
		var yaw_to := atan2(dir.x, dir.z)
		rotation.y = lerp_angle(rotation.y, yaw_to, clampf(delta * 12.0, 0.0, 1.0))
	else:
		velocity.x = move_toward(velocity.x, 0, SPEED * 4 * delta)
		velocity.z = move_toward(velocity.z, 0, SPEED * 4 * delta)
	if not is_on_floor():
		velocity.y -= 20.0 * delta
	else:
		velocity.y = 0.0
	var before := global_position
	move_and_slide()
	# 클릭 이동 중 벽에 막히면 멈춘다
	if _move_target != null and dir.length() > 0.01 and before.distance_to(global_position) < SPEED * delta * 0.05:
		_move_target = null
		_pending_interact = null
		_path.clear()
	# 지역 밖으로 나가지 않게(마을은 원점 기준 반지름 38, 다른 지역은 지역이 정한다)
	var flat := Vector2(global_position.x - bounds_center.x, global_position.z - bounds_center.z)
	if flat.length() > bounds_radius:
		flat = flat.normalized() * bounds_radius
		global_position.x = bounds_center.x + flat.x
		global_position.z = bounds_center.z + flat.y
	_animate(delta, Vector2(velocity.x, velocity.z).length())
	_update_target()


func _animate(delta: float, speed: float) -> void:
	if _avatar == null:
		return
	var body := _avatar.get_node_or_null("Body") as Node3D
	var moving := speed > 0.5
	if moving:
		_walk_t += delta * 10.0
		_step_t += delta
		if _step_t > 0.38:
			_step_t = 0.0
			Audio.play_step()   # Q6: 두 가지 걷기 소리
	_walk_amp = move_toward(_walk_amp, 1.0 if moving else 0.0, delta * 6.0)
	if Settings.reduce_motion:
		AvatarBuilder.pose_walk(body, 0.0, 0.0)
	else:
		AvatarBuilder.pose_walk(body, _walk_t, _walk_amp)
	if _marker and not Settings.reduce_motion:
		var k := 1.0 + sin(Time.get_ticks_msec() / 300.0) * 0.05
		_marker.scale = Vector3(k, 0.25, k)
	_follow_friend(delta, speed)
	if _pet and is_instance_valid(_pet):
		var behind := global_position - transform.basis.z * 1.2 + transform.basis.x * 0.8
		_pet.global_position = _pet.global_position.lerp(behind, clampf(delta * 3.0, 0.0, 1.0))
		var d := global_position - _pet.global_position
		if d.length() > 0.1:
			_pet.rotation.y = atan2(d.x, d.z)
		if not Settings.reduce_motion:
			# 단계마다 뛰는 모습이 다르다: 아기는 빠르고 낮게, 어른은 느리고 높게(E6)
			_pet.global_position.y = absf(sin(Time.get_ticks_msec() / float(_pet_hop[0]))) * float(_pet_hop[1])


## 발밑 고리: 주민 사이에서 내 캐릭터를 바로 찾게 한다(품질 점검 2026-12-16).
func _make_marker() -> MeshInstance3D:
	var m := TorusMesh.new()
	m.inner_radius = 0.46
	m.outer_radius = 0.64
	m.rings = 32
	m.ring_segments = 6
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(1.0, 0.82, 0.25, 0.9)
	mat.render_priority = -1
	var mi := MeshInstance3D.new()
	mi.name = "PlayerMarker"
	mi.mesh = m
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = Vector3(0, 0.04, 0)
	mi.scale = Vector3(1, 0.25, 1)   # 납작하게: 바닥에 그린 고리처럼 보이게
	return mi


func _update_target() -> void:
	var best: Node = null
	var best_d := INF
	for n in get_tree().get_nodes_in_group("interactable"):
		if not (n as Node3D).is_visible_in_tree():
			continue
		var d: float = (n.interact_point() as Vector3).distance_to(global_position)
		if d <= float(n.interact_radius()) and d < best_d:
			best_d = d
			best = n
	if best != _current_target:
		_current_target = best
		EventBus.interact_target_changed.emit(best.interact_info() if best else {})


## 지금 가리키는 대상의 안내 글을 다시 보낸다. 서 있는 동안 대상이 바뀌었을 때(예: 지역 길이 열림) 쓴다.
func refresh_target() -> void:
	if _current_target and is_instance_valid(_current_target):
		EventBus.interact_target_changed.emit(_current_target.interact_info())


## 지역을 떠나거나 들어올 때 부른다. 안내 버튼을 비우고, 다음 프레임에 가까운 대상을 새로 찾는다(E5).
func forget_target() -> void:
	_current_target = null
	EventBus.interact_target_changed.emit({})


func current_target() -> Node:
	return _current_target


func _do_interact(n: Node) -> void:
	if not input_enabled:
		return
	n.interact()
