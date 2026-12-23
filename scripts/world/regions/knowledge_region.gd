class_name KnowledgeRegion
extends RegionBase
## 지식 세계 탐험 지역 (E7). 초록 숲·바닷가처럼 regions.json의 정의 하나로 짓는다.
## - 가운데 학습소 오두막: 누르면 그 지역 학습소(core가 아닌 시설)의 FacilityPanel이 열린다.
## - 숨은 표식 10~20개: 돋보기(tool_magnifier)가 있어야 보이고, 누르면 탐험 카드가 열린다.
## - 마을처럼 상주하지 않는다. 들어갈 때 짓고 나올 때 없앤다(RegionHost, ADR-011).
## - 경치는 BlockKit.bake_blocks(V4: 둥근 블록)로 한 덩어리로 굽고, 반짝이는 표시는 MultiMesh로 묶는다(드로우콜 예산 300).
## 지역 안 좌표: 가운데가 (0, 0), 마을로 가는 문이 +z 쪽 끝.

const HALF := 20.0
const WALK_RADIUS := 18.0
const HUT := Vector3(0, 0, -4.5)
const HUT_DOOR := Vector3(0, 0, -1.6)
const GATE := Vector3(0, 0, 17.0)
const SPAWN := Vector3(0, 0, 13.5)
const SEA_X := 14.0   # 바닷가: 이 선 바깥은 바다(들어갈 수 없음)
## 지역마다 마을·내 집·시험 지역과 겹치지 않는 먼 자리(물리 충돌이 섞이지 않게).
const ORIGINS := {"forest": Vector3(0, 0, -1000), "seashore": Vector3(-1000, 0, 0)}

var def: Dictionary
var facility_id := ""
var theme := "forest"
var origin := Vector3.ZERO
var player: PlayerController
var rig: CameraRig
var gate: RegionGate
var hut: Node3D
var markers := {}   # 표식 id -> Marker
var _sun: DirectionalLight3D
var _hint: Label3D
var _spark_new: MultiMeshInstance3D
var _spark_found: MultiMeshInstance3D


## 표식 하나. 돋보기가 없으면 숨는다(숨은 노드는 상호작용 대상에서 빠진다).
class Marker:
	extends Node3D
	var region_id := ""
	var marker_id := ""
	var title := ""

	func interact_point() -> Vector3:
		return global_position

	func interact_radius() -> float:
		return 1.9

	func interact_info() -> Dictionary:
		if Explore.is_found(region_id, marker_id):
			return {"kind": "marker", "id": marker_id, "label": "탐험 카드 보기: %s" % title}
		return {"kind": "marker", "id": marker_id, "label": "돋보기로 살펴보기"}

	func interact() -> void:
		Explore.find(region_id, marker_id)
		EventBus.open_marker.emit(region_id, marker_id)


## 학습소 오두막 문.
class StudyDoor:
	extends Node3D
	var facility_id := ""
	var label := ""

	func interact_point() -> Vector3:
		return global_position

	func interact_radius() -> float:
		return 2.6

	func interact_info() -> Dictionary:
		return {"kind": "facility", "id": facility_id, "label": label}

	func interact() -> void:
		EventBus.open_facility.emit(facility_id)


func _init(region_def: Dictionary = {}) -> void:
	def = region_def
	region_id = String(def.get("id", "region"))
	facility_id = String(def.get("facility", ""))
	theme = String(def.get("theme", "forest"))
	origin = ORIGINS.get(region_id, Vector3(-1000, 0, -1000))
	name = "Region_" + region_id


func _ready() -> void:
	position = origin
	_build_ground()
	_build_scenery()
	_build_hut()
	_build_gate()
	_build_markers()
	_sun = DirectionalLight3D.new()
	_sun.rotation_degrees = Vector3(-55, -30, 0)
	_sun.light_energy = 0.6 if theme == "forest" else 0.7
	_sun.shadow_enabled = false   # ADR-006: Compatibility 렌더러 그림자 끔(마을과 같음)
	add_child(_sun)
	player = PlayerController.new()
	player.bounds_center = origin
	player.bounds_radius = WALK_RADIUS
	add_child(player)
	player.position = SPAWN
	rig = CameraRig.new()
	rig.target = player
	add_child(rig)
	player.rig = rig
	EventBus.marker_found.connect(_on_marker_found)
	EventBus.item_acquired.connect(_on_item_acquired)
	refresh_markers()


