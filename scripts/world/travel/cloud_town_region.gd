class_name CloudTownRegion
extends RegionBase
## C: 네 번째 마을 "구름 마을"(docs/expansion/PLAN_C.md, ADR-026 보탬).
## - 하늘에 뜬 구름 섬. 기차가 아니라 열기구로 오간다(towns.json travel "balloon", BalloonRideRegion).
## - 다른 마을처럼 상주하지 않는다. 열기구에서 내릴 때 짓고, 떠날 때 없앤다(RegionHost).
## - 북쪽(-z) 끝에 열기구 정류장(BalloonPad). 광장 한가운데 무지개 다리(RainbowArch)가 무지개 등급에 따라 색을 되찾는다.
## - 마을 곳곳 꾸미기 자리 여덟 곳(CloudDecorSpot)에 구름 소품을 놓아 마을을 꾸민다(C3).
## - 섬 아래로는 구름 바다가 깔린다. 하늘은 마인드 타운과 같은 하늘을 쓴다.
## 지역 안 좌표: 광장 가운데가 (0, 0), 정류장이 -z 쪽.

const ID := "cloud_town"
const ORIGIN := Vector3(0, 0, -4000)
const RADIUS := 32.0
const WALK_RADIUS := 27.5
const PLAZA_R := 6.0
const STATION_POS := Vector3(0, 0, -22.0)
## 열기구에서 내려 서는 자리(정류장 앞, 광장 쪽)
const SPAWN := Vector3(0.6, 0, -15.6)
## 배움터 네 곳 자리(facilities.json pos와 같음)
const SPOTS := {"cloud_science": Vector3(14.0, 0, 2.5), "cloud_math": Vector3(4.5, 0, 14.5),
	"cloud_post": Vector3(-10.5, 0, 11.0), "cloud_story": Vector3(-15.0, 0, -4.0)}
## C3 꾸미기 자리 여덟 곳(배움터·선생님·축제 자리·정류장 길과 떨어지게 골랐다)
const DECOR_SLOTS := [Vector3(3.4, 0, 8.3), Vector3(-6.4, 0, 6.4), Vector3(-8.3, 0, -3.4), Vector3(8.3, 0, -3.4),
	Vector3(-2.6, 0, 12.7), Vector3(-7.2, 0, -10.8), Vector3(7.3, 0, -10.8), Vector3(10.8, 0, -7.2)]
const SEA_Y := -9.0
const URU_POS := Vector3(3.0, 0, 3.8)

var player: PlayerController
var rig: CameraRig
var station: BalloonPad
var arch: RainbowArch
var residents := {}
var sites := {}
var decor_spots: Array = []
var festival: Node3D
var _grade := -1
var _sun: DirectionalLight3D


func _init() -> void:
	region_id = ID
	name = "Region_cloud_town"


func _ready() -> void:
	position = ORIGIN
	_build_ground()
	_build_plaza()
	_build_scenery()
	_build_sites()
	_build_decor()
	_build_people()
	station = BalloonPad.new()
	station.setup(ID)
	station.position = STATION_POS
	add_child(station)
	_sun = DirectionalLight3D.new()
	_sun.rotation_degrees = Vector3(-55, -30, 0)
	_sun.light_energy = 0.85
	_sun.light_color = Color("#fff4fb")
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
	for sp in decor_spots:
		(sp as CloudDecorSpot).refresh()
	Audio.step_sound = "cloud_step"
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
	return "cloud"


static func ground_color(kind: String) -> Color:
	match kind:
		"plaza":
			return Color("#f0d3e4")
		"rim":
			return Color("#b3a5dc")
		"path":
			return Color("#f4e2a6")
	return Color("#e2dbf1")


## 구름 땅 색: 넓게 번지는 분홍·하늘·연보라 얼룩(타일마다 조금씩 다르게)
static func cloud_tint(p: Vector2) -> Color:
	var base := ground_color("cloud")
	var u := sin(p.x * 0.19 + 0.7) + cos(p.y * 0.23 - p.x * 0.06)
	var v := sin(p.y * 0.17 + 1.9) + cos(p.x * 0.13 + p.y * 0.08)
	var c := base
	if u > 0.6:
		c = base.lerp(Color("#f1d2e5"), clampf((u - 0.6) * 0.9, 0.0, 1.0))
	elif v > 0.7:
		c = base.lerp(Color("#cfe1f6"), clampf((v - 0.7) * 0.9, 0.0, 1.0))
	elif u < -0.9:
		c = base.lerp(Color("#d4c9ee"), clampf((-u - 0.9) * 0.9, 0.0, 1.0))
	return c


