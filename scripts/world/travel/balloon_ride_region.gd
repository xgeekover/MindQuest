class_name BalloonRideRegion
extends RegionBase
## C1 열기구 타기 장면(PLAN_C §3). 구름 마을(towns.json travel "balloon")을 오갈 때 기차 대신 이 장면을 지난다.
## - 올라가기: 출발 마을 땅에서 아이가 걸어 바구니에 오르고(약 3초), 버너 불로 열기구가 떠올라
##   구름층을 뚫고(약 8초) 구름 마을 정류장에 내려앉은 뒤 걸어 나온다(약 3초).
## - 내려가기: 구름 마을 정류장에서 타고 구름층 아래로 내려가 도착 마을 땅에 내린다.
## - "건너뛰기" 버튼이 늘 있고, "움직임 줄이기"면 TravelPanel이 이 장면 없이 바로 보낸다.
## 플레이어 조작은 없고 마을 HUD·작은 지도는 숨는다(main.gd). 외부 파일 없이 코드로 만든다.

const ID := "balloon_ride"
const ORIGIN := Vector3(-2000, 0, -4000)
## 구름 마을 높이(장면 안 좌표)
const HIGH := 58.0
const CLOUD_Y := HIGH * 0.55
const DRIFT := 14.0
const T_BOARD := 3.0
const T_FLY := 8.0
const T_STOP := T_BOARD + T_FLY
const T_END := T_STOP + 2.6

var route := {}
var from_theme := "meadow"
var to_theme := "cloud"
var to_region := "town"
var up := true
var camera: Camera3D
var balloon: Node3D
var flame: Node3D
var avatar: Node3D
var pet: Node3D
var t := 0.0
var finished := false
var _finish_wanted := false
var _ui: CanvasLayer
var _caption: Label
var _skip: Button
var _walk_phase := 0.0
var _boarded := false
var _alighted := false
var _burn_sfx := [false, false]
var start_pos := Vector3.ZERO
var end_pos := Vector3.ZERO


func _init() -> void:
	region_id = ID
	name = "Region_balloon_ride"


func _ready() -> void:
	position = ORIGIN
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, -35, 0)
	sun.light_energy = 0.75
	sun.shadow_enabled = false
	add_child(sun)
	camera = Camera3D.new()
	camera.fov = 50.0
	camera.far = 500.0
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
	up = to_theme == "cloud" or from_theme != "cloud"
	start_pos = Vector3(0, 0 if up else HIGH, 0)
	end_pos = Vector3(DRIFT, HIGH if up else 0.0, 0)
	_build_world()
	_caption.text = "%s에서 %s 가는 열기구" % [Content.town(route["from"]).get("name", ""), Josa.ro(String(Content.town(route["to"]).get("name", "")))]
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

## 아래 땅의 테마(구름 마을이 아닌 쪽)
func ground_theme() -> String:
	return from_theme if up else to_theme


