class_name SeaTownRegion
extends RegionBase
## O: 다섯 번째 마을 "바닷속 마을"(docs/expansion/PLAN_O.md, ADR-026 보탬).
## - 바다 깊은 곳 모래 바닥에 있는 마을. 기차·열기구가 아니라 마인드 타운 항구에서 잠수함으로 오간다
##   (towns.json travel "submarine", port "town", SubmarineRideRegion).
## - 다른 마을처럼 상주하지 않는다. 잠수함에서 내릴 때 짓고, 떠날 때 없앤다(RegionHost).
## - 북쪽(-z) 끝에 잠수함 정류장(SubmarineDock "sea"). 광장 한가운데 진주 산호(PearlCoral)가 불빛 등급에 따라 다시 켜진다.
## - 마을 곳곳 꾸미기 자리 여덟 곳(CloudDecorSpot, 바닷속 소품)에 소품을 놓아 마을을 꾸민다(O3).
## - 물속 빛: 이 마을 카메라에만 바다색 환경(Environment)을 씌운다. 마인드 타운 하늘은 건드리지 않는다.
## 지역 안 좌표: 광장 가운데가 (0, 0), 정류장이 -z 쪽.

const ID := "sea_town"
const ORIGIN := Vector3(0, 0, -6000)
const RADIUS := 32.0
const WALK_RADIUS := 27.5
const PLAZA_R := 6.0
const STATION_POS := Vector3(0, 0, -22.0)
## 잠수함에서 내려 서는 자리(정류장 앞, 광장 쪽)
const SPAWN := Vector3(0.6, 0, -15.6)
## 배움터 네 곳 자리(facilities.json pos와 같음)
const SPOTS := {"sea_science": Vector3(14.0, 0, 2.5), "sea_math": Vector3(4.5, 0, 14.5),
	"sea_port": Vector3(-10.5, 0, 11.0), "sea_story": Vector3(-15.0, 0, -4.0)}
## O3 꾸미기 자리 여덟 곳(구름 마을과 같은 자리: 배움터·선생님·축제 자리·정류장 길과 떨어져 있다)
const DECOR_SLOTS := [Vector3(3.4, 0, 8.3), Vector3(-6.4, 0, 6.4), Vector3(-8.3, 0, -3.4), Vector3(8.3, 0, -3.4),
	Vector3(-2.6, 0, 12.7), Vector3(-7.2, 0, -10.8), Vector3(7.3, 0, -10.8), Vector3(10.8, 0, -7.2)]
const KKU_POS := Vector3(3.6, 0, 4.4)
const WATER := Color("#1d6f8c")

var player: PlayerController
var rig: CameraRig
var station: SubmarineDock
var coral: PearlCoral
var residents := {}
var sites := {}
var decor_spots: Array = []
var festival: Node3D
var fish: Array = []
var env: Environment
var _grade := -1
var _sun: DirectionalLight3D


func _init() -> void:
	region_id = ID
	name = "Region_sea_town"


func _ready() -> void:
	position = ORIGIN
	_build_ground()
	_build_plaza()
	_build_scenery()
	_build_sites()
	_build_decor()
	_build_people()
	_build_life()
	add_child(SeaCaustics.build(RADIUS * 2.4, RADIUS + 4.0))   # 3.11.1: 바닥에 일렁이는 물결 빛
	if not Settings.reduce_motion:
		add_child(SeaCaustics.sea_snow(RADIUS))
	station = SubmarineDock.new()
	station.setup(ID, "sea")
	station.position = STATION_POS
	add_child(station)
	_sun = DirectionalLight3D.new()
	_sun.rotation_degrees = Vector3(-62, -30, 0)
	_sun.light_energy = 0.9
	_sun.light_color = Color("#fff4dc")
	_sun.shadow_enabled = false
	add_child(_sun)
	player = PlayerController.new()
	player.bounds_center = ORIGIN
	player.bounds_radius = WALK_RADIUS
	add_child(player)
	player.position = SPAWN
	rig = CameraRig.new()
	rig.target = player
	add_child(rig)
	player.rig = rig
	env = build_env()
	if rig.camera:
		rig.camera.environment = env
	_build_tint()


## 물속 빛깔: 3D 화면 위(글자·창 아래)에 옅은 바다색과 가장자리 짙은 물빛을 씌운다. 마을 HUD는 물들지 않는다.
func _build_tint() -> void:
	var layer := CanvasLayer.new()
	layer.name = "SeaTint"
	layer.layer = -1
	add_child(layer)
	var wash := ColorRect.new()
	wash.name = "Wash"
	wash.color = Color(0.1, 0.55, 0.72, 0.13)
	wash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(wash)
	var g := Gradient.new()
	g.set_color(0, Color(0.05, 0.35, 0.5, 0.0))
	g.set_color(1, Color(0.04, 0.3, 0.45, 0.5))
	g.add_point(0.55, Color(0.05, 0.35, 0.5, 0.0))
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1.05, 1.05)
	gt.width = 256
	gt.height = 256
	var vig := TextureRect.new()
	vig.name = "Vignette"
	vig.texture = gt
	vig.stretch_mode = TextureRect.STRETCH_SCALE
	vig.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	vig.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vig.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(vig)


