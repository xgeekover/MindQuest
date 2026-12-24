class_name DinoTownRegion
extends RegionBase
## J: 여섯 번째 마을 "쥐라기 마을"(docs/expansion/PLAN_J.md, ADR-026 보탬).
## - 아주 먼 옛날 쥐라기 숲 한가운데 있는 마을. 기차·열기구·잠수함이 아니라 마인드 타운 타임머신 정류장에서 타임머신으로 오간다
##   (towns.json travel "timemachine", port "town", TimeMachineRideRegion).
## - 다른 마을처럼 상주하지 않는다. 타임머신에서 내릴 때 짓고, 떠날 때 없앤다(RegionHost).
## - 북쪽(-z) 끝에 타임머신 정류장(TimeMachineDock "dino"). 광장 한가운데 커다란 알 둥지(EggNest)의 알이 생기 등급에 따라 깨어난다.
## - 마을 안팎에 여러 공룡(DinoCreature)이 산다: 마을 둘레를 걷는 스테고사우루스, 뛰노는 콤프소그나투스 무리,
##   나무에 앉은 시조새, 하늘을 나는 람포링쿠스, 마을 밖 호수의 브라키오사우루스·풀숲의 디플로도쿠스·먼 숲의 알로사우루스.
##   마을 안팎 공룡은 쥐라기 공룡이다. 가장자리 관찰대에서 멀리 있는 공룡 이야기를 본다.
## - 3.12.1(Joon 12-24 "백악기 시대의 공룡도 같이 출현하게"): 남동쪽 가장자리 "시간의 문" 너머는 백악기 들판이다.
##   트리케라톱스 무리·안킬로사우루스·파라사우롤로푸스·먼 들판의 티라노사우루스·하늘의 프테라노돈이 살고,
##   백악기에 처음 나타난 꽃 피는 나무와 꽃덤불이 핀다. 시간의 문 앞 넷째 관찰대에서 본다. 이름표마다 살던 시대가 적혀 있다.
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
## 가장자리 관찰대(바라보는 공룡). 3.12.1 넷째 트리케라톱스, 3.12.2 다섯째 티라노사우루스
const LOOKOUTS := [{"pos": Vector3(28.0, 0, 7.5), "species": "brachio"}, {"pos": Vector3(-27.5, 0, 9.5), "species": "diplo"},
	{"pos": Vector3(-13.0, 0, 26.0), "species": "allo"}, {"pos": Vector3(17.57, 0, 24.56), "species": "trice"},
	{"pos": Vector3(23.7, 0, 18.4), "species": "trex"}]   # 3.12.2: 멀리 걷는 티라노사우루스는 이 관찰대 망원경으로 본다
## 3.12.1 시간의 문(넷째 관찰대 바로 뒤, 마을 가장자리)과 그 너머 백악기 들판(방향 0.55~1.25 라디안, 38~58m)
const TIME_GATE_POS := Vector3(19.95, 0, 28.06)
const CRETACEOUS_FROM := 0.55
const CRETACEOUS_TO := 1.25
const CRETACEOUS_R0 := 38.0
const CRETACEOUS_R1 := 58.0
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
var time_gate: Node3D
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
	_build_time_gate()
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
	return Color("#7f9650")   # 이끼 낀 흙(풀이 아니다). 3.12.2: 숲 그늘처럼 조금 더 짙게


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
		c = base.lerp(Color("#8c7a52"), clampf((-u - 1.0) * 0.9, 0.0, 0.8))   # 3.12.2 낙엽 쌓인 흙
	var w := sin(p.x * 0.53 + p.y * 0.41) * cos(p.y * 0.47 - 1.3)   # 3.12.2 작은 얼룩(넓은 한 빛깔 풀밭처럼 보이지 않게)
	if w > 0.55:
		c = c.lerp(Color("#5f7a3a"), 0.45)
	elif w < -0.6:
		c = c.lerp(Color("#9a8458"), 0.35)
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
	n.add_child(MeshKit.cylinder(140.0, 0.2, Color("#6f8546"), Vector3(0, -0.25, 0), -1.0, 40))
	n.add_child(MeshKit.cylinder(LAKE_R + 1.2, 0.22, Color("#a89a72"), LAKE_C + Vector3(0, -0.12, 0), -1.0, 28))
	n.add_child(MeshKit.cylinder(LAKE_R, 0.2, Color("#4f9fb3"), LAKE_C + Vector3(0, -0.04, 0), -1.0, 28, 0.08))
	# 3.12.1 백악기 들판: 시간의 문 너머 조금 밝은 풀빛 땅(꽃 피는 식물이 자라는 곳)
	# 3.12.4: 세 원이 서로 겹치므로 높이를 한 단씩 달리한다(같은 높이로 겹치면 그래픽 카드에서 빗살무늬가 생긴다)
	ground_patches.clear()
	for c in [Vector3(26.0, 0, 38.0), Vector3(36.0, 0, 30.0), Vector3(19.0, 0, 46.0)]:
		var top := _patch_top(c, 11.0, MEADOW_TOP)
		ground_patches.append([Vector2(c.x, c.z), 11.0, top])
		n.add_child(MeshKit.cylinder(11.0, 0.21, Color("#8fae5a"), Vector3(c.x, top - 0.105, c.z), -1.0, 28))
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
	# 3.12.4: 바깥 공룡이 걷는 길·서 있는 자리 둘레에는 키 큰 나무를 심지 않는다(Windows 시험 3-1)
	DinoFlora.tall_log.clear()
	DinoFlora.tall_filter = func(q: Vector3) -> bool: return not tall_blocked(q)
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
		if r3 < 66.0 and a3 > CRETACEOUS_FROM - 0.06 and a3 < CRETACEOUS_TO + 0.06:   # 3.12.1 백악기 들판과 티라노사우루스 길(56m)은 트여 있다
			continue
		var roll3 := rng.randf()
		if roll3 < 0.5:
			DinoFlora.conifer(n, p3, rng.randf_range(1.3, 2.0))
		elif roll3 < 0.75:
			DinoFlora.tree_fern(n, p3, rng.randf_range(1.4, 2.0))
		else:
			DinoFlora.ginkgo(n, p3, rng.randf_range(1.4, 1.9))
	_cretaceous_flora(n, rng)
	_undergrowth(n)
	_outer_floor(n)
	_cretaceous_floor(n)
	tall_spots = DinoFlora.tall_log.duplicate()
	DinoFlora.tall_log.clear()
	DinoFlora.tall_filter = Callable()
	var flora := bake_chunks(n, FLORA_CELL)   # 3.12.3: 한 덩어리 대신 칸마다 굽는다(화면 밖 칸은 그리지 않는다)
	flora.name = "Flora"
	add_child(flora)
	_build_rim()
	_build_fern_cover()
	_build_outer_fern_cover()