func _build_world() -> void:
	var g := ground_theme()
	var n := Node3D.new()
	var col := TrainRideRegion.ground_color(g)
	n.add_child(MeshKit.cylinder(160.0, 0.3, col, Vector3(DRIFT * 0.5, -0.15, 0), -1.0, 40))
	# 땅 위 나무(그 마을 모습), 들판 길
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261224
	for k in 70:
		var a := rng.randf() * TAU
		var r := rng.randf_range(9.0, 70.0)
		var p := Vector3(DRIFT * 0.5 + cos(a) * r, 0, sin(a) * r)
		if p.distance_to(Vector3(0, 0, 0)) < 7.0 or p.distance_to(Vector3(DRIFT, 0, 0)) < 7.0:
			continue
		var sc := rng.randf_range(0.9, 1.6)
		match g:
			"snow":
				TrainRideRegion._pine(n, p, sc)
			"desert":
				TrainRideRegion.cactus(n, p, sc)
			_:
				n.add_child(MeshKit.tree(p, sc, Color("#4caf50").lerp(Color("#2e7d32"), rng.randf())))
	# 마을 쪽 작은 집들(멀리서 보이는 마을 느낌)
	for k in 10:
		var a2 := rng.randf() * TAU
		var hp := Vector3(DRIFT * 0.5 + cos(a2) * rng.randf_range(24.0, 48.0), 0, sin(a2) * rng.randf_range(24.0, 48.0))
		var hc := Color("#f5e6c8") if g == "desert" else Color("#ffffff") if g == "snow" else Color("#ffe0b2")
		n.add_child(MeshKit.box(Vector3(3.0, 2.2, 3.0), hc, hp + Vector3(0, 1.1, 0)))
		n.add_child(MeshKit.prism(Vector3(3.4, 1.4, 3.2), Color("#e57373") if k % 2 == 0 else Color("#5c6bc0"), hp + Vector3(0, 2.9, 0)))
	# 3.10.1 땅 정류장: 그 마을 모습의 받침(나무 데크·눈 덮인 데크·사암 판), 둘레 풍선 기둥, 뒤쪽에 그 마을 기차역
	var ground_pad := start_pos if up else end_pos
	build_ground_pad(n, ground_pad, g)
	var st := TrainKit.build_station(g, 14.0)
	st.position = ground_pad + Vector3(-1.0, 0, -9.5)
	n.add_child(st)
	for k in 5:
		var hx := -9.0 + 4.5 * float(k)
		var hp := ground_pad + Vector3(hx, 0, -15.0 - 2.0 * float(k % 2))
		var hc2 := Color("#f5e6c8") if g == "desert" else Color("#ffffff") if g == "snow" else Color("#ffe0b2")
		n.add_child(MeshKit.box(Vector3(3.0, 2.2, 3.0), hc2, hp + Vector3(0, 1.1, 0)))
		n.add_child(MeshKit.prism(Vector3(3.4, 1.4, 3.2), [Color("#e57373"), Color("#5c6bc0"), Color("#26a69a")][k % 3], hp + Vector3(0, 2.9, 0)))
	add_child(BlockKit.bake_blocks(n))
	var pad_sign := MeshKit.name_tag("%s 열기구 정류장" % String(Content.town(route["from"] if up else route["to"]).get("name", "")), 30, Color.WHITE, Color("#3e2723"))
	pad_sign.position = ground_pad + Vector3(-3.4, 2.6, -2.2)
	add_child(pad_sign)
	_build_clouds()
	var b := BalloonKit.build()
	balloon = b["root"]
	flame = b["flame"]
	add_child(balloon)
	balloon.position = start_pos
	_build_riders()


## 3.10.1: 땅 정류장 받침(테마마다 색·장식). 둘레에 작은 풍선 기둥 여섯.
static func build_ground_pad(n: Node3D, p: Vector3, theme: String) -> void:
	var deck: Color = {"snow": Color("#9c7b5d"), "desert": Color("#d3a86c")}.get(theme, Color("#c49a6c"))
	var trim: Color = {"snow": Color("#ffffff"), "desert": Color("#1f8f84")}.get(theme, Color("#7cb342"))
	n.add_child(MeshKit.box(Vector3(6.4, 0.3, 6.4), deck, p + Vector3(0, 0.15, 0)))
	n.add_child(MeshKit.box(Vector3(6.6, 0.12, 6.6), trim, p + Vector3(0, 0.04, 0)))
	for k in 4:
		n.add_child(MeshKit.box(Vector3(5.6, 0.04, 0.12), deck.darkened(0.12), p + Vector3(0, 0.31, -2.1 + 1.4 * float(k))))
	for k in 6:
		var a := TAU * float(k) / 6.0 + 0.3
		var q := p + Vector3(cos(a) * 3.0, 0, sin(a) * 3.0)
		n.add_child(MeshKit.box(Vector3(0.12, 1.4, 0.12), Color("#ffffff") if theme != "desert" else Color("#8d6e63"), q + Vector3(0, 0.7, 0)))
		n.add_child(MeshKit.sphere(0.22, Color(BalloonKit.COLORS[k % 6]), q + Vector3(0, 1.55, 0), 0.4, 8))
	if theme == "meadow" or theme == "":
		for k in 3:
			n.add_child(BlockKit.flowers(p + Vector3(-2.4 + 2.4 * float(k), 0.3, 3.0), [Color("#ff6f91"), Color("#ffd54f")]))
	elif theme == "snow":
		for k in 4:
			var m := MeshKit.sphere(0.5, Color("#ffffff"), p + Vector3(-3.2 + 2.1 * float(k), 0.1, 3.3), 0.0, 10)
			m.scale = Vector3(1.4, 0.5, 1.0)
			n.add_child(m)
	else:
		for k in 2:
			TrainRideRegion.cactus(n, p + Vector3(-3.6 + 7.2 * float(k), 0, 2.6), 0.6)


