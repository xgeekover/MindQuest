class_name CaveTownRegion
extends RegionBase
## U: 일곱 번째 마을 "땅속 마을"(docs/expansion/PLAN_U.md, ADR-026 보탬).
## - 커다란 동굴 속 마을. 마인드 타운 지하철역에서 지하터널 열차로만 오간다(towns.json travel "tunnel", port "town", TunnelRideRegion).
## - 다른 마을처럼 상주하지 않는다. 열차에서 내릴 때 짓고, 떠날 때 없앤다(RegionHost).
## - 북쪽(-z) 끝에 역(TunnelDock "cave"). 광장 한가운데 빛샘(LightSpring)이 빛 등급에 따라 다시 솟는다.
## - 둘레에 광물 여덟과 샘 셋(CaveDiscovery)을 살펴보고, 꾸미기 자리 여덟 곳(CloudDecorSpot)에 땅속 소품을 놓는다.
## - 등불 빛은 진짜 조명 대신 바닥에 번지는 빛 판(CaveKit.light_pools)으로 그려 느린 PC에서도 가볍다.
## 지역 안 좌표: 광장 가운데가 (0, 0), 역이 -z 쪽.

const ID := "cave_town"
const ORIGIN := Vector3(0, 0, -8000)
const RADIUS := 32.0
const WALK_RADIUS := 27.5
const PLAZA_R := 6.0
const STATION_POS := Vector3(0, 0, -22.5)
## 열차에서 내려 서는 자리(역 앞, 광장 쪽)
const SPAWN := Vector3(0.6, 0, -15.6)
## 배움터 네 곳 자리(facilities.json pos와 같음)
const SPOTS := {"cv_science": Vector3(15.5, 0, 3.0), "cv_math": Vector3(5.0, 0, 16.0),
	"cv_society": Vector3(-12.0, 0, 12.5), "cv_story": Vector3(-16.5, 0, -4.5)}
## 꾸미기 자리 여덟 곳
const DECOR_SLOTS := [Vector3(3.4, 0, 8.3), Vector3(-6.4, 0, 6.4), Vector3(-8.3, 0, -3.4), Vector3(8.3, 0, -3.4),
	Vector3(-2.6, 0, 12.7), Vector3(-7.2, 0, -10.8), Vector3(7.3, 0, -10.8), Vector3(10.8, 0, -7.2)]
## 관찰 자리: 광물 여덟·샘 셋
const DISCOVERIES := {"quartz": Vector3(11.3, 0, -19.5), "amethyst": Vector3(18.6, 0, -13.0), "pyrite": Vector3(21.9, 0, -5.0),
	"halite": Vector3(-3.7, 0, 21.4), "magnetite": Vector3(-20.6, 0, 9.6), "fluorite": Vector3(-22.6, 0, 1.0),
	"calcite": Vector3(-18.6, 0, -12.9), "talc": Vector3(-11.9, 0, -19.0),
	"clear": Vector3(21.6, 0, 9.6), "hot": Vector3(14.2, 0, 18.2), "lake": Vector3(3.5, 0, 24.6)}
## 가장자리 밖으로 이어지는 땅속 호수
const LAKE_C := Vector3(4.9, 0, 35.0)
const LAKE_R := 9.6
const BACK := Color("#2b2140")
const CAVE_WALLS := [Color("#6b5a7c"), Color("#5d4f74"), Color("#7a6786"), Color("#54476e")]

var player: PlayerController
var rig: CameraRig
var station: TunnelDock
var spring: LightSpring
var residents := {}
var sites := {}
var discoveries := {}
var decor_spots: Array = []
var walls: Array = []
## 가운데 고리의 큰 버섯·수정 자리(시험용)
var big_spots: Array = []
var festival: Node3D
var env: Environment
var _parade: Node3D
var _grade := -1
var _sun: DirectionalLight3D


func _init() -> void:
	region_id = ID
	name = "Region_cave_town"


func _ready() -> void:
	position = ORIGIN
	_build_ground()
	_build_plaza()
	_build_walls()
	_build_scenery()
	_build_lake()
	_build_sites()
	_build_discoveries()
	_build_decor()
	_build_people()
	_build_lights()
	station = TunnelDock.new()
	station.setup(ID, "cave")
	station.position = STATION_POS
	add_child(station)
	_sun = DirectionalLight3D.new()
	_sun.rotation_degrees = Vector3(-58, -30, 0)
	_sun.light_energy = 0.84
	_sun.light_color = Color("#ffe9cb")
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