## 마을 가장자리를 두르는 이끼 바위 테두리(마을 땅과 바깥 숲이 나뉘어 보이게). 관찰대 자리는 비운다.
func _build_rim() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261228
	var n := Node3D.new()
	for k in 72:
		var a := TAU * float(k) / 72.0 + rng.randf_range(-0.02, 0.02)
		var r := RADIUS + rng.randf_range(-0.2, 0.9)
		var p := Vector3(cos(a), 0, sin(a)) * r
		var near_look := Vector2(p.x, p.z).normalized().dot(Vector2(TIME_GATE_POS.x, TIME_GATE_POS.z).normalized()) > 0.993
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
	while patches < 220 and guard < 7000:   # 3.12.2: 90 → 220 무리(숲 바닥이 빈 풀밭처럼 보이지 않게)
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
	if p.distance_to(TIME_GATE_POS) < 3.4 + gap:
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


## 공룡 자리표(시험과 미니맵이 같이 쓴다). 마을 안팎은 쥐라기 공룡, 3.12.1부터 시간의 문 너머는 백악기 공룡이다.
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
		# 3.12.1 시간의 문 너머 백악기 들판
		{"species": "trice", "mode": "graze", "pos": Vector3(23.0, 0, 32.0), "face": -2.4, "scale": 1.1, "seed": 0.5},
		{"species": "trice", "mode": "graze", "pos": Vector3(29.0, 0, 28.0), "face": -2.2, "scale": 1.0, "seed": 3.1, "col": Color("#c4a070")},
		{"species": "trice", "mode": "graze", "pos": Vector3(26.0, 0, 33.5), "face": -2.6, "scale": 0.55, "seed": 1.9, "col": Color("#cfae7c")},
		{"species": "anky", "mode": "graze", "pos": Vector3(17.0, 0, 39.0), "face": -2.8, "scale": 1.1, "seed": 2.4},
		{"species": "parasaur", "mode": "walk", "center": Vector3.ZERO, "radius": 43.0, "from": 0.57, "to": 0.72, "speed": 0.7, "scale": 1.0},
		{"species": "parasaur", "mode": "walk", "center": Vector3.ZERO, "radius": 46.5, "from": 0.57, "to": 0.72, "speed": 0.7, "scale": 0.9, "start": 0.5, "col": Color("#7fb39a")},
		{"species": "trex", "mode": "walk", "center": Vector3.ZERO, "radius": 56.0, "from": 0.56, "to": 0.88, "speed": 1.0, "scale": 1.3},
		{"species": "pteranodon", "mode": "fly", "center": Vector3(26.0, 0, 38.0), "radius": 13.0, "from": 0.0, "speed": 3.2, "height": 15.0, "seed": 0.9},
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


# ================================================================ 3.12.2 울창한 쥐라기 숲

## 관찰대에서 바깥 공룡 쪽을 보는 길목인지(나무를 세우지 않는다)
static func in_lookout_view(p: Vector3) -> bool:
	var f := Vector2(p.x, p.z)
	for lk in LOOKOUTS:
		var lp: Vector3 = lk["pos"]
		var l2 := Vector2(lp.x, lp.z)
		if f.length() > l2.length() - 1.0 and absf(f.angle_to(l2)) < 0.2:
			return true
	return false


