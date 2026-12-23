class_name DesertTownRegion
extends RegionBase
## D: 세 번째 마을 "사막 마을"(docs/expansion/PLAN_D.md, ADR-026 보탬).
## - 눈꽃 마을처럼 상주하지 않는다. 기차에서 내릴 때 짓고, 떠날 때 없앤다(RegionHost).
## - 북쪽(-z) 끝에 기차역(청록 천 지붕)이 있고, 다른 마을로 가는 기차는 이 역에서만 탄다.
## - 광장 한가운데 오아시스 샘(OasisWell)이 물길 등급에 따라 차오르고, 북동쪽 오아시스 못에 물이 찬다.
## 지역 안 좌표: 광장 가운데가 (0, 0), 역 선로가 -z 쪽.

const ID := "desert_town"
const ORIGIN := Vector3(0, 0, -3000)
const RADIUS := 32.0
const WALK_RADIUS := 27.5
const PLAZA_R := 6.0
const STATION_POS := Vector3(0, 0, -24.5)
## 기차에서 내려 서는 자리(역 승강장 앞, 광장 쪽)
const SPAWN := Vector3(0.6, 0, -17.2)
## D3 놀이 자리: 광장 모래 병 선반, 오아시스 못가 물길 잇기, 역 옆 물항아리 연주
const BOTTLE_POS := Vector3(-4.6, 0, -7.0)
const WATERWAY_POS := Vector3(7.2, 0, -7.6)
const JARS_POS := Vector3(5.6, 0, -17.6)
## 배움터 네 곳 자리(facilities.json pos와 같음). 나무·바위를 두지 않는다.
const SPOTS := {"desert_science": Vector3(14.0, 0, 2.5), "desert_math": Vector3(4.5, 0, 14.5),
	"desert_trade": Vector3(-10.5, 0, 11.0), "desert_story": Vector3(-15.0, 0, -4.0)}
## 오아시스 못(북동쪽)
const POOL := Vector3(13.0, 0, -12.5)
const POOL_R := 4.4

var player: PlayerController
var rig: CameraRig
var station: StationGate
var well: OasisWell
var residents := {}
var sites := {}
var plays := {}
var festival: Node3D
var _grade := -1
var _pool_water: MeshInstance3D
var _palms: Node3D
var _sun: DirectionalLight3D


func _init() -> void:
	region_id = ID
	name = "Region_desert_town"


func _ready() -> void:
	position = ORIGIN
	_build_ground()
	_build_plaza()
	_build_scenery()
	_build_pool()
	_build_sites()
	_build_plays()
	_build_people()
	station = StationGate.new()
	station.setup(ID, "desert")
	station.position = STATION_POS
	add_child(station)
	_sun = DirectionalLight3D.new()
	_sun.rotation_degrees = Vector3(-55, -30, 0)
	_sun.light_energy = 0.95
	_sun.light_color = Color("#fff1d6")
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
	Audio.step_sound = "sand_step"
	if player:
		player.rotation.y = 0.0   # 광장 쪽(+z)을 본다


func on_exit() -> void:
	super.on_exit()
	Audio.step_sound = "step"


# ================================================================ 땅

static func ground_kind(p: Vector2) -> String:
	var r := p.length()
	if r > RADIUS + 0.5:
		return ""
	if r <= PLAZA_R:
		return "plaza"
	if p.distance_to(Vector2(POOL.x, POOL.z)) <= POOL_R + 1.2:
		return "shore"
	if r <= PLAZA_R + 0.8:
		return "rim"
	if absf(p.x) <= 1.6 and p.y < 0.0 and p.y > STATION_POS.z + 4.0:
		return "path"
	# 3.10.1: 광장에서 배움터 네 곳으로 가는 흙길(땅을 구역으로 나눠 길이 보이게)
	for k in SPOTS.keys():
		var sp: Vector3 = SPOTS[k]
		var to := Vector2(sp.x, sp.z)
		if r > PLAZA_R and to.distance_to(p) > 3.0 and Geometry2D.get_closest_point_to_segment(p, Vector2.ZERO, to).distance_to(p) <= 1.3:
			return "path"
	return "sand"


static func ground_color(kind: String) -> Color:
	match kind:
		"plaza":
			return Color("#d9c6a3")
		"rim":
			return Color("#b78756")
		"path":
			return Color("#cf9d63")
		"shore":
			return Color("#c4ad7c")
	return Color("#ebcd92")