## 동굴 속 빛: 짙은 보랏빛 바탕, 밝은 연보라 주변광(어둡고 무섭지 않게), 하늘 반사 없음.
static func build_env() -> Environment:
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = BACK
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("#e2d2f2")
	e.ambient_light_energy = 0.5
	e.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	e.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	e.tonemap_exposure = 1.0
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
	Audio.step_sound = "cave_step"
	if rig and rig.camera and rig.camera.environment != env:
		rig.camera.environment = env
	if player:
		player.rotation.y = 0.0   # 광장 쪽(+z)을 본다


func on_exit() -> void:
	super.on_exit()
	Audio.step_sound = "step"


func _process(delta: float) -> void:
	_update_walls()
	if _parade and not Settings.reduce_motion:
		_parade.rotation.y += delta * 0.22
		var i := 0
		for c in _parade.get_children():
			(c as Node3D).position.y = absf(sin(Time.get_ticks_msec() * 0.006 + float(i) * 1.3)) * 0.16
			i += 1


# ================================================================ 땅

static func ground_kind(p: Vector2) -> String:
	var r := p.length()
	if r > RADIUS + 0.5:
		return ""
	if r <= PLAZA_R:
		return "plaza"
	if r <= PLAZA_R + 0.8:
		return "rim"
	if absf(p.x) <= 1.6 and p.y < 0.0 and p.y > STATION_POS.z + 5.0:
		return "path"
	for k in SPOTS.keys():
		var s := Vector2((SPOTS[k] as Vector3).x, (SPOTS[k] as Vector3).z)
		if Geometry2D.get_closest_point_to_segment(p, Vector2.ZERO, s * 0.82).distance_to(p) <= 1.25:
			return "path"
	return "stone"


static func ground_color(kind: String) -> Color:
	match kind:
		"plaza":
			return Color("#c9b6cf")
		"rim":
			return Color("#8f79a8")
		"path":
			return Color("#e2c79c")
	return Color("#a693a6")


## 돌바닥 색: 이끼 낀 풀빛·푸른 돌·붉은 흙 얼룩이 넓게 번진다.
static func stone_tint(p: Vector2) -> Color:
	var base := ground_color("stone")
	var u := sin(p.x * 0.19 + 0.8) + cos(p.y * 0.17 - p.x * 0.06)
	var v := sin(p.y * 0.14 + 2.1) + cos(p.x * 0.12 + p.y * 0.08)
	if u > 0.7:
		return base.lerp(Color("#8bb37d"), clampf((u - 0.7) * 0.9, 0.0, 0.75))
	if v > 0.6:
		return base.lerp(Color("#7f93c0"), clampf((v - 0.6) * 0.8, 0.0, 0.7))
	if u < -0.8:
		return base.lerp(Color("#c4977a"), clampf((-u - 0.8) * 0.9, 0.0, 0.7))
	return base


func _build_ground() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 20270601
	var xs: Array = []
	var cs: Array = []
	var cells := int(RADIUS / 2.0) + 1
	for gz in range(-cells, cells):
		for gx in range(-cells, cells):
			var c := Vector2(gx * 2.0 + 1.0, gz * 2.0 + 1.0)
			var kind := ground_kind(c)
			if kind == "" or Vector2(LAKE_C.x, LAKE_C.z).distance_to(c) < LAKE_R - 1.0:
				continue
			var col := stone_tint(c) if kind == "stone" else ground_color(kind)
			var j := rng.randf_range(-0.045, 0.03)
			xs.append(Transform3D(Basis.IDENTITY, Vector3(c.x, 0, c.y)))
			cs.append(col.lightened(j) if j > 0.0 else col.darkened(-j))
	var tiles := MeshKit.multimesh(BlockKit.tile_mesh(2.0, 0.5, 0.012), xs, cs)
	tiles.material_override = BlockKit.plastic_glow_vc()
	tiles.name = "StoneTiles"
	add_child(tiles)
	var body := StaticBody3D.new()
	var cs3 := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(90, 0.4, 90)
	cs3.shape = sh
	body.add_child(cs3)
	body.position = Vector3(0, -0.2, 0)
	add_child(body)
	var n := Node3D.new()
	n.add_child(MeshKit.cylinder(95.0, 0.2, Color("#4b3f61"), Vector3(0, -0.34, 0), -1.0, 40))
	var base := CaveKit.bake(n)
	base.name = "CaveFloor"
	add_child(base)


