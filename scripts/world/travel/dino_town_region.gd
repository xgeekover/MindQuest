class_name DinoTownRegion
extends RegionBase
## J: 여섯 번째 마을 "쥐라기 마을"(docs/expansion/PLAN_J.md, ADR-026 보탬).
## - 아주 먼 옛날 쥐라기 숲 한가운데 있는 마을. 기차·열기구·잠수함이 아니라 마인드 타운 타임머신 정류장에서 타임머신으로 오간다
##   (towns.json travel "timemachine", port "town", TimeMachineRideRegion).
## - 다른 마을처럼 상주하지 않는다. 타임머신에서 내릴 때 짓고, 떠날 때 없앤다(RegionHost).
## - 북쪽(-z) 끝에 타임머신 정류장(TimeMachineDock "dino"). 광장 한가운데 커다란 알 둥지(EggNest)의 알이 생기 등급에 따라 깨어난다.
## - 마을 안팎에 여러 공룡(DinoCreature)이 산다: 마을 둘레를 걷는 스테고사우루스, 뛰노는 콤프소그나투스 무리,
##   나무에 앉은 시조새, 하늘을 나는 람포링쿠스, 마을 밖 호수의 브라키오사우루스·풀숲의 디플로도쿠스·먼 숲의 알로사우루스.
##   모두 쥐라기에 살던 공룡이다(백악기 공룡은 넣지 않는다). 가장자리 관찰대 세 곳에서 멀리 있는 공룡 이야기를 본다.
## - 숲은 양치식물·나무고사리·소철·은행나무·침엽수로만 꾸민다(쥐라기에는 꽃 피는 식물과 풀이 아직 거의 없었다).
## - 마을 곳곳 꾸미기 자리 여덟 곳(CloudDecorSpot, 공룡 소품)에 소품을 놓아 마을을 꾸민다(J3).
## 지역 안 좌표: 광장 가운데가 (0, 0), 정류장이 -z 쪽. 남쪽(+z) 먼 곳에 연기 나는 화산이 보인다.

const ID := "dino_town"
const ORIGIN := Vector3(0, 0, -7000)
const RADIUS := 36.0
const WALK_RADIUS := 31.0
const PLAZA_R := 6.5
const STATION_POS := Vector3(0, 0, -24.0)
## 타임머신에서 내려 서는 자리(정류장 앞, 광장 쪽)
const SPAWN := Vector3(0.6, 0, -17.5)
## 배움터 네 곳 자리(facilities.json pos와 같음)
const SPOTS := {"jr_science": Vector3(15.5, 0, 3.0), "jr_math": Vector3(5.0, 0, 16.0),
	"jr_history": Vector3(-12.0, 0, 12.5), "jr_story": Vector3(-16.5, 0, -4.5)}
## J3 꾸미기 자리 여덟 곳(배움터·선생님·축제 자리·정류장 길과 떨어져 있다)
const DECOR_SLOTS := [Vector3(3.7, 0, 9.1), Vector3(-7.0, 0, 7.0), Vector3(-9.1, 0, -3.7), Vector3(9.1, 0, -3.7),
	Vector3(-2.9, 0, 14.0), Vector3(-7.9, 0, -11.9), Vector3(8.0, 0, -11.9), Vector3(11.9, 0, -7.9)]
## 가장자리 관찰대 세 곳(바라보는 공룡)
const LOOKOUTS := [{"pos": Vector3(28.0, 0, 7.5), "species": "brachio"}, {"pos": Vector3(-27.5, 0, 9.5), "species": "diplo"},
	{"pos": Vector3(-13.0, 0, 26.0), "species": "allo"}]
## 마을 밖 공룡 자리
const LAKE_C := Vector3(48.0, 0, 6.0)
const LAKE_R := 10.0
const VOLCANO_POS := Vector3(25.0, 0, 78.0)
## 시조새가 앉는 은행나무
const PERCH_TREE := Vector3(-5.5, 0, -7.5)
## 콤프소그나투스가 뛰노는 작은 빈터
const COMPY_C := Vector3(-21.0, 0, 3.0)
const HAZE := Color("#dfe6cf")