func spawn_point(_gate: String = "") -> Vector3:
	return origin + SPAWN


func get_player() -> PlayerController:
	return player


func get_rig() -> CameraRig:
	return rig


func on_enter(gate_id: String = "") -> void:
	super.on_enter(gate_id)
	refresh_markers()
	if Game.has_profile() and not Explore.can_see_markers():
		EventBus.toast.emit("이곳에는 숨은 표식이 있어요. 돋보기가 있으면 찾을 수 있어요.", "info")


# ================================================================ 땅·경치

func _build_ground() -> void:
	var ground_col := Color("#6fa84f") if theme == "forest" else Color("#efd9a3")
	add_child(MeshKit.box(Vector3(HALF * 2.0 + 24.0, 0.4, HALF * 2.0 + 24.0), ground_col, Vector3(0, -0.2, 0)))
	# 화면 가장자리에 빈 하늘색이 물처럼 보이지 않게, 걸을 수 없는 바깥 땅을 넓게 깐다(충돌 없음).
	add_child(MeshKit.box(Vector3(140.0, 0.2, 140.0), ground_col.darkened(0.06), Vector3(0, -0.32, 0)))
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(HALF * 2.0 + 24.0, 0.4, HALF * 2.0 + 24.0)
	cs.shape = sh
	body.add_child(cs)
	body.position = Vector3(0, -0.2, 0)
	add_child(body)
	if theme == "seashore":
		# 바다: 넓은 물판 + 물가 거품 줄. 물가에 보이지 않는 벽을 세워 바다에는 들어가지 않게 한다.
		var sea := MeshKit.box(Vector3(60.0, 0.1, 140.0), Color("#4fb3e8"), Vector3(SEA_X + 30.0, 0.02, 0))
		add_child(sea)
		add_child(MeshKit.box(Vector3(0.7, 0.06, 140.0), Color("#e3f6ff"), Vector3(SEA_X + 0.2, 0.05, 0)))
		MeshKit.static_box(self, Vector3(0.4, 2.0, HALF * 2.0 + 24.0), Vector3(SEA_X - 0.3, 1.0, 0))


func _build_scenery() -> void:
	var n := Node3D.new()
	# 마을 문에서 오두막까지 흙길
	var path_col := Color("#c8a97a") if theme == "forest" else Color("#e3c98d")
	n.add_child(MeshKit.box(Vector3(2.4, 0.05, GATE.z - HUT_DOOR.z), path_col, Vector3(0, 0.025, (GATE.z + HUT_DOOR.z) * 0.5)))
	if theme == "forest":
		_forest_scenery(n)
	else:
		_seashore_scenery(n)
	for m in def.get("markers", []):
		_marker_prop(n, String(m["id"]), _local(m["pos"]))
	add_child(BlockKit.bake_blocks(n))


static func _local(pos) -> Vector3:
	return Vector3(float(pos[0]), 0, float(pos[1]))


## 오두막·문·표식·길과 겹치지 않는 자리인지.
func _clear_spot(p: Vector3, gap: float) -> bool:
	if p.distance_to(HUT) < 5.0 + gap or p.distance_to(GATE) < 3.0 + gap or p.distance_to(SPAWN) < 2.0 + gap:
		return false
	if absf(p.x) < 1.6 + gap and p.z > HUT_DOOR.z and p.z < GATE.z:
		return false
	for m in def.get("markers", []):
		if _local(m["pos"]).distance_to(p) < 1.6 + gap:
			return false
	return true