func _build_plaza() -> void:
	spring = LightSpring.new()
	add_child(spring)
	var n := Node3D.new()
	for k in 8:   # 광장 둘레 등불 기둥(길 네 갈래를 비켜서)
		var a := TAU * float(k) / 8.0 + PI / 8.0
		if k % 2 == 1:
			continue
		CaveKit.lamp_post(n, Vector3(sin(a), 0, cos(a)) * (PLAZA_R + 0.9), a)
	for k in 5:   # 역에서 광장까지 길 양옆 등불
		for sx in [-1.0, 1.0]:
			if k % 2 == 0:
				CaveKit.lamp_post(n, Vector3(sx * 2.2, 0, -8.2 - 2.2 * float(k)), 0.0 if sx > 0.0 else PI)
	var b := CaveKit.bake(n)
	b.name = "PlazaLamps"
	add_child(b)


## 동굴 벽: 둘레를 두르는 낮은 바위 턱 → 그 뒤로 계단처럼 높아지는 바위 기둥과 굴집.
## 안쪽은 낮게 두어 비스듬히 내려다보는 카메라를 가리지 않는다.
func _build_walls() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 20270602
	var rn := Node3D.new()
	for k in 72:   # 가장자리 바위 턱(호수 쪽은 비운다)
		var a := TAU * float(k) / 72.0 + rng.randf_range(-0.02, 0.02)
		var p := Vector3(cos(a), 0, sin(a)) * (RADIUS + rng.randf_range(-0.2, 0.8))
		if p.distance_to(LAKE_C) < LAKE_R + 0.4:
			continue
		CaveKit.rock(rn, p, rng.randf_range(0.9, 1.5), CAVE_WALLS[rng.randi() % 4].lightened(0.08), rng.randf() < 0.3)
	var rim := CaveKit.bake(rn)
	rim.name = "RockRim"
	add_child(rim)
	var bm := CylinderMesh.new()   # 여섯모 바위 기둥 하나를 되풀이해 그린다(그리기 1번)
	bm.top_radius = 0.92
	bm.bottom_radius = 1.0
	bm.height = 1.0
	bm.radial_segments = 6
	bm.rings = 1
	var sec_x: Array = []
	var sec_c: Array = []
	for i in WALL_SECTORS:
		sec_x.append([])
		sec_c.append([])
	for ring in [[35.2, 2.2, 3.2, 52], [38.6, 3.6, 5.6, 48], [43.0, 6.0, 9.0, 44], [49.0, 9.5, 14.5, 40], [57.0, 15.0, 24.0, 38]]:
		var cnt: int = ring[3]
		for k in cnt:
			var a2 := TAU * (float(k) + rng.randf_range(-0.2, 0.2)) / float(cnt)
			var rr: float = float(ring[0]) + rng.randf_range(-0.8, 0.8)
			var p2 := Vector3(cos(a2), 0, sin(a2)) * rr
			var lk := Vector2(p2.x - LAKE_C.x, p2.z - LAKE_C.z).length()
			if lk < LAKE_R + 1.0:
				continue
			var h := rng.randf_range(ring[1], ring[2])
			var si := sector_of(p2)
			var xs: Array = sec_x[si]
			var cs: Array = sec_c[si]
			var w := TAU * rr / float(cnt) * 0.66
			xs.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU) * Basis.from_scale(Vector3(w, h, w)), p2 + Vector3(0, h * 0.5 - 0.4, 0)))
			var c := (CAVE_WALLS[rng.randi() % 4] as Color).darkened(clampf((rr - 34.0) / 90.0, 0.0, 0.4))
			cs.append(c)
			if rng.randf() < 0.45:   # 위에 얹힌 밝은 돌 테
				xs.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU) * Basis.from_scale(Vector3(w * 0.96, 0.35, w * 0.96)), p2 + Vector3(0, h - 0.3, 0)))
				cs.append(c.lerp(Color("#86ab6c"), 0.45) if rr < 45.0 else c.lightened(0.12))
	for i in WALL_SECTORS:   # 칸마다 한 노드: 화면 쪽 벽은 내려다볼 때 감춘다(_update_walls)
		var holder := Node3D.new()
		holder.name = "Wall_%d" % i
		if not (sec_x[i] as Array).is_empty():
			var mm := MeshKit.multimesh(bm, sec_x[i], sec_c[i])
			mm.name = "Pillars"
			holder.add_child(mm)
		add_child(holder)
		walls.append(holder)
	_build_houses()


