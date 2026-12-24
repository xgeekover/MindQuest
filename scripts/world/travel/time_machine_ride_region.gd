class_name TimeMachineRideRegion
extends RegionBase
## J1 타임머신 타기 장면(PLAN_J §2). 쥐라기 마을(towns.json travel "timemachine")을 오갈 때 기차·잠수함 대신 이 장면을 지난다.
## - 옛날로 가기: 마인드 타운 역사 박물관 뒤 정류장에서 아이가 계단을 올라 타임머신에 앉고 덮개가 닫히면(약 3.2초),
##   놋쇠 고리가 빙글빙글 돌며 빛이 차오르고(약 1.6초) 번쩍! 시간 터널로 들어가 빛 고리와 시계들 사이를 날아간다(약 6초).
##   화면 위 글이 "오늘 → 100년 전 → … → 약 1억 5천만 년 전 · 쥐라기"로 바뀐다. 다시 번쩍! 하면 양치식물 숲 정류장에
##   내려앉고 덮개가 열려 아이가 걸어 나온다(약 2.6초). 멀리 목 긴 공룡과 연기 나는 화산이 보인다.
## - 오늘로 돌아오기는 거꾸로이고 마인드 타운 타임머신 정류장 앞에 내린다.
## - "건너뛰기" 버튼이 늘 있고, "움직임 줄이기"면 TravelPanel이 이 장면 없이 바로 보낸다(번쩍임도 없다).
## 플레이어 조작은 없고 마을 HUD·작은 지도는 숨는다(main.gd). 외부 파일 없이 코드로 만든다.

const ID := "timemachine_ride"
const ORIGIN := Vector3(-2000, 0, -7000)
## 오늘(마인드 타운)·옛날(쥐라기)·시간 터널 자리(장면 안 좌표)
const NOW_C := Vector3(0, 0, 0)
const PAST_C := Vector3(160, 0, 0)
const TUNNEL_C := Vector3(0, 60, 220)
const T_BOARD := 3.2
const T_CHARGE := 1.6
const T_WARP := 6.0
const T_GO := T_BOARD + T_CHARGE
const T_OUT := T_GO + T_WARP
const T_END := T_OUT + 2.6
const FLASH := 0.35
const TUNNEL_LEN := 120.0
const RINGS := 26
## 시간 띠: [진행 비율, 글]. 옛날로 갈 때는 앞에서부터, 돌아올 때는 뒤에서부터 보인다.
const YEARS := [[0.0, "오늘"], [0.12, "100년 전"], [0.26, "1만 년 전 · 신석기 시대"], [0.4, "100만 년 전"],
	[0.56, "6,600만 년 전 · 많은 공룡이 사라진 때"], [0.74, "1억 년 전 · 백악기"], [0.9, "약 1억 5천만 년 전 · 쥐라기"]]

var route := {}
var to_region := "town"
## true면 옛날(쥐라기)로 간다
var back_in_time := true
var camera: Camera3D
var env: Environment
var tm: Dictionary = {}
var machine: Node3D
var avatar: Node3D
var pet: Node3D
var tunnel: Node3D
var _rings: Array = []
var _clocks: Array = []
var _sparks: CPUParticles3D
var t := 0.0
var finished := false
var _finish_wanted := false
var _ui: CanvasLayer
var _caption: Label
var _year: Label
var _flash: ColorRect
var _skip: Button
var _walk_phase := 0.0
var _boarded := false
var _alighted := false
var _climb := false
var _sfx := [false, false, false, false]
var start_pos := Vector3.ZERO
var end_pos := Vector3.ZERO
var _sky_now: Color = Color("#9fd1f2")
var _sky_past: Color = Color("#f0c98c")


func _init() -> void:
	region_id = ID
	name = "Region_timemachine_ride"