## 숲을 더 빽빽하게: 가장자리 나무 띠, 안쪽 덤불(양치식물·속새·이끼 둔덕·소철·쓰러진 통나무), 마을 밖 겹겹 숲.
## 꽃과 풀은 넣지 않는다(쥐라기, PLAN_J J-A6). 길·배움터·꾸미기 자리·관찰대 길목은 비운다. 앞 배치를 바꾸지 않게 따로 씨앗을 쓴다.
func _undergrowth(n: Node3D) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261230
	var placed := 0
	var guard := 0
	while placed < 64 and guard < 2500:   # 가장자리 나무 띠
		guard += 1
		var a := rng.randf() * TAU
		var r := rng.randf_range(25.0, 35.8)
		var p := Vector3(cos(a), 0, sin(a)) * r
		if not clear_spot(p, 1.6) or _on_path(p, 1.0) or in_lookout_view(p):
			continue
		var roll := rng.randf()
		if roll < 0.4:
			DinoFlora.tree_fern(n, p, rng.randf_range(1.1, 1.5))
		elif roll < 0.62:
			DinoFlora.conifer(n, p, rng.randf_range(0.9, 1.25))
		elif roll < 0.78:
			DinoFlora.ginkgo(n, p, rng.randf_range(0.9, 1.2))
		else:
			DinoFlora.cycad(n, p, rng.randf_range(1.0, 1.4))
		placed += 1
	placed = 0
	guard = 0
	while placed < 150 and guard < 6000:   # 안쪽 덤불
		guard += 1
		var p2 := Vector3(rng.randf_range(-RADIUS, RADIUS), 0, rng.randf_range(-RADIUS, RADIUS))
		var r2 := Vector2(p2.x, p2.z).length()
		if r2 > 25.0 or r2 < PLAZA_R + 2.5 or not clear_spot(p2, 1.1) or _on_path(p2, 0.9):
			continue
		var roll2 := rng.randf()
		if roll2 < 0.14 and r2 > 12.0 and clear_spot(p2, 1.8):
			DinoFlora.tree_fern(n, p2, rng.randf_range(0.8, 1.1))   # 마을 안에도 키 큰 나무고사리
		elif roll2 < 0.38:
			DinoFlora.fern(n, p2, rng.randf_range(1.0, 1.5), rng.randf() * TAU)
		elif roll2 < 0.58:
			DinoFlora.horsetail(n, p2, rng.randf_range(0.8, 1.2), rng.randf() * TAU)
		elif roll2 < 0.78:
			DinoFlora.moss_mound(n, p2, rng.randf_range(0.7, 1.2))
		elif roll2 < 0.92:
			DinoFlora.cycad(n, p2, rng.randf_range(0.6, 0.9))
		elif clear_spot(p2, 2.2) and not _on_path(p2, 2.0):
			DinoFlora.fallen_log(n, p2, rng.randf_range(0.8, 1.0), rng.randf() * TAU)
		else:
			continue
		placed += 1
	for k in 110:   # 마을 밖 겹겹 숲(호수·화산·백악기 들판·관찰대 길목은 트여 있다)
		var a3 := rng.randf() * TAU
		var r3 := rng.randf_range(39.0, 82.0)
		var p3 := Vector3(cos(a3), 0, sin(a3)) * r3
		if p3.distance_to(LAKE_C) < LAKE_R + 6.0 or p3.distance_to(VOLCANO_POS) < 30.0 or in_lookout_view(p3):
			continue
		if absf(a3 - 0.12) < 0.22 and r3 < 60.0:
			continue
		if r3 < 66.0 and a3 > CRETACEOUS_FROM - 0.06 and a3 < CRETACEOUS_TO + 0.06:
			continue
		var bad := false
		for d in dino_plan():   # 마을 밖 공룡 자리는 비운다
			var dp: Vector3 = d.get("pos", Vector3.INF)
			if dp != Vector3.INF and p3.distance_to(dp) < 6.0:
				bad = true
		if bad:
			continue
		var roll3 := rng.randf()
		if roll3 < 0.45:
			DinoFlora.conifer(n, p3, rng.randf_range(1.3, 2.1))
		elif roll3 < 0.75:
			DinoFlora.tree_fern(n, p3, rng.randf_range(1.5, 2.1))
		else:
			DinoFlora.ginkgo(n, p3, rng.randf_range(1.4, 2.0))


# ================================================================ 3.12.3 마을 바깥 숲 바닥·백악기 들판 바닥

## 굽는 칸 크기(m). 내려다보기 카메라가 보는 넓이(약 ±12~20m)보다 조금 작게 해 화면 밖 칸을 빼고 그린다.
const FLORA_CELL := 16.0
## 마을 바깥 숲 바닥이 시작·끝나는 거리(m)
const OUTER_R0 := RADIUS + 1.5
const OUTER_R1 := 86.0


## 3.12.4 땅 얼룩 높이: 서로 겹치는 판은 높이가 PATCH_GAP 이상 다르게 PATCH_STEP씩 층을 나눈다.
## 같은 높이로 겹친 판은 그래픽 카드(Intel 등)에서 앞뒤가 픽셀마다 갈려 빗살무늬가 생긴다(Windows 시험 3-3).
const PATCH_STEP := 0.008
const PATCH_GAP := 0.006
const PATCH_LAYERS := 8
const MEADOW_TOP := -0.145
const OUTER_PATCH_TOP := -0.12
const CRETACEOUS_PATCH_TOP := -0.10
## 놓은 땅 판: [가운데(x·z), 닿는 반지름, 윗면 높이]
var ground_patches: Array = []


