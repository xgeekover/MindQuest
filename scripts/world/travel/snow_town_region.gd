class_name SnowTownRegion
extends RegionBase
## S: 두 번째 마을 "눈꽃 마을"(docs/expansion/PLAN_S.md, ADR-026).
## - 마인드 타운처럼 상주하지 않는다. 기차에서 내릴 때 짓고, 떠날 때 없앤다(RegionHost).
## - 북쪽(-z) 끝에 기차역이 있고(기본 카메라가 역 지붕 너머로 아이를 가리지 않는 쪽), 마인드 타운으로 가는 기차는 이 역에서만 탄다.
## 지역 안 좌표: 광장 가운데가 (0, 0), 역 선로가 -z 쪽.

const ID := "snow_town"
const ORIGIN := Vector3(0, 0, -2000)
const RADIUS := 32.0
const WALK_RADIUS := 27.5
const PLAZA_R := 6.0
const STATION_POS := Vector3(0, 0, -24.5)
## 기차에서 내려 서는 자리(역 승강장 앞, 광장 쪽)
const SPAWN := Vector3(0.6, 0, -17.2)
## S4 놀이 자리: 광장 눈사람 자리, 역 옆 고드름 실로폰
const SNOWMAN_POS := Vector3(-4.6, 0, -7.0)
const ICICLE_POS := Vector3(5.6, 0, -17.6)
## S3 배움터 네 곳 자리(눈꽃 과학관·얼음 수학 공방·세시풍속 집·이야기 난롯가). 나무·눈 더미를 두지 않는다.
const SPOTS := {"snow_science": Vector3(14.0, 0, 2.5), "snow_math": Vector3(4.5, 0, 14.5),
	"snow_customs": Vector3(-10.5, 0, 11.0), "snow_story": Vector3(-15.0, 0, -4.0)}
## 얼음 연못(북동쪽)
const POND := Vector3(12.5, 0, -12.5)
const POND_R := 4.6

var player: PlayerController
var rig: CameraRig
var station: StationGate
var stove: StoveTower
var residents := {}
## S3 배움터 id -> SnowSite
var sites := {}
var _warmth := -1
## S4 놀이 자리 kind -> SnowPlaySpot
var plays := {}
## S5 눈꽃 축제 장식(축제가 열리면 만든다)
var festival: Node3D
var _sun: DirectionalLight3D
var _snow: CPUParticles3D


func _init() -> void:
	region_id = ID
	name = "Region_snow_town"


func _ready() -> void:
	position = ORIGIN
	_build_ground()
	_build_plaza()
	_build_scenery()
	_build_sites()
	_build_plays()
	_build_people()
	station = StationGate.new()
	station.setup(ID, "snow")
	station.position = STATION_POS
	add_child(station)
	_sun = DirectionalLight3D.new()
	_sun.rotation_degrees = Vector3(-50, -25, 0)
	_sun.light_energy = 0.75
	_sun.light_color = Color("#eef4ff")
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
	if not Settings.reduce_motion:
		_snow = make_snowfall()
		add_child(_snow)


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
	Audio.step_sound = "snow_step"
	if player:
		player.rotation.y = 0.0   # 광장 쪽(+z)을 본다


func on_exit() -> void:
	super.on_exit()
	Audio.step_sound = "step"


func _process(_delta: float) -> void:
	if _snow and player:
		_snow.position = to_local(player.global_position) + Vector3(0, 9.0, 0)


# ================================================================ 땅

static func ground_kind(p: Vector2) -> String:
	var r := p.length()
	if r > RADIUS + 0.5:
		return ""
	if r <= PLAZA_R:
		return "plaza"
	if p.distance_to(Vector2(POND.x, POND.z)) <= POND_R:
		return "ice"
	if r <= PLAZA_R + 0.8:
		return "rim"
	# 광장에서 역까지 밟아 다진 눈길
	if absf(p.x) <= 1.6 and p.y < 0.0 and p.y > STATION_POS.z + 4.0:
		return "path"
	return "snow"


static func ground_color(kind: String) -> Color:
	match kind:
		"plaza":
			return Color("#d9d4cc")
		"rim":
			return Color("#b8b0a4")
		"path":
			return Color("#dce4ee")
		"ice":
			return Color("#bfe3f5")
	return Color("#f1f5fa")