## 물속 환경: 짙은 바다색 바탕, 물빛 주변광, 하늘 반사 없음(밝은 모래가 하얗게 넘치지 않게 선형 톤).
static func build_env() -> Environment:
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = WATER
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("#bfe6ef")
	e.ambient_light_energy = 0.42
	e.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	e.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	e.tonemap_exposure = 0.95
	return e


func spawn_point(_gate: String = "") -> Vector3:
	return ORIGIN + SPAWN


func get_player() -> PlayerController:
	return player


func get_rig() -> CameraRig:
	return rig


func on_enter(gate: String = "") -> void:
	super.on_enter(gate)
	station.refresh()
	refresh_progress(false)
	for sp in decor_spots:
		(sp as CloudDecorSpot).refresh()
	Audio.step_sound = "sea_step"
	var tint := get_node_or_null("SeaTint") as CanvasLayer
	if tint:
		tint.visible = true
	if rig and rig.camera and rig.camera.environment != env:
		rig.camera.environment = env
	if player:
		player.rotation.y = 0.0   # 광장 쪽(+z)을 본다


func on_exit() -> void:
	super.on_exit()
	Audio.step_sound = "step"
	var tint := get_node_or_null("SeaTint") as CanvasLayer
	if tint:
		tint.visible = false


func _process(delta: float) -> void:
	if Settings.reduce_motion:
		return
	for i in fish.size():
		(fish[i] as Node3D).rotation.y += delta * (0.12 + 0.05 * float(i % 3)) * (1.0 if i % 2 == 0 else -1.0)


# ================================================================ 땅

static func ground_kind(p: Vector2) -> String:
	var r := p.length()
	if r > RADIUS + 0.5:
		return ""
	if r <= PLAZA_R:
		return "plaza"
	if r <= PLAZA_R + 0.8:
		return "rim"
	if absf(p.x) <= 1.6 and p.y < 0.0 and p.y > STATION_POS.z + 4.0:
		return "path"
	return "sand"


static func ground_color(kind: String) -> Color:
	match kind:
		"plaza":
			return Color("#d9c2c4")
		"rim":
			return Color("#4f93a3")
		"path":
			return Color("#ece2c6")
	return Color("#dcd3b6")   # 3.11.1: 물빛에 누렇게 보이지 않게 옅고 차가운 모래


## 모래 바닥 색: 넓게 번지는 밝은 모래·물빛·자갈 얼룩(타일마다 조금씩 다르게)
static func sand_tint(p: Vector2) -> Color:
	var base := ground_color("sand")
	var u := sin(p.x * 0.21 + 0.4) + cos(p.y * 0.19 - p.x * 0.05)
	var v := sin(p.y * 0.15 + 1.3) + cos(p.x * 0.11 + p.y * 0.09)
	var c := base
	if u > 0.6:
		c = base.lerp(Color("#efe6cc"), clampf((u - 0.6) * 0.9, 0.0, 1.0))
	elif v > 0.4:
		c = base.lerp(Color("#9fcfcf"), clampf((v - 0.4) * 0.8, 0.0, 0.85))   # 물빛 얼룩(더 넓게)
	elif u < -0.9:
		c = base.lerp(Color("#b9b6a0"), clampf((-u - 0.9) * 0.9, 0.0, 1.0))
	return c


func _build_ground() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 20270201
	var xs: Array = []
	var cs: Array = []
	var cells := int(RADIUS / 2.0) + 1
	for gz in range(-cells, cells):
		for gx in range(-cells, cells):
			var c := Vector2(gx * 2.0 + 1.0, gz * 2.0 + 1.0)
			var kind := ground_kind(c)
			if kind == "":
				continue
			var j := rng.randf_range(-0.03, 0.02)
			var col := ground_color(kind)
			if kind == "sand":
				col = sand_tint(c)
			xs.append(Transform3D(Basis.IDENTITY, Vector3(c.x, 0, c.y)))
			cs.append(col.lightened(j) if j > 0.0 else col.darkened(-j))
	var tiles := MeshKit.multimesh(BlockKit.tile_mesh(2.0, 0.5, 0.012), xs, cs)
	tiles.material_override = BlockKit.plastic_glow_vc()
	tiles.name = "SandTiles"
	add_child(tiles)
	var body := StaticBody3D.new()
	var cs3 := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(90, 0.4, 90)
	cs3.shape = sh
	body.add_child(cs3)
	body.position = Vector3(0, -0.2, 0)
	add_child(body)
	# 마을 밖으로 이어지는 넓은 바다 바닥(조금 낮고 짙은 모래)
	var n := Node3D.new()
	n.add_child(MeshKit.cylinder(120.0, 0.2, Color("#7f9c98"), Vector3(0, -0.25, 0), -1.0, 40))
	var sea_floor := MeshKit.bake(n)
	sea_floor.name = "SeaFloor"
	add_child(sea_floor)


func _build_plaza() -> void:
	coral = PearlCoral.new()
	coral.position = Vector3(0, 0, 0.3)
	add_child(coral)
	var n := Node3D.new()
	# 광장 둘레 거품 등 네 개
	for k in 4:
		var a := TAU * float(k) / 4.0 + PI / 4.0
		var lp := Vector3(sin(a), 0, cos(a)) * (PLAZA_R + 0.4)
		n.add_child(MeshKit.cylinder(0.12, 2.6, Color("#8d6e63"), lp + Vector3(0, 1.3, 0), -1.0, 8))
		n.add_child(MeshKit.sphere(0.32, Color("#dff7ff"), lp + Vector3(0, 2.85, 0), 1.0, 10))
		var s := MeshKit.sphere(0.34, Color("#8a9aa3"), lp + Vector3(0, 0.12, 0), 0.0, 10)
		s.scale = Vector3(1.3, 0.55, 1.3)
		n.add_child(s)
	add_child(BlockKit.bake_blocks(n))