func _build_ground() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 20270101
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
			if kind == "cloud":
				col = cloud_tint(c)
			xs.append(Transform3D(Basis.IDENTITY, Vector3(c.x, 0, c.y)))
			cs.append(col.lightened(j) if j > 0.0 else col.darkened(-j))
	# 3.10.1: 모서리 깎음을 줄여 타일 격자선이 덜 보이게(구름 땅이 욕실 타일처럼 보이지 않게)
	var tiles := MeshKit.multimesh(BlockKit.tile_mesh(2.0, 0.5, 0.012), xs, cs)   # 3.10.1: 모서리 홈을 얕게(격자선이 하얗게 뜨지 않게)
	tiles.material_override = BlockKit.plastic_glow_vc()
	tiles.name = "CloudTiles"
	add_child(tiles)
	var body := StaticBody3D.new()
	var cs3 := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(90, 0.4, 90)
	cs3.shape = sh
	body.add_child(cs3)
	body.position = Vector3(0, -0.2, 0)
	add_child(body)
	# 섬 아랫면(둥근 구름 덩이)과 아래 구름 바다
	var n := Node3D.new()
	for k in 30:
		var a := TAU * float(k) / 30.0
		var s := MeshKit.sphere(rng.randf_range(3.2, 4.4), Color("#ffffff").darkened(rng.randf_range(0.0, 0.05)), Vector3(cos(a), 0, sin(a)) * (RADIUS - 1.0) + Vector3(0, -2.4, 0), 0.0, 12)
		s.scale = Vector3(1.3, 0.75, 1.3)
		n.add_child(s)
	for k in 10:
		var a := TAU * float(k) / 10.0 + 0.2
		var s := MeshKit.sphere(rng.randf_range(5.0, 7.0), Color("#efeaf8"), Vector3(cos(a), 0, sin(a)) * 16.0 + Vector3(0, -5.0, 0), 0.0, 12)
		s.scale = Vector3(1.4, 0.6, 1.4)
		n.add_child(s)
	var sea := MeshKit.cylinder(110.0, 0.2, Color("#f4f1fb"), Vector3(0, SEA_Y, 0), -1.0, 40)
	n.add_child(sea)
	for k in 26:
		var a := rng.randf() * TAU
		var r := rng.randf_range(42.0, 90.0)
		var s := MeshKit.sphere(rng.randf_range(3.0, 7.0), Color("#ffffff"), Vector3(cos(a), 0, sin(a)) * r + Vector3(0, SEA_Y + 0.5, 0), 0.0, 12)
		s.scale = Vector3(1.6, 0.5, 1.2)
		n.add_child(s)
	var under := MeshKit.bake(n)   # 3.10.1: 구름은 둥근 공 그대로 굽는다(납작한 판처럼 보이지 않게)
	under.name = "CloudSea"
	add_child(under)


func _build_plaza() -> void:
	arch = RainbowArch.new()
	arch.position = Vector3(0, 0, 0.5)
	add_child(arch)
	var n := Node3D.new()
	# 광장 둘레 별 등 네 개
	for k in 4:
		var a := TAU * float(k) / 4.0 + PI / 4.0
		var lp := Vector3(sin(a), 0, cos(a)) * (PLAZA_R + 0.4)
		n.add_child(MeshKit.box(Vector3(0.18, 2.6, 0.18), Color("#b39ddb"), lp + Vector3(0, 1.3, 0)))
		n.add_child(MeshKit.sphere(0.3, Color("#fff6c8"), lp + Vector3(0, 2.85, 0), 1.0, 10))
		var s := MeshKit.sphere(0.34, Color("#ffffff"), lp + Vector3(0, 0.15, 0), 0.0, 10)
		s.scale = Vector3(1.3, 0.6, 1.3)
		n.add_child(s)
	add_child(BlockKit.bake_blocks(n))


## 구름 솜 나무(줄기 + 솜뭉치)
static func cotton_tree(n: Node3D, p: Vector3, sc: float, col: Color) -> void:
	n.add_child(MeshKit.cylinder(0.16 * sc, 1.5 * sc, Color("#d7ccc8"), p + Vector3(0, 0.75 * sc, 0), 0.12 * sc, 8))
	for q in [Vector3(0, 2.0, 0), Vector3(0.55, 1.7, 0.1), Vector3(-0.5, 1.75, -0.1), Vector3(0.1, 2.45, 0.15)]:
		n.add_child(MeshKit.sphere(0.62 * sc, col, p + q * sc, 0.0, 10))