var player: PlayerController
var rig: CameraRig
var station: TimeMachineDock
var nest: EggNest
var residents := {}
var sites := {}
var decor_spots: Array = []
var dinos: Array = []
var lookouts: Array = []
var festival: Node3D
var volcano: Node3D
var env: Environment
var _grade := -1
var _sun: DirectionalLight3D


func _init() -> void:
	region_id = ID
	name = "Region_dino_town"


func _ready() -> void:
	position = ORIGIN
	_build_ground()
	_build_plaza()
	_build_scenery()
	_build_sites()
	_build_decor()
	_build_people()
	_build_lookouts()
	_build_dinos()
	volcano = DinoFlora.volcano(VOLCANO_POS, 1.6, not Settings.reduce_motion)
	add_child(volcano)
	station = TimeMachineDock.new()
	station.setup(ID, "dino")
	station.position = STATION_POS
	add_child(station)
	_sun = DirectionalLight3D.new()
	_sun.rotation_degrees = Vector3(-55, -35, 0)
	_sun.light_energy = 1.0
	_sun.light_color = Color("#fff0d2")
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


## 쥐라기 하늘: 따뜻한 살굿빛 지평선과 맑은 하늘, 멀리 갈수록 옅은 안개(화산·숲이 겹겹이 멀어 보이게).
## 하늘 반사를 끄고 선형 톤(밝은 흙·잎이 하얗게 바래지 않게).
static func build_env() -> Environment:
	var e := Environment.new()
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color("#5fa8d6")
	sm.sky_horizon_color = Color("#f4d6a4")
	sm.ground_horizon_color = Color("#d9c08c")
	sm.ground_bottom_color = Color("#8a7a52")
	sm.sun_angle_max = 0.0
	sky.sky_material = sm
	e.background_mode = Environment.BG_SKY
	e.sky = sky
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("#eef0dc")
	e.ambient_light_energy = 0.36
	e.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	e.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	e.tonemap_exposure = 1.0
	e.fog_enabled = true
	e.fog_light_color = HAZE
	e.fog_density = 0.0018
	e.fog_sky_affect = 0.15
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
	Audio.step_sound = "dino_step"
	if rig and rig.camera and rig.camera.environment != env:
		rig.camera.environment = env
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
	if r <= PLAZA_R + 0.8:
		return "rim"
	if absf(p.x) <= 1.6 and p.y < 0.0 and p.y > STATION_POS.z + 4.0:
		return "path"
	for k in SPOTS.keys():   # 배움터 앞으로 이어지는 흙길(광장에서 문까지)
		var s: Vector3 = SPOTS[k]
		var d := Vector2(s.x, s.z)
		var t := clampf(p.dot(d) / d.length_squared(), 0.0, 1.0)
		if t > 0.0 and t < 0.82 and p.distance_to(d * t) <= 1.1:
			return "path"
	return "moss"


static func ground_color(kind: String) -> Color:
	match kind:
		"plaza":
			return Color("#dccaa4")
		"rim":
			return Color("#9b8565")
		"path":
			return Color("#c9ad7e")
	return Color("#93a95e")   # 이끼 낀 흙(풀이 아니다)


