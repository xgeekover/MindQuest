class_name TrainRideRegion
extends RegionBase
## S1: 기차 타기 장면(Joon 2026-12-23 "기차 타는 것과 이동하는 장면을 직접 보여주면 좋을 것 같아", ADR-026).
## 순서(약 14초, "건너뛰기" 버튼으로 언제든 넘어간다):
##   1. 출발역: 아이(와 펫)가 승강장을 걸어 기차 문으로 들어가 창가에 앉는다. 문이 닫히고 기적이 울린다.
##   2. 달리기: 기차가 들판을 달린다. 땅·나무가 출발 마을 모습에서 도착 마을 모습으로 바뀌고(눈 마을이면 눈이 내린다),
##      가운데쯤 강 위 다리를 건넌다. 카메라는 옆에서 따라가다가 앞쪽 높은 자리로 바뀐다.
##   3. 도착역: 기차가 멈추고 문이 열리면 아이가 승강장에 내린다. 그다음 도착 마을의 역 앞으로 옮긴다.
## - 들어올 때 문(gate) 자리에 "출발 마을>도착 마을"을 받는다(TownTravel.route_gate). 모양이 틀리면 바로 마인드 타운으로 돌아간다.
## - 플레이어 조작은 없다(get_player null). 마을 HUD·작은 지도는 숨는다.
## - "움직임 줄이기"가 켜져 있으면 이 장면을 거치지 않는다(TravelPanel이 바로 도착 마을로 보낸다).
## - 그리기: 경치는 한 덩어리로 굽고(BlockKit.bake_blocks), 침목·연기·눈은 한 번씩 그린다.

const ID := "train_ride"
const ORIGIN := Vector3(-2000, 0, -3000)
const DEPART_X := 0.0
const TRAVEL := 260.0
const ARRIVE_X := DEPART_X + TRAVEL
const T_DOOR_OPEN := 0.35
const T_BOARD := 3.4
const T_RUN := 7.6
const T_STOP := T_BOARD + T_RUN
const T_END := T_STOP + 3.2
const RIVER_X := DEPART_X + TRAVEL * 0.52
const RIVER_W := 14.0
const SIDE_SHOT := 3.8
## 역 가운데(쉼터)를 문에서 -x 쪽으로 이만큼 비켜 둔다.
const STATION_SHIFT := 5.4

var route := {}
var from_theme := "meadow"
var to_theme := "snow"
var to_region := "town"
var camera: Camera3D
var train: Node3D
var door: Node3D
var avatar: Node3D
var pet: Node3D
var t := 0.0
var finished := false
var _finish_wanted := false
var _steam: CPUParticles3D
var _snow: CPUParticles3D
var _ui: CanvasLayer
var _caption: Label
var _skip: Button
var _walk_phase := 0.0
var _boarded := false
var _alighted := false
var _whistle_a := false
var _whistle_b := false
var _door_sfx := [false, false, false, false]


func _init() -> void:
	region_id = ID
	name = "Region_train_ride"


func _ready() -> void:
	position = ORIGIN
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, -35, 0)
	sun.light_energy = 0.7
	sun.shadow_enabled = false
	add_child(sun)
	camera = Camera3D.new()
	camera.fov = 50.0
	camera.far = 400.0
	add_child(camera)
	_build_ui()


func on_enter(gate: String = "") -> void:
	super.on_enter(gate)
	route = TownTravel.parse_route(gate)
	if route.is_empty():
		route = {"from": "town", "to": "town"}
		to_region = "town"
		_finish_wanted = true
	else:
		from_theme = String(Content.town(route["from"]).get("theme", "meadow"))
		to_theme = String(Content.town(route["to"]).get("theme", "meadow"))
		to_region = TownTravel.region_of(route["to"])
	_build_world()
	_caption.text = "%s에서 %s 가는 기차" % [Content.town(route["from"]).get("name", ""), Josa.ro(String(Content.town(route["to"]).get("name", "")))]
	camera.current = true
	_tick(0.0)


func on_exit() -> void:
	super.on_exit()
	if _ui:
		_ui.visible = false