func _build_ground() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261224
	var xs: Array = []
	var cs: Array = []
	var cells := int(RADIUS / 2.0) + 1
	for gz in range(-cells, cells):
		for gx in range(-cells, cells):
			var c := Vector2(gx * 2.0 + 1.0, gz * 2.0 + 1.0)
			var kind := ground_kind(c)
			if kind == "":
				continue
			var j := rng.randf_range(-0.02, 0.02)
			var col := ground_color(kind)
			xs.append(Transform3D(Basis.IDENTITY, Vector3(c.x, 0, c.y)))
			cs.append(col.lightened(j) if j > 0.0 else col.darkened(-j))
	var tiles := MeshKit.multimesh(BlockKit.tile_mesh(2.0, 0.5, 0.1), xs, cs)
	tiles.material_override = BlockKit.plastic_glow_vc()
	tiles.name = "SnowTiles"
	add_child(tiles)
	var under := MeshKit.cylinder(70.0, 0.1, Color("#dfe7f0"), Vector3(0, -0.16, 0), -1.0, 40)
	under.name = "SnowUnder"
	add_child(under)
	var body := StaticBody3D.new()
	var cs3 := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(90, 0.4, 90)
	cs3.shape = sh
	body.add_child(cs3)
	body.position = Vector3(0, -0.2, 0)
	add_child(body)


func _build_plaza() -> void:
	stove = StoveTower.new()
	add_child(stove)
	MeshKit.static_box(self, Vector3(3.6, 3.0, 3.6), Vector3(0, 1.5, 0))
	var n := Node3D.new()
	# 광장 둘레 가로등 네 개(따뜻한 불빛)
	for k in 4:
		var a := TAU * float(k) / 4.0 + PI / 4.0
		var lp := Vector3(sin(a), 0, cos(a)) * (PLAZA_R + 0.4)
		n.add_child(MeshKit.box(Vector3(0.18, 2.8, 0.18), Color("#3b3b4a"), lp + Vector3(0, 1.4, 0)))
		n.add_child(MeshKit.box(Vector3(0.5, 0.5, 0.5), Color("#ffe082"), lp + Vector3(0, 2.95, 0), 0.9))
		n.add_child(MeshKit.box(Vector3(0.62, 0.12, 0.62), Color("#ffffff"), lp + Vector3(0, 3.26, 0)))
	add_child(BlockKit.bake_blocks(n))


## S2 경치: 눈 쌓인 소나무(바깥 고리와 안쪽 무리), 눈 더미, 얼음 연못 둘레 돌, 눈 덮인 울타리, 멀리 눈 언덕.
## 모두 한 덩어리로 굽는다(그리기 1번).
func _build_scenery() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261225
	var n := Node3D.new()
	var placed := 0
	var guard := 0
	while placed < 64 and guard < 900:
		guard += 1
		var a := rng.randf() * TAU
		var r := rng.randf_range(23.0, 33.0)
		var p := Vector3(cos(a) * r, 0, sin(a) * r)
		if not clear_spot(p, 2.4):
			continue
		TrainRideRegion._pine(n, p, rng.randf_range(1.0, 1.6))
		placed += 1
	guard = 0
	placed = 0
	while placed < 14 and guard < 600:
		guard += 1
		var p2 := Vector3(rng.randf_range(-20.0, 20.0), 0, rng.randf_range(-20.0, 20.0))
		if p2.length() < PLAZA_R + 4.0 or not clear_spot(p2, 3.2):
			continue
		TrainRideRegion._pine(n, p2, rng.randf_range(0.7, 1.1))
		placed += 1
	guard = 0
	placed = 0
	while placed < 18 and guard < 600:
		guard += 1
		var p3 := Vector3(rng.randf_range(-26.0, 26.0), 0, rng.randf_range(-26.0, 26.0))
		if p3.length() > RADIUS - 2.0 or p3.length() < PLAZA_R + 2.5 or not clear_spot(p3, 1.6):
			continue
		var w := rng.randf_range(0.8, 1.5)
		var pile := Node3D.new()
		pile.position = p3
		pile.rotation.y = rng.randf() * TAU
		pile.add_child(MeshKit.box(Vector3(w * 1.8, 0.36, w * 1.4), Color("#ffffff"), Vector3(0, 0.18, 0)))
		pile.add_child(MeshKit.box(Vector3(w * 1.1, 0.3, w * 0.85), Color("#f7fbff"), Vector3(0.1, 0.48, -0.05)))
		n.add_child(pile)
		placed += 1
	for k in 9:
		var a := TAU * float(k) / 9.0
		var rp := POND + Vector3(cos(a), 0, sin(a)) * (POND_R + 0.5)
		n.add_child(MeshKit.box(Vector3(0.7, 0.4, 0.6), Color("#9ea7b3"), rp + Vector3(0, 0.2, 0)))
		n.add_child(MeshKit.box(Vector3(0.6, 0.12, 0.5), Color("#ffffff"), rp + Vector3(0, 0.46, 0)))
	# 울타리(눈 모자를 쓴 나무 기둥, 역 선로 자리는 비움)
	for k in 64:
		var a := TAU * float(k) / 64.0
		var fp := Vector3(cos(a), 0, sin(a)) * (RADIUS + 1.2)
		if fp.z < STATION_POS.z + 5.0 and absf(fp.x) < 17.5:
			continue
		n.add_child(MeshKit.box(Vector3(0.22, 1.0, 0.22), Color("#8d6e63"), fp + Vector3(0, 0.5, 0)))
		n.add_child(MeshKit.box(Vector3(0.3, 0.12, 0.3), Color("#ffffff"), fp + Vector3(0, 1.06, 0)))
	# 멀리 눈 언덕
	for k in 22:
		var a := TAU * float(k) / 22.0 + 0.1
		var hp := Vector3(cos(a), 0, sin(a)) * rng.randf_range(44.0, 54.0)
		var h := rng.randf_range(4.0, 9.0)
		var hb := MeshKit.box(Vector3(rng.randf_range(12.0, 20.0), h, 10.0), Color("#e6edf5"), hp + Vector3(0, h * 0.5 - 0.3, 0))
		hb.rotation.y = -a
		n.add_child(hb)
	add_child(BlockKit.bake_blocks(n))