func _ready() -> void:
	position = ORIGIN
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55, -35, 0)
	sun.light_energy = 0.9
	sun.light_color = Color("#fff4dc")
	sun.shadow_enabled = false
	add_child(sun)
	camera = Camera3D.new()
	camera.fov = 52.0
	camera.far = 500.0
	env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = _sky_now
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#ffffff")
	env.ambient_light_energy = 0.55
	env.fog_enabled = true
	env.fog_light_color = _sky_now
	env.fog_density = 0.0
	camera.environment = env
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
		to_region = TownTravel.region_of(route["to"])
	back_in_time = TownTravel.travel_of(String(route["to"])) == "timemachine"
	start_pos = (NOW_C if back_in_time else PAST_C) + Vector3(0, 0.24, 0)
	end_pos = (PAST_C if back_in_time else NOW_C) + Vector3(0, 0.24, 0)
	_build_world()
	_caption.text = "%s에서 %s 가는 타임머신" % [Content.town(route["from"]).get("name", ""), Josa.ro(String(Content.town(route["to"]).get("name", "")))]
	_year.text = year_text_at(0.0)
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
	_flash = ColorRect.new()
	_flash.name = "Flash"
	_flash.color = Color(1, 1, 0.94, 0.0)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(_flash)
	var cap_box := PanelContainer.new()
	cap_box.add_theme_stylebox_override("panel", UiTheme.box(UiTheme.c("bg"), UiTheme.c("primary"), 18, -1, 12))
	cap_box.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	cap_box.offset_top = 18
	cap_box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	root.add_child(cap_box)
	var v := UiTheme.vbox(4)
	cap_box.add_child(v)
	_caption = UiTheme.label("", 2, "ink", "bold")
	_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_caption)
	_year = UiTheme.label("", 1, "primary", "bold")
	_year.name = "YearLabel"
	_year.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_year)
	_skip = UiTheme.button("건너뛰기", finish, 0)
	_skip.name = "SkipButton"
	_skip.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	_skip.offset_left = -190
	_skip.offset_top = -86
	_skip.offset_right = -24
	_skip.offset_bottom = -24
	root.add_child(_skip)


# ================================================================ 경치

func _build_world() -> void:
	_build_now(NOW_C)
	_build_past(PAST_C)
	_build_tunnel()
	tm = TimeMachineKit.build()
	machine = tm["root"]
	add_child(machine)
	machine.position = start_pos
	machine.rotation.y = 0.0
	if not Settings.reduce_motion:
		_sparks = CPUParticles3D.new()
		_sparks.name = "Sparks"
		_sparks.amount = 40
		_sparks.lifetime = 1.2
		_sparks.emitting = false
		_sparks.local_coords = false
		_sparks.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
		_sparks.emission_sphere_radius = 2.0
		_sparks.position = Vector3(0, 1.3, 0)
		_sparks.direction = Vector3(0, 1, 0)
		_sparks.spread = 180.0
		_sparks.gravity = Vector3.ZERO
		_sparks.initial_velocity_min = 0.5
		_sparks.initial_velocity_max = 1.6
		var q := QuadMesh.new()
		q.size = Vector2(0.16, 0.16)
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		m.albedo_color = Color("#fff3b0")
		q.material = m
		_sparks.mesh = q
		machine.add_child(_sparks)
	_build_riders()