## 산호 덤불(줄기 + 동글한 끝)
static func coral_bush(n: Node3D, p: Vector3, sc: float, col: Color) -> void:
	n.add_child(MeshKit.cylinder(0.16 * sc, 1.0 * sc, col.darkened(0.1), p + Vector3(0, 0.5 * sc, 0), 0.12 * sc, 8))
	for q in [Vector3(0.45, 1.1, 0.1), Vector3(-0.4, 1.25, -0.1), Vector3(0.05, 1.6, 0.15), Vector3(0.2, 0.9, -0.4)]:
		n.add_child(MeshKit.cylinder(0.09 * sc, 0.7 * sc, col, p + q * sc * 0.75, 0.07 * sc, 6))
		n.add_child(MeshKit.sphere(0.2 * sc, col.lightened(0.2), p + q * sc, 0.0, 8))


## 해초 한 무리(줄기 셋)
static func kelp_patch(n: Node3D, p: Vector3, h: float) -> void:
	for j in 3:
		var hh := h * (0.75 + 0.15 * float(j))
		var seg := MeshKit.box(Vector3(0.22, hh, 0.12), Color("#3f8f5a").lerp(Color("#5bb46c"), float(j) / 2.0), p + Vector3(0.35 * float(j - 1), hh * 0.5, 0.2 * float(j % 2)))
		seg.rotation.z = 0.1 * float(j - 1)
		n.add_child(seg)


## 경치: 가장자리 바위 고리, 산호 덤불, 해초, 조개·불가사리, 멀리 둥근 바위와 산호 언덕. 한 덩어리로 굽는다.
func _build_scenery() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 20270202
	var n := Node3D.new()
	var cols := [Color("#ef7a6d"), Color("#f2a65a"), Color("#c47ad1"), Color("#4fc3c3"), Color("#ffd54f")]
	var placed := 0
	var guard := 0
	while placed < 34 and guard < 900:
		guard += 1
		var a := rng.randf() * TAU
		var r := rng.randf_range(22.0, 30.5)
		var p := Vector3(cos(a), 0, sin(a)) * r
		if not clear_spot(p, 2.2):
			continue
		var roll := rng.randf()
		if roll < 0.45:
			coral_bush(n, p, rng.randf_range(0.9, 1.4), cols[rng.randi() % cols.size()])
		elif roll < 0.75:
			kelp_patch(n, p, rng.randf_range(2.4, 3.8))
		else:
			var rk := MeshKit.sphere(rng.randf_range(0.9, 1.6), Color("#5f7d86").lerp(Color("#768f96"), rng.randf()), p + Vector3(0, 0.1, 0), 0.0, 12)
			rk.scale = Vector3(1.4, 0.7, 1.1)
			n.add_child(rk)
		placed += 1
	# 안쪽: 작은 산호와 조개·불가사리
	guard = 0
	placed = 0
	while placed < 16 and guard < 600:
		guard += 1
		var p2 := Vector3(rng.randf_range(-22.0, 22.0), 0, rng.randf_range(-22.0, 22.0))
		if p2.length() > RADIUS - 3.0 or p2.length() < PLAZA_R + 2.5 or not clear_spot(p2, 1.6):
			continue
		var roll2 := rng.randf()
		if roll2 < 0.4:
			coral_bush(n, p2, rng.randf_range(0.55, 0.8), cols[rng.randi() % cols.size()])
		elif roll2 < 0.7:
			for k in 5:
				var am := TAU * float(k) / 5.0
				var arm := MeshKit.box(Vector3(0.14, 0.06, 0.4), Color("#ff8a65"), p2 + Vector3(sin(am) * 0.2, 0.05, cos(am) * 0.2))
				arm.rotation.y = am
				n.add_child(arm)
		else:
			var sh := MeshKit.sphere(0.3, Color("#f3c9b5"), p2 + Vector3(0, 0.08, 0), 0.0, 10)
			sh.scale = Vector3(1.2, 0.45, 1.0)
			n.add_child(sh)
		placed += 1
	# 멀리 둥근 바위 언덕과 큰 산호(마을 밖)
	for k in 9:
		var a2 := TAU * float(k) / 9.0 + 0.3
		var c := Vector3(cos(a2), 0, sin(a2)) * rng.randf_range(44.0, 58.0)
		for j in 3:
			var hill := MeshKit.sphere(rng.randf_range(3.0, 5.0), Color("#4f6b74").lerp(Color("#5f7d86"), rng.randf()), c + Vector3(rng.randf_range(-3.0, 3.0), -0.5, rng.randf_range(-3.0, 3.0)), 0.0, 10)
			hill.scale = Vector3(1.4, 0.8, 1.2)
			n.add_child(hill)
		coral_bush(n, c + Vector3(2.0, 1.5, 1.5), 2.2, cols[k % cols.size()])
		kelp_patch(n, c + Vector3(-3.5, 0, 2.0), 6.0)
	add_child(BlockKit.bake_blocks(n))
	_build_rim()
	_build_reef()
	_build_seagrass()