## c 자리에 reach 반지름 판을 놓을 때, 겹치는 판과 높이가 PATCH_GAP 이상 다른 가장 낮은 층(없으면 NAN)
func _patch_top(c: Vector3, reach: float, base_top: float) -> float:
	var c2 := Vector2(c.x, c.z)
	for k in PATCH_LAYERS:
		var top := base_top + PATCH_STEP * float(k)
		var clash := false
		for g in ground_patches:
			if c2.distance_to(g[0]) < reach + float(g[1]) and absf(top - float(g[2])) < PATCH_GAP:
				clash = true
				break
		if not clash:
			return top
	return NAN


## 땅 얼룩 하나를 층을 골라 놓는다. 알맞은 층이 없으면 놓지 않는다.
func _place_patch(n: Node3D, c: Vector3, radius: float, col: Color, base_top: float) -> bool:
	var reach := radius * 1.2   # floor_patch는 한쪽으로 1.2배까지 늘인다
	var top := _patch_top(c, reach, base_top)
	if is_nan(top):
		return false
	ground_patches.append([Vector2(c.x, c.z), reach, top])
	DinoFlora.floor_patch(n, Vector3(c.x, top - 0.03, c.z), radius, col)
	return true


## n의 자식들을 자리(땅 위 x·z)에 따라 cell 크기 칸으로 나눠 칸마다 한 덩어리로 굽는다. 돌려주는 노드 아래 칸 노드들이 붙는다.
static func bake_chunks(n: Node3D, cell: float) -> Node3D:
	var out := Node3D.new()
	var groups := {}
	for ch in n.get_children():
		if not (ch is Node3D):
			continue
		var p := (ch as Node3D).position
		var key := Vector2i(floori(p.x / cell), floori(p.z / cell))
		if not groups.has(key):
			groups[key] = Node3D.new()
		n.remove_child(ch)
		(groups[key] as Node3D).add_child(ch)
	for key in groups.keys():
		var baked := BlockKit.bake_blocks(groups[key])
		baked.name = "Chunk_%d_%d" % [key.x, key.y]
		out.add_child(baked)
	n.free()
	return out


## 3.12.4 키 큰 나무를 비우는 거리: 바깥 공룡이 걷는 길에서 8m, 서 있는 자리에서 8.6m
const TALL_GAP := 6.2
## 심은 키 큰 나무: [자리, 꼭대기 높이, 잎 반지름](카메라 가림 계산과 시험에 쓴다)
var tall_spots: Array = []


static func tall_blocked(p: Vector3) -> bool:
	return dino_spot(p, TALL_GAP)


## 바깥 바닥에 아무것도 두지 않는 곳: 호수·화산·백악기 들판(따로 채움)·공룡이 서거나 걷는 자리
static func outer_blocked(p: Vector3, gap: float) -> bool:
	var r := Vector2(p.x, p.z).length()
	var a := atan2(p.z, p.x)
	if p.distance_to(LAKE_C) < LAKE_R + 1.5 + gap or p.distance_to(VOLCANO_POS) < 27.0:
		return true
	if in_cretaceous(p, 0.0) or (r < 66.0 and a > CRETACEOUS_FROM - 0.06 and a < CRETACEOUS_TO + 0.06):
		return true
	return dino_spot(p, gap)


## 공룡이 서 있거나 걷는 길에 가까운지(발이 덤불에 묻히지 않게)
static func dino_spot(p: Vector3, gap: float) -> bool:
	var r := Vector2(p.x, p.z).length()
	var a := atan2(p.z, p.x)
	for d in dino_plan():
		var mode := String(d["mode"])
		if mode == "graze" and p.distance_to(d["pos"]) < 2.6 + gap:
			return true
		if mode == "walk" and float(d["radius"]) > RADIUS:
			var am := 0.08 + maxf(gap, 0.0) / maxf(r, 1.0)
			if absf(r - float(d["radius"])) < 1.8 + gap and a > float(d["from"]) - am and a < float(d["to"]) + am:
				return true
	return false


## 마을 바깥 숲 바닥: 땅 얼룩 판과 낮은 덤불(양치식물·속새·이끼 둔덕·바위·쓰러진 통나무·작은 소철). 꽃과 풀은 없다.
func _outer_floor(n: Node3D) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261231
	var cols := [Color("#5f7a3a"), Color("#8c7a52"), Color("#9a8458"), Color("#6f8f45"), Color("#57703a")]
	var placed := 0
	var guard := 0
	while placed < 320 and guard < 5000:   # 땅 얼룩
		guard += 1
		var a := rng.randf() * TAU
		var r := sqrt(rng.randf_range(OUTER_R0 * OUTER_R0, OUTER_R1 * OUTER_R1))
		var p := Vector3(cos(a), -0.15, sin(a)) * Vector3(r, 1.0, r)
		if outer_blocked(Vector3(p.x, 0, p.z), -2.0):
			continue
		if _place_patch(n, p, rng.randf_range(1.6, 3.8), cols[rng.randi() % cols.size()], OUTER_PATCH_TOP):
			placed += 1
	placed = 0
	guard = 0
	while placed < 520 and guard < 9000:   # 낮은 덤불
		guard += 1
		var a2 := rng.randf() * TAU
		var r2 := sqrt(rng.randf_range(OUTER_R0 * OUTER_R0, 80.0 * 80.0))
		var q := Vector3(cos(a2), 0, sin(a2)) * r2
		if outer_blocked(q, 0.0):
			continue
		var roll := rng.randf()
		if roll < 0.36:
			DinoFlora.fern(n, q, rng.randf_range(1.1, 1.7), rng.randf() * TAU)
		elif roll < 0.55:
			DinoFlora.horsetail(n, q, rng.randf_range(0.9, 1.3), rng.randf() * TAU)
		elif roll < 0.72:
			DinoFlora.moss_mound(n, q, rng.randf_range(0.8, 1.5))
		elif roll < 0.82:
			DinoFlora.rock(n, q, rng.randf_range(0.7, 1.3))
		elif roll < 0.9:
			DinoFlora.fallen_log(n, q, rng.randf_range(0.9, 1.2), rng.randf() * TAU)
		else:
			DinoFlora.cycad(n, q, rng.randf_range(0.7, 1.0))
		placed += 1