func _build_ui() -> void:
	_ui = CanvasLayer.new()
	_ui.layer = 6
	add_child(_ui)
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = UiTheme.build()
	_ui.add_child(root)
	var cap_box := PanelContainer.new()
	cap_box.add_theme_stylebox_override("panel", UiTheme.box(UiTheme.c("bg"), UiTheme.c("primary"), 18, -1, 12))
	cap_box.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	cap_box.offset_top = 18
	cap_box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	root.add_child(cap_box)
	_caption = UiTheme.label("", 2, "ink", "bold")
	_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cap_box.add_child(_caption)
	_skip = UiTheme.button("건너뛰기", finish, 0)
	_skip.name = "SkipButton"
	_skip.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	_skip.offset_left = -190
	_skip.offset_top = -86
	_skip.offset_right = -24
	_skip.offset_bottom = -24
	root.add_child(_skip)


# ================================================================ 경치

## x 자리의 도착 마을 섞임(0 = 출발 마을 모습, 1 = 도착 마을 모습)
static func blend_at(x: float) -> float:
	var a := DEPART_X + TRAVEL * 0.3
	var b := DEPART_X + TRAVEL * 0.72
	var s := clampf((x - a) / (b - a), 0.0, 1.0)
	return s * s * (3.0 - 2.0 * s)


func _theme_at(x: float) -> String:
	return to_theme if blend_at(x) >= 0.5 else from_theme


static func ground_color(theme: String) -> Color:
	match theme:
		"snow":
			return Color("#eef3f8")
		"desert":
			return Color("#ecd09a")
	return Color("#8fc25a")


func _build_world() -> void:
	var lo := DEPART_X - 50.0
	var hi := ARRIVE_X + 50.0
	var track := TrainKit.build_track(hi - lo, from_theme if from_theme == to_theme else "meadow")
	track.position = Vector3((lo + hi) * 0.5, 0, 0)
	add_child(track)
	var n := Node3D.new()
	# 땅: 10m 띠마다 색이 출발 마을에서 도착 마을로 바뀐다. 강 자리는 비운다.
	var x := lo - 20.0
	while x < hi + 20.0:
		var cx := x + 5.0
		if absf(cx - RIVER_X) > RIVER_W * 0.5:
			var col := ground_color(from_theme).lerp(ground_color(to_theme), blend_at(cx))
			n.add_child(MeshKit.box(Vector3(10.05, 0.3, 160.0), col, Vector3(cx, -0.15, 0)))
		x += 10.0
	_build_river(n)
	_build_trees(n, lo, hi)
	_build_hills(n, lo, hi)
	add_child(BlockKit.bake_blocks(n))
	# 두 역. 문은 쉼터 지붕 오른쪽 바깥(승강장 끝 쪽)에 서서 카메라가 기둥·의자에 가리지 않고 타고 내리는 모습을 본다.
	for side in [[DEPART_X, from_theme, route["from"]], [ARRIVE_X, to_theme, route["to"]]]:
		var st := TrainKit.build_station(side[1])
		st.position = Vector3(float(side[0]) + TrainKit.DOOR_X - STATION_SHIFT, 0, 0)
		add_child(st)
		var sign := MeshKit.text3d("%s 역" % String(Content.town(side[2]).get("name", "")), 34, Color("#3e2723"), Color("#fff8e1"))
		sign.position = st.position + TrainKit.sign_pos()
		add_child(sign)
	var tr := TrainKit.build_train(true)
	train = tr["root"]
	train.position = Vector3(DEPART_X, 0, 0)
	add_child(train)
	door = (tr["doors"] as Array)[0]
	if not Settings.reduce_motion:
		_steam = TrainKit.steam(tr["chimney"])
		train.add_child(_steam)
		_steam.emitting = false
		if from_theme == "snow" or to_theme == "snow":
			_snow = _make_snow()
			camera.add_child(_snow)
	_build_riders()