## 경치: 가장자리 구름 둔덕 고리, 솜 나무, 별 막대, 멀리 떠 있는 작은 구름 섬. 한 덩어리로 굽는다.
func _build_scenery() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 20270102
	var n := Node3D.new()
	var tree_cols := [Color("#f8bbd0"), Color("#b3e5fc"), Color("#fff59d"), Color("#c5e1a5"), Color("#d1c4e9")]
	# 바깥 고리: 솜 나무와 구름 더미
	var placed := 0
	var guard := 0
	while placed < 34 and guard < 900:
		guard += 1
		var a := rng.randf() * TAU
		var r := rng.randf_range(22.0, 30.5)
		var p := Vector3(cos(a), 0, sin(a)) * r
		if not clear_spot(p, 2.2):
			continue
		if rng.randf() < 0.6:
			cotton_tree(n, p, rng.randf_range(0.85, 1.25), tree_cols[rng.randi() % tree_cols.size()])
		else:
			var s := MeshKit.sphere(rng.randf_range(1.0, 1.8), Color("#fbfaff"), p + Vector3(0, 0.2, 0), 0.0, 12)
			s.scale = Vector3(1.5, 0.6, 1.1)
			n.add_child(s)
		placed += 1
	# 안쪽: 작은 솜 나무와 별 막대
	guard = 0
	placed = 0
	while placed < 14 and guard < 600:
		guard += 1
		var p2 := Vector3(rng.randf_range(-22.0, 22.0), 0, rng.randf_range(-22.0, 22.0))
		if p2.length() > RADIUS - 3.0 or p2.length() < PLAZA_R + 2.5 or not clear_spot(p2, 1.6):
			continue
		if rng.randf() < 0.6:
			cotton_tree(n, p2, rng.randf_range(0.6, 0.85), tree_cols[rng.randi() % tree_cols.size()])
		else:
			n.add_child(MeshKit.box(Vector3(0.1, 1.4, 0.1), Color("#ffffff"), p2 + Vector3(0, 0.7, 0)))
			n.add_child(MeshKit.sphere(0.2, Color("#ffe082"), p2 + Vector3(0, 1.5, 0), 0.8, 8))
		placed += 1
	# 멀리 떠 있는 작은 구름 섬(지붕 집 하나씩)
	for k in 7:
		var a := TAU * float(k) / 7.0 + 0.4
		var c := Vector3(cos(a), 0, sin(a)) * rng.randf_range(48.0, 62.0) + Vector3(0, rng.randf_range(-3.0, 6.0), 0)
		for j in 4:
			var s := MeshKit.sphere(rng.randf_range(2.0, 3.0), Color("#ffffff"), c + Vector3(rng.randf_range(-2.5, 2.5), 0, rng.randf_range(-2.0, 2.0)), 0.0, 10)
			s.scale = Vector3(1.4, 0.6, 1.2)
			n.add_child(s)
		if k % 2 == 0:
			n.add_child(MeshKit.box(Vector3(2.2, 1.8, 2.0), Color("#fdfbff"), c + Vector3(0, 1.8, 0)))
			n.add_child(MeshKit.prism(Vector3(2.6, 1.2, 2.4), tree_cols[k % tree_cols.size()].darkened(0.1), c + Vector3(0, 3.3, 0)))
	add_child(BlockKit.bake_blocks(n))
	_build_rim()


## 3.10.1: 섬 가장자리를 두르는 몽글몽글한 구름 테두리(둥근 공, 안쪽은 조금 걸치게)
func _build_rim() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 20270103
	var n := Node3D.new()
	for k in 72:
		var a := TAU * float(k) / 72.0 + rng.randf_range(-0.02, 0.02)
		var r := RADIUS + rng.randf_range(-0.2, 0.9)
		var p := Vector3(cos(a), 0, sin(a)) * r
		var s := MeshKit.sphere(rng.randf_range(1.2, 1.9), Color("#ffffff").lerp(Color("#efe9fa"), rng.randf()), p + Vector3(0, 0.15, 0), 0.0, 14)
		s.scale = Vector3(1.35, 0.62, 1.15)
		n.add_child(s)
	var rim := MeshKit.bake(n)
	rim.name = "CloudRim"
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


func _build_sites() -> void:
	for f in TownTravel.town_facilities(ID):
		var site := CloudSite.new()
		site.setup(f)
		add_child(site)
		sites[String(f["id"])] = site
	EventBus.facility_stage_changed.connect(_on_stage_changed)


func _build_decor() -> void:
	for i in DECOR_SLOTS.size():
		var sp := CloudDecorSpot.new()
		sp.setup(i, DECOR_SLOTS[i])
		add_child(sp)
		decor_spots.append(sp)


func _on_stage_changed(fid: String, _stage: int) -> void:
	if sites.has(fid):
		refresh_progress(true)