## 경치: 수정 밭, 버섯 숲, 석순과 돌, 바닥의 작은 수정·버섯·조약돌. 덩어리로 굽는다.
func _build_scenery() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 20270603
	var n := Node3D.new()
	# 가장자리 큰 수정·버섯·석순
	var placed := 0
	var guard := 0
	while placed < 64 and guard < 2600:
		guard += 1
		var a2 := rng.randf() * TAU
		var r := rng.randf_range(23.0, 31.0)
		var p2 := Vector3(cos(a2), 0, sin(a2)) * r
		if not clear_spot(p2, 1.5):
			continue
		var roll := rng.randf()
		if roll < 0.36:
			CaveKit.crystals(n, p2, rng.randf_range(0.8, 1.5), CaveKit.GEMS[rng.randi() % 5], 0.4, placed)
		elif roll < 0.66:
			CaveKit.mushroom_patch(n, p2, rng.randf_range(1.0, 2.5), CaveKit.CAPS[rng.randi() % 4], 0.5)
		elif roll < 0.86:
			CaveKit.stalagmite(n, p2, rng.randf_range(1.2, 2.6), Color("#9b88a5").lerp(Color("#b59a8c"), rng.randf()))
		else:
			CaveKit.rock(n, p2, rng.randf_range(0.6, 1.1), CaveKit.ROCK, true)
		placed += 1
	# 가운데 고리: 나무처럼 큰 버섯과 수정(마을 안쪽이 비어 보이지 않게)
	placed = 0
	guard = 0
	while placed < 20 and guard < 2500:
		guard += 1
		var a4 := rng.randf() * TAU
		var p4 := Vector3(cos(a4), 0, sin(a4)) * rng.randf_range(PLAZA_R + 3.5, 22.0)
		if not clear_spot(p4, 1.3):
			continue
		if placed % 3 < 2:
			CaveKit.mushroom_patch(n, p4, rng.randf_range(1.5, 2.6), CaveKit.CAPS[placed % 4], 0.5)
		else:
			CaveKit.crystals(n, p4, rng.randf_range(0.9, 1.3), CaveKit.GEMS[placed % 5], 0.45, placed + 400)
		big_spots.append(p4)
		MeshKit.static_box(self, Vector3(0.9, 1.6, 0.9), p4 + Vector3(0, 0.8, 0))   # 나무처럼 돌아서 간다
		placed += 1
	# 안쪽 빈 바닥: 작은 버섯·수정 싹·조약돌 무리
	placed = 0
	guard = 0
	while placed < 120 and guard < 5000:
		guard += 1
		var a3 := rng.randf() * TAU
		var r3 := rng.randf_range(PLAZA_R + 2.2, 26.0)
		var p3 := Vector3(cos(a3), 0, sin(a3)) * r3
		if not clear_spot(p3, 0.7):
			continue
		match rng.randi() % 4:
			0:
				CaveKit.mushroom_patch(n, p3, rng.randf_range(0.32, 0.55), CaveKit.CAPS[rng.randi() % 4], 0.6)
			1:
				CaveKit.crystals(n, p3, rng.randf_range(0.28, 0.45), CaveKit.GEMS[rng.randi() % 5], 0.5, placed + 100, 4)
			2:
				for k in 4:
					CaveKit.rock(n, p3 + Vector3(rng.randf_range(-0.7, 0.7), 0, rng.randf_range(-0.7, 0.7)), rng.randf_range(0.12, 0.3), [Color("#a897a8"), Color("#8d8fa8"), Color("#b29a86")][k % 3])
			_:
				for k in 5:   # 이끼 방석
					var ms := MeshKit.sphere(rng.randf_range(0.3, 0.55), Color("#7fae6f").lerp(Color("#a3c97a"), rng.randf()), p3 + Vector3(rng.randf_range(-0.8, 0.8), 0.02, rng.randf_range(-0.8, 0.8)), 0.0, 8)
					ms.scale = Vector3(1.3, 0.28, 1.1)
					n.add_child(ms)
		placed += 1
	var b := CaveKit.bake(n)
	b.name = "Scenery"
	add_child(b)


## 바깥 턱 위 굴집들(친구들이 사는 집). 안쪽을 보고, 벽 칸에 나누어 붙인다.
func _build_houses() -> void:
	var cols := [Color("#ef8354"), Color("#4db6ac"), Color("#9575cd"), Color("#ffb74d"), Color("#e57399"), Color("#64a6e0")]
	for i in HOUSES.size():
		var hs: Array = HOUSES[i]
		var a := deg_to_rad(float(hs[0]))
		var p := Vector3(cos(a), 0, sin(a)) * float(hs[1])
		var hn := Node3D.new()
		CaveKit.burrow(hn, p, atan2(-p.x, -p.z), cols[i % cols.size()], float(hs[2]))
		var b := CaveKit.bake(hn)
		b.name = "House_%d" % i
		(walls[sector_of(p)] as Node3D).add_child(b)


static func sector_of(p: Vector3) -> int:
	return int(fposmod(atan2(p.z, p.x), TAU) / TAU * float(WALL_SECTORS)) % WALL_SECTORS