func _build_river(n: Node3D) -> void:
	var water := Color("#9fd6f0") if _theme_at(RIVER_X) == "snow" else Color("#4fb3e8")
	n.add_child(MeshKit.box(Vector3(RIVER_W, 0.1, 160.0), water, Vector3(RIVER_X, -0.55, 0)))
	n.add_child(MeshKit.box(Vector3(RIVER_W + 1.0, 0.3, 160.0), Color("#7b8794"), Vector3(RIVER_X, -0.75, 0)))
	# 다리: 받침 두 개 + 바닥 + 난간
	n.add_child(MeshKit.box(Vector3(RIVER_W + 1.0, 0.3, 3.2), Color("#a1887f"), Vector3(RIVER_X, -0.12, 0)))
	for px in [RIVER_X - 3.5, RIVER_X + 3.5]:
		n.add_child(MeshKit.box(Vector3(1.0, 1.0, 2.4), Color("#9e9e9e"), Vector3(px, -0.7, 0)))
	for sz in [-1.55, 1.55]:
		n.add_child(MeshKit.box(Vector3(RIVER_W + 1.0, 0.12, 0.12), Color("#e0574f"), Vector3(RIVER_X, 0.9, sz)))
		for k in 6:
			n.add_child(MeshKit.box(Vector3(0.12, 0.9, 0.12), Color("#e0574f"), Vector3(RIVER_X - RIVER_W * 0.5 + 0.5 + float(k) * 2.6, 0.45, sz)))
	if _theme_at(RIVER_X) == "snow":
		for k in 5:
			n.add_child(MeshKit.box(Vector3(2.0, 0.08, 1.6), Color("#f5fbff"), Vector3(RIVER_X - 4.0 + float(k) * 2.0, -0.48, 12.0 + float(k % 2) * 9.0)))


func _build_trees(n: Node3D, lo: float, hi: float) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261223
	var x := lo
	while x < hi:
		for side in [-1.0, 1.0]:
			if rng.randf() < 0.25:
				continue
			var tx: float = x + rng.randf_range(-1.5, 1.5)
			if absf(tx - RIVER_X) < RIVER_W * 0.5 + 2.0:
				continue
			# 카메라가 서는 +z 쪽은 기차를 가리지 않게 멀리, 반대쪽은 가까이에도 둔다
			var tz: float = rng.randf_range(17.0, 40.0) if side > 0.0 else -rng.randf_range(6.5, 38.0)
			var sc := rng.randf_range(0.9, 1.5)
			var b := blend_at(tx)
			# 이 자리의 풍경: 도착 마을 쪽일수록 도착 마을 나무
			var th := to_theme if rng.randf() < b else from_theme
			if th == "snow":
				_pine(n, Vector3(tx, 0, tz), sc)
			elif th == "desert":
				if rng.randf() < 0.6:
					cactus(n, Vector3(tx, 0, tz), sc)
				else:
					var rk := MeshKit.box(Vector3(1.4, 0.8, 1.1) * sc, Color("#c8915a"), Vector3(tx, 0.3 * sc, tz))
					rk.rotation.y = rng.randf() * TAU
					n.add_child(rk)
			else:
				var leaf := Color("#4caf50").lerp(Color("#2e7d32"), rng.randf())
				n.add_child(MeshKit.tree(Vector3(tx, 0, tz), sc, leaf))
		x += 4.5


## D1 선인장: 줄기 하나에 팔 둘(블록, 새로 그린 모양).
static func cactus(n: Node3D, p: Vector3, sc: float) -> void:
	var g := Color("#5d9b4a")
	n.add_child(MeshKit.cylinder(0.32 * sc, 2.4 * sc, g, p + Vector3(0, 1.2 * sc, 0), -1.0, 8))
	n.add_child(MeshKit.sphere(0.32 * sc, g, p + Vector3(0, 2.4 * sc, 0), 0.0, 8))
	for side in [-1.0, 1.0]:
		var h := (1.0 if side < 0.0 else 1.4) * sc
		n.add_child(MeshKit.cylinder(0.2 * sc, 0.5 * sc, g, p + Vector3(side * 0.45 * sc, h, 0), -1.0, 8))
		var arm := MeshKit.cylinder(0.2 * sc, 0.4 * sc, g, p + Vector3(side * 0.55 * sc, h, 0), -1.0, 8)
		arm.rotation.z = PI / 2.0
		n.add_child(arm)
		n.add_child(MeshKit.cylinder(0.2 * sc, 0.8 * sc, g, p + Vector3(side * 0.75 * sc, h + 0.4 * sc, 0), -1.0, 8))
		n.add_child(MeshKit.sphere(0.2 * sc, g, p + Vector3(side * 0.75 * sc, h + 0.8 * sc, 0), 0.0, 8))