func _forest_scenery(n: Node3D) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7001
	# 바깥 숲 벽: 걸을 수 있는 원 밖을 큰 나무로 두른다.
	for i in 64:
		var a := TAU * float(i) / 64.0 + rng.randf_range(-0.04, 0.04)
		var r := rng.randf_range(19.5, 27.0)
		var leaf := Color("#2e7d32").lerp(Color("#43a047"), rng.randf())
		n.add_child(MeshKit.tree(Vector3(cos(a) * r, 0, sin(a) * r), rng.randf_range(1.5, 2.2), leaf))
	# 안쪽 나무·덤불·버섯
	var placed := 0
	var guard := 0
	while placed < 26 and guard < 500:
		guard += 1
		var a := rng.randf() * TAU
		var r := rng.randf_range(4.0, 17.0)
		var p := Vector3(cos(a) * r, 0, sin(a) * r)
		var sc := rng.randf_range(1.0, 1.6)
		var leaf := Color("#388e3c").lerp(Color("#66bb6a"), rng.randf())
		if not _clear_spot(p, 1.2):
			continue
		n.add_child(MeshKit.tree(p, sc, leaf))
		placed += 1
	for i in 30:
		var p := Vector3(rng.randf_range(-17, 17), 0, rng.randf_range(-17, 17))
		var c := Color("#4caf50").lerp(Color("#7cb342"), rng.randf())
		if p.length() > 17.5 or not _clear_spot(p, 0.3):
			continue
		if i % 3 == 0:
			n.add_child(BlockKit.flowers(p, [Color("#fff176"), Color("#f8bbd0"), Color("#ffffff")]))
		else:
			n.add_child(MeshKit.bush(p, c))
	# 쓰러진 통나무 두 개(앉을 자리처럼)
	var log1 := MeshKit.cylinder(0.35, 3.2, Color("#795548"), Vector3(-5.2, 0.35, 7.6), -1.0, 10)
	log1.rotation_degrees = Vector3(0, 30, 90)
	n.add_child(log1)
	var log2 := MeshKit.cylinder(0.3, 2.6, Color("#6d4c41"), Vector3(9.4, 0.3, -6.0), -1.0, 10)
	log2.rotation_degrees = Vector3(0, -50, 90)
	n.add_child(log2)


func _seashore_scenery(n: Node3D) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7002
	# 뒤쪽 절벽: 색이 다른 층을 쌓아 지층처럼 보이게(5학년 '지층과 화석')
	var layers := [Color("#a1887f"), Color("#d7ccc8"), Color("#bcaaa4"), Color("#8d6e63"), Color("#c8b49a"), Color("#9e8d7c")]
	for i in layers.size():
		n.add_child(MeshKit.box(Vector3(34.0, 1.0, 3.2 - i * 0.18), layers[i], Vector3(-3.0, 0.5 + i, -19.0 + i * 0.09)))
	n.add_child(MeshKit.box(Vector3(34.0, 0.4, 2.6), Color("#7cb342"), Vector3(-3.0, 6.2, -19.3)))
	MeshKit.static_box(self, Vector3(34.0, 6.0, 3.2), Vector3(-3.0, 3.0, -19.0))
	# 왼쪽 솔숲(바닷바람을 막는 방풍림)
	for i in 14:
		var p := Vector3(rng.randf_range(-27.0, -18.5), 0, rng.randf_range(-16.0, 22.0))
		n.add_child(MeshKit.tree(p, rng.randf_range(1.3, 1.9), Color("#2e7d32").lerp(Color("#558b2f"), rng.randf())))
	# 등대
	var lh := Vector3(-12.5, 0, -13.0)
	n.add_child(MeshKit.cylinder(1.5, 0.6, Color("#9e9e9e"), lh + Vector3(0, 0.3, 0), -1.0, 14))
	for k in 4:
		n.add_child(MeshKit.cylinder(1.0 - k * 0.1, 1.5, Color("#ffffff") if k % 2 == 0 else Color("#e53935"), lh + Vector3(0, 1.35 + k * 1.5, 0), 0.9 - k * 0.1, 14))
	n.add_child(MeshKit.cylinder(0.75, 0.9, Color("#fff59d"), lh + Vector3(0, 7.2, 0), -1.0, 12, 0.8))
	n.add_child(MeshKit.cone(0.9, 0.9, Color("#c62828"), lh + Vector3(0, 8.1, 0), 12))
	MeshKit.static_box(self, Vector3(2.4, 6.0, 2.4), lh + Vector3(0, 3.0, 0))
	# 물가 바위·조약돌
	for i in 26:
		var p := Vector3(rng.randf_range(8.0, SEA_X - 0.4), 0, rng.randf_range(-16.0, 16.0))
		if not _clear_spot(p, 0.4):
			continue
		var s := rng.randf_range(0.25, 0.8)
		n.add_child(MeshKit.sphere(s, Color("#90a4ae").lerp(Color("#cfd8dc"), rng.randf()), p + Vector3(0, s * 0.45, 0), 0.0, 8))
	# 바다 위 작은 섬과 배
	n.add_child(MeshKit.sphere(3.0, Color("#7cb342"), Vector3(30.0, -1.4, -8.0), 0.0, 12))
	n.add_child(MeshKit.box(Vector3(1.6, 0.5, 3.4), Color("#ff7043"), Vector3(24.0, 0.3, 9.0)))
	n.add_child(MeshKit.box(Vector3(0.1, 2.0, 0.1), Color("#5d4037"), Vector3(24.0, 1.5, 9.0)))
	n.add_child(MeshKit.prism(Vector3(0.1, 1.6, 1.4), Color("#ffffff"), Vector3(24.05, 1.6, 9.5)))
	# 파라솔(물놀이 안전 안내 자리)
	n.add_child(MeshKit.cylinder(0.06, 2.4, Color("#eeeeee"), Vector3(-3.4, 1.2, 10.0), -1.0, 6))
	n.add_child(MeshKit.cone(1.4, 0.7, Color("#ff8a65"), Vector3(-3.4, 2.5, 10.0), 10))