## 오늘: 마인드 타운 역사 박물관 뒤 풀밭. 보랏빛 박물관 건물, 나무, 정류장 돌판과 시계 아치.
func _build_now(c: Vector3) -> void:
	var n := Node3D.new()
	n.add_child(MeshKit.box(Vector3(80, 0.4, 80), Color("#8cc66a"), c + Vector3(0, -0.2, 0)))
	n.add_child(MeshKit.cylinder(TimeMachineDock.PAD_R, 0.22, Color("#b9b2a3"), c + Vector3(0, 0.11, 0), -1.0, 32))
	for k in 11:
		var am := PI * (float(k) + 0.5) / 11.0
		var seg := MeshKit.box(Vector3(0.36, 0.7, 0.42), TimeMachineKit.BRASS if k % 2 == 0 else Color("#c08a2e"), c + Vector3(cos(am) * 2.9, sin(am) * 2.9 + 0.4, -2.7))
		seg.rotation.z = am
		n.add_child(seg)
	# 역사 박물관(보랏빛 지붕 건물)과 뒤쪽 집·나무
	var mu := c + Vector3(-1.0, 0, -13.0)
	n.add_child(MeshKit.box(Vector3(9.0, 4.0, 6.0), Color("#efe6f7"), mu + Vector3(0, 2.0, 0)))
	n.add_child(MeshKit.prism(Vector3(9.8, 2.2, 6.6), Color("#8e6cc9"), mu + Vector3(0, 5.1, 0)))
	for x in [-3.0, -1.0, 1.0, 3.0]:
		n.add_child(MeshKit.box(Vector3(0.5, 3.6, 0.5), Color("#ffffff"), mu + Vector3(x, 1.8, 3.2)))
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261224
	for k in 16:
		var p := c + Vector3(rng.randf_range(-30, 30), 0, rng.randf_range(-30, 22))
		if p.distance_to(c) < 7.0 or p.distance_to(mu) < 7.0:
			continue
		n.add_child(MeshKit.tree(p, rng.randf_range(0.9, 1.4), Color("#4caf50").lerp(Color("#2e7d32"), rng.randf())))
	add_child(BlockKit.bake_blocks(n))
	var sign := MeshKit.name_tag("%s 타임머신 정류장" % String(Content.town(route["from"] if back_in_time else route["to"]).get("name", "")), 30, Color.WHITE, Color("#00796b"))
	sign.position = c + Vector3(-4.2, 3.4, 0.8)
	add_child(sign)


## 옛날: 쥐라기 숲. 이끼 땅, 양치식물·소철·침엽수, 멀리 연기 나는 화산과 목 긴 공룡, 하늘을 나는 익룡.
func _build_past(c: Vector3) -> void:
	var n := Node3D.new()
	n.add_child(MeshKit.box(Vector3(120, 0.4, 120), Color("#7c9a55"), c + Vector3(0, -0.2, 0)))
	n.add_child(MeshKit.cylinder(TimeMachineDock.PAD_R + 0.6, 0.24, Color("#8f8576"), c + Vector3(0, 0.12, 0), -1.0, 28))
	for x in [-2.4, 2.4]:
		n.add_child(MeshKit.box(Vector3(0.9, 3.2, 0.9), Color("#9b8f7d"), c + Vector3(x, 1.6, -2.6)))
	n.add_child(MeshKit.box(Vector3(6.0, 0.7, 1.0), Color("#a89c88"), c + Vector3(0, 3.55, -2.6)))
	var rng := RandomNumberGenerator.new()
	rng.seed = 150
	for k in 44:
		var p := c + Vector3(rng.randf_range(-40, 40), 0, rng.randf_range(-40, 30))
		if p.distance_to(c) < 6.5:
			continue
		var roll := rng.randf()
		if roll < 0.45:
			DinoFlora.fern(n, p, rng.randf_range(0.8, 1.4), rng.randf() * TAU)
		elif roll < 0.7:
			DinoFlora.cycad(n, p, rng.randf_range(0.8, 1.3))
		elif roll < 0.88:
			DinoFlora.conifer(n, p, rng.randf_range(1.1, 1.8))
		else:
			DinoFlora.tree_fern(n, p, rng.randf_range(1.0, 1.4))
	add_child(BlockKit.bake_blocks(n))
	var volcano := DinoFlora.volcano(Vector3(0, 0, 0), 1.0, not Settings.reduce_motion)
	volcano.position = c + Vector3(26, 0, -58)
	add_child(volcano)
	var br: Dictionary = DinoKit.build("brachio")
	var bn: Node3D = br["root"]
	bn.position = c + Vector3(-18, 0, -24)
	bn.rotation.y = 0.9
	add_child(bn)
	var st: Dictionary = DinoKit.build("stego")
	var sn: Node3D = st["root"]
	sn.position = c + Vector3(9, 0, -12)
	sn.rotation.y = -0.7
	add_child(sn)
	for k in 2:
		var pt: Dictionary = DinoKit.build("ptero")
		var pn: Node3D = pt["root"]
		pn.position = c + Vector3(-6.0 + 14.0 * float(k), 13.0 + 2.0 * float(k), -18.0)
		pn.rotation.y = 1.6 if k == 0 else -1.4
		pn.scale = Vector3.ONE * 2.2
		for w in pt["wings"]:
			(w as Node3D).rotation.z = 0.0
		add_child(pn)
	var sign := MeshKit.name_tag("%s 타임머신 정류장" % String(Content.town(route["to"] if back_in_time else route["from"]).get("name", "")), 30, Color.WHITE, Color("#00796b"))
	sign.position = c + Vector3(4.4, 3.6, 1.0)
	add_child(sign)