## 3.10.1 모래 땅 색: 바람에 쓸린 모래 물결처럼 밝고 진한 띠가 넓게 번진다
static func sand_tint(p: Vector2) -> Color:
	var base := ground_color("sand")
	var u := sin(p.x * 0.16 + p.y * 0.07 + 0.4) + 0.6 * cos(p.y * 0.21 - 1.1)
	if u > 0.7:
		return base.lerp(Color("#f2dbaa"), clampf((u - 0.7) * 0.8, 0.0, 1.0))
	if u < -0.6:
		return base.lerp(Color("#d9b479"), clampf((-u - 0.6) * 0.8, 0.0, 1.0))
	return base


func _build_ground() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261231
	# 3.10.1: 광장·둘레는 깎은 돌판(모서리 깎음 큼), 모래·길은 거의 평평한 타일로 따로 그려 구역이 보이게
	var stone_x: Array = []
	var stone_c: Array = []
	var flat_x: Array = []
	var flat_c: Array = []
	var cells := int(RADIUS / 2.0) + 1
	for gz in range(-cells, cells):
		for gx in range(-cells, cells):
			var c := Vector2(gx * 2.0 + 1.0, gz * 2.0 + 1.0)
			var kind := ground_kind(c)
			if kind == "":
				continue
			var j := rng.randf_range(-0.025, 0.025)
			var col := sand_tint(c) if kind == "sand" else ground_color(kind)
			col = col.lightened(j) if j > 0.0 else col.darkened(-j)
			if kind in ["plaza", "rim"]:
				stone_x.append(Transform3D(Basis.IDENTITY, Vector3(c.x, 0, c.y)))
				stone_c.append(col)
			else:
				flat_x.append(Transform3D(Basis.IDENTITY, Vector3(c.x, 0, c.y)))
				flat_c.append(col)
	var tiles := MeshKit.multimesh(BlockKit.tile_mesh(2.0, 0.5, 0.03), flat_x, flat_c)
	tiles.material_override = BlockKit.plastic_glow_vc()
	tiles.name = "SandTiles"
	add_child(tiles)
	var stones := MeshKit.multimesh(BlockKit.tile_mesh(2.0, 0.5, 0.12), stone_x, stone_c)
	stones.material_override = BlockKit.plastic_glow_vc()
	stones.name = "PlazaStones"
	add_child(stones)
	var under := MeshKit.cylinder(70.0, 0.1, Color("#e6cb94"), Vector3(0, -0.16, 0), -1.0, 40)
	under.name = "SandUnder"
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
	well = OasisWell.new()
	add_child(well)
	MeshKit.static_box(self, Vector3(4.8, 2.0, 4.8), Vector3(0, 1.0, 0))
	var n := Node3D.new()
	# 광장 둘레 등불 기둥 네 개
	for k in 4:
		var a := TAU * float(k) / 4.0 + PI / 4.0
		var lp := Vector3(sin(a), 0, cos(a)) * (PLAZA_R + 0.4)
		n.add_child(MeshKit.box(Vector3(0.2, 2.6, 0.2), Color("#6d4c41"), lp + Vector3(0, 1.3, 0)))
		n.add_child(MeshKit.box(Vector3(0.46, 0.56, 0.46), Color("#ffcc80"), lp + Vector3(0, 2.85, 0), 0.8))
		n.add_child(MeshKit.cone(0.38, 0.32, Color("#26a69a"), lp + Vector3(0, 3.3, 0), 6))
	add_child(BlockKit.bake_blocks(n))


