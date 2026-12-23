class_name SubmarineRideRegion
extends RegionBase
## O1 잠수함 타기 장면(PLAN_O §3). 바닷속 마을(towns.json travel "submarine")을 오갈 때 기차·열기구 대신 이 장면을 지난다.
## - 내려가기: 마인드 타운 항구 물 위에 뜬 노란 잠수함까지 아이가 잔교를 걸어가 덮개로 들어가고(약 3.4초),
##   잠수함이 물속으로 들어가 햇살 기둥·물고기 떼·해초 사이를 지나 점점 어두운 깊은 곳으로 내려가(약 9초)
##   바닷속 마을 정류장에 내려앉은 뒤 덮개로 나와 걸어 나온다(약 2.6초).
## - 올라가기: 바닷속 마을 정류장에서 타고 물 위 항구로 올라온다.
## - "건너뛰기" 버튼이 늘 있고, "움직임 줄이기"면 TravelPanel이 이 장면 없이 바로 보낸다(물고기·거품도 멈춘다).
## 플레이어 조작은 없고 마을 HUD·작은 지도는 숨는다(main.gd). 외부 파일 없이 코드로 만든다.

const ID := "submarine_ride"
const ORIGIN := Vector3(-2000, 0, -5000)
## 바닷속 마을 바닥 높이(장면 안 좌표)
const DEPTH := -34.0
## 항구 아래 얕은 바닥 높이
const SHELF_Y := -6.0
const DRIFT := 26.0
const FLOAT_Y := -0.55
const T_BOARD := 3.4
const T_DIVE := 9.0
const T_STOP := T_BOARD + T_DIVE
const T_END := T_STOP + 2.6
const SURFACE_SKY := Color("#9fd1f2")
const SEA_TOP := Color("#2f9fc4")
const SEA_DEEP := Color("#0c3a55")

var route := {}
var from_theme := "meadow"
var to_theme := "sea"
var to_region := "town"
var down := true
var camera: Camera3D
var env: Environment
var sub: Node3D
var hatch: Node3D
var prop: Node3D
var lamp: Node3D
var lamp_light: OmniLight3D
var bubbles: CPUParticles3D
var avatar: Node3D
var pet: Node3D
var fish_groups: Array = []
var t := 0.0
var finished := false
var _finish_wanted := false
var _ui: CanvasLayer
var _caption: Label
var _skip: Button
var _walk_phase := 0.0
var _boarded := false
var _alighted := false
var _climb := false
var _sfx := [false, false, false]
var start_pos := Vector3.ZERO
var end_pos := Vector3.ZERO


func _init() -> void:
	region_id = ID
	name = "Region_submarine_ride"


func _ready() -> void:
	position = ORIGIN
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-60, -30, 0)
	sun.light_energy = 0.8
	sun.light_color = Color("#eafcff")
	sun.shadow_enabled = false
	add_child(sun)
	camera = Camera3D.new()
	camera.fov = 50.0
	camera.far = 400.0
	env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = SURFACE_SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#ffffff")
	env.ambient_light_energy = 0.55
	env.fog_enabled = true
	env.fog_light_color = SEA_TOP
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
		from_theme = String(Content.town(route["from"]).get("theme", "meadow"))
		to_theme = String(Content.town(route["to"]).get("theme", "meadow"))
		to_region = TownTravel.region_of(route["to"])
	down = TownTravel.travel_of(String(route["to"])) == "submarine"
	start_pos = Vector3(0, FLOAT_Y if down else DEPTH + 0.3, 0)
	end_pos = Vector3(DRIFT, DEPTH + 0.3 if down else FLOAT_Y, 0)
	_build_world()
	_caption.text = "%s에서 %s 가는 잠수함" % [Content.town(route["from"]).get("name", ""), Josa.ro(String(Content.town(route["to"]).get("name", "")))]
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

## 물 위 항구 자리(마인드 타운 쪽)와 바닷속 정류장 자리
func harbor_pos() -> Vector3:
	return start_pos if down else end_pos