## 백악기 들판 바닥: 밝은 땅 얼룩, 낮은 꽃 무리(꽃은 이 들판에만), 양치식물. 걷는 공룡 길·풀 뜯는 자리·시간의 문 앞은 비운다.
func _cretaceous_floor(n: Node3D) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 20270101
	var cols := [Color("#9cb766"), Color("#b4a46c"), Color("#86a556"), Color("#a7b06a")]
	var petals := [Color("#f2a7c3"), Color("#fff1a8"), Color("#f7f2ea"), Color("#e9a0d0")]
	var placed := 0
	var guard := 0
	while placed < 230 and guard < 5000:
		guard += 1
		var a := rng.randf_range(CRETACEOUS_FROM, CRETACEOUS_TO)
		var r := rng.randf_range(CRETACEOUS_R0 - 1.0, CRETACEOUS_R1 + 6.0)
		var p := Vector3(cos(a), 0, sin(a)) * r
		if p.distance_to(VOLCANO_POS) < 27.0 or p.distance_to(LAKE_C) < LAKE_R + 2.0 or p.distance_to(TIME_GATE_POS) < 5.0:
			continue
		if placed < 70:
			if not _place_patch(n, p, rng.randf_range(1.8, 3.6), cols[rng.randi() % cols.size()], CRETACEOUS_PATCH_TOP):
				continue
		elif dino_spot(p, 0.0):
			continue
		elif placed < 190:
			DinoFlora.flower_patch(n, p, rng.randf_range(0.8, 1.3), petals[rng.randi() % petals.size()])
		else:
			DinoFlora.fern(n, p, rng.randf_range(0.9, 1.3), rng.randf() * TAU)
		placed += 1


## 마을 바깥 양치식물 덮개(낮은 잎 무리). 칸마다 따로 그려 화면 밖은 빼고 그린다.
func _build_outer_fern_cover() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 20270102
	var groups := {}
	var patches := 0
	var guard := 0
	while patches < 700 and guard < 12000:
		guard += 1
		var a := rng.randf() * TAU
		var r := sqrt(rng.randf_range(OUTER_R0 * OUTER_R0, 80.0 * 80.0))
		var c := Vector3(cos(a), 0, sin(a)) * r
		if outer_blocked(c, -0.5):
			continue
		patches += 1
		var key := Vector2i(floori(c.x / FLORA_CELL), floori(c.z / FLORA_CELL))
		if not groups.has(key):
			groups[key] = [[], []]
		var fronds := rng.randi_range(5, 7)
		var turn := rng.randf() * TAU
		var sc := rng.randf_range(0.8, 1.3)
		for k in fronds:
			var fa := turn + TAU * float(k) / float(fronds)
			var b := Basis(Vector3.UP, fa) * Basis(Vector3.RIGHT, -0.6)
			var p := c + Vector3(sin(fa), 0, cos(fa)) * 0.32 * sc + Vector3(0, 0.22 * sc, 0)
			groups[key][0].append(Transform3D(b.scaled(Vector3(1.0, 1.0, sc)), p))
			groups[key][1].append(Color("#4f8a3e").lerp(Color("#8fbf5e"), rng.randf()))
	var root := Node3D.new()
	root.name = "OuterFernCover"
	var bm := BoxMesh.new()
	bm.size = Vector3(0.16, 0.03, 0.8)
	var count := 0
	for key in groups.keys():
		var mm := MeshKit.multimesh(bm, groups[key][0], groups[key][1])
		mm.material_override = BlockKit.plastic_glow_vc()
		mm.name = "Cell_%d_%d" % [key.x, key.y]
		count += (groups[key][0] as Array).size()
		root.add_child(mm)
	root.set_meta("patches", patches)
	root.set_meta("leaves", count)
	add_child(root)


# ================================================================ 3.12.1 시간의 문과 백악기 들판

## 시간의 문 너머 백악기 들판 안인지(마을 밖, 방향 0.55~1.25 라디안, 38~58m). pad만큼 넓혀 본다.
static func in_cretaceous(p: Vector3, pad := 0.0) -> bool:
	var r := Vector2(p.x, p.z).length()
	var a := atan2(p.z, p.x)
	var da := pad / maxf(r, 1.0)
	return r > CRETACEOUS_R0 - pad and r < CRETACEOUS_R1 + pad and a > CRETACEOUS_FROM - da and a < CRETACEOUS_TO + da


