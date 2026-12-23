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

var player: PlayerController
var rig: CameraRig
var station: StationGate
var _sun: DirectionalLight3D


func _init() -> void:
	region_id = ID
	name = "Region_snow_town"


func _ready() -> void:
	position = ORIGIN
	_build_ground()
	_build_plaza()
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


func spawn_point(_gate: String = "") -> Vector3:
	return ORIGIN + SPAWN


func get_player() -> PlayerController:
	return player


func get_rig() -> CameraRig:
	return rig


func on_enter(gate: String = "") -> void:
	super.on_enter(gate)
	station.refresh()
	if player:
		player.rotation.y = 0.0   # 광장 쪽(+z)을 본다


# ================================================================ 땅

static func ground_kind(p: Vector2) -> String:
	var r := p.length()
	if r > RADIUS + 0.5:
		return ""
	if r <= PLAZA_R:
		return "plaza"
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
	# S1: 광장 가운데 꺼진 큰 난로 탑 자리(S2에서 난로 탑이 선다)
	var n := Node3D.new()
	n.add_child(MeshKit.cylinder(1.8, 0.5, Color("#9e9e9e"), Vector3(0, 0.25, 0), -1.0, 12))
	n.add_child(MeshKit.cylinder(1.2, 1.4, Color("#8d6e63"), Vector3(0, 1.2, 0), 0.9, 12))
	n.add_child(MeshKit.cylinder(1.3, 0.25, Color("#ffffff"), Vector3(0, 2.0, 0), -1.0, 12))
	add_child(BlockKit.bake_blocks(n))
	MeshKit.static_box(self, Vector3(3.0, 2.0, 3.0), Vector3(0, 1.0, 0))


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
	MinimapMath.disc(img, b, MAP_PPU, Vector2.ZERO, PLAZA_R + 0.8, ground_color("rim"))
	MinimapMath.disc(img, b, MAP_PPU, Vector2.ZERO, PLAZA_R, ground_color("plaza"))
	_map_tex = ImageTexture.create_from_image(img)
	return _map_tex


func minimap_points() -> Array:
	var pts: Array = []
	pts.append({"id": "plaza", "pos": Vector2.ZERO, "icon": "plaza", "color": Color("#ff8a65"), "label": "광장"})
	var sp := STATION_POS + Vector3(0, 0, 3.0)
	pts.append({"id": "station", "pos": Vector2(sp.x, sp.z), "icon": "gate", "color": Color("#5c7fb8"), "label": "기차역"})
	return pts


func minimap_info() -> Dictionary:
	return {"title": String(Content.town(ID).get("name", "눈꽃 마을")), "bounds": MAP_BOUNDS, "tex": _map_base(),
		"bg": Color("#cfd8e3"), "span": 34.0, "points": minimap_points(), "legend": "● 광장   ▲ 기차역"}