## 배움터 단계와 무지개 등급을 다시 그린다. tell이면 등급이 오를 때 알림을 띄운다.
func refresh_progress(tell: bool) -> void:
	for fid in sites.keys():
		(sites[fid] as CloudSite).set_stage(Progression.facility_stage(fid) if Game.has_profile() else 0)
	var w := TownTravel.warmth(ID)
	var lvl := maxi(int(w["index"]), 3 if TownTravel.festival_open(ID) else 0)
	arch.set_level(lvl)
	if tell and _grade >= 0 and int(w["index"]) > _grade:
		EventBus.toast.emit("구름 마을이 %s이 되었어요!" % w["name"], "level")
	_grade = int(w["index"])
	_on_festival_check()


## C4 무지개 축제: 무지개 등급 3(배움터 넷 모두 1단계 이상·합 8 이상)이면 열리고, 한 번 열리면 계속.
func _on_festival_check() -> void:
	if not TownTravel.festival_open(ID):
		return
	if festival == null:
		festival = build_festival()
		add_child(festival)
	if TownTravel.mark(ID, "festival"):
		Game.add_stat("cloud_festivals")
		Audio.play_scene(Audio.scene_for_region(ID))
		EventBus.toast.emit("무지개 축제가 열렸어요!", "level")
		EventBus.town_story.emit.call_deferred(ID, TownTravel.guide_of(ID), "festival")


static func festival_spots() -> Array:
	return [{"kind": "sheep", "pos": Vector3(6.5, 0, 5.5)}, {"kind": "star", "pos": Vector3(-2.2, 0, 8.4)},
		{"kind": "moon", "pos": Vector3(-8.4, 0, 2.2)}]


## C4 축제 장식: 광장 둘레 풍선 고리, 구름 조각 셋(양·별·달, 새로 만든 모양), 친구가 된 우르릉이.
func build_festival() -> Node3D:
	var root := Node3D.new()
	root.name = "Festival"
	var n := Node3D.new()
	var cols := RainbowArch.BANDS
	var ring := PLAZA_R + 0.5
	for k in 10:   # 3.10.1: 풍선을 절반으로(아이가 놓은 소품이 묻히지 않게)
		var a := TAU * float(k) / 10.0 + 0.16
		var base := Vector3(sin(a), 0, cos(a)) * ring
		var h := 2.4 + 0.3 * float(k % 3)
		n.add_child(MeshKit.box(Vector3(0.03, h, 0.03), Color("#ffffff"), base + Vector3(0, h * 0.5, 0)))
		n.add_child(MeshKit.sphere(0.34, Color(cols[k % cols.size()]), base + Vector3(0, h + 0.3, 0), 0.2, 10))
	for sc in festival_spots():
		var c: Vector3 = sc["pos"]
		var s := MeshKit.sphere(0.95, Color("#ffffff"), c + Vector3(0, 0.25, 0), 0.0, 12)
		s.scale = Vector3(1.2, 0.5, 1.2)
		n.add_child(s)
		match String(sc["kind"]):
			"sheep":
				var sh := SnowResident.sheep_model()
				sh.position = c + Vector3(0, 0.45, 0)
				sh.rotation.y = -PI / 4.0
				sh.scale = Vector3.ONE * 1.2
				n.add_child(sh)
			"star":
				for k in 5:
					var a := TAU * float(k) / 5.0 + PI / 2.0
					var arm := MeshKit.box(Vector3(0.5, 0.9, 0.3), Color("#ffe082"), c + Vector3(cos(a) * 0.55, 1.5 + sin(a) * 0.55, 0), 0.5)
					arm.rotation.z = a - PI / 2.0
					n.add_child(arm)
				n.add_child(MeshKit.sphere(0.45, Color("#fff3b0"), c + Vector3(0, 1.5, 0), 0.6, 10))
			_:
				for k in 9:
					var a := lerpf(-1.3, 1.3, float(k) / 8.0)
					var seg := MeshKit.box(Vector3(0.36, 0.34, 0.4), Color("#fff8e1"), c + Vector3(sin(a) * 0.8, 1.4 + cos(a) * 0.8 - 0.6, 0), 0.4)
					seg.rotation.z = -a
					n.add_child(seg)
		MeshKit.static_box(root, Vector3(1.6, 2.0, 1.6), c + Vector3(0, 1.0, 0))
	root.add_child(BlockKit.bake_blocks(n))
	var uru := urureung_model()
	uru.name = "Urureung"
	uru.position = URU_POS + Vector3(0, 0.6, 0)
	uru.rotation.y = PI / 4.0
	root.add_child(uru)
	var tag := MeshKit.name_tag("우르릉이", 34, Color.WHITE, Color("#5c6bc0"))
	tag.position = URU_POS + Vector3(0, 2.9, 0)
	root.add_child(tag)
	return root