func seabed_pos() -> Vector3:
	return end_pos if down else start_pos


func _build_world() -> void:
	var hp := Vector3(harbor_pos().x, 0, 0)
	var bp := Vector3(seabed_pos().x, DEPTH, 0)
	var n := Node3D.new()
	# 뭍(마인드 타운 바닷가): 항구 뒤(+z)와 왼쪽(-x)에 풀밭 땅, 위에 집·나무
	# 풀밭은 위 한 겹만, 물에 잠긴 옆면은 바위색(물속에서 초록 벽처럼 보이지 않게)
	n.add_child(MeshKit.box(Vector3(90, 0.6, 50), Color("#7cb75a"), hp + Vector3(-20, 0.0, 30.5)))
	n.add_child(MeshKit.box(Vector3(90, 7.4, 50), Color("#5f7d86"), hp + Vector3(-20, -4.0, 30.5)))
	n.add_child(MeshKit.box(Vector3(90, 0.2, 2.0), Color("#e9d9a6"), hp + Vector3(-20, 0.2, 5.6)))
	n.add_child(MeshKit.box(Vector3(50, 0.6, 40), Color("#7cb75a"), hp + Vector3(-31, 0.0, -10)))
	n.add_child(MeshKit.box(Vector3(50, 7.4, 40), Color("#5f7d86"), hp + Vector3(-31, -4.0, -10)))
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261225
	for k in 18:
		var p := hp + Vector3(rng.randf_range(-48, 18), 0.3, rng.randf_range(9, 40))
		n.add_child(MeshKit.tree(p, rng.randf_range(0.9, 1.5), Color("#4caf50").lerp(Color("#2e7d32"), rng.randf())))
	for k in 6:
		var p2 := hp + Vector3(-14.0 + 5.0 * float(k), 0.3, 14.0 + 2.5 * float(k % 2))
		n.add_child(MeshKit.box(Vector3(3.0, 2.2, 3.0), Color("#ffe0b2"), p2 + Vector3(0, 1.1, 0)))
		n.add_child(MeshKit.prism(Vector3(3.4, 1.4, 3.2), [Color("#e57373"), Color("#5c6bc0"), Color("#26a69a")][k % 3], p2 + Vector3(0, 2.9, 0)))
	# 잔교(뭍 → 잠수함 옆)와 작은 등대
	for k in 7:
		n.add_child(MeshKit.box(Vector3(1.7, 0.14, 0.55), Color("#a1785a").lerp(Color("#8d6e4f"), float(k % 2)), hp + Vector3(-0.3, 0.32, 5.0 - 0.6 * float(k))))
	for z in [5.0, 1.6]:
		for x in [-1.1, 0.5]:
			n.add_child(MeshKit.box(Vector3(0.18, 6.6, 0.18), Color("#6d4c41"), hp + Vector3(x, -3.0, z)))
	var lh := hp + Vector3(-9.0, 0.3, -2.5)
	for k in 4:
		n.add_child(MeshKit.cylinder(0.6 - 0.06 * float(k), 0.7, Color("#e53935") if k % 2 == 0 else Color("#fafafa"), lh + Vector3(0, 0.35 + 0.7 * float(k), 0), 0.54 - 0.06 * float(k), 14))
	n.add_child(MeshKit.cylinder(0.45, 0.55, Color("#fff8d0"), lh + Vector3(0, 3.1, 0), -1.0, 12, 1.2))
	n.add_child(MeshKit.cone(0.55, 0.55, Color("#c62828"), lh + Vector3(0, 3.65, 0), 12))
	# 항구 아래 얕은 바닥(모래) → 바위 낭떠러지 → 깊은 바닥
	n.add_child(MeshKit.box(Vector3(40, 0.6, 80), Color("#cbb88f"), hp + Vector3(-16, SHELF_Y - 0.3, 0)))
	n.add_child(MeshKit.box(Vector3(40, SHELF_Y - DEPTH, 80), Color("#4f6b74"), hp + Vector3(-16, (SHELF_Y + DEPTH) * 0.5 - 0.3, 0)))
	for k in 22:
		var rz := rng.randf_range(-30.0, -6.5)
		var rp := hp + Vector3(rng.randf_range(4.5, 7.5), SHELF_Y - rng.randf_range(2.0, 24.0), rz)
		var rock := MeshKit.sphere(rng.randf_range(2.0, 3.6), Color("#5f7d86").lerp(Color("#4a636b"), rng.randf()), rp, 0.0, 10)
		rock.scale = Vector3(1.0, 1.6, 1.3)
		n.add_child(rock)
	n.add_child(MeshKit.box(Vector3(260, 1.0, 160), Color("#b9a57c"), Vector3(DRIFT * 0.5 + 40, DEPTH - 0.5, 0)))
	# 깊은 바닥: 바위·해초·산호 무리
	for k in 60:
		var a := rng.randf() * TAU
		var r := rng.randf_range(6.0, 60.0)
		var p3 := bp + Vector3(cos(a) * r, 0, sin(a) * r * 0.8)
		if p3.x < hp.x + 12.0 or p3.distance_to(bp) < 6.0:
			continue
		match k % 3:
			0:
				var rk := MeshKit.sphere(rng.randf_range(0.8, 2.0), Color("#647f88"), p3, 0.0, 10)
				rk.scale = Vector3(1.4, 0.7, 1.1)
				n.add_child(rk)
			1:
				for j in 3:
					var h := rng.randf_range(3.0, 6.0)
					var kelp := MeshKit.box(Vector3(0.25, h, 0.16), Color("#3f8f5a").lerp(Color("#5bb46c"), rng.randf()), p3 + Vector3(0.5 * float(j - 1), h * 0.5, 0.3 * float(j % 2)))
					kelp.rotation.z = rng.randf_range(-0.12, 0.12)
					n.add_child(kelp)
			_:
				var cc: Color = [Color("#ef7a6d"), Color("#f2a65a"), Color("#c47ad1"), Color("#4fc3c3")][k % 4]
				n.add_child(MeshKit.cylinder(0.2, 1.2, cc, p3 + Vector3(0, 0.6, 0), 0.14, 8))
				for q in [Vector3(0.45, 1.2, 0), Vector3(-0.4, 1.4, 0.15), Vector3(0.05, 1.7, -0.2)]:
					n.add_child(MeshKit.sphere(0.32, cc, p3 + q, 0.0, 8))
	# 바닷속 마을이 멀리 보인다(둥근 지붕 집들, 둥근 모양 그대로 굽는다)
	var domes := Node3D.new()
	for k in 7:
		var dp := bp + Vector3(8.0 + 4.5 * float(k), 0, -12.0 - 4.0 * float(k % 3))
		var dome := MeshKit.sphere(2.2, [Color("#4fc3c3"), Color("#ff8a65"), Color("#9575cd"), Color("#ffd54f")][k % 4], dp + Vector3(0, 0.2, 0), 0.0, 16)
		dome.scale = Vector3(1.0, 0.85, 1.0)
		domes.add_child(dome)
		var win := MeshKit.sphere(0.4, Color("#fff4c2"), dp + Vector3(0, 1.0, 1.75), 1.2, 10)
		win.scale = Vector3(1.0, 1.0, 0.3)
		domes.add_child(win)
	var round_domes := MeshKit.bake(domes)
	round_domes.name = "Domes"
	add_child(round_domes)
	# 바닷속 정류장 판(산호 돌 판 + 조개 아치)
	n.add_child(MeshKit.cylinder(4.2, 0.24, Color("#6f8790"), bp + Vector3(0, 0.12, 0), -1.0, 28))
	n.add_child(MeshKit.cylinder(3.4, 0.06, Color("#9fb6bd"), bp + Vector3(0, 0.27, 0), -1.0, 28))
	for k in 9:
		var am := PI * (float(k) + 0.5) / 9.0
		var seg := MeshKit.box(Vector3(0.3, 0.75, 0.4), Color("#f3c9b5") if k % 2 == 0 else Color("#e9a98f"), bp + Vector3(cos(am) * 3.0, sin(am) * 3.0 + 0.3, -2.8))
		seg.rotation.z = am
		n.add_child(seg)
	add_child(BlockKit.bake_blocks(n))
	_build_water(hp)
	_build_light_rays(hp, bp)
	_build_fish(hp, bp)
	var harbor_sign := MeshKit.name_tag("%s 잠수함 항구" % String(Content.town(route["from"] if down else route["to"]).get("name", "")), 30, Color.WHITE, Color("#1f5f7a"))
	harbor_sign.position = hp + Vector3(-5.2, 3.4, -1.0)
	add_child(harbor_sign)
	var sea_sign := MeshKit.name_tag("%s 잠수함 정류장" % String(Content.town(route["to"] if down else route["from"]).get("name", "")), 30, Color.WHITE, Color("#1f5f7a"))
	sea_sign.position = bp + Vector3(4.2, 6.2, -4.0)
	add_child(sea_sign)
	var b := SubmarineKit.build()
	sub = b["root"]
	hatch = b["hatch"]
	prop = b["prop"]
	lamp = b["lamp"]
	add_child(sub)
	sub.position = start_pos
	lamp_light = OmniLight3D.new()
	lamp_light.light_color = Color("#fff1c0")
	lamp_light.omni_range = 9.0
	lamp_light.light_energy = 0.0
	lamp_light.position = Vector3(3.2, SubmarineKit.CY - 0.4, 0)
	sub.add_child(lamp_light)
	if not Settings.reduce_motion:
		bubbles = CPUParticles3D.new()
		bubbles.name = "Bubbles"
		bubbles.amount = 26
		bubbles.lifetime = 2.4
		bubbles.emitting = false
		bubbles.local_coords = false
		bubbles.position = Vector3(-3.3, SubmarineKit.CY, 0)
		bubbles.direction = Vector3(0, 1, 0)
		bubbles.spread = 25.0
		bubbles.gravity = Vector3(0, 1.2, 0)
		bubbles.initial_velocity_min = 0.4
		bubbles.initial_velocity_max = 1.1
		bubbles.scale_amount_min = 0.5
		bubbles.scale_amount_max = 1.3
		var sm := SphereMesh.new()
		sm.radius = 0.09
		sm.height = 0.18
		sm.radial_segments = 8
		sm.rings = 4
		var bm := StandardMaterial3D.new()
		bm.albedo_color = Color(0.86, 0.97, 1.0, 0.7)
		bm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		bm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		sm.material = bm
		bubbles.mesh = sm
		sub.add_child(bubbles)
	_build_riders()