## 눈 쌓인 소나무: 층층 원뿔 + 흰 눈 모자.
static func _pine(n: Node3D, p: Vector3, sc: float) -> void:
	n.add_child(MeshKit.box(Vector3(0.3, 0.8, 0.3) * sc, Color("#795548"), p + Vector3(0, 0.4 * sc, 0)))
	for k in 3:
		var r := (1.25 - 0.3 * k) * sc
		var y := (0.8 + 0.75 * k) * sc
		n.add_child(MeshKit.cone(r, 1.1 * sc, Color("#2e6b4f"), p + Vector3(0, y + 0.55 * sc, 0), 8))
		n.add_child(MeshKit.cone(r * 0.55, 0.5 * sc, Color("#ffffff"), p + Vector3(0, y + 0.95 * sc, 0), 8))


func _build_hills(n: Node3D, lo: float, hi: float) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 512
	var x := lo
	while x < hi:
		for side in [-1.0, 1.0]:
			var w := rng.randf_range(14.0, 26.0)
			var h := rng.randf_range(3.0, 8.0)
			var z: float = side * rng.randf_range(50.0, 66.0)
			var col := ground_color(from_theme).lerp(ground_color(to_theme), blend_at(x)).darkened(0.08)
			n.add_child(MeshKit.box(Vector3(w, h, 14.0), col, Vector3(x, h * 0.5 - 0.3, z)))
			if h > 5.5:
				n.add_child(MeshKit.box(Vector3(w * 0.6, h * 0.5, 9.0), col.lightened(0.05), Vector3(x + 2.0, h + h * 0.25 - 0.3, z)))
		x += 22.0


## 눈: 카메라에 붙은 입자 한 묶음(그리기 1번). 도착/출발 쪽이 눈 마을일 때만 그 구간에서 내린다.
func _make_snow() -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.name = "Snow"
	var m := BoxMesh.new()
	m.size = Vector3(0.09, 0.09, 0.09)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color.WHITE
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.material = mat
	p.mesh = m
	p.amount = 220
	p.lifetime = 3.5
	p.preprocess = 2.0
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(18, 0.5, 14)
	p.position = Vector3(0, 7, -12)
	p.direction = Vector3(0, -1, 0)
	p.spread = 15.0
	p.gravity = Vector3(0, -1.2, 0)
	p.initial_velocity_min = 1.0
	p.initial_velocity_max = 2.0
	p.local_coords = false
	p.emitting = false
	return p


func _build_riders() -> void:
	var av := Game.avatar() if Game.has_profile() else {}
	avatar = AvatarBuilder.build(av)
	avatar.name = "Rider"
	add_child(avatar)
	avatar.position = _door_world(DEPART_X) + Vector3(-3.4, TrainKit.PLATFORM_Y, 3.4)
	var pet_id := String(av.get("pet", "none"))
	if pet_id != "none" and pet_id != "":
		pet = AvatarBuilder.pet_model(pet_id, Character.pet_stage(pet_id))
		if pet:
			pet.name = "RiderPet"
			add_child(pet)
			pet.position = avatar.position + Vector3(-1.0, 0, 0.6)


func _door_world(train_x: float) -> Vector3:
	return Vector3(train_x + TrainKit.DOOR_X, 0, TrainKit.SIDE_Z)


# ================================================================ 시간 흐름

func _process(delta: float) -> void:
	_tick(delta)


## 장면을 delta초 앞으로 보낸다(시험은 이 함수를 직접 부른다).
func _tick(delta: float) -> void:
	if route.is_empty():
		return
	t += delta
	if _finish_wanted:
		_try_finish()
		return
	_update_train()
	_update_door()
	_update_riders(delta)
	_update_camera()
	_update_effects()
	if t >= T_END:
		finish()