## 이끼 흙 바닥 색: 이끼 얼룩·맨흙·짙은 이끼가 넓게 번진다(타일마다 조금씩 다르게)
static func moss_tint(p: Vector2) -> Color:
	var base := ground_color("moss")
	var u := sin(p.x * 0.19 + 0.7) + cos(p.y * 0.17 - p.x * 0.06)
	var v := sin(p.y * 0.13 + 2.1) + cos(p.x * 0.12 + p.y * 0.08)
	var c := base
	if u > 0.7:
		c = base.lerp(Color("#b9a274"), clampf((u - 0.7) * 0.9, 0.0, 0.9))   # 맨흙
	elif v > 0.5:
		c = base.lerp(Color("#6f8f45"), clampf((v - 0.5) * 0.9, 0.0, 0.9))   # 짙은 이끼
	elif u < -1.0:
		c = base.lerp(Color("#a8b56a"), clampf((-u - 1.0) * 0.9, 0.0, 1.0))
	return c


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
			var j := rng.randf_range(-0.03, 0.02)
			var col := ground_color(kind)
			if kind == "moss":
				col = moss_tint(c)
			xs.append(Transform3D(Basis.IDENTITY, Vector3(c.x, 0, c.y)))
			cs.append(col.lightened(j) if j > 0.0 else col.darkened(-j))
	var tiles := MeshKit.multimesh(BlockKit.tile_mesh(2.0, 0.5, 0.012), xs, cs)
	tiles.material_override = BlockKit.plastic_glow_vc()
	tiles.name = "MossTiles"
	add_child(tiles)
	var body := StaticBody3D.new()
	var cs3 := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(100, 0.4, 100)
	cs3.shape = sh
	body.add_child(cs3)
	body.position = Vector3(0, -0.2, 0)
	add_child(body)
	# 마을 밖으로 이어지는 넓은 숲 바닥과 동쪽 호수
	var n := Node3D.new()
	n.add_child(MeshKit.cylinder(140.0, 0.2, Color("#7c9150"), Vector3(0, -0.25, 0), -1.0, 40))
	n.add_child(MeshKit.cylinder(LAKE_R + 1.2, 0.22, Color("#a89a72"), LAKE_C + Vector3(0, -0.12, 0), -1.0, 28))
	n.add_child(MeshKit.cylinder(LAKE_R, 0.2, Color("#4f9fb3"), LAKE_C + Vector3(0, -0.04, 0), -1.0, 28, 0.08))
	var outer := MeshKit.bake(n)
	outer.name = "ForestFloor"
	add_child(outer)


func _build_plaza() -> void:
	nest = EggNest.new()
	add_child(nest)
	var n := Node3D.new()
	# 광장 둘레 돌기둥 등불 넷(알 모양 등)과 둘레 돌 테두리
	for k in 4:
		var a := TAU * float(k) / 4.0 + PI / 4.0
		var lp := Vector3(sin(a), 0, cos(a)) * (PLAZA_R + 0.4)
		n.add_child(MeshKit.cylinder(0.22, 2.4, Color("#a39886"), lp + Vector3(0, 1.2, 0), 0.16, 8))
		var egg := MeshKit.sphere(0.32, Color("#fff3d6"), lp + Vector3(0, 2.75, 0), 1.0, 10)
		egg.scale = Vector3(0.85, 1.15, 0.85)
		n.add_child(egg)
		var s := MeshKit.sphere(0.4, Color("#8f8576"), lp + Vector3(0, 0.12, 0), 0.0, 10)
		s.scale = Vector3(1.3, 0.55, 1.3)
		n.add_child(s)
	for k in 28:
		var a2 := TAU * float(k) / 28.0
		var st := MeshKit.box(Vector3(1.2, 0.16, 0.5), Color("#b3a284").lerp(Color("#9c8b6c"), float(k % 3) / 2.0), Vector3(sin(a2), 0, cos(a2)) * (PLAZA_R + 0.35) + Vector3(0, 0.08, 0))
		st.rotation.y = a2
		n.add_child(st)
	add_child(BlockKit.bake_blocks(n))