## 시간 터널: 빛 고리가 줄지어 다가오고, 시계판이 둥둥 떠서 스쳐 간다. 빛을 받지 않는 재질(밤하늘 같은 바탕)
func _build_tunnel() -> void:
	tunnel = Node3D.new()
	tunnel.name = "Tunnel"
	tunnel.position = TUNNEL_C
	add_child(tunnel)
	var cols := [Color("#7fdbff"), Color("#b39ddb"), Color("#ffd54f"), Color("#80cbc4"), Color("#f48fb1")]
	for k in RINGS:
		var tor := TorusMesh.new()
		tor.inner_radius = 6.2
		tor.outer_radius = 6.6
		tor.rings = 32
		tor.ring_segments = 8
		var mi := MeshInstance3D.new()
		mi.mesh = tor
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = cols[k % cols.size()]
		mi.material_override = m
		mi.rotation.x = PI / 2.0
		mi.position = Vector3(0, 0, -TUNNEL_LEN * float(k) / float(RINGS))
		tunnel.add_child(mi)
		_rings.append(mi)
	var rng := RandomNumberGenerator.new()
	rng.seed = 314
	for k in 12:
		var clock := Node3D.new()
		var a := rng.randf() * TAU
		clock.position = Vector3(cos(a) * rng.randf_range(3.0, 5.0), sin(a) * rng.randf_range(3.0, 5.0), -rng.randf() * TUNNEL_LEN)
		var face := MeshKit.cylinder(0.7, 0.1, Color("#fff4dc"), Vector3.ZERO, -1.0, 20)
		face.rotation.x = PI / 2.0
		clock.add_child(face)
		var rim := MeshKit.torus(0.66, 0.8, TimeMachineKit.BRASS, Vector3.ZERO, 0.4)
		rim.rotation.x = PI / 2.0
		clock.add_child(rim)
		for h in 2:
			var hand := MeshKit.box(Vector3(0.06, 0.45 if h == 0 else 0.6, 0.04), Color("#2b2b3a"), Vector3(0, 0.2 if h == 0 else 0.28, 0.08))
			hand.rotation.z = rng.randf() * TAU
			clock.add_child(hand)
		tunnel.add_child(clock)
		_clocks.append(clock)


func _build_riders() -> void:
	var av := Game.avatar() if Game.has_profile() else {}
	avatar = AvatarBuilder.build(av)
	avatar.name = "Rider"
	add_child(avatar)
	avatar.position = start_pos + Vector3(0.4, -0.24, 5.4)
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
	_update_machine(delta)
	_update_riders(delta)
	_update_camera()
	_update_effects(delta)
	_year.text = year_text_at(warp_ratio_at(t))
	if t >= T_END:
		finish()


## 시간 터널을 지나는 비율(0 출발 ~ 1 도착)
func warp_ratio_at(time: float) -> float:
	return clampf((time - T_GO) / T_WARP, 0.0, 1.0)


## 지금 보일 시간 띠 글. 옛날로 갈 때는 비율이 커질수록 먼 옛날, 돌아올 때는 거꾸로.
func year_text_at(ratio: float) -> String:
	var k := ratio if back_in_time else 1.0 - ratio
	var out := String(YEARS[0][1])
	for y in YEARS:
		if k >= float(y[0]):
			out = String(y[1])
	return out


## 지금 어느 장면인지: "board"(타기) · "charge"(빛 차오름) · "warp"(시간 터널) · "arrive"(도착)
func phase_at(time: float) -> String:
	if time < T_BOARD:
		return "board"
	if time < T_GO:
		return "charge"
	if time < T_OUT:
		return "warp"
	return "arrive"