## 물 위 수면(위에서도 아래에서도 보이게 양면). 물속에서 올려다보면 밝은 천장처럼 보인다.
func _build_water(hp: Vector3) -> void:
	var water := MeshInstance3D.new()
	water.name = "WaterSurface"
	var pm := PlaneMesh.new()
	pm.size = Vector2(320, 320)
	water.mesh = pm
	var wm := StandardMaterial3D.new()
	wm.albedo_color = Color(0.25, 0.62, 0.82, 0.78)
	wm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	wm.cull_mode = BaseMaterial3D.CULL_DISABLED
	wm.roughness = 0.2
	water.material_override = wm
	water.position = Vector3(hp.x + 60.0, 0.0, -40.0)
	add_child(water)


## 물속 햇살 기둥: 비스듬한 옅은 빛 띠(빛을 받지 않는 투명 재질)
func _build_light_rays(hp: Vector3, bp: Vector3) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 99
	var xs: Array = []
	var cs: Array = []
	for k in 16:
		var x := lerpf(hp.x + 2.0, bp.x + 10.0, float(k) / 15.0) + rng.randf_range(-2.0, 2.0)
		var z := rng.randf_range(-14.0, 4.0)
		var h := rng.randf_range(16.0, 26.0)
		var w := rng.randf_range(0.8, 1.8)
		var bs := Basis(Vector3(0, 0, 1), 0.28) * Basis.from_scale(Vector3(w, h, 0.05))
		xs.append(Transform3D(bs, Vector3(x, -h * 0.5, z)))
		cs.append(Color(0.85, 0.97, 1.0, rng.randf_range(0.08, 0.16)))
	var bm := BoxMesh.new()
	bm.size = Vector3.ONE
	var mm := MeshKit.multimesh(bm, xs, cs, true, true)
	mm.name = "LightRays"
	add_child(mm)