## 경치: 가장자리 숲 고리(나무고사리·소철·침엽수·은행나무·바위), 안쪽 작은 양치식물·바위, 마을 밖 겹겹 숲. 덩어리로 굽는다.
func _build_scenery() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261227
	var n := Node3D.new()
	var placed := 0
	var guard := 0
	while placed < 46 and guard < 1500:
		guard += 1
		var a := rng.randf() * TAU
		var r := rng.randf_range(23.5, 34.5)
		var p := Vector3(cos(a), 0, sin(a)) * r
		if not clear_spot(p, 2.0):
			continue
		var roll := rng.randf()
		if roll < 0.28:
			DinoFlora.tree_fern(n, p, rng.randf_range(0.9, 1.3))
		elif roll < 0.5:
			DinoFlora.cycad(n, p, rng.randf_range(0.9, 1.3))
		elif roll < 0.66:
			DinoFlora.conifer(n, p, rng.randf_range(0.8, 1.15))
		elif roll < 0.78:
			DinoFlora.ginkgo(n, p, rng.randf_range(0.8, 1.1))
		elif roll < 0.9:
			DinoFlora.rock(n, p, rng.randf_range(0.9, 1.5))
		else:
			DinoFlora.fern(n, p, rng.randf_range(1.2, 1.7), rng.randf() * TAU)
		placed += 1
	# 안쪽: 작은 양치식물·이끼 바위·소철
	guard = 0
	placed = 0
	while placed < 20 and guard < 800:
		guard += 1
		var p2 := Vector3(rng.randf_range(-23.0, 23.0), 0, rng.randf_range(-23.0, 23.0))
		if p2.length() > RADIUS - 6.0 or p2.length() < PLAZA_R + 2.5 or not clear_spot(p2, 1.6):
			continue
		var roll2 := rng.randf()
		if roll2 < 0.5:
			DinoFlora.fern(n, p2, rng.randf_range(0.8, 1.2), rng.randf() * TAU)
		elif roll2 < 0.75:
			DinoFlora.rock(n, p2, rng.randf_range(0.5, 0.8))
		else:
			DinoFlora.cycad(n, p2, rng.randf_range(0.6, 0.85))
		placed += 1
	DinoFlora.ginkgo(n, PERCH_TREE, 1.0)   # 시조새가 앉는 나무
	# 마을 밖 겹겹 숲(호수 쪽 동쪽과 화산 쪽 남쪽은 트여 있다)
	for k in 70:
		var a3 := rng.randf() * TAU
		var r3 := rng.randf_range(42.0, 78.0)
		var p3 := Vector3(cos(a3), 0, sin(a3)) * r3
		if p3.distance_to(LAKE_C) < LAKE_R + 6.0 or p3.distance_to(VOLCANO_POS) < 30.0:
			continue
		if absf(a3 - 0.12) < 0.22 and r3 < 60.0:   # 호수 너머로 이어지는 빈 들(브라키오사우루스가 보이게)
			continue
		var roll3 := rng.randf()
		if roll3 < 0.5:
			DinoFlora.conifer(n, p3, rng.randf_range(1.3, 2.0))
		elif roll3 < 0.75:
			DinoFlora.tree_fern(n, p3, rng.randf_range(1.4, 2.0))
		else:
			DinoFlora.ginkgo(n, p3, rng.randf_range(1.4, 1.9))
	var flora := BlockKit.bake_blocks(n)
	flora.name = "Flora"
	add_child(flora)
	_build_rim()
	_build_fern_cover()


## 마을 가장자리를 두르는 이끼 바위 테두리(마을 땅과 바깥 숲이 나뉘어 보이게). 관찰대 자리는 비운다.
func _build_rim() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261228
	var n := Node3D.new()
	for k in 72:
		var a := TAU * float(k) / 72.0 + rng.randf_range(-0.02, 0.02)
		var r := RADIUS + rng.randf_range(-0.2, 0.9)
		var p := Vector3(cos(a), 0, sin(a)) * r
		var near_look := false
		for lk in LOOKOUTS:
			var lp: Vector3 = lk["pos"]
			if Vector2(p.x, p.z).normalized().dot(Vector2(lp.x, lp.z).normalized()) > 0.995:
				near_look = true
		if near_look:
			continue
		var s := MeshKit.sphere(rng.randf_range(1.0, 1.6), Color("#8a8072").lerp(Color("#9a9080"), rng.randf()), p + Vector3(0, 0.1, 0), 0.0, 12)
		s.scale = Vector3(1.35, 0.62, 1.15)
		n.add_child(s)
		if k % 3 == 0:
			var m := MeshKit.sphere(0.8, Color("#7fa452"), p + Vector3(0, 0.55, 0), 0.0, 10)
			m.scale = Vector3(1.4, 0.4, 1.1)
			n.add_child(m)
	var rim := MeshKit.bake(n)
	rim.name = "RockRim"
	add_child(rim)