## 3.11.2(Joon "바닷속 마을의 빈 바닥을 산호와 해초로 더 채워 줘"): 광장과 가장자리 사이 빈 모래에 산호 정원 무리.
## 무리마다 가지 산호·부채 산호·뇌 산호·관 해면·짧은 해초를 섞는다. 길·배움터·꾸미기 자리·사람 자리는 비운다. 한 덩어리로 굽는다.
func _build_reef() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261225
	var n := Node3D.new()
	n.name = "ReefParts"
	var cols := [Color("#ef7a6d"), Color("#f2a65a"), Color("#c47ad1"), Color("#4fc3c3"), Color("#ffd54f"), Color("#f48fb1")]
	var made := 0
	var guard := 0
	var centers: Array = []
	while made < 40 and guard < 2500:
		guard += 1
		var a := rng.randf() * TAU
		var r := rng.randf_range(PLAZA_R + 3.2, RADIUS - 2.5)
		var c := Vector3(cos(a), 0, sin(a)) * r
		if not clear_spot(c, 1.9):
			continue
		var far := true
		for q in centers:
			if (q as Vector3).distance_to(c) < 3.3:
				far = false
		if not far:
			continue
		centers.append(c)
		var parts := rng.randi_range(4, 6)
		for k in parts:
			var off := Vector3(rng.randf_range(-1.5, 1.5), 0, rng.randf_range(-1.5, 1.5)) if k > 0 else Vector3.ZERO
			var p := c + off
			if not clear_spot(p, 0.9):
				continue
			var col: Color = cols[rng.randi() % cols.size()]
			match rng.randi() % 5:
				0:
					coral_bush(n, p, rng.randf_range(0.8, 1.25), col)
				1:
					fan_coral(n, p, rng.randf_range(1.1, 1.6), col, rng.randf() * TAU)
				2:
					brain_coral(n, p, rng.randf_range(0.65, 1.0), col)
				3:
					tube_sponge(n, p, rng.randf_range(0.95, 1.4), col)
				_:
					kelp_patch(n, p, rng.randf_range(1.8, 3.0))
		made += 1
	var reef := BlockKit.bake_blocks(n)
	reef.name = "Reef"
	add_child(reef)


## 바닥을 덮는 짧은 바다풀 무리(가는 잎 수백 개를 MultiMesh 하나로). 네모 칸 바닥이 덜 비어 보이게.
func _build_seagrass() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261226
	var xs: Array = []
	var cs: Array = []
	var patches := 0
	var guard := 0
	while patches < 80 and guard < 3000:
		guard += 1
		var a := rng.randf() * TAU
		var r := rng.randf_range(PLAZA_R + 1.8, RADIUS - 0.5)
		var c := Vector3(cos(a), 0, sin(a)) * r
		if not clear_spot(c, 0.7):
			continue
		patches += 1
		var blades := rng.randi_range(14, 24)
		for k in blades:
			var p := c + Vector3(rng.randf_range(-1.1, 1.1), 0, rng.randf_range(-1.1, 1.1))
			if not clear_spot(p, 0.3):
				continue
			var h := rng.randf_range(0.5, 1.1)
			var b := Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, rng.randf_range(-0.25, 0.25))
			xs.append(Transform3D(b.scaled(Vector3(1.0, h, 1.0)), p + Vector3(0, h * 0.5, 0)))
			cs.append(Color("#4f9f6a").lerp(Color("#8fcf7f"), rng.randf()))
	if xs.is_empty():
		return
	var bm := BoxMesh.new()
	bm.size = Vector3(0.12, 1.0, 0.04)
	var mm := MeshKit.multimesh(bm, xs, cs)
	mm.material_override = BlockKit.plastic_glow_vc()
	mm.name = "Seagrass"
	var spots := PackedVector3Array()
	for x in xs:
		spots.append((x as Transform3D).origin)
	mm.set_meta("spots", spots)   # 시험용(화면 없는 시험은 인스턴스 자리를 읽을 수 없다)
	add_child(mm)


## 부채 산호(3.11.3): 밑동에서 부채꼴로 퍼지는 얇은 막(가장자리는 물결 모양, 살짝 오목)과
## 그 위를 지나는 가지·잔가지. 예전 둥근 판+막대는 가까이서 표지판처럼 보였다.
static func fan_coral(n: Node3D, p: Vector3, sc: float, col: Color, turn: float) -> void:
	var fan := Node3D.new()
	fan.position = p
	fan.rotation.y = turn
	fan.rotation.z = sin(turn * 3.0) * 0.12          # 조금씩 기울어 줄 맞춰 선 느낌이 덜하게
	fan.add_child(MeshKit.cylinder(0.11 * sc, 0.12 * sc, col.darkened(0.35), Vector3(0, 0.06 * sc, 0), 0.07 * sc, 8))
	fan.add_child(MeshKit.cylinder(0.06 * sc, 0.22 * sc, col.darkened(0.25), Vector3(0, 0.2 * sc, 0), 0.045 * sc, 6))
	var web := MeshInstance3D.new()
	web.name = "FanWeb"
	web.mesh = fan_web_mesh(sc, turn)
	var wm := MeshKit.mat(col.lerp(Color.WHITE, 0.08))
	wm.vertex_color_use_as_albedo = true
	web.material_override = wm
	fan.add_child(web)
	var rib_col := col.lightened(0.3)
	var rr := 0.024 * sc
	for k in FAN_RIBS:
		var th := lerpf(-FAN_SPREAD, FAN_SPREAD, (float(k) + 0.5) / float(FAN_RIBS))
		var tip := fan_edge_r(th, turn) * sc * 0.97
		var a := fan_point(0.0, th, sc)
		for seg in 3:
			var b := fan_point(tip * float(seg + 1) / 3.0, th + 0.05 * float(seg) * signf(th), sc)
			fan.add_child(_rib(a, b, rr * (1.0 - 0.22 * float(seg)), rib_col))
			if seg >= 1:
				var tw := fan_point(tip * (float(seg) + 0.85) / 3.0, th + (0.22 if k % 2 == 0 else -0.22), sc)
				fan.add_child(_rib(a.lerp(b, 0.4), tw, rr * 0.6, rib_col))
			a = b
	n.add_child(fan)