## 구름층(가운데 높이에 둥근 구름 무리)과 위쪽 구름 마을 정류장 구름 판
func _build_clouds() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	var xs: Array = []
	var cs: Array = []
	for k in 90:
		var a := rng.randf() * TAU
		var r := rng.randf_range(3.0, 60.0)
		var p := Vector3(DRIFT * 0.5 + cos(a) * r, CLOUD_Y + rng.randf_range(-2.5, 2.5), sin(a) * r)
		var s := rng.randf_range(2.0, 4.5)
		xs.append(Transform3D(Basis.IDENTITY.scaled(Vector3(s * 1.6, s * 0.7, s * 1.2)), p))
		cs.append(Color("#ffffff").lerp(Color("#e3ecf7"), rng.randf()))
	var sm := SphereMesh.new()
	sm.radius = 1.0
	sm.height = 2.0
	sm.radial_segments = 12
	sm.rings = 6
	var mm := MeshKit.multimesh(sm, xs, cs)
	mm.name = "CloudLayer"
	add_child(mm)
	# 3.10.1 구름 바다: 구름층 바로 위에 깔린 넓은 판. 위에서만 보이고(아래에서는 보이지 않음)
	# 열기구가 구름 위로 올라오면 아래 땅을 가려 "하늘 높이 떠 있다"는 느낌을 준다.
	var sea := MeshInstance3D.new()
	sea.name = "CloudSea"
	var pm := PlaneMesh.new()
	pm.size = Vector2(420, 420)
	sea.mesh = pm
	var sm2 := StandardMaterial3D.new()
	sm2.albedo_color = Color("#d6cfe9")   # 3.10.1 보완: 흰색으로 넘치지 않는 연보라 구름 바다
	sm2.cull_mode = BaseMaterial3D.CULL_BACK
	sm2.roughness = 1.0
	sm2.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	sea.material_override = sm2
	sea.position = Vector3(DRIFT * 0.5, CLOUD_Y + 3.2, 0)
	add_child(sea)
	var bumps: Array = []
	var bc: Array = []
	for k in 70:
		var a2 := rng.randf() * TAU
		var r2 := rng.randf_range(6.0, 120.0)
		var s2 := rng.randf_range(3.0, 7.0)
		bumps.append(Transform3D(Basis.IDENTITY.scaled(Vector3(s2 * 1.5, s2 * 0.45, s2 * 1.2)), Vector3(DRIFT * 0.5 + cos(a2) * r2, CLOUD_Y + 3.2, sin(a2) * r2)))
		bc.append(Color("#ece7f7").lerp(Color("#dcd3ee"), rng.randf()))
	var bm := MeshKit.multimesh(sm, bumps, bc)
	bm.name = "CloudSeaBumps"
	add_child(bm)
	# 위쪽 구름 판(구름 마을 정류장 자리): 납작한 흰 구름 덩어리 + 연보라 판
	var deck := Node3D.new()
	var puffs := Node3D.new()
	var top_pad := end_pos if up else start_pos
	for k in 9:
		var a := TAU * float(k) / 9.0
		var dp := top_pad + Vector3(cos(a) * 4.2, -0.6, sin(a) * 4.2)
		var c := MeshKit.sphere(2.4, [Color("#e6def5"), Color("#d9cdef"), Color("#efdbe9")][k % 3], dp, 0.0, 14)
		c.scale = Vector3(1.4, 0.55, 1.2)
		puffs.add_child(c)
	var mid := MeshKit.sphere(4.0, Color("#d6cbea"), top_pad + Vector3(0, -0.9, 0), 0.0, 16)
	mid.scale = Vector3(1.6, 0.35, 1.6)
	puffs.add_child(mid)
	# 3.10.1: 구름 판은 둥근 공 그대로 굽는다(납작한 판을 쌓은 것처럼 보이지 않게)
	var round_puffs := MeshKit.bake(puffs)
	round_puffs.name = "DeckPuffs"
	add_child(round_puffs)
	# 3.10.1 보완: 흰 구름 판이 하늘빛에 하얗게 넘쳐 보여서 연보라·분홍으로 한 단계 진하게, 가운데 판은 테두리를 둔다
	deck.add_child(MeshKit.cylinder(2.9, 0.1, Color("#a996d6"), top_pad + Vector3(0, -0.04, 0), -1.0, 24))
	deck.add_child(MeshKit.cylinder(2.6, 0.12, Color("#c9bbe8"), top_pad + Vector3(0, -0.02, 0), -1.0, 24))
	for k in 6:
		var a2 := TAU * float(k) / 6.0
		deck.add_child(MeshKit.box(Vector3(0.12, 1.6, 0.12), Color("#ffffff"), top_pad + Vector3(cos(a2) * 3.0, 0.8, sin(a2) * 3.0)))
		deck.add_child(MeshKit.sphere(0.22, Color(BalloonKit.COLORS[k]), top_pad + Vector3(cos(a2) * 3.0, 1.7, sin(a2) * 3.0), 0.4, 8))
	add_child(BlockKit.bake_blocks(deck))
	var cloud_sign := MeshKit.name_tag("%s 열기구 정류장" % String(Content.town("cloud_town").get("name", "구름 마을")), 30, Color.WHITE, Color("#4a3a7a"))
	cloud_sign.position = top_pad + Vector3(-3.2, 2.6, -2.4)
	add_child(cloud_sign)