func train_x_at(time: float) -> float:
	var s := clampf((time - T_BOARD) / T_RUN, 0.0, 1.0)
	return DEPART_X + TRAVEL * s * s * (3.0 - 2.0 * s)


func _update_train() -> void:
	train.position.x = train_x_at(t)


## 문 열림 정도(0 닫힘 ~ 1 열림). 출발 전 열렸다 닫히고, 도착 뒤 다시 열린다.
func door_open_amount(time: float) -> float:
	if time < T_BOARD:
		return clampf((time - T_DOOR_OPEN) / 0.45, 0.0, 1.0) * (1.0 - clampf((time - (T_BOARD - 0.7)) / 0.45, 0.0, 1.0))
	return clampf((time - (T_STOP + 0.25)) / 0.45, 0.0, 1.0)


func _update_door() -> void:
	var a := door_open_amount(t)
	door.position.x = float(door.get_meta("closed_x")) + a * (TrainKit.DOOR_W + 0.05)
	var opening := [t >= T_DOOR_OPEN, t >= T_BOARD - 0.7, t >= T_STOP + 0.25, false]
	for i in 3:
		if opening[i] and not _door_sfx[i]:
			_door_sfx[i] = true
			Audio.play_sfx("close" if i == 1 else "open")


func _walk(node: Node3D, to: Vector3, speed: float, delta: float) -> bool:
	var d := to - node.position
	d.y = 0
	if d.length() < 0.06:
		node.position = Vector3(to.x, to.y, to.z)
		return true
	var step := minf(d.length(), speed * delta)
	node.position += d.normalized() * step
	node.position.y = to.y
	node.rotation.y = atan2(d.x, d.z)
	return false


func _pose(node: Node3D, moving: bool, delta: float) -> void:
	if node == null:
		return
	var body := node.get_node_or_null("Body") as Node3D
	if moving and not Settings.reduce_motion:
		_walk_phase += delta * 10.0
		AvatarBuilder.pose_walk(body, _walk_phase, 1.0)
	else:
		AvatarBuilder.pose_walk(body, 0.0, 0.0)


func _update_riders(delta: float) -> void:
	if avatar == null:
		return
	var floor_y := 0.78
	if not _boarded:
		var dw := _door_world(DEPART_X)
		var moving := false
		if t >= T_DOOR_OPEN + 0.2:
			var front := dw + Vector3(0, TrainKit.PLATFORM_Y, 1.25)
			var inside := dw + Vector3(-0.1, floor_y, -0.75)
			if avatar.position.z > front.z + 0.05 or absf(avatar.position.x - front.x) > 0.06:
				moving = not _walk(avatar, front, 2.6, delta)
			else:
				moving = not _walk(avatar, inside, 2.2, delta)
				if not moving:
					_board()
		_pose(avatar, moving, delta)
		if pet and not _boarded:
			var behind := avatar.position - avatar.global_transform.basis.z * 0.9 + Vector3(-0.3, 0, 0)
			pet.position = pet.position.lerp(Vector3(behind.x, avatar.position.y, behind.z), clampf(delta * 4.0, 0.0, 1.0))
			pet.rotation.y = avatar.rotation.y
		if t >= T_BOARD - 0.8 and not _boarded:
			_board()   # 시간이 모자라면(느린 기기) 자리로 바로 앉힌다
		return
	if not _alighted and t >= T_STOP + 0.7:
		_alight()
	if _alighted:
		var dw2 := _door_world(ARRIVE_X)
		var out := dw2 + Vector3(0, TrainKit.PLATFORM_Y, 1.6)
		var stand := dw2 + Vector3(0.6, TrainKit.PLATFORM_Y, 3.4)
		var moving2 := false
		if avatar.position.z < out.z - 0.05:
			moving2 = not _walk(avatar, out, 2.2, delta)
		else:
			moving2 = not _walk(avatar, stand, 2.2, delta)
			if not moving2:
				avatar.rotation.y = lerp_angle(avatar.rotation.y, 0.0, clampf(delta * 6.0, 0.0, 1.0))
		_pose(avatar, moving2, delta)
		if pet:
			var side := avatar.position + Vector3(-1.0, 0, -0.3)
			pet.position = pet.position.lerp(Vector3(side.x, TrainKit.PLATFORM_Y, side.z), clampf(delta * 4.0, 0.0, 1.0))
			pet.rotation.y = avatar.rotation.y