## 바닥을 덮는 작은 양치식물 무리(잎 수백 장을 MultiMesh 하나로). 네모 칸 바닥이 덜 비어 보이게.
func _build_fern_cover() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261229
	var xs: Array = []
	var cs: Array = []
	var patches := 0
	var guard := 0
	while patches < 90 and guard < 3500:
		guard += 1
		var a := rng.randf() * TAU
		var r := rng.randf_range(PLAZA_R + 1.8, RADIUS - 0.5)
		var c := Vector3(cos(a), 0, sin(a)) * r
		if not clear_spot(c, 0.7) or _on_path(c, 0.6):
			continue
		patches += 1
		var fronds := rng.randi_range(5, 8)
		var turn := rng.randf() * TAU
		var sc := rng.randf_range(0.6, 1.0)
		for k in fronds:
			var fa := turn + TAU * float(k) / float(fronds)
			var b := Basis(Vector3.UP, fa) * Basis(Vector3.RIGHT, -0.6)
			var p := c + Vector3(sin(fa), 0, cos(fa)) * 0.32 * sc + Vector3(0, 0.22 * sc, 0)
			xs.append(Transform3D(b.scaled(Vector3(1.0, 1.0, sc)), p))
			cs.append(Color("#5f9f4a").lerp(Color("#9ccc6a"), rng.randf()))
	if xs.is_empty():
		return
	var bm := BoxMesh.new()
	bm.size = Vector3(0.16, 0.03, 0.8)
	var mm := MeshKit.multimesh(bm, xs, cs)
	mm.material_override = BlockKit.plastic_glow_vc()
	mm.name = "FernCover"
	var spots := PackedVector3Array()
	for x in xs:
		spots.append((x as Transform3D).origin)
	mm.set_meta("spots", spots)   # 시험용(화면 없는 시험은 인스턴스 자리를 읽을 수 없다)
	add_child(mm)


## 흙길 위인지(광장에서 배움터 문까지, 정류장 길)
static func _on_path(p: Vector3, gap: float) -> bool:
	var f := Vector2(p.x, p.z)
	if absf(p.x) < 1.6 + gap and p.z < 0.0 and p.z > STATION_POS.z:
		return true
	for k in SPOTS.keys():
		var s: Vector3 = SPOTS[k]
		var d := Vector2(s.x, s.z)
		var t := clampf(f.dot(d) / d.length_squared(), 0.0, 1.0)
		if f.distance_to(d * t) <= 1.1 + gap:
			return true
	return false


## 길·광장·정류장·배움터·꾸미기 자리·축제 자리·사람·관찰대·공룡 자리와 겹치지 않는 곳인지.
static func clear_spot(p: Vector3, gap: float) -> bool:
	var flat := Vector2(p.x, p.z)
	if flat.length() > RADIUS + 3.5:
		return false
	if flat.length() < PLAZA_R + gap:
		return false
	if absf(p.x) < 2.0 + gap and p.z < 0.0 and p.z > STATION_POS.z:
		return false
	if p.distance_to(STATION_POS) < 6.0 + gap:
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
	for lk in LOOKOUTS:
		if p.distance_to(lk["pos"]) < 3.2 + gap:
			return false
	if p.distance_to(PERCH_TREE) < 1.6 + gap:
		return false
	if p.distance_to(COMPY_C) < 4.6 + gap:
		return false
	var r := flat.length()   # 스테고사우루스가 걷는 둘레길(r 23, 남동쪽 호)
	var ang := atan2(p.z, p.x)
	if absf(r - STEGO_R) < 1.6 + gap and ang > STEGO_FROM - 0.12 and ang < STEGO_TO + 0.12:
		return false
	return true


# ================================================================ 공룡

const STEGO_R := 23.0
const STEGO_FROM := 0.35
const STEGO_TO := 1.4