## 길·광장·역·배움터 자리·연못과 겹치지 않는 곳인지.
static func clear_spot(p: Vector3, gap: float) -> bool:
	var flat := Vector2(p.x, p.z)
	if flat.length() > RADIUS + 3.5:
		return false
	if flat.length() < PLAZA_R + gap:
		return false
	if absf(p.x) < 2.0 + gap and p.z < 0.0 and p.z > STATION_POS.z:   # 역으로 가는 길
		return false
	if p.z < STATION_POS.z + 6.0 + gap and absf(p.x) < 17.0 + gap:   # 역·선로
		return false
	for k in SPOTS.keys():
		if (SPOTS[k] as Vector3).distance_to(p) < 5.5 + gap:
			return false
	if p.distance_to(POND) < POND_R + gap:
		return false
	if p.distance_to(SNOWMAN_POS) < 2.6 + gap or p.distance_to(ICICLE_POS) < 3.0 + gap:
		return false
	for sc in festival_spots():
		if p.distance_to(sc["pos"]) < 1.8 + gap:
			return false
	return true


## S3: 배움터 네 곳(facilities.json의 region snow_town). 단계가 오르면 건물이 녹고 난로 탑이 밝아진다.
func _build_sites() -> void:
	for f in TownTravel.town_facilities(ID):
		var site := SnowSite.new()
		site.setup(f)
		add_child(site)
		sites[String(f["id"])] = site
	EventBus.facility_stage_changed.connect(_on_stage_changed)


## S4: 눈사람 자리(광장을 봄)와 고드름 실로폰(광장 쪽 남쪽을 봄)
func _build_plays() -> void:
	for kd in ["snowman", "icicle"]:
		var sp := SnowPlaySpot.new()
		var pos := SNOWMAN_POS if kd == "snowman" else ICICLE_POS
		sp.setup(kd, pos, atan2(-pos.x, -pos.z) if kd == "snowman" else 0.0)
		add_child(sp)
		plays[kd] = sp


func _on_stage_changed(fid: String, _stage: int) -> void:
	if sites.has(fid):
		refresh_progress(true)


## 배움터 단계와 온기 등급을 다시 그린다. tell이면 등급이 오를 때 알림을 띄운다.
func refresh_progress(tell: bool) -> void:
	for fid in sites.keys():
		(sites[fid] as SnowSite).set_stage(Progression.facility_stage(fid) if Game.has_profile() else 0)
	var w := TownTravel.warmth(ID)
	stove.set_level(maxi(int(w["index"]), 3 if TownTravel.festival_open(ID) else 0))
	if tell and _warmth >= 0 and int(w["index"]) > _warmth:
		EventBus.toast.emit("눈꽃 마을이 %s이 되었어요!" % w["name"], "level")
	_warmth = int(w["index"])
	if TownTravel.festival_open(ID):
		if festival == null:
			festival = build_festival()
			add_child(festival)
		# 처음 열린 순간: 기록·업적 통계·축제 곡·안내 곰 이야기(한 번만)
		if TownTravel.mark(ID, "festival"):
			Game.add_stat("snow_festivals")
			Audio.play_scene(Audio.scene_for_region(ID))
			EventBus.toast.emit("눈꽃 축제가 열렸어요!", "level")
			EventBus.town_story.emit.call_deferred(ID, TownTravel.guide_of(ID), "festival")