## 비스듬히 내려다보는 동안에는 카메라 쪽 벽 칸을 감춰 화면 아래를 가리지 않는다.
func _update_walls() -> void:
	if rig == null:
		return
	var y := rig.yaw_radians()
	var to_cam := Vector2(sin(y), cos(y))
	for i in walls.size():
		var a := TAU * (float(i) + 0.5) / float(WALL_SECTORS)
		(walls[i] as Node3D).visible = Vector2(cos(a), sin(a)).dot(to_cam) < 0.35


## 굴집 자리 [각도(+x에서 +z 쪽), 거리, 크기]
const WALL_SECTORS := 24
const HOUSES := [[22.0, 36.0, 1.05], [40.0, 36.5, 1.2], [56.0, 36.0, 0.95], [122.0, 36.0, 1.1], [139.0, 36.5, 1.25], [157.0, 36.0, 1.0],
	[178.0, 36.5, 1.15], [199.0, 36.0, 1.2], [222.0, 36.5, 1.0], [246.0, 36.0, 1.15], [294.0, 36.0, 1.1], [316.0, 36.5, 1.2], [338.0, 36.0, 1.05], [0.0, 36.5, 1.15]]


## 가장자리 밖으로 이어지는 땅속 호수: 물 위 떠 있는 돌, 빛나는 수정 섬, 물가 돌
func _build_lake() -> void:
	var w := CaveKit.water_disc(LAKE_R, LAKE_C + Vector3(0, -0.12, 0), Color("#4cc4e8"), 0.42, 0.9)
	w.name = "Lake"
	add_child(w)
	var rng := RandomNumberGenerator.new()
	rng.seed = 20270604
	var n := Node3D.new()
	n.add_child(MeshKit.cylinder(LAKE_R + 0.2, 0.1, Color("#2f6a8a"), LAKE_C + Vector3(0, -0.24, 0), -1.0, 36))
	for k in 34:
		var a := TAU * float(k) / 34.0
		var p := LAKE_C + Vector3(cos(a), 0, sin(a)) * (LAKE_R + 0.2)
		if p.distance_to(DISCOVERIES["lake"]) < 2.6:
			continue
		CaveKit.rock(n, p, rng.randf_range(0.5, 0.95), CAVE_WALLS[k % 4].lightened(0.14), k % 4 == 0)
		if p.length() < WALK_RADIUS + 1.0:
			MeshKit.static_box(self, Vector3(1.9, 1.6, 1.9), p + Vector3(0, 0.8, 0))   # 물 위로 걸어 들어가지 않게(마루로만)
	for sx in [-1.0, 1.0]:   # 마루 양옆 물가도 바위로 막는다
		var dir := ((DISCOVERIES["lake"] as Vector3) - LAKE_C).normalized().rotated(Vector3.UP, 0.225 * sx)
		var q2 := LAKE_C + dir * (LAKE_R + 0.2)
		CaveKit.rock(n, q2, 0.55, CAVE_WALLS[1].lightened(0.14))
		MeshKit.static_box(self, Vector3(1.6, 1.6, 1.2), q2 + Vector3(0, 0.8, 0))
	CaveKit.rock(n, LAKE_C + Vector3(-1.5, -0.1, 2.0), 1.5, Color("#6f6088"), true)
	CaveKit.crystals(n, LAKE_C + Vector3(-1.5, 0.7, 2.0), 1.7, CaveKit.GEMS[1], 0.7, 301)
	CaveKit.rock(n, LAKE_C + Vector3(4.6, -0.1, -0.5), 0.9, Color("#6f6088"), true)
	CaveKit.mushroom_patch(n, LAKE_C + Vector3(4.6, 0.4, -0.5), 1.0, CaveKit.CAPS[0], 0.8)
	for k in 7:   # 물 위 빛나는 잎배
		var q := LAKE_C + Vector3(rng.randf_range(-6.0, 6.0), -0.06, rng.randf_range(-5.0, 6.0))
		var leaf := MeshKit.sphere(0.5, Color("#6fcf9a"), q, 0.15, 12)
		leaf.scale = Vector3(1.2, 0.08, 1.0)
		n.add_child(leaf)
		n.add_child(MeshKit.sphere(0.13, Color("#fff0b0"), q + Vector3(0, 0.12, 0), 1.2, 8))
	var b := CaveKit.bake(n)
	b.name = "LakeShore"
	add_child(b)