## 공룡 자리표(시험과 미니맵이 같이 쓴다). 모두 쥐라기에 살던 공룡이다.
static func dino_plan() -> Array:
	return [
		{"species": "stego", "mode": "walk", "center": Vector3.ZERO, "radius": STEGO_R, "from": STEGO_FROM, "to": STEGO_TO, "speed": 0.7, "interactive": true, "scale": 1.1},
		{"species": "compy", "mode": "loop", "center": COMPY_C, "radius": 3.2, "from": 0.0, "speed": 2.6, "interactive": true, "seed": 0.0},
		{"species": "compy", "mode": "loop", "center": COMPY_C, "radius": 3.2, "from": 2.1, "speed": 2.6, "seed": 1.3, "col": Color("#a3b85c")},
		{"species": "compy", "mode": "loop", "center": COMPY_C, "radius": 3.2, "from": 4.2, "speed": 2.6, "seed": 2.6, "col": Color("#c9a35c")},
		{"species": "archae", "mode": "perch", "pos": PERCH_TREE + Vector3(0.75, 3.55, 0.2), "face": 2.4, "interactive": false, "seed": 0.7},
		{"species": "archae", "mode": "fly", "center": Vector3.ZERO, "radius": 10.0, "from": 1.0, "speed": 2.4, "height": 7.5, "seed": 0.3},
		{"species": "ptero", "mode": "fly", "center": Vector3(0, 0, 4.0), "radius": 26.0, "from": 0.0, "speed": 4.0, "height": 13.0, "seed": 0.0},
		{"species": "ptero", "mode": "fly", "center": Vector3(0, 0, 4.0), "radius": 24.0, "from": 3.3, "speed": 3.6, "height": 12.0, "seed": 1.7},
		{"species": "brachio", "mode": "graze", "pos": LAKE_C + Vector3(-1.5, 0, -3.5), "face": -1.9, "scale": 1.15, "seed": 0.0},
		{"species": "diplo", "mode": "graze", "pos": Vector3(-49.0, 0, 13.0), "face": 1.2, "scale": 1.1, "seed": 2.0},
		{"species": "diplo", "mode": "graze", "pos": Vector3(-55.0, 0, 3.0), "face": 1.6, "scale": 0.8, "seed": 4.5},
		{"species": "allo", "mode": "walk", "center": Vector3.ZERO, "radius": 62.0, "from": 1.85, "to": 2.25, "speed": 0.9, "scale": 1.2},
	]


func _build_dinos() -> void:
	var i := 0
	for d in dino_plan():
		var c := DinoCreature.new()
		var opts: Dictionary = d.duplicate()
		opts["name"] = "Dino_%s_%d" % [String(d["species"]), i]
		c.setup(String(d["species"]), String(d["mode"]), opts)
		add_child(c)
		dinos.append(c)
		i += 1


func dino_species() -> Array:
	var out: Array = []
	for c in dinos:
		var s := String((c as DinoCreature).species)
		if not s in out:
			out.append(s)
	return out


## 관찰대: 나무 마루와 난간, 망원경, 바라보는 공룡 이름 표지. 누르면 그 공룡 이야기(DinoKit.FACTS).
func _build_lookouts() -> void:
	for i in LOOKOUTS.size():
		var lk: Dictionary = LOOKOUTS[i]
		var post := DinoLookout.new()
		post.setup(i, lk["pos"], String(lk["species"]))
		add_child(post)
		lookouts.append(post)


func _build_sites() -> void:
	for f in TownTravel.town_facilities(ID):
		var site := DinoSite.new()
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


## 배움터 단계와 알 둥지 생기 등급을 다시 그린다. tell이면 등급이 오를 때 알림을 띄운다.
func refresh_progress(tell: bool) -> void:
	for fid in sites.keys():
		(sites[fid] as DinoSite).set_stage(Progression.facility_stage(fid) if Game.has_profile() else 0)
	var w := TownTravel.warmth(ID)
	var lvl := maxi(int(w["index"]), 3 if TownTravel.festival_open(ID) else 0)
	nest.set_level(lvl)
	if tell and _grade >= 0 and int(w["index"]) > _grade:
		EventBus.toast.emit("쥐라기 마을이 %s이 되었어요!" % w["name"], "level")
	_grade = int(w["index"])
	_on_festival_check()