## 백악기 들판 꽃 피는 나무(목련을 닮은 둥근 나무, 분홍·흰 꽃)와 꽃덤불. 쥐라기 숲에는 없는 꽃을 여기서만 보여 준다.
func _cretaceous_flora(n: Node3D, rng: RandomNumberGenerator) -> void:
	var spots: Array = []
	for d in dino_plan():
		if String(d["species"]) in DinoKit.CRETACEOUS and String(d["mode"]) == "graze":
			spots.append(d["pos"])
	var placed := 0
	var guard := 0
	while placed < 34 and guard < 900:
		guard += 1
		var a := rng.randf_range(CRETACEOUS_FROM, CRETACEOUS_TO)
		var r := rng.randf_range(CRETACEOUS_R0 + 3.0, CRETACEOUS_R1)
		var p := Vector3(cos(a), 0, sin(a)) * r
		var bad := p.distance_to(VOLCANO_POS) < 28.0 or p.distance_to(LAKE_C) < LAKE_R + 3.0
		for q in spots:
			if p.distance_to(q) < 4.5:
				bad = true
		for d2 in dino_plan():   # 걷는 백악기 공룡 길(둥근 호)은 비운다
			if String(d2["species"]) in ["parasaur", "trex"] and absf(r - float(d2["radius"])) < 2.2:
				bad = true
		if bad:
			continue
		if placed < 12:
			if a > 0.68 and a < 1.08:   # 꽃나무는 들판 양옆에만(관찰대에서 가운데 공룡이 가리지 않게)
				continue
			DinoFlora.magnolia(n, p, rng.randf_range(1.0, 1.4), rng.randf() < 0.5)
		else:
			DinoFlora.flower_bush(n, p, rng.randf_range(0.8, 1.2), rng.randf() < 0.5)
		placed += 1


## 시간의 문: 이끼 낀 돌기둥 둘과 위 판돌, 기둥 사이에 청록빛으로 도는 둥근 고리. 문 위 표지와 시대 글.
func _build_time_gate() -> void:
	time_gate = Node3D.new()
	time_gate.name = "TimeGate"
	time_gate.position = TIME_GATE_POS
	time_gate.rotation.y = atan2(-TIME_GATE_POS.x, -TIME_GATE_POS.z)   # 앞(+z)이 마을 가운데를 본다
	var n := Node3D.new()
	for x in [-2.3, 2.3]:
		n.add_child(MeshKit.box(Vector3(0.9, 4.2, 0.9), Color("#9b8f7d"), Vector3(x, 2.1, 0)))
		n.add_child(MeshKit.box(Vector3(1.1, 0.35, 1.1), Color("#6f8a52"), Vector3(x, 4.3, 0)))
		n.add_child(MeshKit.box(Vector3(1.2, 0.4, 1.2), Color("#8a7f6e"), Vector3(x, 0.2, 0)))
	n.add_child(MeshKit.box(Vector3(6.0, 0.7, 1.1), Color("#a89c88"), Vector3(0, 4.75, 0)))
	n.add_child(MeshKit.sphere(0.32, Color("#7ff3e0"), Vector3(0, 5.3, 0), 1.0, 10))
	add_child(time_gate)
	time_gate.add_child(BlockKit.bake_blocks(n))
	var ring := Node3D.new()
	ring.name = "Ring"
	for k in 18:
		var a := TAU * float(k) / 18.0
		ring.add_child(MeshKit.sphere(0.2, Color("#59d8c8").lerp(Color("#b6fff4"), float(k % 3) / 2.0), Vector3(cos(a) * 1.55, sin(a) * 1.55, 0), 0.9, 8))
	var veil := MeshKit.sphere(1.45, Color("#9ff0e6"), Vector3.ZERO, 0.35, 18)
	veil.scale = Vector3(1.0, 1.0, 0.06)
	ring.add_child(veil)
	ring.position = Vector3(0, 2.3, 0)
	time_gate.add_child(ring)
	var tag := MeshKit.name_tag("시간의 문 · 너머는 백악기", 34, Color.WHITE, Color("#00796b"))
	tag.name = "GateTag"
	tag.position = Vector3(0, 6.6, 0)
	time_gate.add_child(tag)
	var era := MeshKit.text3d("약 1억 4500만 ~ 6600만 년 전", 26, Color("#3e2723"), Color("#fff8e1"))
	era.name = "GateEra"
	era.position = Vector3(0, 7.7, 0)
	time_gate.add_child(era)


func _process(delta: float) -> void:
	_frame_camera(delta)
	declutter_tags()
	if time_gate == null or Settings.reduce_motion:
		return
	var ring := time_gate.get_node_or_null("Ring") as Node3D
	if ring:
		ring.rotation.z += delta * 0.5


# ================================================================ 3.12.4 이름표 겹침 숨기기

## 이름표 사이 여백(화면 픽셀)
const TAG_MARGIN := 4.0