## 표식마다 그 내용과 맞는 작은 물건을 둔다(반짝임은 따로 그린다).
func _marker_prop(n: Node3D, mid: String, p: Vector3) -> void:
	var key := mid.substr(3)
	match key:
		"moss":
			n.add_child(MeshKit.sphere(0.6, Color("#9e9e9e"), p + Vector3(0.4, 0.3, -0.5), 0.0, 10))
			n.add_child(MeshKit.sphere(0.45, Color("#7cb342"), p + Vector3(0.4, 0.55, -0.4), 0.0, 10))
		"rings":
			n.add_child(MeshKit.cylinder(0.6, 0.5, Color("#a1887f"), p + Vector3(0, 0.25, -0.6), -1.0, 14))
			n.add_child(MeshKit.cylinder(0.45, 0.02, Color("#d7ccc8"), p + Vector3(0, 0.51, -0.6), -1.0, 14))
		"hole", "oxygen", "layers":
			n.add_child(MeshKit.tree(p + Vector3(0.9, 0, -0.9), 1.6, Color("#2e7d32")))
		"fern":
			for k in 5:
				var leaf := MeshKit.box(Vector3(0.18, 0.04, 1.0), Color("#43a047"), p + Vector3(0.6, 0.25, -0.4))
				leaf.rotation_degrees = Vector3(-25, 72 * k, 0)
				n.add_child(leaf)
		"ants":
			n.add_child(MeshKit.cone(0.6, 0.6, Color("#8d6e63"), p + Vector3(0.5, 0.3, -0.5), 10))
		"mushroom":
			for k in 3:
				var q := p + Vector3(0.4 * k - 0.4, 0, -0.5)
				n.add_child(MeshKit.cylinder(0.06, 0.3, Color("#fff8e1"), q + Vector3(0, 0.15, 0), -1.0, 6))
				n.add_child(MeshKit.sphere(0.18, Color("#d84315") if k == 1 else Color("#bcaaa4"), q + Vector3(0, 0.32, 0), 0.0, 8))
		"acorn", "leaves":
			n.add_child(MeshKit.cylinder(0.8, 0.12, Color("#bf8040"), p + Vector3(0, 0.06, -0.3), -1.0, 12))
		"web":
			n.add_child(MeshKit.box(Vector3(0.08, 1.4, 0.08), Color("#6d4c41"), p + Vector3(-0.5, 0.7, -0.5)))
			n.add_child(MeshKit.box(Vector3(0.08, 1.4, 0.08), Color("#6d4c41"), p + Vector3(0.5, 0.7, -0.5)))
			n.add_child(MeshKit.box(Vector3(0.9, 0.7, 0.02), Color("#eceff1"), p + Vector3(0, 0.9, -0.5)))
		"pinecone":
			n.add_child(MeshKit.tree(p + Vector3(0.9, 0, -0.9), 1.8, Color("#1b5e20")))
			n.add_child(MeshKit.cone(0.12, 0.25, Color("#795548"), p + Vector3(0.3, 0.12, 0.2), 6))
		"shell":
			n.add_child(MeshKit.sphere(0.2, Color("#ffccbc"), p + Vector3(0.3, 0.08, -0.2), 0.0, 8))
		"crabhole":
			n.add_child(MeshKit.cylinder(0.9, 0.04, Color("#8d7b68"), p + Vector3(0, 0.02, 0), -1.0, 12))
			n.add_child(MeshKit.cylinder(0.1, 0.05, Color("#3e2723"), p + Vector3(0.3, 0.04, -0.2), -1.0, 8))
		"gull":
			n.add_child(MeshKit.box(Vector3(0.12, 1.0, 0.12), Color("#8d6e63"), p + Vector3(0.6, 0.5, -0.4)))
			n.add_child(MeshKit.sphere(0.22, Color("#fafafa"), p + Vector3(0.6, 1.15, -0.4), 0.0, 8))
		"starfish":
			for k in 5:
				var arm := MeshKit.box(Vector3(0.1, 0.05, 0.4), Color("#ff7043"), p + Vector3(0.4, 0.04, -0.3))
				arm.rotation_degrees = Vector3(0, 72 * k, 0)
				n.add_child(arm)
		"ripple":
			for k in 4:
				n.add_child(MeshKit.box(Vector3(2.0, 0.04, 0.12), Color("#d9bf86"), p + Vector3(0, 0.03, -0.9 + 0.45 * k)))
		"salt":
			n.add_child(MeshKit.cone(0.5, 0.5, Color("#fafafa"), p + Vector3(0.5, 0.25, -0.5), 10))
			n.add_child(MeshKit.box(Vector3(1.4, 0.08, 1.0), Color("#b0bec5"), p + Vector3(0.5, 0.04, -0.5)))
		"seaweed":
			for k in 3:
				n.add_child(MeshKit.box(Vector3(0.1, 0.06, 0.9), Color("#33691e"), p + Vector3(0.3 * k, 0.03, -0.3)))
		"barnacle", "fossil":
			n.add_child(MeshKit.sphere(0.7, Color("#90a4ae"), p + Vector3(0.6, 0.35, -0.5), 0.0, 10))
		"plastic":
			n.add_child(MeshKit.cylinder(0.1, 0.4, Color("#81d4fa"), p + Vector3(0.4, 0.1, -0.2), -1.0, 8))