## J4 공룡 알 축제: 생기 등급 3(배움터 넷 모두 1단계 이상·합 8 이상)이면 열리고, 한 번 열리면 계속.
func _on_festival_check() -> void:
	if not TownTravel.festival_open(ID):
		return
	if festival == null:
		festival = build_festival()
		add_child(festival)
	if TownTravel.mark(ID, "festival"):
		Game.add_stat("dino_festivals")
		Audio.play_scene(Audio.scene_for_region(ID))
		EventBus.toast.emit("공룡 알 축제가 열렸어요!", "level")
		EventBus.town_story.emit.call_deferred(ID, TownTravel.guide_of(ID), "festival")


static func festival_spots() -> Array:
	return [{"kind": "egg", "pos": Vector3(7.0, 0, 6.0)}, {"kind": "bone", "pos": Vector3(-2.4, 0, 9.2)},
		{"kind": "foot", "pos": Vector3(-9.2, 0, 2.4)}]


const HATCH_COLS := ["#8fd16a", "#f2a65a", "#64b5f6"]


## J4 축제 장식: 광장 둘레 알 등 줄 고리, 화석 조각 셋(깨진 큰 알·뼈 모형·발자국 돌, 새로 만든 모양),
## 알에서 깨어나 둥지 둘레를 뛰노는 아기 공룡 셋.
func build_festival() -> Node3D:
	var root := Node3D.new()
	root.name = "Festival"
	var n := Node3D.new()
	var rn := Node3D.new()
	var ring := PLAZA_R + 0.6
	for k in 12:
		var a := TAU * float(k) / 12.0 + 0.13
		var base := Vector3(sin(a), 0, cos(a)) * ring
		var h := 2.3 + 0.3 * float(k % 3)
		n.add_child(MeshKit.box(Vector3(0.06, h, 0.06), Color("#8d6e4f"), base + Vector3(0, h * 0.5, 0)))
		var lamp := MeshKit.sphere(0.28, Color(EggNest.EGGS[k % EggNest.EGGS.size()]).lightened(0.35), base + Vector3(0, h + 0.3, 0), 0.8, 10)
		lamp.scale = Vector3(0.85, 1.15, 0.85)
		rn.add_child(lamp)
	for sc in festival_spots():
		var c: Vector3 = sc["pos"]
		var s := MeshKit.sphere(0.95, Color("#b3a284"), c + Vector3(0, 0.1, 0), 0.0, 12)
		s.scale = Vector3(1.2, 0.35, 1.2)
		n.add_child(s)
		match String(sc["kind"]):
			"egg":
				var shell := DinoKit.egg(Color("#fff3d6"), 0.85, true)
				shell.position = c + Vector3(0, 0.3, 0)
				root.add_child(shell)
			"bone":
				var bc := Color("#f4ead2")
				DinoSite.bone(rn, c + Vector3(-0.8, 1.3, 0), c + Vector3(0.8, 1.3, 0), 0.12, bc)
				for k in 4:
					DinoKit.seg(rn, c + Vector3(-0.5 + 0.33 * float(k), 1.3, 0), c + Vector3(-0.5 + 0.33 * float(k), 0.6, 0.35), 0.06, 0.05, bc, 6)
				var skull := MeshKit.sphere(0.32, bc, c + Vector3(1.05, 1.45, 0), 0.0, 10)
				skull.scale = Vector3(1.4, 0.9, 0.8)
				rn.add_child(skull)
				n.add_child(MeshKit.box(Vector3(0.12, 1.2, 0.12), Color("#8d6e4f"), c + Vector3(0, 0.6, 0)))
			_:
				var pad := MeshKit.sphere(0.55, Color("#9b8f7d"), c + Vector3(0, 0.25, 0), 0.0, 12)
				pad.scale = Vector3(1.0, 0.25, 1.1)
				rn.add_child(pad)
				for t in 3:
					var ta := -0.5 + 0.5 * float(t)
					var toe := MeshKit.sphere(0.22, Color("#9b8f7d"), c + Vector3(sin(ta) * 0.75, 0.25, cos(ta) * 0.75), 0.0, 8)
					toe.scale = Vector3(0.8, 0.3, 1.6)
					toe.rotation.y = ta
					rn.add_child(toe)
		MeshKit.static_box(root, Vector3(1.6, 2.0, 1.6), c + Vector3(0, 1.0, 0))
	root.add_child(BlockKit.bake_blocks(n))
	root.add_child(MeshKit.bake(rn))
	for i in HATCH_COLS.size():   # 깨어난 아기 공룡 셋(둥지 둘레 원을 따라 아장아장)
		var b := DinoCreature.new()
		b.setup("baby", "loop", {"center": Vector3.ZERO, "radius": 4.6, "from": TAU * float(i) / 3.0, "speed": 0.9, "seed": float(i), "scale": 0.7, "name": "Hatchling_%d" % i, "col": Color(HATCH_COLS[i])})
		root.add_child(b)
	return root