## 물고기 떼(무리마다 한 덩어리로 굽고 무리째 돈다)
func _build_fish(hp: Vector3, bp: Vector3) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var spots := [Vector3(lerpf(hp.x, bp.x, 0.3), -9.0, -9.0), Vector3(lerpf(hp.x, bp.x, 0.55), -18.0, -11.0),
		Vector3(lerpf(hp.x, bp.x, 0.8), -26.0, -10.0), Vector3(bp.x + 8.0, DEPTH + 6.0, -10.0)]
	var cols := [Color("#ffb74d"), Color("#4dd0e1"), Color("#f06292"), Color("#fff176")]
	for g in spots.size():
		var holder := Node3D.new()
		holder.name = "FishSchool_%d" % g
		holder.position = spots[g]
		var n := Node3D.new()
		for k in 10:
			var a := TAU * float(k) / 10.0 + rng.randf_range(-0.2, 0.2)
			var r := rng.randf_range(2.6, 4.2)
			var p := Vector3(cos(a) * r, rng.randf_range(-0.8, 0.8), sin(a) * r)
			var body := MeshKit.box(Vector3(0.3, 0.46, 0.85), cols[g], p)
			body.rotation.y = a
			n.add_child(body)
			var tail := MeshKit.box(Vector3(0.08, 0.4, 0.26), cols[g].darkened(0.2), p - Vector3(sin(a), 0, cos(a)) * 0.55)
			tail.rotation.y = a
			n.add_child(tail)
		holder.add_child(BlockKit.bake_blocks(n))
		add_child(holder)
		fish_groups.append(holder)
	# 지나가는 바다거북 한 마리
	var turtle := SnowResident.turtle_model()
	turtle.name = "SwimTurtle"
	turtle.position = Vector3(lerpf(hp.x, bp.x, 0.6), -20.0, -9.0)
	turtle.rotation.y = PI / 2.0
	turtle.scale = Vector3.ONE * 1.4
	add_child(turtle)
	fish_groups.append(turtle)