func _update_machine(_delta: float) -> void:
	match phase_at(t):
		"board", "charge":
			machine.position = start_pos
			if phase_at(t) == "charge":
				var k := clampf((t - T_BOARD) / T_CHARGE, 0.0, 1.0)
				machine.position.y = start_pos.y + k * k * 0.6
		"warp":
			var r := warp_ratio_at(t)
			var wob := 0.0 if Settings.reduce_motion else sin(t * 5.0) * 0.15
			machine.position = TUNNEL_C + Vector3(wob, sin(t * 2.3) * 0.25 * (0.0 if Settings.reduce_motion else 1.0), -r * 6.0)
			machine.rotation.z = 0.0 if Settings.reduce_motion else sin(t * 1.7) * 0.08
		_:
			var k2 := clampf((t - T_OUT) / 0.6, 0.0, 1.0)
			machine.position = end_pos + Vector3(0, (1.0 - k2) * 0.6, 0)
			machine.rotation.z = 0.0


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
		# 타임머신 앞 계단까지 걸어간 뒤 올라가 앉는다
		var foot := start_pos + Vector3(0, -0.24, 2.4)
		var moving := not _walk(avatar, foot, 2.6, delta)
		_pose(avatar, moving, delta)
		if pet:
			var behind := avatar.position - avatar.global_transform.basis.z * 0.9 + Vector3(-0.3, 0, 0)
			pet.position = pet.position.lerp(Vector3(behind.x, avatar.position.y, behind.z), clampf(delta * 4.0, 0.0, 1.0))
			pet.rotation.y = avatar.rotation.y
		if not _climb and (t >= T_BOARD - 1.1 or not moving and t >= 1.8):
			_climb = true
			TimeMachineKit.set_dome(tm["dome"], true)
			avatar.position = start_pos + TimeMachineKit.STEP
			avatar.rotation.y = PI
			if pet:
				pet.position = avatar.position + Vector3(-0.6, 0, 0.2)
		if _climb and t >= T_BOARD - 0.45:
			_board()
		return
	if not _alighted and t >= T_OUT + 0.7:
		_alight()
	if _alighted:
		var stand := end_pos + Vector3(0.4, -0.24, 4.6)
		if t < T_OUT + 1.2:
			return   # 계단 위에 잠깐 선다
		var moving2 := not _walk(avatar, stand, 2.2, delta)
		if not moving2:
			avatar.rotation.y = lerp_angle(avatar.rotation.y, 0.0, clampf(delta * 6.0, 0.0, 1.0))
		_pose(avatar, moving2, delta)
		if pet:
			var side := avatar.position + Vector3(-1.0, 0, -0.3)
			pet.position = pet.position.lerp(Vector3(side.x, avatar.position.y, side.z), clampf(delta * 4.0, 0.0, 1.0))


## 자리에 앉힌다(타임머신과 같이 움직이게 그 아래로 옮긴다). 유리 덮개 너머로 보인다.
func _board() -> void:
	_boarded = true
	TimeMachineKit.set_dome(tm["dome"], false)
	avatar.reparent(machine, false)
	avatar.position = TimeMachineKit.SEAT
	avatar.rotation = Vector3.ZERO
	avatar.scale = Vector3.ONE * 0.62
	_pose(avatar, false, 0.0)
	if pet:
		pet.reparent(machine, false)
		pet.position = TimeMachineKit.SEAT + Vector3(-0.45, 0.0, 0.1)
		pet.rotation = Vector3.ZERO
		pet.scale = Vector3.ONE * 0.55


func _alight() -> void:
	_alighted = true
	TimeMachineKit.set_dome(tm["dome"], true)
	avatar.reparent(self, false)
	avatar.scale = Vector3.ONE
	avatar.position = end_pos + TimeMachineKit.STEP + Vector3(0, -0.24, 0)
	avatar.rotation = Vector3.ZERO
	if pet:
		pet.reparent(self, false)
		pet.scale = Vector3.ONE
		pet.position = avatar.position + Vector3(-0.6, 0, 0.2)


func is_boarded() -> bool:
	return _boarded