# ================================================================ 오두막·문

func _build_hut() -> void:
	var f := Content.facility(facility_id)
	var col := Color(String(f.get("color", "#43A047")))
	var n := Node3D.new()
	n.add_child(MeshKit.box(Vector3(6.0, 0.3, 5.0), Color("#bcaaa4"), HUT + Vector3(0, 0.15, 0)))
	n.add_child(MeshKit.box(Vector3(5.2, 2.8, 4.2), Color("#fff8e1") if theme == "seashore" else Color("#d7b98e"), HUT + Vector3(0, 1.7, 0)))
	var roof := MeshKit.prism(Vector3(6.0, 1.6, 5.0), col, HUT + Vector3(0, 3.9, 0))
	n.add_child(roof)
	n.add_child(MeshKit.box(Vector3(1.1, 1.9, 0.12), Color("#8d6e63"), HUT + Vector3(0, 1.25, 2.12)))
	for sx in [-1.7, 1.7]:
		n.add_child(MeshKit.box(Vector3(0.9, 0.8, 0.1), Color("#fff3b0"), HUT + Vector3(sx, 1.9, 2.12), 0.4))
	n.add_child(MeshKit.box(Vector3(2.6, 0.7, 0.1), col.lightened(0.6), HUT + Vector3(0, 3.35, 2.4)))
	add_child(BlockKit.bake_blocks(n))
	MeshKit.static_box(self, Vector3(5.2, 2.8, 4.2), HUT + Vector3(0, 1.4, 0))
	var label := MeshKit.text3d(String(f.get("name", "학습소")), 60, Color.WHITE, col.darkened(0.35))
	label.position = HUT + Vector3(0, 5.3, 0)
	add_child(label)
	var door := StudyDoor.new()
	door.name = "StudyDoor"
	door.facility_id = facility_id
	door.label = "%s 들어가기" % String(f.get("name", "학습소"))
	door.position = HUT_DOOR
	door.add_to_group("interactable")
	add_child(door)
	hut = door