## 경치: 바깥 모래 언덕 고리, 선인장, 바위, 대추야자 나무, 낮은 흙담, 멀리 큰 모래 언덕. 한 덩어리로 굽는다.
func _build_scenery() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261232
	var n := Node3D.new()
	var placed := 0
	var guard := 0
	# 바깥 고리: 선인장과 둥근 모래 둔덕
	while placed < 40 and guard < 900:
		guard += 1
		var a := rng.randf() * TAU
		var r := rng.randf_range(23.0, 33.0)
		var p := Vector3(cos(a), 0, sin(a)) * r
		if not clear_spot(p, 2.4):
			continue
		if rng.randf() < 0.55:
			TrainRideRegion.cactus(n, p, rng.randf_range(0.9, 1.4))
		else:
			var dune := MeshKit.sphere(rng.randf_range(1.6, 2.6), Color("#e8c992").darkened(rng.randf_range(0.0, 0.06)), p, 0.0, 12)
			dune.scale = Vector3(1.6, 0.45, 1.1)
			dune.rotation.y = rng.randf() * TAU
			n.add_child(dune)
		placed += 1
	# 안쪽: 바위와 작은 선인장
	guard = 0
	placed = 0
	while placed < 16 and guard < 600:
		guard += 1
		var p2 := Vector3(rng.randf_range(-24.0, 24.0), 0, rng.randf_range(-24.0, 24.0))
		if p2.length() > RADIUS - 2.0 or p2.length() < PLAZA_R + 2.5 or not clear_spot(p2, 1.8):
			continue
		if rng.randf() < 0.5:
			var w := rng.randf_range(0.7, 1.3)
			var rock := MeshKit.box(Vector3(w * 1.4, w * 0.8, w * 1.1), Color("#c8915a").darkened(rng.randf_range(0.0, 0.1)), p2 + Vector3(0, w * 0.35, 0))
			rock.rotation.y = rng.randf() * TAU
			n.add_child(rock)
		else:
			TrainRideRegion.cactus(n, p2, rng.randf_range(0.6, 0.9))
		placed += 1
	# 낮은 흙담(역 선로 자리는 비움)
	for k in 56:
		var a := TAU * float(k) / 56.0
		var fp := Vector3(cos(a), 0, sin(a)) * (RADIUS + 1.2)
		if fp.z < STATION_POS.z + 5.0 and absf(fp.x) < 17.5:
			continue
		var wall := MeshKit.box(Vector3(3.3, 0.8, 0.5), Color("#d6b27e"), fp + Vector3(0, 0.4, 0))
		wall.rotation.y = -a + PI / 2.0
		n.add_child(wall)
	# 멀리 큰 모래 언덕
	for k in 18:
		var a := TAU * float(k) / 18.0 + 0.1
		var hp := Vector3(cos(a), 0, sin(a)) * rng.randf_range(44.0, 56.0)
		var big := MeshKit.sphere(rng.randf_range(7.0, 11.0), Color("#e3bf83"), hp + Vector3(0, -1.5, 0), 0.0, 14)
		big.scale = Vector3(1.8, 0.6, 1.0)
		big.rotation.y = -a
		n.add_child(big)
	add_child(BlockKit.bake_blocks(n))


## 대추야자 나무: 굵은 줄기 마디 + 잎 여섯 장(블록, 새로 그린 모양)
static func palm(n: Node3D, p: Vector3, sc: float) -> void:
	var trunk := Color("#8d6e63")
	for k in 5:
		n.add_child(MeshKit.cylinder(0.2 * sc, 0.6 * sc, trunk.darkened(0.05 * float(k % 2)), p + Vector3(0.05 * float(k) * sc, (0.3 + 0.6 * float(k)) * sc, 0), 0.18 * sc, 8))
	var top := p + Vector3(0.25 * sc, 3.1 * sc, 0)
	for k in 6:
		var a := TAU * float(k) / 6.0
		var leaf := MeshKit.box(Vector3(1.8 * sc, 0.08, 0.45 * sc), Color("#43a047").darkened(0.06 * float(k % 2)), top + Vector3(cos(a), -0.3, sin(a)) * 0.8 * sc)
		leaf.rotation.y = -a
		leaf.rotation.z = -0.35
		n.add_child(leaf)
	n.add_child(MeshKit.sphere(0.25 * sc, Color("#6d4c41"), top, 0.0, 8))


## 오아시스 못: 둘레 돌 + 물(물길 등급 1부터) + 대추야자(등급마다 늘어남)
func _build_pool() -> void:
	var n := Node3D.new()
	for k in 12:
		var a := TAU * float(k) / 12.0
		n.add_child(MeshKit.box(Vector3(0.8, 0.4, 0.7), Color("#b8946a"), POOL + Vector3(cos(a), 0, sin(a)) * (POOL_R + 0.4) + Vector3(0, 0.2, 0)))
	n.add_child(MeshKit.cylinder(POOL_R, 0.12, Color("#c9a77c"), POOL + Vector3(0, -0.02, 0), -1.0, 24))
	add_child(BlockKit.bake_blocks(n))
	_pool_water = MeshInstance3D.new()
	_pool_water.name = "PoolWater"
	_pool_water.mesh = MeshKit.cylinder_mesh(POOL_R - 0.2, 0.08, -1.0, 24)
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.22, 0.66, 0.82, 0.88)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.roughness = 0.05
	m.metallic = 0.25
	m.emission_enabled = true
	m.emission = Color("#7fe3f0")
	m.emission_energy_multiplier = 0.2
	_pool_water.material_override = m
	_pool_water.position = POOL + Vector3(0, 0.1, 0)
	add_child(_pool_water)