const FAN_SPREAD := 1.1      # 부채가 퍼지는 각(라디안, 세로에서 좌우로)
const FAN_RIBS := 6


## 부채 가장자리까지의 길이(sc=1 기준): 물결 모양으로 들쭉날쭉
static func fan_edge_r(th: float, phase: float) -> float:
	return 1.05 * (0.9 + 0.07 * sin(th * 7.0 + phase) + 0.04 * sin(th * 13.0 + phase * 2.0)) * (1.0 - 0.18 * absf(th) / FAN_SPREAD)


## 부채 막 위의 점: 밑동(0, 0.3sc)에서 각 th 방향으로 r만큼, 좌우 끝으로 갈수록 앞(z)으로 살짝 휜다
static func fan_point(r: float, th: float, sc: float) -> Vector3:
	var x := sin(th) * r
	var y := 0.3 * sc + cos(th) * r
	var z := 0.22 * (x * x) / maxf(sc, 0.01)
	return Vector3(x, y, z)


## 얇은 부채 막(앞뒤 두 겹, 밑동은 어둡고 끝은 밝게 정점 색)
static func fan_web_mesh(sc: float, phase: float) -> ArrayMesh:
	var na := 14
	var nr := 5
	var half := 0.014
	var v := PackedVector3Array()
	var nn := PackedVector3Array()
	var c := PackedColorArray()
	var idx := PackedInt32Array()
	for side in 2:
		var sgn := 1.0 if side == 0 else -1.0
		var base := v.size()
		for i in na + 1:
			var th := lerpf(-FAN_SPREAD, FAN_SPREAD, float(i) / float(na))
			var edge := fan_edge_r(th, phase) * sc
			for j in nr + 1:
				var t := float(j) / float(nr)
				var q := fan_point(edge * t, th, sc)
				var rn := maxf(edge * t, 0.1 * sc)   # 밑동 한 점에서도 법선이 정해지게
				var q1 := fan_point(rn, th, sc)
				var nor := (fan_point(rn, th + 0.02, sc) - q1).cross(fan_point(rn + 0.02, th, sc) - q1).normalized()
				if nor.dot(Vector3.BACK) < 0.0:
					nor = -nor
				nor *= sgn
				v.append(q + nor * half)
				nn.append(nor)
				var g := lerpf(0.62, 1.0, t)
				c.append(Color(g, g, g))
		for i in na:
			for j in nr:
				var a := base + i * (nr + 1) + j
				var b := a + nr + 1
				if side == 0:
					idx.append_array([a, a + 1, b, b, a + 1, b + 1])
				else:
					idx.append_array([a, b, a + 1, b, b + 1, a + 1])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = nn
	arr[Mesh.ARRAY_COLOR] = c
	arr[Mesh.ARRAY_INDEX] = idx
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return am


## a에서 b로 가는 가는 가지(원기둥)
static func _rib(a: Vector3, b: Vector3, r: float, col: Color) -> MeshInstance3D:
	var len := maxf(a.distance_to(b), 0.01)
	var m := MeshKit.cylinder(r, len, col, Vector3.ZERO, r * 0.7, 5)
	var up := (b - a) / len
	var side := up.cross(Vector3.FORWARD)
	if side.length() < 0.01:
		side = up.cross(Vector3.RIGHT)
	side = side.normalized()
	m.transform = Transform3D(Basis(side, up, side.cross(up)), (a + b) * 0.5)
	return m


## 뇌 산호: 납작하고 둥근 덩어리와 둘레 홈
static func brain_coral(n: Node3D, p: Vector3, sc: float, col: Color) -> void:
	var dome := MeshKit.sphere(0.8 * sc, col, p + Vector3(0, 0.25 * sc, 0), 0.0, 14)
	dome.scale = Vector3(1.0, 0.62, 1.0)
	n.add_child(dome)
	n.add_child(MeshKit.torus(0.55 * sc, 0.66 * sc, col.darkened(0.25), p + Vector3(0, 0.42 * sc, 0)))


## 관 해면: 키가 다른 통 셋(위가 열린 느낌으로 안쪽을 어둡게)
static func tube_sponge(n: Node3D, p: Vector3, sc: float, col: Color) -> void:
	for k in 3:
		var h := (0.55 + 0.3 * float(k)) * sc
		var q := p + Vector3((-0.25 + 0.25 * float(k)) * sc, 0, (0.12 if k == 1 else -0.08) * sc)
		n.add_child(MeshKit.cylinder(0.17 * sc, h, col, q + Vector3(0, h * 0.5, 0), 0.2 * sc, 10))
		n.add_child(MeshKit.cylinder(0.11 * sc, 0.03, col.darkened(0.45), q + Vector3(0, h + 0.005, 0), -1.0, 10))