func _build_riders() -> void:
	var av := Game.avatar() if Game.has_profile() else {}
	avatar = AvatarBuilder.build(av)
	avatar.name = "Rider"
	add_child(avatar)
	if down:
		avatar.position = start_pos + Vector3(-0.3, 0.39 - FLOAT_Y, 5.2)
	else:
		avatar.position = start_pos + Vector3(0.2, 0.0, 3.6)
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
	sub.position = sub_pos_at(t)
	_update_riders(delta)
	_update_camera()
	_update_effects(delta)
	if t >= T_END:
		finish()


## 시각 time의 잠수함 자리. 내려갈 때는 먼저 앞으로 나아가며 잠기고, 비탈을 넘으면 깊이 내려간다.
func sub_pos_at(time: float) -> Vector3:
	var s := clampf((time - T_BOARD) / T_DIVE, 0.0, 1.0)
	var fwd := s * s * (3.0 - 2.0 * s)
	var dv := s if down else 1.0 - s
	var depth_k := clampf((dv - 0.1) / 0.9, 0.0, 1.0)
	depth_k = depth_k * depth_k * (3.0 - 2.0 * depth_k)
	var y := lerpf(FLOAT_Y, DEPTH + 0.3, depth_k)
	var bob := 0.0 if Settings.reduce_motion else sin(time * 1.4) * 0.12 * sin(s * PI)
	if s <= 0.0:
		return start_pos
	if s >= 1.0:
		return end_pos
	return Vector3(lerpf(start_pos.x, end_pos.x, fwd), y + bob, 0)