func _build_riders() -> void:
	var av := Game.avatar() if Game.has_profile() else {}
	avatar = AvatarBuilder.build(av)
	avatar.name = "Rider"
	add_child(avatar)
	avatar.position = start_pos + Vector3(-3.0, 0.3 if up else 0.0, 3.0)
	var pet_id := String(av.get("pet", "none"))
	if pet_id != "none" and pet_id != "":
		pet = AvatarBuilder.pet_model(pet_id, Character.pet_stage(pet_id))
		if pet:
			pet.name = "RiderPet"
			add_child(pet)
			pet.position = avatar.position + Vector3(-1.0, 0, 0.6)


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
	balloon.position = balloon_pos_at(t)
	_update_riders(delta)
	_update_camera()
	_update_effects()
	if t >= T_END:
		finish()


## 시각 time의 열기구 자리: 출발 → (부드럽게) 도착. 올라갈 때는 먼저 똑바로 뜨고 나중에 옆으로 흐른다.
func balloon_pos_at(time: float) -> Vector3:
	var s := clampf((time - T_BOARD) / T_FLY, 0.0, 1.0)
	var e := s * s * (3.0 - 2.0 * s)
	var side := clampf((s - 0.2) / 0.8, 0.0, 1.0)
	side = side * side * (3.0 - 2.0 * side)
	var bob := 0.0 if Settings.reduce_motion else sin(time * 1.3) * 0.25 * sin(s * PI)
	return Vector3(lerpf(start_pos.x, end_pos.x, side), lerpf(start_pos.y, end_pos.y, e) + bob, 0)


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
	if not _boarded:
		var front := start_pos + Vector3(0, avatar.position.y - start_pos.y, BalloonKit.BASKET.z * 0.5 + 0.5)
		var moving := not _walk(avatar, front, 2.6, delta)
		_pose(avatar, moving, delta)
		if pet:
			var behind := avatar.position - avatar.global_transform.basis.z * 0.9 + Vector3(-0.3, 0, 0)
			pet.position = pet.position.lerp(Vector3(behind.x, avatar.position.y, behind.z), clampf(delta * 4.0, 0.0, 1.0))
			pet.rotation.y = avatar.rotation.y
		if t >= T_BOARD - 0.6 or not moving and t >= 1.6:
			_board()
		return
	if not _alighted and t >= T_STOP + 0.4:
		_alight()
	if _alighted:
		var stand := end_pos + Vector3(0, avatar.position.y - end_pos.y, 3.4)
		var moving2 := not _walk(avatar, stand, 2.2, delta)
		if not moving2:
			avatar.rotation.y = lerp_angle(avatar.rotation.y, 0.0, clampf(delta * 6.0, 0.0, 1.0))
		_pose(avatar, moving2, delta)
		if pet:
			var side := avatar.position + Vector3(-1.0, 0, -0.3)
			pet.position = pet.position.lerp(Vector3(side.x, avatar.position.y, side.z), clampf(delta * 4.0, 0.0, 1.0))


