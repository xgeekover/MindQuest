class_name PlayerController
extends CharacterBody3D
## 플레이어. WASD/방향키 이동(카메라 기준), 마우스 클릭 이동, E/Enter/클릭으로 상호작용.
## 가장 가까운 상호작용 대상(group "interactable")을 찾아 EventBus.interact_target_changed로 알린다.

const SPEED := 6.0
const CLICK_ARRIVE := 0.35

var rig: CameraRig
var input_enabled := true
var _avatar: Node3D
var _pet: Node3D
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
	EventBus.ui_modal_changed.connect(func(open: bool): set_input_enabled(not open))


func set_input_enabled(on: bool) -> void:
	input_enabled = on
	if not on:
		_move_target = null
		_pending_interact = null
		velocity = Vector3.ZERO


func avatar_node() -> Node3D:
	return _avatar


func rebuild_avatar() -> void:
	if _avatar:
		_avatar.queue_free()
	var av := Game.avatar() if Game.has_profile() else {}
	_avatar = AvatarBuilder.build(av)
	add_child(_avatar)
	if _pet:
		_pet.queue_free()
		_pet = null
	var pet_id := String(av.get("pet", "none"))
	if pet_id != "none" and pet_id != "":
		_pet = AvatarBuilder.pet_model(pet_id)
		if _pet:
			_pet.top_level = true
			add_child(_pet)
			_pet.global_position = global_position + Vector3(1, 0, 1)


func _unhandled_input(event: InputEvent) -> void:
	if not input_enabled:
		return
	if event.is_action_pressed("interact"):
		if _current_target and is_instance_valid(_current_target):
			_do_interact(_current_target)
			get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var hit = _ground_point(event.position)
		if hit != null:
			var picked := _interactable_near(hit, 1.8)
			if picked:
				_pending_interact = picked
				_move_target = picked.interact_point()
			else:
				_pending_interact = null
				_move_target = hit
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
	if input_enabled:
		var v := Input.get_vector("move_left", "move_right", "move_up", "move_down")
		if v.length() > 0.05:
			_move_target = null
			_pending_interact = null
			var yaw := rig.yaw_radians() if rig else 0.0
			dir = Vector3(v.x, 0, v.y).rotated(Vector3.UP, yaw)
		elif _move_target != null:
			var to: Vector3 = (_move_target as Vector3) - global_position
			to.y = 0
			var arrive := CLICK_ARRIVE
			if _pending_interact and is_instance_valid(_pending_interact):
				arrive = maxf(CLICK_ARRIVE, _pending_interact.interact_radius() * 0.6)
			if to.length() <= arrive:
				_move_target = null
				if _pending_interact and is_instance_valid(_pending_interact):
					var p := _pending_interact
					_pending_interact = null
					_do_interact(p)
			else:
				dir = to.normalized()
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
	# 마을 밖으로 나가지 않게
	var flat := Vector2(global_position.x, global_position.z)
	if flat.length() > 38.0:
		flat = flat.normalized() * 38.0
		global_position.x = flat.x
		global_position.z = flat.y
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
			Audio.play_sfx("step")
	_walk_amp = move_toward(_walk_amp, 1.0 if moving else 0.0, delta * 6.0)
	if Settings.reduce_motion:
		AvatarBuilder.pose_walk(body, 0.0, 0.0)
	else:
		AvatarBuilder.pose_walk(body, _walk_t, _walk_amp)
	if _marker and not Settings.reduce_motion:
		var k := 1.0 + sin(Time.get_ticks_msec() / 300.0) * 0.05
		_marker.scale = Vector3(k, 0.25, k)
	if _pet and is_instance_valid(_pet):
		var behind := global_position - transform.basis.z * 1.2 + transform.basis.x * 0.8
		_pet.global_position = _pet.global_position.lerp(behind, clampf(delta * 3.0, 0.0, 1.0))
		var d := global_position - _pet.global_position
		if d.length() > 0.1:
			_pet.rotation.y = atan2(d.x, d.z)
		if not Settings.reduce_motion:
			_pet.global_position.y = absf(sin(Time.get_ticks_msec() / 160.0)) * 0.12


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
		var d: float = (n.interact_point() as Vector3).distance_to(global_position)
		if d <= float(n.interact_radius()) and d < best_d:
			best_d = d
			best = n
	if best != _current_target:
		_current_target = best
		EventBus.interact_target_changed.emit(best.interact_info() if best else {})


func current_target() -> Node:
	return _current_target


func _do_interact(n: Node) -> void:
	if not input_enabled:
		return
	n.interact()