## 마을 가장자리를 두르는 바위·해초 테두리(마을 땅과 바깥 바다 바닥이 나뉘어 보이게)
func _build_rim() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 20270203
	var n := Node3D.new()
	for k in 64:
		var a := TAU * float(k) / 64.0 + rng.randf_range(-0.02, 0.02)
		var r := RADIUS + rng.randf_range(-0.2, 0.9)
		var p := Vector3(cos(a), 0, sin(a)) * r
		var s := MeshKit.sphere(rng.randf_range(1.0, 1.6), Color("#5f7d86").lerp(Color("#71898f"), rng.randf()), p + Vector3(0, 0.1, 0), 0.0, 12)
		s.scale = Vector3(1.35, 0.62, 1.15)
		n.add_child(s)
	var rim := MeshKit.bake(n)
	rim.name = "RockRim"
	add_child(rim)


## 길·광장·정류장·배움터·꾸미기 자리·축제 자리와 겹치지 않는 곳인지.
static func clear_spot(p: Vector3, gap: float) -> bool:
	var flat := Vector2(p.x, p.z)
	if flat.length() > RADIUS + 3.5:
		return false
	if flat.length() < PLAZA_R + gap:
		return false
	if absf(p.x) < 2.0 + gap and p.z < 0.0 and p.z > STATION_POS.z:
		return false
	if p.distance_to(STATION_POS) < 5.5 + gap:
		return false
	for k in SPOTS.keys():
		if (SPOTS[k] as Vector3).distance_to(p) < 5.5 + gap:
			return false
	for q in DECOR_SLOTS:
		if p.distance_to(q) < 1.8 + gap:
			return false
	for pd in Content.town(ID).get("people", []):
		var pp: Array = pd.get("pos", [0, 0])
		if p.distance_to(Vector3(float(pp[0]), 0, float(pp[1]))) < 1.2 + gap:
			return false
	for sc in festival_spots():
		if p.distance_to(sc["pos"]) < 1.8 + gap:
			return false
	return true


## 물속 생기: 떠오르는 거품(움직임 줄이기면 없음), 가장자리 위를 도는 물고기 떼(햇살 띠는 위에서 보면 바닥 얼룩처럼 보여 넣지 않는다)
func _build_life() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 20270204
	if not Settings.reduce_motion:
		for k in 5:
			var a := TAU * float(k) / 5.0 + 0.5
			var bp := Vector3(cos(a), 0, sin(a)) * rng.randf_range(18.0, 26.0)
			var b := CPUParticles3D.new()
			b.name = "Bubbles_%d" % k
			b.amount = 10
			b.lifetime = 4.0
			b.position = bp
			b.direction = Vector3(0, 1, 0)
			b.spread = 12.0
			b.gravity = Vector3(0, 0.6, 0)
			b.initial_velocity_min = 0.4
			b.initial_velocity_max = 0.9
			var sm := SphereMesh.new()
			sm.radius = 0.12
			sm.height = 0.24
			sm.radial_segments = 8
			sm.rings = 4
			var bm := StandardMaterial3D.new()
			bm.albedo_color = Color(0.88, 0.98, 1.0, 0.65)
			bm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			bm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			sm.material = bm
			b.mesh = sm
			add_child(b)
	# 물고기 떼 셋(마을 둘레를 천천히 돈다)
	var fcols := [Color("#ffb74d"), Color("#4dd0e1"), Color("#f06292")]
	for g in 3:
		var holder := Node3D.new()
		holder.name = "FishSchool_%d" % g
		var n := Node3D.new()
		var ring := 24.0 + 3.0 * float(g)
		var a0 := TAU * float(g) / 3.0
		for k in 9:
			var a3 := a0 + 0.08 * float(k) + rng.randf_range(-0.03, 0.03)
			var p3 := Vector3(cos(a3) * ring, 3.2 + rng.randf_range(-0.5, 0.6) + 0.6 * float(g), sin(a3) * ring)
			var body := MeshKit.box(Vector3(0.2, 0.3, 0.55), fcols[g], p3)
			body.rotation.y = -a3
			n.add_child(body)
			var dir := Vector3(-sin(a3), 0, cos(a3))
			var tail := MeshKit.box(Vector3(0.05, 0.26, 0.18), fcols[g].darkened(0.2), p3 - dir * 0.36)
			tail.rotation.y = -a3
			n.add_child(tail)
		holder.add_child(BlockKit.bake_blocks(n))
		add_child(holder)
		fish.append(holder)


func _build_sites() -> void:
	for f in TownTravel.town_facilities(ID):
		var site := SeaSite.new()
		site.setup(f)
		add_child(site)
		sites[String(f["id"])] = site
	EventBus.facility_stage_changed.connect(_on_stage_changed)


func _build_decor() -> void:
	for i in DECOR_SLOTS.size():
		var sp := CloudDecorSpot.new()
		sp.setup(i, DECOR_SLOTS[i], ID)
		add_child(sp)
		decor_spots.append(sp)