## 친구가 된 꼬마 천둥구름 우르릉이(새로 만든 모양): 동글동글 회색 구름 몸 + 웃는 얼굴 + 노란 번개 꼬리 + 무지개 목도리.
static func urureung_model() -> Node3D:
	var n := Node3D.new()
	var body := Color("#9fa8c7")
	for p in [Vector3(0, 0.9, 0), Vector3(0.45, 0.8, 0.05), Vector3(-0.45, 0.8, 0.05), Vector3(0.2, 1.25, -0.05), Vector3(-0.22, 1.22, 0.0)]:
		n.add_child(MeshKit.sphere(0.48, body, p, 0.0, 12))
	for ex in [-0.18, 0.18]:
		n.add_child(MeshKit.box(Vector3(0.1, 0.14, 0.04), Color("#2b2b3a"), Vector3(ex, 1.0, 0.47)))
	n.add_child(MeshKit.box(Vector3(0.22, 0.05, 0.04), Color("#e57373"), Vector3(0, 0.84, 0.48)))
	for sx in [-0.32, 0.32]:
		n.add_child(MeshKit.sphere(0.07, Color("#f8bbd0"), Vector3(sx, 0.9, 0.44), 0.0, 8))
	# 노란 번개 꼬리
	var z1 := MeshKit.box(Vector3(0.14, 0.4, 0.08), Color("#ffd54f"), Vector3(0.05, 0.28, 0), 0.6)
	z1.rotation.z = 0.5
	n.add_child(z1)
	var z2 := MeshKit.box(Vector3(0.14, 0.36, 0.08), Color("#ffd54f"), Vector3(-0.05, -0.02, 0), 0.6)
	z2.rotation.z = -0.5
	n.add_child(z2)
	for k in 4:
		n.add_child(MeshKit.box(Vector3(0.9, 0.05, 0.1), Color(["#ef5350", "#ffee58", "#66bb6a", "#42a5f5"][k]), Vector3(0, 0.62 - 0.05 * float(k), 0.38)))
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
	var img := MinimapMath.new_base(b, MAP_PPU, Color("#b9d7f2"))
	MinimapMath.disc(img, b, MAP_PPU, Vector2.ZERO, RADIUS, ground_color("cloud"))
	MinimapMath.segment(img, b, MAP_PPU, Vector2(0, -PLAZA_R), Vector2(0, STATION_POS.z + 4.0), 3.2, ground_color("path"))
	MinimapMath.disc(img, b, MAP_PPU, Vector2(STATION_POS.x, STATION_POS.z), 4.2, Color("#d1c4e9"))
	MinimapMath.disc(img, b, MAP_PPU, Vector2.ZERO, PLAZA_R + 0.8, ground_color("rim"))
	MinimapMath.disc(img, b, MAP_PPU, Vector2.ZERO, PLAZA_R, ground_color("plaza"))
	_map_tex = ImageTexture.create_from_image(img)
	return _map_tex


func minimap_points() -> Array:
	var pts: Array = []
	pts.append({"id": "plaza", "pos": Vector2.ZERO, "icon": "plaza", "color": Color("#ab47bc"), "label": "무지개 다리"})
	for f in TownTravel.town_facilities(ID):
		var fp: Array = f.get("pos", [0, 0])
		pts.append({"id": String(f["id"]), "pos": Vector2(float(fp[0]), float(fp[1])), "icon": "facility",
			"color": Color(String(f.get("color", "#888888"))), "label": String(f["name"])})
	pts.append({"id": "station", "pos": Vector2(STATION_POS.x, STATION_POS.z), "icon": "gate", "color": Color("#7e57c2"), "label": "열기구 정류장"})
	for i in DECOR_SLOTS.size():
		var dp: Vector3 = DECOR_SLOTS[i]
		pts.append({"id": "decor_%d" % i, "pos": Vector2(dp.x, dp.z), "icon": "marker", "color": Color("#f48fb1"), "label": "꾸미기 자리 %d" % (i + 1)})
	return pts


func minimap_info() -> Dictionary:
	return {"title": String(Content.town(ID).get("name", "구름 마을")), "bounds": MAP_BOUNDS, "tex": _map_base(),
		"bg": Color("#b9d7f2"), "span": 34.0, "points": minimap_points(), "legend": "● 배움터·무지개 다리   ▲ 열기구 정류장   ◆ 꾸미기 자리"}