## 지금 물 깊이 비율(0 물 위 ~ 1 바닥)
func depth_ratio_at(y: float) -> float:
	return clampf(-y / -DEPTH, 0.0, 1.0)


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
		# 잠수함 옆(덮개 아래)까지 걸어간 뒤 덮개 위로 올라 들어간다
		var beside := Vector3(start_pos.x - 0.3, avatar.position.y, start_pos.z + 1.7)
		var moving := not _walk(avatar, beside, 2.6, delta)
		_pose(avatar, moving, delta)
		if pet:
			var behind := avatar.position - avatar.global_transform.basis.z * 0.9 + Vector3(-0.3, 0, 0)
			pet.position = pet.position.lerp(Vector3(behind.x, avatar.position.y, behind.z), clampf(delta * 4.0, 0.0, 1.0))
			pet.rotation.y = avatar.rotation.y
		if not _climb and (t >= T_BOARD - 1.2 or not moving and t >= 1.8):
			_climb = true
			SubmarineKit.set_hatch(hatch, true)
			avatar.position = sub.position + SubmarineKit.HATCH + Vector3(0, -0.15, 0)
			avatar.rotation.y = 0.0
			if pet:
				pet.position = avatar.position + Vector3(-0.6, 0, 0.3)
		if _climb and t >= T_BOARD - 0.5:
			_board()
		return
	if not _alighted and t >= T_STOP + 0.3:
		_alight()
	if _alighted:
		var stand := end_pos + Vector3(-0.3, (0.39 - FLOAT_Y) if not down else 0.0, 3.6 if down else 5.0)
		if t < T_STOP + 0.9:
			return   # 덮개 위에 잠깐 선다
		if avatar.position.y > stand.y + 0.01:
			avatar.position = Vector3(end_pos.x - 0.3, stand.y, end_pos.z + 1.7)
			if pet:
				pet.position = avatar.position + Vector3(-0.8, 0, -0.2)
		var moving2 := not _walk(avatar, stand, 2.2, delta)
		if not moving2:
			avatar.rotation.y = lerp_angle(avatar.rotation.y, 0.0, clampf(delta * 6.0, 0.0, 1.0))
		_pose(avatar, moving2, delta)
		if pet:
			var side := avatar.position + Vector3(-1.0, 0, -0.3)
			pet.position = pet.position.lerp(Vector3(side.x, avatar.position.y, side.z), clampf(delta * 4.0, 0.0, 1.0))


## 조종석에 앉힌다(잠수함과 같이 움직이게 잠수함 노드 아래로 옮긴다). 유리창 너머로 보인다.
func _board() -> void:
	_boarded = true
	SubmarineKit.set_hatch(hatch, false)
	avatar.reparent(sub, false)
	avatar.position = SubmarineKit.SEAT
	avatar.rotation = Vector3(0, PI / 2.0, 0)
	avatar.scale = Vector3.ONE * 0.6
	_pose(avatar, false, 0.0)
	if pet:
		pet.reparent(sub, false)
		pet.position = SubmarineKit.SEAT + Vector3(-0.2, 0, -0.55)
		pet.rotation = Vector3(0, PI / 2.0, 0)
		pet.scale = Vector3.ONE * 0.6


func _alight() -> void:
	_alighted = true
	SubmarineKit.set_hatch(hatch, true)
	avatar.reparent(self, false)
	avatar.scale = Vector3.ONE
	avatar.position = end_pos + SubmarineKit.HATCH + Vector3(0, -0.15, 0)
	avatar.rotation = Vector3.ZERO
	if pet:
		pet.reparent(self, false)
		pet.scale = Vector3.ONE
		pet.position = avatar.position + Vector3(-0.6, 0, 0.3)