## 바구니에 태운다(열기구와 같이 움직이게 열기구 노드 아래로 옮긴다).
func _board() -> void:
	_boarded = true
	avatar.reparent(balloon, false)
	avatar.position = Vector3(0.2, BalloonKit.FLOOR_Y, 0.2)
	avatar.rotation = Vector3(0, 0.4, 0)
	_pose(avatar, false, 0.0)
	if pet:
		pet.reparent(balloon, false)
		pet.position = Vector3(-0.4, BalloonKit.FLOOR_Y, -0.2)
		pet.rotation = Vector3.ZERO


func _alight() -> void:
	_alighted = true
	var at := end_pos + Vector3(0, 0.3 if up else 0.3, BalloonKit.BASKET.z * 0.5 + 0.4)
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
	var bp := balloon.position
	if t < T_BOARD:
		camera.position = start_pos + Vector3(-4.5, 3.4, 10.0)
		camera.look_at(global_transform * (start_pos + Vector3(-1.0, 2.2, 1.0)))
	elif t < T_BOARD + T_FLY * 0.35:
		# 떠오르는 열기구를 옆 아래에서 올려다본다
		camera.position = bp + Vector3(-7.0, -2.5 if up else 3.0, 13.0)
		camera.look_at(global_transform * (bp + Vector3(0, 3.0, 0)))
	elif t < T_STOP - 1.2:
		# 구름층을 지나며 옆에서 따라간다
		camera.position = bp + Vector3(-10.0, 3.5, 12.0)
		camera.look_at(global_transform * (bp + Vector3(1.0, 2.4, 0)))
	else:
		camera.position = end_pos + Vector3(-5.0, 4.0, 11.0)
		camera.look_at(global_transform * (end_pos + Vector3(0, 2.0, 1.0)))


func shot_name() -> String:
	if t < T_BOARD:
		return "board"
	if t < T_BOARD + T_FLY * 0.35:
		return "rise"
	if t < T_STOP - 1.2:
		return "clouds"
	return "arrive"


func _update_effects() -> void:
	if flame:
		var burn := t > T_BOARD - 0.4 and t < T_STOP - (0.0 if up else T_FLY * 0.6)
		flame.visible = burn
		if burn and not Settings.reduce_motion:
			flame.scale = Vector3.ONE * (0.85 + 0.25 * absf(sin(t * 17.0)))
	if not _burn_sfx[0] and t >= T_BOARD - 0.4:
		_burn_sfx[0] = true
		Audio.play_sfx("pop", 0.7)
	if not _burn_sfx[1] and t >= T_STOP - 0.3:
		_burn_sfx[1] = true
		Audio.play_sfx("arrive")


# ================================================================ 끝

## 장면을 끝내고 도착 마을의 정류장(역) 앞으로 간다(건너뛰기도 같다). 전환 중이면 다음 프레임에 다시 한다.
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
	EventBus.region_travel_requested.emit(to_region, TownTravel.arrive_gate(String(route.get("from", "")), String(route.get("to", ""))))   # 3.12.1: 마인드 타운이면 열기구 정류장 앞