func _on_stage_changed(fid: String, _stage: int) -> void:
	if sites.has(fid):
		refresh_progress(true)


## 배움터 단계와 산호 불빛 등급을 다시 그린다. tell이면 등급이 오를 때 알림을 띄운다.
func refresh_progress(tell: bool) -> void:
	for fid in sites.keys():
		(sites[fid] as SeaSite).set_stage(Progression.facility_stage(fid) if Game.has_profile() else 0)
	var w := TownTravel.warmth(ID)
	var lvl := maxi(int(w["index"]), 3 if TownTravel.festival_open(ID) else 0)
	coral.set_level(lvl)
	if tell and _grade >= 0 and int(w["index"]) > _grade:
		EventBus.toast.emit("바닷속 마을이 %s이 되었어요!" % w["name"], "level")
	_grade = int(w["index"])
	_on_festival_check()


## O4 진주 축제: 불빛 등급 3(배움터 넷 모두 1단계 이상·합 8 이상)이면 열리고, 한 번 열리면 계속.
func _on_festival_check() -> void:
	if not TownTravel.festival_open(ID):
		return
	if festival == null:
		festival = build_festival()
		add_child(festival)
	if TownTravel.mark(ID, "festival"):
		Game.add_stat("sea_festivals")
		Audio.play_scene(Audio.scene_for_region(ID))
		EventBus.toast.emit("진주 축제가 열렸어요!", "level")
		EventBus.town_story.emit.call_deferred(ID, TownTravel.guide_of(ID), "festival")


static func festival_spots() -> Array:
	return [{"kind": "fish", "pos": Vector3(6.5, 0, 5.5)}, {"kind": "star", "pos": Vector3(-2.2, 0, 8.4)},
		{"kind": "shell", "pos": Vector3(-8.4, 0, 2.2)}]


## O4 축제 장식: 광장 둘레 해파리 등 고리, 모래 조각 셋(물고기·불가사리·소라, 새로 만든 모양), 친구가 된 꾸물이.
func build_festival() -> Node3D:
	var root := Node3D.new()
	root.name = "Festival"
	var n := Node3D.new()
	var cols := PearlCoral.LAMPS
	var ring := PLAZA_R + 0.5
	for k in 10:
		var a := TAU * float(k) / 10.0 + 0.16
		var base := Vector3(sin(a), 0, cos(a)) * ring
		var h := 2.4 + 0.3 * float(k % 3)
		n.add_child(MeshKit.box(Vector3(0.03, h, 0.03), Color("#e0f7fa"), base + Vector3(0, h * 0.5, 0)))
		var bell := MeshKit.sphere(0.34, Color(cols[k % cols.size()]).lightened(0.3), base + Vector3(0, h + 0.3, 0), 0.7, 10)
		bell.scale = Vector3(1.0, 0.7, 1.0)
		n.add_child(bell)
	for sc in festival_spots():
		var c: Vector3 = sc["pos"]
		var s := MeshKit.sphere(0.95, Color("#cbb58b"), c + Vector3(0, 0.1, 0), 0.0, 12)
		s.scale = Vector3(1.2, 0.35, 1.2)
		n.add_child(s)
		match String(sc["kind"]):
			"fish":
				var body := MeshKit.sphere(0.6, Color("#ffb74d"), c + Vector3(0, 1.2, 0), 0.0, 14)
				body.scale = Vector3(1.4, 1.0, 0.6)
				n.add_child(body)
				var tail := MeshKit.box(Vector3(0.5, 0.7, 0.12), Color("#ff9800"), c + Vector3(-1.0, 1.2, 0))
				tail.rotation.z = PI / 4.0
				n.add_child(tail)
				n.add_child(MeshKit.box(Vector3(0.12, 0.12, 0.7), Color("#2b2b3a"), c + Vector3(0.5, 1.35, 0)))
				for k in 3:
					n.add_child(MeshKit.box(Vector3(0.1, 0.9, 0.64), Color("#ffffff"), c + Vector3(-0.3 + 0.35 * float(k), 1.2, 0)))
			"star":
				for k in 5:
					var a := TAU * float(k) / 5.0 + PI / 2.0
					var arm := MeshKit.box(Vector3(0.5, 0.9, 0.3), Color("#ff8a65"), c + Vector3(cos(a) * 0.55, 1.5 + sin(a) * 0.55, 0), 0.3)
					arm.rotation.z = a - PI / 2.0
					n.add_child(arm)
				n.add_child(MeshKit.sphere(0.45, Color("#ffab91"), c + Vector3(0, 1.5, 0), 0.3, 10))
			_:
				for i in 4:
					var r := 0.75 - 0.15 * float(i)
					n.add_child(MeshKit.cylinder(r, 0.45, Color("#f3c9b5") if i % 2 == 0 else Color("#e9a98f"), c + Vector3(0.08 * float(i), 0.4 + 0.42 * float(i), 0), r - 0.12, 14))
				n.add_child(MeshKit.cone(0.25, 0.45, Color("#e9a98f"), c + Vector3(0.32, 2.1, 0), 10))
		MeshKit.static_box(root, Vector3(1.6, 2.0, 1.6), c + Vector3(0, 1.0, 0))
	root.add_child(BlockKit.bake_blocks(n))
	var kku := kkumul_model()
	kku.name = "Kkumul"
	kku.position = KKU_POS
	kku.rotation.y = PI / 4.0
	root.add_child(kku)
	var tag := MeshKit.name_tag("꾸물이", 34, Color.WHITE, Color("#8e24aa"))
	tag.position = KKU_POS + Vector3(0, 2.4, 0)
	root.add_child(tag)
	return root