func is_alighted() -> bool:
	return _alighted


func _update_camera() -> void:
	match phase_at(t):
		"board":
			camera.position = start_pos + Vector3(-4.0, 3.4, 9.5)
			camera.look_at(global_transform * (start_pos + Vector3(0, 1.4, 1.0)))
			_set_sky(not back_in_time)
		"charge":
			var k := clampf((t - T_BOARD) / T_CHARGE, 0.0, 1.0)
			var a := lerpf(-0.4, 0.5, k)
			camera.position = start_pos + Vector3(sin(a) * 8.0, 2.6 + k, cos(a) * 8.0)
			camera.look_at(global_transform * (machine.position + Vector3(0, 1.4, 0)))
			_set_sky(not back_in_time)
		"warp":
			camera.position = machine.position + Vector3(2.6, 2.0, 6.5)
			camera.look_at(global_transform * (machine.position + Vector3(0, 1.2, -3.0)))
			env.background_color = Color("#140f33")
			env.ambient_light_color = Color("#d8d0ff")
			env.fog_density = 0.0
		_:
			camera.position = end_pos + Vector3(-4.6, 3.6, 10.5)
			camera.look_at(global_transform * (end_pos + Vector3(0, 1.6, 1.0)))
			_set_sky(back_in_time)


## past면 쥐라기 하늘(따뜻한 노을빛 아지랑이), 아니면 오늘 하늘
func _set_sky(past: bool) -> void:
	var c := _sky_past if past else _sky_now
	env.background_color = c
	env.ambient_light_color = Color("#fff1dc") if past else Color("#ffffff")
	env.fog_light_color = c
	env.fog_density = 0.006 if past else 0.0


func shot_name() -> String:
	return phase_at(t)


func _update_effects(delta: float) -> void:
	var ph := phase_at(t)
	var speed := 0.6
	if ph == "charge":
		speed = lerpf(0.6, 9.0, clampf((t - T_BOARD) / T_CHARGE, 0.0, 1.0))
	elif ph == "warp":
		speed = 9.0
	elif ph == "arrive":
		speed = lerpf(9.0, 0.6, clampf((t - T_OUT) / 1.2, 0.0, 1.0))
	if not Settings.reduce_motion:
		TimeMachineKit.spin(tm, delta, speed)
	if _sparks:
		_sparks.emitting = ph == "charge" or (ph == "arrive" and t < T_OUT + 0.8)
	# 번쩍임: 터널에 들어갈 때와 나올 때
	var f := 0.0
	if not Settings.reduce_motion:
		for edge in [T_GO, T_OUT]:
			var d := absf(t - float(edge))
			if d < FLASH:
				f = maxf(f, 1.0 - d / FLASH)
	_flash.color.a = f * 0.9
	# 터널의 빛 고리와 시계가 다가온다(빙 돌아 다시 앞으로)
	if ph == "warp" and not Settings.reduce_motion:
		for r in _rings:
			var mi := r as MeshInstance3D
			mi.position.z += delta * 34.0
			if mi.position.z > 8.0:
				mi.position.z -= TUNNEL_LEN
		for c in _clocks:
			var cl := c as Node3D
			cl.position.z += delta * 22.0
			cl.rotation.z += delta * 1.5
			if cl.position.z > 8.0:
				cl.position.z -= TUNNEL_LEN
	if not _sfx[0] and _climb:
		_sfx[0] = true
		Audio.play_sfx("click")
	if not _sfx[1] and t >= T_BOARD + 0.1:
		_sfx[1] = true
		Audio.play_sfx("pop", 0.6)
	if not _sfx[2] and t >= T_GO:
		_sfx[2] = true
		Audio.play_sfx("levelup")
	if not _sfx[3] and t >= T_OUT:
		_sfx[3] = true
		Audio.play_sfx("arrive")


# ================================================================ 끝

## 장면을 끝내고 도착 마을의 정류장 앞으로 간다(건너뛰기도 같다). 전환 중이면 다음 프레임에 다시 한다.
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
	EventBus.region_travel_requested.emit(to_region, TownTravel.arrive_gate(String(route["from"]), String(route["to"])))
