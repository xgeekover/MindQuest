class_name DesertPlaySpot
extends Node3D
## D3: 사막 마을 놀이 자리(PLAN_D §4). 누르면 놀이 창이 열린다.
## "bottle": 광장 나무 선반(놓아 둔 모래 병이 보임), "waterway": 오아시스 못가 돌 물길(판을 깨면 물이 흐름),
## "jars": 역 옆 나무 받침의 물항아리 여덟 개.

const TITLES := {"bottle": "모래 병 쌓기", "waterway": "오아시스 물길 잇기", "jars": "물항아리 연주"}

var town_id := "desert_town"
var kind := "bottle"
var _model: Node3D


func setup(p_kind: String, pos: Vector3, face: float) -> void:
	kind = p_kind
	name = "Play_" + kind
	position = pos
	rotation.y = face
	add_to_group("interactable")


func title() -> String:
	return String(TITLES.get(kind, kind))


func _ready() -> void:
	var tag := MeshKit.name_tag(title(), 34, Color.WHITE, Color("#8d5a2b"))
	tag.position = Vector3(0, 3.0, 0)
	add_child(tag)
	match kind:
		"bottle":
			MeshKit.static_box(self, Vector3(2.4, 1.8, 0.8), Vector3(0, 0.9, 0))
		"waterway":
			MeshKit.static_box(self, Vector3(3.0, 0.5, 2.0), Vector3(0, 0.25, 0))
		"jars":
			MeshKit.static_box(self, Vector3(3.4, 1.2, 0.8), Vector3(0, 0.6, 0))
	refresh()
	if not EventBus.town_play_changed.is_connected(_on_changed):
		EventBus.town_play_changed.connect(_on_changed)


func _on_changed(t: String, k: String) -> void:
	if t == town_id and k == kind:
		refresh()


func refresh() -> void:
	if _model:
		remove_child(_model)
		_model.queue_free()
	match kind:
		"bottle":
			_model = _shelf()
		"waterway":
			_model = _channel()
		_:
			_model = _jar_bench()
	_model.name = "Model"
	add_child(_model)


func has_bottle() -> bool:
	return Game.has_profile() and not Game.state.towns.bottle(town_id).is_empty()


## 나무 선반 + 놓아 둔 모래 병(없으면 빈 병과 작은 팻말)
func _shelf() -> Node3D:
	var root := Node3D.new()
	var n := Node3D.new()
	var wood := Color("#a1714a")
	for x in [-1.05, 1.05]:
		n.add_child(MeshKit.box(Vector3(0.14, 1.6, 0.5), wood.darkened(0.1), Vector3(x, 0.8, 0)))
	n.add_child(MeshKit.box(Vector3(2.3, 0.1, 0.6), wood, Vector3(0, 0.62, 0)))
	n.add_child(MeshKit.box(Vector3(2.3, 0.1, 0.6), wood, Vector3(0, 1.55, 0)))
	n.add_child(MeshKit.box(Vector3(2.3, 0.08, 0.04), Color("#26a69a"), Vector3(0, 1.62, 0.3)))
	root.add_child(MeshKit.bake(n))
	var layers := Game.state.towns.bottle(town_id) if Game.has_profile() else []
	var b := SandBottleKit.build(layers)
	b.scale = Vector3.ONE * 0.62
	b.position = Vector3(0, 0.67, 0)
	root.add_child(b)
	if layers.is_empty():
		var sign := Node3D.new()
		sign.add_child(MeshKit.box(Vector3(0.06, 0.6, 0.06), Color("#6d4c41"), Vector3(0.7, 0.95, 0.1)))
		sign.add_child(MeshKit.box(Vector3(0.5, 0.32, 0.05), Color("#fff3e0"), Vector3(0.7, 1.2, 0.14)))
		root.add_child(MeshKit.bake(sign))
	return root


## 작은 돌 물길(돌 조각 셋 + 샘 + 야자). 판을 하나라도 깼으면 물이 흐른다.
func _channel() -> Node3D:
	var root := Node3D.new()
	var n := Node3D.new()
	var flowing := Game.has_profile() and Game.state.towns.waterway(town_id) > 0
	n.add_child(MeshKit.box(Vector3(3.0, 0.1, 1.6), Color("#c79a62"), Vector3(0, 0.05, 0)))
	n.add_child(MeshKit.cylinder(0.35, 0.3, Color("#b8946a"), Vector3(-1.2, 0.15, 0), -1.0, 12))
	for k in 3:
		var x := -0.5 + 0.55 * float(k)
		n.add_child(MeshKit.box(Vector3(0.5, 0.14, 0.5), WaterwayBoard.STONE, Vector3(x, 0.17, 0)))
		n.add_child(MeshKit.box(Vector3(0.52, 0.03, 0.18), WaterwayBoard.GROOVE, Vector3(x, 0.245, 0)))
	DesertTownRegion.palm(n, Vector3(1.15, 0.1, 0), 0.45 if flowing else 0.36)
	root.add_child(MeshKit.bake(n))
	if flowing:
		var w := Node3D.new()
		w.add_child(MeshKit.box(Vector3(1.7, 0.03, 0.14), Color("#4fc3f7"), Vector3(-0.2, 0.265, 0), 0.4))
		w.add_child(MeshKit.cylinder(0.28, 0.03, Color("#4fc3f7"), Vector3(-1.2, 0.31, 0), -1.0, 12, 0.4))
		root.add_child(MeshKit.bake(w))
	return root


## 나무 받침 + 물 높이가 다른 항아리 여덟 개(한 덩어리)
func _jar_bench() -> Node3D:
	var n := Node3D.new()
	var wood := Color("#a1714a")
	n.add_child(MeshKit.box(Vector3(3.3, 0.1, 0.6), wood, Vector3(0, 0.5, 0)))
	for x in [-1.5, 1.5]:
		n.add_child(MeshKit.box(Vector3(0.12, 0.5, 0.5), wood.darkened(0.1), Vector3(x, 0.25, 0)))
	for i in JarRig.COUNT:
		var x := (float(i) - 3.5) * 0.4
		var h := 0.5
		var wh := h * JarRig.level_of(i)
		n.add_child(MeshKit.cylinder(0.15, wh, Color("#4fc3f7"), Vector3(x, 0.55 + wh * 0.5, 0), -1.0, 10))
		n.add_child(MeshKit.cylinder(0.15, h - wh, Color("#dff4f8"), Vector3(x, 0.55 + wh + (h - wh) * 0.5, 0), 0.11, 10))
		n.add_child(MeshKit.cylinder(0.09, 0.05, Color(JarRig.BANDS[i]), Vector3(x, 1.08, 0), -1.0, 10))
	return MeshKit.bake(n)


func interact_point() -> Vector3:
	return global_transform * Vector3(0, 0, 1.6)


func interact_radius() -> float:
	return 2.4


func interact_info() -> Dictionary:
	return {"kind": "play", "id": kind, "label": title()}


func interact() -> void:
	EventBus.open_town_play.emit(town_id, kind)