## 친구가 된 꼬마 문어 꾸물이(새로 만든 모양): 둥근 보라 머리 + 웃는 얼굴 + 동글게 말린 다리 여덟 + 진주 머리띠.
static func kkumul_model() -> Node3D:
	var n := Node3D.new()
	var body := Color("#b07ad1")
	var head := MeshKit.sphere(0.6, body, Vector3(0, 1.25, 0), 0.0, 14)
	head.scale = Vector3(1.0, 1.1, 1.0)
	n.add_child(head)
	for ex in [-0.2, 0.2]:
		n.add_child(MeshKit.box(Vector3(0.14, 0.18, 0.05), Color("#ffffff"), Vector3(ex, 1.2, 0.57)))
		n.add_child(MeshKit.box(Vector3(0.08, 0.1, 0.04), Color("#1b1b24"), Vector3(ex, 1.2, 0.6)))
	n.add_child(MeshKit.box(Vector3(0.22, 0.05, 0.04), Color("#e57373"), Vector3(0, 1.0, 0.58)))
	for sx in [-0.36, 0.36]:
		n.add_child(MeshKit.sphere(0.08, Color("#f8bbd0"), Vector3(sx, 1.08, 0.5), 0.0, 8))
	for k in 8:
		var a := TAU * float(k) / 8.0
		var p := Vector3(cos(a) * 0.45, 0.45, sin(a) * 0.45)
		var leg := MeshKit.box(Vector3(0.18, 0.6, 0.18), body.darkened(0.08), p)
		leg.rotation.x = sin(a) * 0.5
		leg.rotation.z = -cos(a) * 0.5
		n.add_child(leg)
		n.add_child(MeshKit.sphere(0.12, body.lightened(0.15), Vector3(cos(a) * 0.7, 0.14, sin(a) * 0.7), 0.0, 8))
	for k in 7:
		var a2 := lerpf(-1.0, 1.0, float(k) / 6.0)
		n.add_child(MeshKit.sphere(0.07, Color("#fff8f0"), Vector3(sin(a2) * 0.55, 1.62 + cos(a2) * 0.12, cos(a2) * 0.3), 0.3, 6))
	return BlockKit.bake_blocks(n)


func _build_people() -> void:
	for pd in Content.town(ID).get("people", []):
		var r := SnowResident.new()
		r.setup(ID, pd)
		add_child(r)
		residents[String(pd["id"])] = r


# ------------------------------------------------------------------ 미니맵(N1)

const MAP_BOUNDS := Rect2(-30, -30, 60, 60)
const MAP_PPU := 4
var _map_tex: ImageTexture


func _map_base() -> ImageTexture:
	if _map_tex:
		return _map_tex
	var b := MAP_BOUNDS
	var img := MinimapMath.new_base(b, MAP_PPU, Color("#2d7f9b"))
	MinimapMath.disc(img, b, MAP_PPU, Vector2.ZERO, RADIUS, ground_color("sand"))
	MinimapMath.segment(img, b, MAP_PPU, Vector2(0, -PLAZA_R), Vector2(0, STATION_POS.z + 4.0), 3.2, ground_color("path"))
	MinimapMath.disc(img, b, MAP_PPU, Vector2(STATION_POS.x, STATION_POS.z), 4.2, Color("#9fb6bd"))
	MinimapMath.disc(img, b, MAP_PPU, Vector2.ZERO, PLAZA_R + 0.8, ground_color("rim"))
	MinimapMath.disc(img, b, MAP_PPU, Vector2.ZERO, PLAZA_R, ground_color("plaza"))
	_map_tex = ImageTexture.create_from_image(img)
	return _map_tex


func minimap_points() -> Array:
	var pts: Array = []
	pts.append({"id": "plaza", "pos": Vector2.ZERO, "icon": "plaza", "color": Color("#ab47bc"), "label": "진주 산호"})
	for f in TownTravel.town_facilities(ID):
		var fp: Array = f.get("pos", [0, 0])
		pts.append({"id": String(f["id"]), "pos": Vector2(float(fp[0]), float(fp[1])), "icon": "facility",
			"color": Color(String(f.get("color", "#888888"))), "label": String(f["name"])})
	pts.append({"id": "station", "pos": Vector2(STATION_POS.x, STATION_POS.z), "icon": "gate", "color": Color("#ffb300"), "label": "잠수함 정류장"})
	for i in DECOR_SLOTS.size():
		var dp: Vector3 = DECOR_SLOTS[i]
		pts.append({"id": "decor_%d" % i, "pos": Vector2(dp.x, dp.z), "icon": "marker", "color": Color("#4dd0e1"), "label": "꾸미기 자리 %d" % (i + 1)})
	return pts


func minimap_info() -> Dictionary:
	return {"title": String(Content.town(ID).get("name", "바닷속 마을")), "bounds": MAP_BOUNDS, "tex": _map_base(),
		"bg": Color("#2d7f9b"), "span": 34.0, "points": minimap_points(), "legend": "● 배움터·진주 산호   ▲ 잠수함 정류장   ◆ 꾸미기 자리"}