func _set_pool(level: int) -> void:
	_pool_water.visible = level >= 1
	_pool_water.scale = Vector3.ONE * [0.4, 0.6, 0.85, 1.0][level]
	if _palms:
		_palms.queue_free()
		_palms = null
	var count: int = [1, 2, 4, 6][level]
	var n := Node3D.new()
	for k in count:
		var a := TAU * float(k) / 6.0 + 0.5
		palm(n, POOL + Vector3(cos(a), 0, sin(a)) * (POOL_R + 1.6), 1.0 if level >= 1 or k > 0 else 0.7)
	_palms = BlockKit.bake_blocks(n)
	_palms.name = "Palms"
	add_child(_palms)


## 길·광장·역·배움터 자리·못·놀이 자리와 겹치지 않는 곳인지.
static func clear_spot(p: Vector3, gap: float) -> bool:
	var flat := Vector2(p.x, p.z)
	if flat.length() > RADIUS + 3.5:
		return false
	if flat.length() < PLAZA_R + gap:
		return false
	if absf(p.x) < 2.0 + gap and p.z < 0.0 and p.z > STATION_POS.z:
		return false
	if ground_kind(flat) == "path":   # 3.10.1 배움터 흙길 위에는 두지 않음
		return false
	if p.z < STATION_POS.z + 6.0 + gap and absf(p.x) < 17.0 + gap:
		return false
	for k in SPOTS.keys():
		if (SPOTS[k] as Vector3).distance_to(p) < 5.5 + gap:
			return false
	if p.distance_to(POOL) < POOL_R + 2.4 + gap:
		return false
	for q in [BOTTLE_POS, WATERWAY_POS, JARS_POS]:
		if p.distance_to(q) < 2.8 + gap:
			return false
	for sc in festival_spots():
		if p.distance_to(sc["pos"]) < 1.8 + gap:
			return false
	return true


func _build_sites() -> void:
	for f in TownTravel.town_facilities(ID):
		var site := DesertSite.new()
		site.setup(f)
		add_child(site)
		sites[String(f["id"])] = site
	EventBus.facility_stage_changed.connect(_on_stage_changed)


## D3 놀이 자리: 광장 모래 병 선반, 못가 물길, 역 옆 물항아리. 모두 광장 쪽을 본다.
func _build_plays() -> void:
	for kd in ["bottle", "waterway", "jars"]:
		var sp := DesertPlaySpot.new()
		var pos: Vector3 = {"bottle": BOTTLE_POS, "waterway": WATERWAY_POS, "jars": JARS_POS}[kd]
		sp.setup(kd, pos, atan2(-pos.x, -pos.z) if kd != "jars" else 0.0)
		add_child(sp)
		plays[kd] = sp


func _on_stage_changed(fid: String, _stage: int) -> void:
	if sites.has(fid):
		refresh_progress(true)


## 배움터 단계와 물길 등급을 다시 그린다. tell이면 등급이 오를 때 알림을 띄운다.
func refresh_progress(tell: bool) -> void:
	for fid in sites.keys():
		(sites[fid] as DesertSite).set_stage(Progression.facility_stage(fid) if Game.has_profile() else 0)
	var w := TownTravel.warmth(ID)
	var lvl := maxi(int(w["index"]), 3 if TownTravel.festival_open(ID) else 0)
	well.set_level(lvl)
	_set_pool(lvl)
	if tell and _grade >= 0 and int(w["index"]) > _grade:
		EventBus.toast.emit("사막 마을이 %s이 되었어요!" % w["name"], "level")
	_grade = int(w["index"])
	_on_festival_check()


## D4 오아시스 축제: 물길 등급 3(배움터 넷 모두 1단계 이상·합 8 이상)이면 열리고, 한 번 열리면 계속.
func _on_festival_check() -> void:
	if not TownTravel.festival_open(ID):
		return
	if festival == null:
		festival = build_festival()
		add_child(festival)
	# 처음 열린 순간: 기록·업적 통계·축제 곡·안내 낙타 이야기(한 번만)
	if TownTravel.mark(ID, "festival"):
		Game.add_stat("desert_festivals")
		Audio.play_scene(Audio.scene_for_region(ID))
		EventBus.toast.emit("오아시스 축제가 열렸어요!", "level")
		EventBus.town_story.emit.call_deferred(ID, TownTravel.guide_of(ID), "festival")