## 보이려는 이름표들을 화면 자리로 바꿔 겹치면 덜 중요한 쪽을 숨긴다(Windows 시험 3-4).
## 우선순위: 망원경으로 보는 공룡 > 주인공에 가까운 공룡 > 관찰대 > 시간의 문(이름표·연대 글 한 묶음).
## 망원경 보기 중에는 보는 공룡 이름표만 남긴다. 보이게 된 이름표 묶음 목록을 돌려준다(시험용).
func declutter_tags() -> Array:
	var cam: Camera3D = rig.camera if rig else null
	if cam == null or not cam.is_inside_tree():
		return []
	var pp := player.global_position if player else Vector3.ZERO
	var groups: Array = []   # [우선순위, 이름표 배열, 숨김 함수]
	for c in dinos:
		var d := c as DinoCreature
		var t := d.tag_node()
		if t == null:
			continue
		var want := d.tag_wanted()
		var pri := 1.0 + d.global_position.distance_to(pp) / 1000.0
		if watching():
			want = d == _watch
			pri = 0.0
		groups.append([pri, [t], d, want])
	for l in lookouts:
		var lk := l as DinoLookout
		if lk.tag:
			groups.append([2.0 + lk.global_position.distance_to(pp) / 1000.0, [lk.tag], lk, not watching()])
	if time_gate:
		var gt := time_gate.get_node_or_null("GateTag") as Label3D
		var ge := time_gate.get_node_or_null("GateEra") as Label3D
		if gt and ge:
			groups.append([3.0, [gt, ge], time_gate, not watching()])
	groups.sort_custom(func(a, b): return float(a[0]) < float(b[0]))
	var placed: Array = []
	var shown: Array = []
	for g in groups:
		var show := bool(g[3])
		var rects: Array = []
		if show:
			for t in g[1]:
				var rr := _tag_rect(cam, t as Label3D)
				if rr.size == Vector2.ZERO:
					continue
				rects.append(rr)
			for rr in rects:
				for q in placed:
					if (rr as Rect2).grow(TAG_MARGIN * 0.5).intersects((q as Rect2).grow(TAG_MARGIN * 0.5)):
						show = false
		if show:
			placed.append_array(rects)
			shown.append(g[1])
		var owner: Object = g[2]
		if owner is DinoCreature:
			(owner as DinoCreature).tag_hidden = not show
			(owner as DinoCreature).tag_node().visible = show
		else:
			for t in g[1]:
				(t as Label3D).visible = show
	return shown


## 이름표가 화면에서 차지하는 사각형(픽셀). 카메라 뒤면 빈 사각형.
static func _tag_rect(cam: Camera3D, t: Label3D) -> Rect2:
	var c := t.global_position
	if cam.is_position_behind(c):
		return Rect2()
	var font := t.font if t.font else UiTheme.font("bold")
	var w := font.get_string_size(t.text, HORIZONTAL_ALIGNMENT_LEFT, -1, t.font_size).x + float(t.font_size) * 0.9
	var h := float(t.font_size) * 1.35
	var sc := t.global_transform.basis.get_scale().x
	var right := cam.global_transform.basis.x * (w * t.pixel_size * sc * 0.5)
	var up := cam.global_transform.basis.y * (h * t.pixel_size * sc * 0.5)
	var a := cam.unproject_position(c - right - up)
	var b := cam.unproject_position(c + right + up)
	return Rect2(a, Vector2.ZERO).expand(b).abs()


# ================================================================ 3.12.2 큰 공룡이 다 보이는 카메라

## 이만큼 키가 크면 카메라가 몸 전체를 담는다(m)
const BIG_DINO_H := 2.2
## 이 거리 안(땅 위, m)에 들어온 큰 공룡을 담고, 멀어지면 놓는다(조금 더 멀리서 놓아 흔들리지 않게)
const FRAME_NEAR := 15.0
const FRAME_FAR := 19.0
## 관찰대 망원경 보기 시간(초)
const WATCH_SECS := 6.0

var framed: DinoCreature
var _watch: DinoCreature
var _watch_left := 0.0
var _watch_from := Vector3.ZERO


## 3.12.4: 망원경 보기에서 가림을 피해 돌려 볼 카메라 각도(지금 각도부터)와 가려도 되는 몫
const WATCH_YAWS := [0.0, 30.0, -30.0, 60.0, -60.0, 90.0, -90.0]
const WATCH_OCCLUSION_OK := 0.05
var watch_yaw_saved := NAN
var _watch_yaw_set := NAN


## 관찰대에서 부른다: 그 종 가운데 시간의 문·키 큰 나무에 가리지 않는 공룡을 몇 초 화면 가득 보여 준다.
## 지금 카메라 각도에서 가까운 공룡부터 보고, 모두 가리면 카메라를 30°씩 90°까지 돌려 찾는다(Windows 시험 3-2).
## 끝나면 아이가 쓰던 각도로 돌아간다.
func watch(species: String, from: Vector3) -> void:
	var cands: Array = []
	for c in dinos:
		if (c as DinoCreature).species == species:
			cands.append(c)
	cands.sort_custom(func(a, b): return (a as Node3D).global_position.distance_to(from) < (b as Node3D).global_position.distance_to(from))
	if cands.is_empty():
		return
	_end_watch()
	var base_yaw: float = rig.yaw_deg if rig else 45.0
	var best: DinoCreature = cands[0]
	var best_yaw := base_yaw
	var best_occ := INF
	for off in WATCH_YAWS:
		var yaw := wrapf(base_yaw + float(off), -180.0, 180.0)
		for c in cands:
			var occ := view_occlusion((c as DinoCreature).frame_points(), yaw)
			if occ < best_occ - 0.001:
				best_occ = occ
				best = c
				best_yaw = yaw
		if best_occ <= WATCH_OCCLUSION_OK:
			break
	_watch = best
	_watch_left = WATCH_SECS
	_watch_from = player.global_position if player else Vector3.ZERO
	if rig and absf(wrapf(best_yaw - base_yaw, -180.0, 180.0)) > 0.5:
		watch_yaw_saved = base_yaw
		rig.yaw_deg = best_yaw
		_watch_yaw_set = best_yaw