## 창가 자리에 앉힌다(기차와 같이 움직이게 기차 노드 아래로 옮긴다).
func _board() -> void:
	_boarded = true
	avatar.reparent(train, false)
	avatar.position = TrainKit.SEAT
	avatar.rotation = Vector3.ZERO
	_pose(avatar, false, 0.0)
	if pet:
		pet.reparent(train, false)
		pet.position = TrainKit.PET_SEAT
		pet.rotation = Vector3.ZERO


func _alight() -> void:
	_alighted = true
	var at := _door_world(ARRIVE_X) + Vector3(0, 0.78, -0.4)
	avatar.reparent(self, false)
	avatar.position = at
	if pet:
		pet.reparent(self, false)
		pet.position = at + Vector3(-0.8, 0, -0.2)


func is_boarded() -> bool:
	return _boarded


func is_alighted() -> bool:
	return _alighted


func _update_camera() -> void:
	var tx := train.position.x
	if t < T_BOARD:
		var dw := _door_world(DEPART_X)
		var k := clampf(t / T_BOARD, 0.0, 1.0)
		camera.position = dw + Vector3(-2.6 + 1.2 * k, 2.7, 10.0 - 1.0 * k)
		camera.look_at(global_transform * (dw + Vector3(-0.4, 1.3, 1.4)))
	elif t < T_BOARD + SIDE_SHOT:
		camera.position = Vector3(tx - 5.0, 3.0, 12.5)
		camera.look_at(global_transform * (Vector3(tx - 3.0, 1.4, 0)))
	elif t < T_STOP - 1.4:
		camera.position = Vector3(tx + 17.0, 6.5, 11.0)
		camera.look_at(global_transform * (Vector3(tx - 4.0, 1.2, 0)))
	else:
		var dw2 := _door_world(ARRIVE_X)
		camera.position = dw2 + Vector3(-1.0, 2.7, 10.0)
		camera.look_at(global_transform * (dw2 + Vector3(-1.5, 1.3, 1.4)))


func shot_name() -> String:
	if t < T_BOARD:
		return "board"
	if t < T_BOARD + SIDE_SHOT:
		return "side"
	if t < T_STOP - 1.4:
		return "front"
	return "arrive"


func _update_effects() -> void:
	if _steam:
		_steam.emitting = t > T_BOARD - 0.6 and t < T_STOP + 0.6
	if not _whistle_a and t >= T_BOARD - 0.4:
		_whistle_a = true
		Audio.play_sfx("whistle")
	if not _whistle_b and t >= T_STOP - 1.6:
		_whistle_b = true
		Audio.play_sfx("whistle", 0.94)
	if _snow:
		_snow.emitting = snow_amount(camera.position.x) > 0.5


## x 자리에 눈이 내리는 정도(0~1): 출발·도착 마을 중 눈 마을 쪽으로 갈수록 1.
func snow_amount(x: float) -> float:
	var b := blend_at(x)
	return (1.0 - b) * (1.0 if from_theme == "snow" else 0.0) + b * (1.0 if to_theme == "snow" else 0.0)


# ================================================================ 끝

## 장면을 끝내고 도착 마을의 역 앞으로 간다(건너뛰기도 같다). 전환 중이면 다음 프레임에 다시 한다.
func finish() -> void:
	if finished:
		return
	_finish_wanted = true
	_try_finish()


func _try_finish() -> void:
	if finished:
		return
	var host := get_parent() as RegionHost
	if host and host.busy:
		return
	finished = true
	if _skip:
		_skip.disabled = true
	EventBus.region_travel_requested.emit(to_region, TownTravel.ARRIVE_GATE)