func _build_gate() -> void:
	gate = RegionGate.new()
	gate.setup("to_town", "town", region_id, "마을로 돌아가기")
	var mark := Node3D.new()
	mark.add_child(MeshKit.box(Vector3(2.4, 0.06, 1.6), Color("#a1887f"), Vector3(0, 0.03, 0)))
	mark.add_child(MeshKit.box(Vector3(0.14, 1.4, 0.14), Color("#8d6e63"), Vector3(1.4, 0.7, 0)))
	mark.add_child(MeshKit.box(Vector3(1.2, 0.45, 0.08), Color("#fff3e0"), Vector3(1.4, 1.25, 0.05)))
	var baked := BlockKit.bake_blocks(mark)   # 굽기는 글자(Label3D)를 버리므로 뒤에 붙인다
	var sign := MeshKit.text3d("마을로", 44, Color("#5d4037"), Color("#fff3e0"))
	sign.position = Vector3(1.4, 1.25, 0.12)
	baked.add_child(sign)
	gate.custom_model = baked
	gate.position = GATE
	add_child(gate)
	_hint = MeshKit.text3d("돋보기가 있으면 숨은 표식이 보여요", 40, Color("#5d4037"), Color("#fff8e1"))
	_hint.position = SPAWN + Vector3(-2.2, 1.6, -1.0)
	add_child(_hint)


# ================================================================ 표식

func _build_markers() -> void:
	for m in def.get("markers", []):
		var mk := Marker.new()
		mk.region_id = region_id
		mk.marker_id = String(m["id"])
		mk.title = String(m.get("title", ""))
		mk.name = "Marker_" + mk.marker_id
		mk.position = _local(m["pos"])
		mk.add_to_group("interactable")
		add_child(mk)
		markers[mk.marker_id] = mk


func refresh_markers() -> void:
	var see := Explore.can_see_markers()
	for id in markers.keys():
		(markers[id] as Node3D).visible = see
	if _hint:
		_hint.visible = not see
	_rebuild_sparkles(see)


func _rebuild_sparkles(see: bool) -> void:
	for mm in [_spark_new, _spark_found]:
		if mm and is_instance_valid(mm):
			mm.queue_free()
	_spark_new = null
	_spark_found = null
	if not see:
		return
	var new_x: Array = []
	var new_c: Array = []
	var got_x: Array = []
	var got_c: Array = []
	for id in markers.keys():
		var p: Vector3 = (markers[id] as Node3D).position
		if Explore.is_found(region_id, id):
			got_x.append(Transform3D(Basis.from_scale(Vector3(1, 0.15, 1)), p + Vector3(0, 0.05, 0)))
			got_c.append(Color(0.55, 0.8, 1.0, 0.8))
		else:
			new_x.append(Transform3D(Basis.IDENTITY, p + Vector3(0, 1.1, 0)))
			new_c.append(Color(1.0, 0.85, 0.3, 1.0))
			new_x.append(Transform3D(Basis.from_scale(Vector3(2.6, 0.15, 2.6)), p + Vector3(0, 0.05, 0)))
			new_c.append(Color(1.0, 0.92, 0.5, 0.55))
	var sp := SphereMesh.new()
	sp.radius = 0.22
	sp.height = 0.44
	sp.radial_segments = 10
	sp.rings = 5
	if not new_x.is_empty():
		_spark_new = MeshKit.multimesh(sp, new_x, new_c, true, true)
		_spark_new.name = "SparkNew"
		add_child(_spark_new)
	if not got_x.is_empty():
		var ring := SphereMesh.new()
		ring.radius = 0.5
		ring.height = 1.0
		ring.radial_segments = 12
		ring.rings = 4
		_spark_found = MeshKit.multimesh(ring, got_x, got_c, true, true)
		_spark_found.name = "SparkFound"
		add_child(_spark_found)