const BARAM_POS := Vector3(3.0, 0, 3.8)


static func festival_spots() -> Array:
	return [{"kind": "camel", "pos": Vector3(6.5, 0, 5.5)}, {"kind": "lantern", "pos": Vector3(-2.2, 0, 8.4)},
		{"kind": "hourglass", "pos": Vector3(-8.4, 0, 2.2)}]


## D4 축제 장식: 광장 둘레 색 천 깃발 줄, 모래 조각 셋(낙타·등불·모래시계, 새로 만든 모양), 친구가 된 바람이.
func build_festival() -> Node3D:
	var root := Node3D.new()
	root.name = "Festival"
	var n := Node3D.new()
	var cols := [Color("#ef5350"), Color("#ffb300"), Color("#26a69a"), Color("#ab47bc"), Color("#42a5f5")]
	var ring := PLAZA_R + 0.4
	for k in 24:
		var a := TAU * float(k) / 24.0
		var p := Vector3(sin(a), 0, cos(a)) * ring + Vector3(0, 2.6 - 0.2 * absf(sin(a * 2.0)), 0)
		var flag := MeshKit.prism(Vector3(0.34, 0.38, 0.04), cols[k % cols.size()], p)
		flag.rotation.y = -a
		flag.rotation.z = PI
		n.add_child(flag)
		var a2 := TAU * float(k + 1) / 24.0
		var p2 := Vector3(sin(a2), 0, cos(a2)) * ring + Vector3(0, 2.6 - 0.2 * absf(sin(a2 * 2.0)), 0)
		var cord := MeshKit.box(Vector3(0.04, 0.04, p.distance_to(p2)), Color("#5d4037"), (p + p2) * 0.5 + Vector3(0, 0.2, 0))
		cord.look_at_from_position(cord.position, p2 + Vector3(0, 0.2, 0), Vector3.UP)
		n.add_child(cord)
	var sand := Color("#e8c48a")
	for sc in festival_spots():
		var c: Vector3 = sc["pos"]
		n.add_child(MeshKit.box(Vector3(1.7, 0.35, 1.7), Color("#c9a06a"), c + Vector3(0, 0.18, 0)))
		match String(sc["kind"]):
			"camel":
				var cam := SnowResident.camel_model()
				cam.position = c + Vector3(0, 0.35, 0)
				cam.rotation.y = -PI / 4.0
				n.add_child(cam)
			"lantern":
				n.add_child(MeshKit.box(Vector3(0.9, 1.1, 0.9), sand, c + Vector3(0, 0.9, 0)))
				n.add_child(MeshKit.box(Vector3(0.6, 0.7, 0.95), Color("#ffcc80"), c + Vector3(0, 0.95, 0), 0.9))
				n.add_child(MeshKit.cone(0.75, 0.6, sand.darkened(0.08), c + Vector3(0, 1.75, 0), 8))
				n.add_child(MeshKit.sphere(0.12, Color("#ffb300"), c + Vector3(0, 2.1, 0), 0.6, 8))
			_:
				n.add_child(MeshKit.box(Vector3(1.0, 0.15, 1.0), Color("#8d6e63"), c + Vector3(0, 0.42, 0)))
				n.add_child(MeshKit.box(Vector3(1.0, 0.15, 1.0), Color("#8d6e63"), c + Vector3(0, 2.0, 0)))
				n.add_child(MeshKit.cone(0.45, 0.7, sand, c + Vector3(0, 0.85, 0), 10))
				var top := MeshKit.cone(0.45, 0.7, Color("#fff3e0"), c + Vector3(0, 1.57, 0), 10)
				top.rotation.x = PI
				n.add_child(top)
				for k in 4:
					var a := TAU * float(k) / 4.0 + PI / 4.0
					n.add_child(MeshKit.box(Vector3(0.08, 1.5, 0.08), Color("#6d4c41"), c + Vector3(cos(a) * 0.5, 1.2, sin(a) * 0.5)))
		MeshKit.static_box(root, Vector3(1.5, 2.0, 1.5), c + Vector3(0, 1.0, 0))
	root.add_child(BlockKit.bake_blocks(n))
	var baram := baram_model()
	baram.name = "Baram"
	baram.position = BARAM_POS
	baram.rotation.y = PI / 4.0
	root.add_child(baram)
	var tag := MeshKit.name_tag("바람이", 34, Color.WHITE, Color("#2e7d73"))
	tag.position = BARAM_POS + Vector3(0, 2.7, 0)
	root.add_child(tag)
	return root