## 번지는 불빛: 등불·집 창·수정·버섯 아래 바닥, 광장으로 내려오는 빛기둥, 떠다니는 반딧불
func _build_lights() -> void:
	var warm := Color(1.0, 0.76, 0.42, 0.42)
	var pools: Array = []
	for k in 4:
		var a := TAU * float(k * 2) / 8.0 + PI / 8.0
		pools.append([Vector3(sin(a), 0, cos(a)) * (PLAZA_R + 0.9), 3.4, warm])
	for k in [0, 2, 4]:
		for sx in [-1.0, 1.0]:
			pools.append([Vector3(sx * 2.4, 0, -8.2 - 2.2 * float(k)), 2.6, warm])
	for hs in HOUSES:
		var a2 := deg_to_rad(float(hs[0]))
		pools.append([Vector3(cos(a2), 0, sin(a2)) * (float(hs[1]) - 3.6), 3.6, warm])
	for id in DISCOVERIES.keys():
		var c := Color(0.45, 0.75, 1.0, 0.34) if id in CaveDiscovery.SPRINGS else Color(0.75, 0.55, 1.0, 0.36)
		pools.append([DISCOVERIES[id], 3.6 if id in CaveDiscovery.SPRINGS else 2.8, c])
	for fid in SPOTS.keys():
		var s: Vector3 = SPOTS[fid]
		pools.append([s - s.normalized() * 3.0, 4.2, warm])
	pools.append([LAKE_C, 13.5, Color(0.3, 0.72, 0.95, 0.4)])
	add_child(CaveKit.light_pools(pools, 0.035))
	var shaft := CaveKit.light_shaft(5.5, 26.0, Color("#fff0c4"), 0.26)
	shaft.position += Vector3(0, 0.05, 0)
	add_child(shaft)
	var sun_spot := CaveKit.light_pools([[Vector3.ZERO, 8.5, Color(1.0, 0.92, 0.66, 0.13)]], 0.06)
	sun_spot.name = "SunSpot"
	add_child(sun_spot)
	if not Settings.reduce_motion:
		add_child(CaveKit.motes(24.0, 5.0, 70, Color("#ffeaa0")))


func _build_sites() -> void:
	for f in TownTravel.town_facilities(ID):
		var site := CaveSite.new()
		site.setup(f)
		add_child(site)
		sites[String(f["id"])] = site
	EventBus.facility_stage_changed.connect(_on_stage_changed)


func _build_discoveries() -> void:
	for id in DISCOVERIES.keys():
		var d := CaveDiscovery.new()
		d.setup(id, DISCOVERIES[id])
		add_child(d)
		discoveries[id] = d


func _build_decor() -> void:
	for i in DECOR_SLOTS.size():
		var sp := CloudDecorSpot.new()
		sp.setup(i, DECOR_SLOTS[i], ID)
		add_child(sp)
		decor_spots.append(sp)


func _build_people() -> void:
	for pd in Content.town(ID).get("people", []):
		var r := SnowResident.new()
		r.setup(ID, pd)
		add_child(r)
		residents[String(pd["id"])] = r


## 길·광장·역·배움터·관찰 자리·꾸미기 자리·축제 자리와 겹치지 않는 곳인지.
static func clear_spot(p: Vector3, gap: float) -> bool:
	var flat := Vector2(p.x, p.z)
	if flat.length() > RADIUS + 0.5 or flat.length() < PLAZA_R + 1.0 + gap:
		return false
	if ground_kind(flat) == "path" or (absf(p.x) < 3.0 + gap and p.z < 0.0):
		return false
	if p.distance_to(STATION_POS) < 6.0 + gap:
		return false
	if Vector2(p.x - LAKE_C.x, p.z - LAKE_C.z).length() < LAKE_R + 0.8 + gap:
		return false
	for k in SPOTS.keys():
		var s: Vector3 = SPOTS[k]
		if s.distance_to(p) < 5.0 + gap:
			return false
		if Geometry2D.get_closest_point_to_segment(flat, Vector2.ZERO, Vector2(s.x, s.z)).distance_to(flat) < 1.6 + gap:
			return false
	for k in DISCOVERIES.keys():
		if (DISCOVERIES[k] as Vector3).distance_to(p) < (3.3 if k in CaveDiscovery.SPRINGS else 2.4) + gap:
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


# ================================================================ 진행과 축제

func _on_stage_changed(fid: String, _stage: int) -> void:
	if sites.has(fid):
		refresh_progress(true)


