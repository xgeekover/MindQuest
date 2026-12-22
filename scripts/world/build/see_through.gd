class_name SeeThrough
extends Node
## X6(Joon 2026-12-20 "캐릭터가 벽에 가려질 때는 벽을 반투명하게"): 블록 땅(LandView)에서 캐릭터가 벽에 가리면
## - 카메라와 캐릭터 사이 벽에 둥근 반투명 구멍을 낸다(block_voxel 셰이더의 seethru_* 값, 점무늬로 군데군데 비움).
## - 캐릭터 위에 흐린 윤곽(see_through_ghost 셰이더)을 겹쳐 그려 어디 있는지 보이게 한다.
## 가렸는지는 캐릭터 가슴·머리에서 카메라 쪽으로 블록 칸을 따라가 불투명 블록이 있는지로 본다(보이지 않는 벽은 뺌).
## 가리지 않을 때는 아무것도 하지 않는다. 1인칭(내 눈으로)에서는 끈다. 움직임 줄이기면 서서히 바뀌지 않고 바로.
## 섬(IslandRegion)·보스 마당(IslandBossRegion)·내 땅(HomeRegion)이 같은 노드를 쓴다.

const RADIUS := 1.35
const FADE_SPEED := 5.0
const RAY_STEP := 0.2
const RAY_START := 0.55
const RAY_MAX := 30.0
## 가슴·머리 높이(발에서)
const BODY_POINTS := [0.85, 1.45]
const GHOST_SHADER := "res://assets/shaders/see_through_ghost.gdshader"

var view: LandView
var player: LandPlayer
var rig: CameraRig
## 0(끔) ~ 1(가장 많이 비움)
var amount := 0.0
## 지금 캐릭터가 가렸는가
var hidden := false
## 잠시 끄기(사진 찍을 때 등). 켜는 동안 구멍·윤곽이 바로 사라진다.
var paused := false
var _ghost_mat: ShaderMaterial
var _ghosted: Array = []    # 윤곽을 붙인 MeshInstance3D
var _applied_zero := false  # 0을 이미 넣었으면 다시 넣지 않는다
var _scan_left := 0.0       # 캐릭터 메시를 다시 훑기까지(모양을 바꾸면 새 메시)
const SCAN_EVERY := 0.3


func setup(v: LandView, p: LandPlayer, r: CameraRig) -> SeeThrough:
	view = v
	player = p
	rig = r
	name = "SeeThrough"
	_ghost_mat = ShaderMaterial.new()
	_ghost_mat.shader = load(GHOST_SHADER)
	return self


func _process(delta: float) -> void:
	update(delta)


## 한 화면만큼 진행(시험은 바로 부른다)
func update(delta: float) -> void:
	if view == null or player == null or rig == null or rig.camera == null or view.land == null:
		return
	if not player.is_inside_tree() or not view.is_inside_tree():
		return
	hidden = not paused and rig.current_mode() != "first" and is_hidden()
	var want := 1.0 if hidden else 0.0
	amount = want if (Settings.reduce_motion or paused) else move_toward(amount, want, delta * FADE_SPEED)
	_scan_left -= delta
	_apply()


## 카메라에서 캐릭터 쪽으로 가는 방향(월드)
func view_dir() -> Vector3:
	var cam := rig.camera
	if cam.projection == Camera3D.PROJECTION_ORTHOGONAL:
		return -cam.global_transform.basis.z.normalized()
	var to := player.global_position + Vector3(0, BODY_POINTS[0], 0) - cam.global_position
	return to.normalized() if to.length() > 0.001 else -cam.global_transform.basis.z


## 캐릭터 가슴이나 머리가 불투명 블록에 가렸는가
func is_hidden() -> bool:
	var cam_pos := rig.camera.global_position
	var back := -view_dir()
	for h in BODY_POINTS:
		var from: Vector3 = player.global_position + Vector3(0, float(h), 0)
		var dist := minf(RAY_MAX, from.distance_to(cam_pos))
		if occluded(view.land, view.to_local(from), view.global_transform.basis.inverse() * back, dist):
			return true
	return false


## from(땅 좌표)에서 dir 쪽으로 dist까지 불투명 블록이 있는가(처음 RAY_START는 캐릭터 몸이라 건너뜀)
static func occluded(land: LandData, from: Vector3, dir: Vector3, dist: float) -> bool:
	var d := dir.normalized()
	var t := RAY_START
	var last := Vector3i(-999999, -999999, -999999)
	while t <= dist:
		var p := from + d * t
		var c := Vector3i(floori(p.x), floori(p.y), floori(p.z))
		if c != last:
			last = c
			if blocks_view(land, c):
				return true
		t += RAY_STEP
	return false


## 이 칸이 뒤를 가리는 블록인가: 불투명 정육면체만(유리·물·울타리·창문·보이지 않는 벽은 아님, X6 리뷰)
static func blocks_view(land: LandData, c: Vector3i) -> bool:
	if not LandTerrain.in_bounds(c):
		return false
	var b := land.get_block(c)
	return b != 0 and land.types.opaque[b] == 1


func _apply() -> void:
	var on := amount > 0.001
	if not on and _applied_zero:
		return
	_applied_zero = not on
	for m in [view.mat_solid, view.mat_clear]:
		if m == null:
			continue
		var mat := m as ShaderMaterial
		mat.set_shader_parameter("seethru_amount", amount if on else 0.0)
		if on:
			mat.set_shader_parameter("seethru_pos", player.global_position + Vector3(0, BODY_POINTS[0], 0))
			mat.set_shader_parameter("seethru_dir", view_dir())
			mat.set_shader_parameter("seethru_radius", RADIUS)
			mat.set_shader_parameter("seethru_feet", player.global_position.y)
	_ghost(on)


## 캐릭터 메시에 흐린 윤곽을 붙이거나 뗀다(모양을 다시 만들어도 다음 화면에 새 메시에 붙는다)
func _ghost(on: bool) -> void:
	_ghost_mat.set_shader_parameter("amount", amount)
	if not on:
		if _ghosted.is_empty():
			return
		for mi in _ghosted:
			if is_instance_valid(mi) and (mi as MeshInstance3D).material_overlay == _ghost_mat:
				(mi as MeshInstance3D).material_overlay = null
		_ghosted.clear()
		return
	if _scan_left > 0.0 and not _ghosted.is_empty():
		return
	_scan_left = SCAN_EVERY
	_ghosted = _ghosted.filter(func(mi): return is_instance_valid(mi))
	var av := player.avatar_node()
	if av == null:
		return
	for mi in _meshes(av):
		if mi.material_overlay != _ghost_mat:
			mi.material_overlay = _ghost_mat
			_ghosted.append(mi)


## 윤곽을 붙인 메시 수(시험용)
func ghost_count() -> int:
	var n := 0
	for mi in _ghosted:
		if is_instance_valid(mi) and (mi as MeshInstance3D).material_overlay == _ghost_mat:
			n += 1
	return n


## 캐릭터 모양(avatar_node) 아래 보이는 메시. 따로 서는(top_level) 것은 뺀다(X6 리뷰: 펫·발밑 표시는 윤곽 없음).
func _meshes(n: Node) -> Array:
	var out: Array = []
	if n is MeshInstance3D and (n as MeshInstance3D).visible:
		out.append(n)
	for c in n.get_children():
		if c is Node3D and (not (c as Node3D).visible or (c as Node3D).top_level):
			continue
		out.append_array(_meshes(c))
	return out