func _on_item_acquired(_item_id: String) -> void:
	refresh_markers()


func _on_marker_found(rid: String, _mid: String) -> void:
	if rid != region_id:
		return
	_rebuild_sparkles(Explore.can_see_markers())
	if player:
		player.forget_target()


# ================================================================ 미니맵(N1)

const MAP_PPU := 4
var _map_tex: ImageTexture


func _map_bounds() -> Rect2:
	return Rect2(-HALF - 12.0, -HALF - 12.0, HALF * 2.0 + 24.0, HALF * 2.0 + 24.0)


## 바닥 그림: 땅·걸을 수 있는 둘레·흙길·(바닷가) 바다. 한 번 그려 둔다.
func _map_base() -> ImageTexture:
	if _map_tex:
		return _map_tex
	var b := _map_bounds()
	var ground := Color("#6fa84f") if theme == "forest" else Color("#efd9a3")
	var img := MinimapMath.new_base(b, MAP_PPU, ground.darkened(0.12))
	MinimapMath.disc(img, b, MAP_PPU, Vector2.ZERO, WALK_RADIUS + 0.6, ground)
	var path_col := Color("#c8a97a") if theme == "forest" else Color("#e3c98d")
	MinimapMath.segment(img, b, MAP_PPU, Vector2(HUT_DOOR.x, HUT_DOOR.z), Vector2(GATE.x, GATE.z), 2.4, path_col)
	if theme == "seashore":
		MinimapMath.box(img, b, MAP_PPU, Vector2(SEA_X + 30.0, 0), Vector2(60.0, 140.0), Color("#4fb3e8"))
		MinimapMath.box(img, b, MAP_PPU, Vector2(SEA_X + 0.2, 0), Vector2(0.7, 140.0), Color("#e3f6ff"))
	_map_tex = ImageTexture.create_from_image(img)
	return _map_tex


func minimap_info() -> Dictionary:
	var f := Content.facility(facility_id)
	var pts: Array = []
	pts.append({"id": "hut", "pos": Vector2(HUT.x, HUT.z), "icon": "hut", "color": Color(String(f.get("color", "#43A047"))),
		"label": String(f.get("name", "학습소"))})
	pts.append({"id": "to_town", "pos": Vector2(GATE.x, GATE.z), "icon": "gate", "color": Color("#a1887f"), "label": "마을로"})
	var legend := "■ 학습소   ▲ 마을로 가는 길"
	if Game.has_profile() and Explore.can_see_markers():
		legend += "   ◆ 숨은 표식(찾은 곳은 흐리게)"
		for m in def.get("markers", []):
			var mid := String(m["id"])
			var p := _local(m["pos"])
			var found := Explore.is_found(region_id, mid)
			pts.append({"id": mid, "pos": Vector2(p.x, p.z), "icon": "marker", "color": Color("#ffca28"),
				"label": String(m.get("title", "")) if found else "", "dim": found})
	return {"title": String(def.get("name", "탐험 지역")), "bounds": _map_bounds(), "tex": _map_base(),
		"bg": (Color("#6fa84f") if theme == "forest" else Color("#efd9a3")).darkened(0.12), "span": 30.0, "points": pts, "legend": legend}