## 배움터 단계와 빛샘 등급을 다시 그린다. tell이면 등급이 오를 때 알림을 띄운다.
func refresh_progress(tell: bool) -> void:
	for fid in sites.keys():
		(sites[fid] as CaveSite).set_stage(Progression.facility_stage(fid) if Game.has_profile() else 0)
	var w := TownTravel.warmth(ID)
	spring.set_level(maxi(int(w["index"]), 3 if TownTravel.festival_open(ID) else 0))
	if tell and _grade >= 0 and int(w["index"]) > _grade:
		EventBus.toast.emit("땅속 마을이 %s이 되었어요!" % w["name"], "level")
	_grade = int(w["index"])
	_on_festival_check()


## U4 수정 빛 축제: 빛 등급 3(배움터 넷 모두 1단계 이상·합 8 이상)이면 열리고, 한 번 열리면 계속.
func _on_festival_check() -> void:
	if not TownTravel.festival_open(ID):
		return
	if festival == null:
		festival = build_festival()
		add_child(festival)
	if TownTravel.mark(ID, "festival"):
		Game.add_stat("cave_festivals")
		Audio.play_scene(Audio.scene_for_region(ID))
		EventBus.toast.emit("수정 빛 축제가 열렸어요!", "level")
		EventBus.town_story.emit.call_deferred(ID, TownTravel.guide_of(ID), "festival")


static func festival_spots() -> Array:
	return [{"kind": "star", "pos": Vector3(6.9, 0, 5.6)}, {"kind": "drop", "pos": Vector3(-1.9, 0, 8.6)}, {"kind": "heart", "pos": Vector3(-8.6, 0, 2.0)}]


## 축제 장식: 광장 둘레 보석 깃발 줄, 수정 조각 셋(별·물방울·하트), 빛샘을 돌며 춤추는 꼬마 친구들.
func build_festival() -> Node3D:
	var root := Node3D.new()
	root.name = "Festival"
	var n := Node3D.new()
	var ring := PLAZA_R + 1.5
	var poles: Array = []
	for k in 10:
		var a := TAU * float(k) / 10.0 + 0.16
		var b := Vector3(sin(a), 0, cos(a)) * ring
		n.add_child(MeshKit.cylinder(0.07, 3.3, Color("#8a5f3c"), b + Vector3(0, 1.65, 0), 0.05, 8))
		CaveKit.crystal(n, b + Vector3(0, 3.2, 0), Vector3.UP, 0.7, 0.14, CaveKit.GEMS[k % 5], 1.0)
		poles.append(b + Vector3(0, 3.1, 0))
	for k in 10:   # 기둥 사이 늘어진 줄과 보석 깃발
		var p0: Vector3 = poles[k]
		var p1: Vector3 = poles[(k + 1) % 10]
		var prev := p0
		for j in range(1, 7):
			var u := float(j) / 6.0
			var q := p0.lerp(p1, u) - Vector3(0, sin(u * PI) * 0.55, 0)
			DinoKit.seg(n, prev, q, 0.018, 0.018, Color("#fff3d6"), 5)
			if j < 6:
				n.add_child(MeshKit.cylinder(0.01, 0.34, CaveKit.GEMS[(k + j) % 5], q - Vector3(0, 0.19, 0), 0.15, 4, 0.7))
			prev = q
	for sc in festival_spots():
		var c: Vector3 = sc["pos"]
		n.add_child(MeshKit.cylinder(1.05, 0.4, Color("#a794ad"), c + Vector3(0, 0.2, 0), 0.85, 10))
		var f := Node3D.new()
		f.position = c + Vector3(0, 1.55, 0)
		f.rotation.y = atan2(c.x, c.z)
		match String(sc["kind"]):
			"star":
				for k in 5:
					var a2 := TAU * float(k) / 5.0
					CaveKit.crystal(f, Vector3.ZERO, Vector3(sin(a2), cos(a2), 0), 1.05, 0.26, Color("#ffd76a"), 0.7)
				f.add_child(MeshKit.sphere(0.36, Color("#fff0b0"), Vector3.ZERO, 0.9, 12))
			"drop":
				f.add_child(MeshKit.sphere(0.72, Color("#66d3f0"), Vector3(0, -0.25, 0), 0.5, 18))
				f.add_child(MeshKit.cylinder(0.6, 1.05, Color("#7fdcf4"), Vector3(0, 0.55, 0), 0.03, 18, 0.5))
				f.add_child(MeshKit.sphere(0.15, Color("#eafcff"), Vector3(0.28, 0.0, 0.6), 1.0, 8))
			_:
				for sx in [-1.0, 1.0]:
					var lobe := MeshKit.sphere(0.5, Color("#ff8fb8"), Vector3(sx * 0.36, 0.28, 0), 0.5, 16)
					lobe.scale = Vector3(1, 1, 0.62)
					f.add_child(lobe)
				var tip := MeshKit.cylinder(0.03, 1.05, Color("#ff8fb8"), Vector3(0, -0.42, 0), 0.76, 18, 0.5)
				tip.scale = Vector3(1, 1, 0.55)
				f.add_child(tip)
		n.add_child(f)
		MeshKit.static_box(root, Vector3(1.7, 2.0, 1.7), c + Vector3(0, 1.0, 0))
	root.add_child(CaveKit.bake(n))
	_parade = Node3D.new()
	_parade.name = "Parade"
	root.add_child(_parade)
	for k in 6:
		var a3 := TAU * float(k) / 6.0
		var kid := CaveFolk.build(["mole", "rabbit", "hedgehog"][k % 3], [Color("#a1887f"), Color("#ffcc80"), Color("#7fb0d8")][k % 3], "cv_twin%d" % (1 + k % 2) if k % 3 < 2 else "")
		kid.name = "Kid_%d" % k
		kid.scale *= 0.62
		kid.position = Vector3(cos(a3), 0, sin(a3)) * 4.35
		kid.rotation.y = -a3 + PI   # 도는 쪽을 본다
		_parade.add_child(kid)
	return root