## S5 눈꽃 축제 장식: 광장 둘레 색 등불 줄, 얼음 조각 셋(눈 결정·기차·곰, 새로 만든 모양), 친구가 된 흐림이.
func build_festival() -> Node3D:
	var root := Node3D.new()
	root.name = "Festival"
	var n := Node3D.new()
	var cols := [Color("#ff8a65"), Color("#ffd54f"), Color("#81d4fa"), Color("#ce93d8"), Color("#a5d6a7")]
	var ring := PLAZA_R + 0.4
	for k in 20:
		var a := TAU * float(k) / 20.0
		var p := Vector3(sin(a), 0, cos(a)) * ring + Vector3(0, 2.55 - 0.18 * absf(sin(a * 2.0)), 0)
		n.add_child(MeshKit.box(Vector3(0.26, 0.32, 0.26), cols[k % cols.size()], p, 0.9))
		var a2 := TAU * float(k + 1) / 20.0
		var p2 := Vector3(sin(a2), 0, cos(a2)) * ring + Vector3(0, 2.55 - 0.18 * absf(sin(a2 * 2.0)), 0)
		var cord := MeshKit.box(Vector3(0.04, 0.04, p.distance_to(p2)), Color("#5d4037"), (p + p2) * 0.5 + Vector3(0, 0.2, 0))
		cord.look_at_from_position(cord.position, p2 + Vector3(0, 0.2, 0), Vector3.UP)
		n.add_child(cord)
	var ice := Color("#b3e5fc")
	for sc in festival_spots():
		var c: Vector3 = sc["pos"]
		n.add_child(MeshKit.box(Vector3(1.6, 0.4, 1.6), Color("#e1f5fe"), c + Vector3(0, 0.2, 0)))
		match String(sc["kind"]):
			"flake":
				for k in 3:
					var arm := MeshKit.box(Vector3(2.0, 0.22, 0.22), ice, c + Vector3(0, 1.55, 0), 0.25)
					arm.rotation.z = PI / 3.0 * float(k)
					n.add_child(arm)
				n.add_child(MeshKit.box(Vector3(0.3, 0.6, 0.3), ice, c + Vector3(0, 0.7, 0), 0.25))
			"train":
				n.add_child(MeshKit.box(Vector3(1.3, 0.7, 0.8), ice, c + Vector3(0, 0.75, 0), 0.25))
				n.add_child(MeshKit.box(Vector3(0.5, 0.6, 0.8), ice, c + Vector3(-0.4, 1.4, 0), 0.25))
				n.add_child(MeshKit.cylinder(0.14, 0.5, ice, c + Vector3(0.4, 1.35, 0), -1.0, 8, 0.25))
				for wx in [-0.4, 0.4]:
					n.add_child(MeshKit.cylinder(0.2, 0.9, Color("#81d4fa"), c + Vector3(wx, 0.5, 0), -1.0, 10))
			_:
				n.add_child(MeshKit.sphere(0.6, ice, c + Vector3(0, 0.95, 0), 0.25, 12))
				n.add_child(MeshKit.sphere(0.42, ice, c + Vector3(0, 1.85, 0), 0.25, 12))
				for ex in [-0.28, 0.28]:
					n.add_child(MeshKit.sphere(0.14, ice, c + Vector3(ex, 2.22, 0), 0.25, 8))
		MeshKit.static_box(root, Vector3(1.4, 2.0, 1.4), c + Vector3(0, 1.0, 0))
	root.add_child(BlockKit.bake_blocks(n))
	# 친구가 된 흐림이(모험 모드의 흐림이 모습, 노란 친구 색)
	var cloud_holder := Node3D.new()
	cloud_holder.name = "Hurimi"
	cloud_holder.position = HURIMI_POS
	cloud_holder.rotation.y = PI / 4.0
	cloud_holder.scale = Vector3.ONE * 1.5
	var cloud := AdvEnemy.new().setup("snow_friend", EncounterRules.NORMAL, Vector2(0, 0.4))
	cloud_holder.add_child(cloud)
	cloud.apply_status(EncounterRules.FRIEND, false)
	root.add_child(cloud_holder)
	var tag := MeshKit.name_tag("흐림이", 34, Color.WHITE, Color("#a0711c"))
	tag.position = HURIMI_POS + Vector3(0, 2.6, 0)
	root.add_child(tag)
	return root