## 망원경 보기를 끝낸다. 카메라를 돌렸고 아이가 그새 직접 돌리지 않았으면 원래 각도로 돌린다.
func _end_watch() -> void:
	if rig and not is_nan(watch_yaw_saved) and absf(wrapf(rig.yaw_deg - _watch_yaw_set, -180.0, 180.0)) < 0.5:
		rig.yaw_deg = watch_yaw_saved
	watch_yaw_saved = NAN
	_watch_yaw_set = NAN
	_watch = null
	_watch_left = 0.0


## 내려다보기 카메라(직교, 35° 내려다봄)가 yaw 각도에서 target 점들을 볼 때 앞을 가리는 몫(0~1).
## 가리개: 시간의 문, 키 큰 나무(target 25m 안). 화면 위 사각형이 겹치고 카메라에 더 가까우면 가린다고 본다.
func view_occlusion(target: Array, yaw: float) -> float:
	if target.is_empty():
		return 0.0
	var b := Basis(Vector3.UP, deg_to_rad(yaw))
	var pitch := deg_to_rad(-CameraRig.PITCH_DEG)
	var right := b * Vector3.RIGHT
	var up := b * Vector3(0, cos(pitch), -sin(pitch))
	var toward := b * Vector3(0, sin(pitch), cos(pitch))
	var tr := _screen_rect(target, right, up)
	var area := tr.get_area()
	if area <= 0.0001:
		return 0.0
	var tdepth := 0.0
	var ground := Vector3.ZERO
	for q in target:
		tdepth += (q as Vector3).dot(toward)
		ground += q
	tdepth /= float(target.size())
	ground /= float(target.size())
	var covered := 0.0
	for occ in occluders_near(ground, 25.0):
		var od := 0.0
		for q in occ:
			od += (q as Vector3).dot(toward)
		if od / float(occ.size()) <= tdepth + 0.5:
			continue   # 공룡과 같은 깊이거나 뒤에 있다
		covered += tr.intersection(_screen_rect(occ, right, up)).get_area()
	return clampf(covered / area, 0.0, 1.0)


static func _screen_rect(pts: Array, right: Vector3, up: Vector3) -> Rect2:
	var p0 := Vector2((pts[0] as Vector3).dot(right), (pts[0] as Vector3).dot(up))
	var r := Rect2(p0, Vector2.ZERO)
	for q in pts:
		r = r.expand(Vector2((q as Vector3).dot(right), (q as Vector3).dot(up)))
	return r


## 가리개 점 묶음(월드): 시간의 문 상자, around 반경 안 키 큰 나무의 잎 상자
func occluders_near(around: Vector3, radius: float) -> Array:
	var out: Array = []
	if time_gate:
		var gate: Array = []
		for i in 8:
			gate.append(time_gate.global_transform * AABB(Vector3(-3.0, 0, -0.6), Vector3(6.0, 5.2, 1.2)).get_endpoint(i))
		out.append(gate)
	for t in tall_spots:
		var g := to_global(t[0])
		if Vector2(g.x - around.x, g.z - around.z).length() > radius:
			continue
		var top := float(t[1])
		var cr := float(t[2])
		var box: Array = []
		for i in 8:
			box.append(g + AABB(Vector3(-cr, maxf(top - cr * 2.0, 0.0), -cr), Vector3(cr * 2.0, minf(cr * 2.0, top), cr * 2.0)).get_endpoint(i))
		out.append(box)
	return out


func watching() -> bool:
	return _watch != null and _watch_left > 0.0


## 아이 가까이 있는 가장 가까운 큰 공룡(없으면 null). 지금 담고 있는 공룡은 FRAME_FAR까지 그대로 둔다.
func nearest_big_dino(at: Vector3) -> DinoCreature:
	var best: DinoCreature = null
	var bd := INF
	for c in dinos:
		var d := c as DinoCreature
		if d.box_height() < BIG_DINO_H:
			continue
		var gd := Vector2(d.global_position.x - at.x, d.global_position.z - at.z).length()
		var lim := FRAME_FAR if d == framed else FRAME_NEAR
		if gd < lim and gd < bd:
			bd = gd
			best = d
	return best


func _frame_camera(delta: float) -> void:
	if rig == null or player == null:
		return
	if _watch != null and not watching():
		_end_watch()
	if watching():
		_watch_left -= delta
		var v := Vector2(player.velocity.x, player.velocity.z).length() if player is CharacterBody3D else 0.0
		if v > 0.8 or player.global_position.distance_to(_watch_from) > 2.5:
			_watch_left = 0.0   # 걸으면 바로 아이 쪽으로 돌아온다
		else:
			rig.frame_points(_watch.frame_points())
			return
	framed = nearest_big_dino(player.global_position)
	if framed == null:
		rig.clear_frame()
		return
	var pts: Array = framed.frame_points()
	var pp := player.global_position
	pts.append(pp)
	pts.append(pp + Vector3(0, 1.9, 0))
	rig.frame_points(pts)