# ------------------------------------------------------------------ 미니맵(N1)

const MAP_BOUNDS := Rect2(-34, -34, 68, 72)
const MAP_PPU := 4
var _map_tex: ImageTexture


func _map_base() -> ImageTexture:
	if _map_tex:
		return _map_tex
	var b := MAP_BOUNDS
	var img := MinimapMath.new_base(b, MAP_PPU, Color("#4d4168"))
	MinimapMath.disc(img, b, MAP_PPU, Vector2.ZERO, RADIUS, ground_color("stone"))
	MinimapMath.disc(img, b, MAP_PPU, Vector2(LAKE_C.x, LAKE_C.z), LAKE_R, Color("#4cc4e8"))
	MinimapMath.segment(img, b, MAP_PPU, Vector2(0, -PLAZA_R), Vector2(0, STATION_POS.z + 4.0), 3.2, ground_color("path"))
	for k in SPOTS.keys():
		var s: Vector3 = SPOTS[k]
		MinimapMath.segment(img, b, MAP_PPU, Vector2.ZERO, Vector2(s.x, s.z) * 0.8, 2.4, ground_color("path"))
	MinimapMath.disc(img, b, MAP_PPU, Vector2(STATION_POS.x, STATION_POS.z), 4.2, Color("#a894b5"))
	MinimapMath.disc(img, b, MAP_PPU, Vector2.ZERO, PLAZA_R + 0.8, ground_color("rim"))
	MinimapMath.disc(img, b, MAP_PPU, Vector2.ZERO, PLAZA_R, ground_color("plaza"))
	_map_tex = ImageTexture.create_from_image(img)
	return _map_tex


func minimap_points() -> Array:
	var pts: Array = []
	pts.append({"id": "plaza", "pos": Vector2.ZERO, "icon": "plaza", "color": Color("#4dd0e1"), "label": "빛샘"})
	for f in TownTravel.town_facilities(ID):
		var fp: Array = f.get("pos", [0, 0])
		pts.append({"id": String(f["id"]), "pos": Vector2(float(fp[0]), float(fp[1])), "icon": "facility",
			"color": Color(String(f.get("color", "#888888"))), "label": String(f["name"])})
	pts.append({"id": "station", "pos": Vector2(STATION_POS.x, STATION_POS.z), "icon": "gate", "color": Color("#ffb300"), "label": "지하철역"})
	for i in DECOR_SLOTS.size():
		var dp: Vector3 = DECOR_SLOTS[i]
		pts.append({"id": "decor_%d" % i, "pos": Vector2(dp.x, dp.z), "icon": "marker", "color": Color("#ce93d8"), "label": "꾸미기 자리 %d" % (i + 1)})
	for id in DISCOVERIES.keys():
		var q: Vector3 = DISCOVERIES[id]
		pts.append({"id": "find_" + String(id), "pos": Vector2(q.x, q.z), "icon": "marker",
			"color": Color("#4fc3f7") if id in CaveDiscovery.SPRINGS else Color("#ffd54f"), "label": String(CaveDiscovery.NAMES[id])})
	return pts


func minimap_info() -> Dictionary:
	return {"title": String(Content.town(ID).get("name", "땅속 마을")), "bounds": MAP_BOUNDS, "tex": _map_base(),
		"bg": Color("#4d4168"), "span": 38.0, "points": minimap_points(), "legend": "● 배움터·빛샘   ▲ 지하철역   ◆ 꾸미기 자리·광물·샘"}