## 친구가 된 바람 아이 바람이(새로 만든 모양): 겹겹 바람 고리 몸 + 둥근 얼굴 + 작은 망토.
static func baram_model() -> Node3D:
	var n := Node3D.new()
	var wind := Color("#b2ebf2")
	for k in 4:
		var r := 0.55 - 0.09 * float(k)
		var ring := MeshKit.cylinder(r, 0.16, wind.darkened(0.05 * float(k)), Vector3(0.06 * sin(float(k) * 1.7), 0.35 + 0.28 * float(k), 0), r * 0.85, 14)
		n.add_child(ring)
	n.add_child(MeshKit.sphere(0.42, Color("#e0f7fa"), Vector3(0, 1.75, 0), 0.0, 14))
	for ex in [-0.15, 0.15]:
		n.add_child(MeshKit.box(Vector3(0.08, 0.12, 0.04), Color("#2b2b3a"), Vector3(ex, 1.8, 0.4)))
	n.add_child(MeshKit.box(Vector3(0.16, 0.04, 0.04), Color("#e57373"), Vector3(0, 1.64, 0.41)))
	for side in [-1.0, 1.0]:
		var swirl := MeshKit.box(Vector3(0.5, 0.06, 0.12), Color("#80deea"), Vector3(side * 0.55, 1.95, 0))
		swirl.rotation.z = side * 0.5
		n.add_child(swirl)
	n.add_child(MeshKit.box(Vector3(0.7, 0.5, 0.06), Color("#26a69a"), Vector3(0, 1.35, -0.42)))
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
	var img := MinimapMath.new_base(b, MAP_PPU, Color("#dcc59a"))
	MinimapMath.disc(img, b, MAP_PPU, Vector2.ZERO, RADIUS, ground_color("sand"))
	MinimapMath.segment(img, b, MAP_PPU, Vector2(0, -PLAZA_R), Vector2(0, STATION_POS.z + 4.0), 3.2, ground_color("path"))
	MinimapMath.box(img, b, MAP_PPU, Vector2(0, STATION_POS.z), Vector2(30, 2.8), Color("#a89070"))
	MinimapMath.disc(img, b, MAP_PPU, Vector2(POOL.x, POOL.z), POOL_R + 1.2, ground_color("shore"))
	MinimapMath.disc(img, b, MAP_PPU, Vector2(POOL.x, POOL.z), POOL_R - 0.2, Color("#5bb8d4"))
	MinimapMath.disc(img, b, MAP_PPU, Vector2.ZERO, PLAZA_R + 0.8, ground_color("rim"))
	MinimapMath.disc(img, b, MAP_PPU, Vector2.ZERO, PLAZA_R, ground_color("plaza"))
	_map_tex = ImageTexture.create_from_image(img)
	return _map_tex


func minimap_points() -> Array:
	var pts: Array = []
	pts.append({"id": "plaza", "pos": Vector2.ZERO, "icon": "plaza", "color": Color("#26a69a"), "label": "오아시스 샘"})
	pts.append({"id": "pool", "pos": Vector2(POOL.x, POOL.z), "icon": "marker", "color": Color("#5bb8d4"), "label": "오아시스 못"})
	for f in TownTravel.town_facilities(ID):
		var fp: Array = f.get("pos", [0, 0])
		pts.append({"id": String(f["id"]), "pos": Vector2(float(fp[0]), float(fp[1])), "icon": "facility",
			"color": Color(String(f.get("color", "#888888"))), "label": String(f["name"])})
	var sp := STATION_POS + Vector3(0, 0, 3.0)
	pts.append({"id": "station", "pos": Vector2(sp.x, sp.z), "icon": "gate", "color": Color("#26a69a"), "label": "기차역"})
	for k in plays.keys():
		var pp: Vector3 = (plays[k] as Node3D).position
		pts.append({"id": String(k), "pos": Vector2(pp.x, pp.z), "icon": "marker", "color": Color("#ef8a3a"), "label": String((plays[k] as Node3D).call("title"))})
	return pts


func minimap_info() -> Dictionary:
	return {"title": String(Content.town(ID).get("name", "사막 마을")), "bounds": MAP_BOUNDS, "tex": _map_base(),
		"bg": Color("#dcc59a"), "span": 34.0, "points": minimap_points(), "legend": "● 배움터·오아시스 샘   ▲ 기차역   ◆ 못·놀이 자리"}