func _build_people() -> void:
	for pd in Content.town(ID).get("people", []):
		var r := SnowResident.new()
		r.setup(ID, pd)
		add_child(r)
		residents[String(pd["id"])] = r


# ------------------------------------------------------------------ 미니맵(N1)

const MAP_BOUNDS := Rect2(-34, -34, 68, 68)
const MAP_PPU := 4
var _map_tex: ImageTexture


func _map_base() -> ImageTexture:
	if _map_tex:
		return _map_tex
	var b := MAP_BOUNDS
	var img := MinimapMath.new_base(b, MAP_PPU, Color("#5f7a3e"))
	MinimapMath.disc(img, b, MAP_PPU, Vector2.ZERO, RADIUS, ground_color("moss"))
	MinimapMath.segment(img, b, MAP_PPU, Vector2(0, -PLAZA_R), Vector2(0, STATION_POS.z + 4.0), 3.2, ground_color("path"))
	for k in SPOTS.keys():
		var s: Vector3 = SPOTS[k]
		MinimapMath.segment(img, b, MAP_PPU, Vector2.ZERO, Vector2(s.x, s.z) * 0.8, 2.2, ground_color("path"))
	MinimapMath.disc(img, b, MAP_PPU, Vector2(STATION_POS.x, STATION_POS.z), 4.2, Color("#b8a88f"))
	MinimapMath.disc(img, b, MAP_PPU, Vector2.ZERO, PLAZA_R + 0.8, ground_color("rim"))
	MinimapMath.disc(img, b, MAP_PPU, Vector2.ZERO, PLAZA_R, ground_color("plaza"))
	_map_tex = ImageTexture.create_from_image(img)
	return _map_tex


func minimap_points() -> Array:
	var pts: Array = []
	pts.append({"id": "plaza", "pos": Vector2.ZERO, "icon": "plaza", "color": Color("#ff8f00"), "label": "알 둥지"})
	for f in TownTravel.town_facilities(ID):
		var fp: Array = f.get("pos", [0, 0])
		pts.append({"id": String(f["id"]), "pos": Vector2(float(fp[0]), float(fp[1])), "icon": "facility",
			"color": Color(String(f.get("color", "#888888"))), "label": String(f["name"])})
	pts.append({"id": "station", "pos": Vector2(STATION_POS.x, STATION_POS.z), "icon": "gate", "color": Color("#ffb300"), "label": "타임머신 정류장"})
	for i in DECOR_SLOTS.size():
		var dp: Vector3 = DECOR_SLOTS[i]
		pts.append({"id": "decor_%d" % i, "pos": Vector2(dp.x, dp.z), "icon": "marker", "color": Color("#9ccc65"), "label": "꾸미기 자리 %d" % (i + 1)})
	for i in LOOKOUTS.size():
		var lp: Vector3 = LOOKOUTS[i]["pos"]
		pts.append({"id": "lookout_%d" % i, "pos": Vector2(lp.x, lp.z), "icon": "marker", "color": Color("#8d6e4f"),
			"label": "%s 관찰대" % String(DinoKit.NAMES.get(String(LOOKOUTS[i]["species"]), "공룡"))})
	return pts


func minimap_info() -> Dictionary:
	return {"title": String(Content.town(ID).get("name", "쥐라기 마을")), "bounds": MAP_BOUNDS, "tex": _map_base(),
		"bg": Color("#5f7a3e"), "span": 38.0, "points": minimap_points(), "legend": "● 배움터·알 둥지   ▲ 타임머신 정류장   ◆ 꾸미기 자리·관찰대"}