func is_boarded() -> bool:
	return _boarded


func is_alighted() -> bool:
	return _alighted


func _update_camera() -> void:
	var sp := sub.position
	if t < T_BOARD:
		camera.position = start_pos + Vector3(-4.5, 3.6, 11.0)
		camera.look_at(global_transform * (start_pos + Vector3(-0.2, 1.8, 1.2)))
	elif t < T_BOARD + T_DIVE * 0.3:
		# 물에 잠기는 잠수함을 바다 쪽(-z)에서 본다(뒤쪽 잔교 기둥이 가리지 않게)
		camera.position = sp + Vector3(-5.0, 1.8, -11.0)
		camera.look_at(global_transform * (sp + Vector3(1.0, 1.0, 0)))
	elif t < T_STOP - 1.2:
		# 깊이 내려가며 옆에서 따라간다(조종석의 아이가 보인다)
		camera.position = sp + Vector3(-3.0, 2.6, 9.5)
		camera.look_at(global_transform * (sp + Vector3(1.5, 1.2, 0)))
	else:
		camera.position = end_pos + Vector3(-5.0, 4.0, 11.5)
		camera.look_at(global_transform * (end_pos + Vector3(0, 1.8, 1.0)))
	_update_env(camera.position.y)


## 카메라 깊이에 맞춰 물빛을 바꾼다. 물 위는 하늘색, 물속은 내려갈수록 짙은 바다색과 옅은 물안개.
func _update_env(cam_y: float) -> void:
	if env == null:
		return
	if cam_y > 0.0:
		env.background_color = SURFACE_SKY
		env.ambient_light_color = Color("#ffffff")
		env.ambient_light_energy = 0.55
		env.fog_density = 0.0
		return
	var k := depth_ratio_at(cam_y)
	var c := SEA_TOP.lerp(SEA_DEEP, k)
	env.background_color = c
	env.ambient_light_color = Color("#bfeaf5").lerp(Color("#7fb8d6"), k)
	env.ambient_light_energy = lerpf(0.6, 0.45, k)
	env.fog_light_color = c
	env.fog_density = lerpf(0.006, 0.016, k)


func shot_name() -> String:
	if t < T_BOARD:
		return "board"
	if t < T_BOARD + T_DIVE * 0.3:
		return "dive" if down else "rise"
	if t < T_STOP - 1.2:
		return "deep"
	return "arrive"


func _update_effects(delta: float) -> void:
	var moving := t > T_BOARD and t < T_STOP
	if bubbles:
		bubbles.emitting = moving and sub.position.y < -0.8
	if prop and moving and not Settings.reduce_motion:
		prop.rotation.x += delta * 9.0
	var deep := depth_ratio_at(sub.position.y)
	if lamp_light:
		lamp_light.light_energy = clampf((deep - 0.3) * 2.5, 0.0, 1.4)
	if lamp:
		lamp.visible = deep > 0.3
	if not Settings.reduce_motion:
		for i in fish_groups.size():
			var g: Node3D = fish_groups[i]
			if g.name == "SwimTurtle":
				g.position.x += delta * 0.8
			else:
				g.rotation.y += delta * (0.35 + 0.1 * float(i))
	if not _sfx[0] and _climb:
		_sfx[0] = true
		Audio.play_sfx("click")
	if not _sfx[1] and t >= T_BOARD + 0.2:
		_sfx[1] = true
		Audio.play_sfx("pop", 0.6)
	if not _sfx[2] and t >= T_STOP - 0.3:
		_sfx[2] = true
		Audio.play_sfx("arrive")


# ================================================================ 끝

## 장면을 끝내고 도착 마을의 정류장(항구) 앞으로 간다(건너뛰기도 같다). 전환 중이면 다음 프레임에 다시 한다.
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