const HURIMI_POS := Vector3(3.0, 0, 3.8)


static func festival_spots() -> Array:
	return [{"kind": "flake", "pos": Vector3(6.5, 0, 5.5)}, {"kind": "train", "pos": Vector3(-2.2, 0, 8.4)},
		{"kind": "bear", "pos": Vector3(-8.4, 0, 2.2)}]


func _build_people() -> void:
	for pd in Content.town(ID).get("people", []):
		var r := SnowResident.new()
		r.setup(ID, pd)
		add_child(r)
		residents[String(pd["id"])] = r


## 내리는 눈: 아이 머리 위를 따라다니는 입자 한 묶음(그리기 1번). 움직임 줄이기면 만들지 않는다.
static func make_snowfall() -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.name = "Snowfall"
	var m := BoxMesh.new()
	m.size = Vector3(0.08, 0.08, 0.08)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color.WHITE
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.material = mat
	p.mesh = m
	p.amount = 160
	p.lifetime = 5.0
	p.preprocess = 4.0
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(16, 0.5, 16)
	p.direction = Vector3(0.15, -1, 0)
	p.spread = 12.0
	p.gravity = Vector3(0, -0.6, 0)
	p.initial_velocity_min = 1.2
	p.initial_velocity_max = 1.8
	p.local_coords = false
	return p


# ------------------------------------------------------------------ 미니맵(N1)

const MAP_BOUNDS := Rect2(-30, -30, 60, 60)
const MAP_PPU := 4
var _map_tex: ImageTexture


func _map_base() -> ImageTexture:
	if _map_tex:
		return _map_tex
	var b := MAP_BOUNDS
	var img := MinimapMath.new_base(b, MAP_PPU, Color("#cfd8e3"))
	MinimapMath.disc(img, b, MAP_PPU, Vector2.ZERO, RADIUS, ground_color("snow"))
	MinimapMath.segment(img, b, MAP_PPU, Vector2(0, -PLAZA_R), Vector2(0, STATION_POS.z + 4.0), 3.2, ground_color("path"))
	MinimapMath.box(img, b, MAP_PPU, Vector2(0, STATION_POS.z), Vector2(30, 2.8), Color("#9aa4b0"))
	MinimapMath.disc(img, b, MAP_PPU, Vector2(POND.x, POND.z), POND_R, ground_color("ice"))
	MinimapMath.disc(img, b, MAP_PPU, Vector2.ZERO, PLAZA_R + 0.8, ground_color("rim"))
	MinimapMath.disc(img, b, MAP_PPU, Vector2.ZERO, PLAZA_R, ground_color("plaza"))
	_map_tex = ImageTexture.create_from_image(img)
	return _map_tex


func minimap_points() -> Array:
	var pts: Array = []
	pts.append({"id": "plaza", "pos": Vector2.ZERO, "icon": "plaza", "color": Color("#ff8a65"), "label": "큰 난로 탑"})
	pts.append({"id": "pond", "pos": Vector2(POND.x, POND.z), "icon": "marker", "color": Color("#81d4fa"), "label": "얼음 연못"})
	for f in TownTravel.town_facilities(ID):
		var fp: Array = f.get("pos", [0, 0])
		pts.append({"id": String(f["id"]), "pos": Vector2(float(fp[0]), float(fp[1])), "icon": "facility",
			"color": Color(String(f.get("color", "#888888"))), "label": String(f["name"])})
	var sp := STATION_POS + Vector3(0, 0, 3.0)
	pts.append({"id": "station", "pos": Vector2(sp.x, sp.z), "icon": "gate", "color": Color("#5c7fb8"), "label": "기차역"})
	pts.append({"id": "snowman", "pos": Vector2(SNOWMAN_POS.x, SNOWMAN_POS.z), "icon": "marker", "color": Color("#ff8a3d"), "label": "눈사람 자리"})
	pts.append({"id": "icicle", "pos": Vector2(ICICLE_POS.x, ICICLE_POS.z), "icon": "marker", "color": Color("#90caf9"), "label": "고드름 실로폰"})
	return pts


func minimap_info() -> Dictionary:
	return {"title": String(Content.town(ID).get("name", "눈꽃 마을")), "bounds": MAP_BOUNDS, "tex": _map_base(),
		"bg": Color("#cfd8e3"), "span": 34.0, "points": minimap_points(), "legend": "● 배움터·큰 난로 탑   ▲ 기차역   ◆ 연못·눈사람·고드름 실로폰"}
