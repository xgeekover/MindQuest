class_name CloudDecorSpot
extends Node3D
## C3: 구름 마을 꾸미기 자리 하나. 비어 있으면 연보라 구름 받침 위에 반짝이는 "＋" 표지, 소품을 놓으면 그 소품(CloudDecorKit)이 선다.
## 누르면 꾸미기 창(CloudDecorPanel)이 열린다(EventBus.open_town_play(마을, "decor:번호")).
## 풍선 다발은 살짝 떠오르고 가라앉는다(움직임 줄이기면 멈춤).

var town_id := "cloud_town"
var index := 0
var _model: Node3D
var _mark: Node3D
var _t := 0.0


func setup(i: int, pos: Vector3) -> void:
	index = i
	name = "Decor_%d" % i
	position = pos
	rotation.y = atan2(-pos.x, -pos.z)   # 앞이 광장을 본다
	add_to_group("interactable")


func _ready() -> void:
	var n := Node3D.new()
	n.add_child(MeshKit.cylinder(1.25, 0.14, Color("#e1d7f5"), Vector3(0, 0.07, 0), -1.0, 20))
	for k in 6:
		var a := TAU * float(k) / 6.0
		var s := MeshKit.sphere(0.32, Color("#ffffff"), Vector3(cos(a) * 1.2, 0.12, sin(a) * 1.2), 0.0, 10)
		s.scale = Vector3(1.3, 0.6, 1.0)
		n.add_child(s)
	add_child(BlockKit.bake_blocks(n))
	refresh()
	if not EventBus.town_play_changed.is_connected(_on_changed):
		EventBus.town_play_changed.connect(_on_changed)


func _on_changed(t: String, k: String) -> void:
	if t == town_id and k == "decor":
		refresh()


func slot() -> Dictionary:
	if not Game.has_profile():
		return {}
	var s: Dictionary = Game.state.towns.decor(town_id).get(str(index), {})
	return s if not s.is_empty() and CloudDecorCatalog.is_decor_id(String(s["item"])) else {}   # 없어진 소품은 빈 자리로


func refresh() -> void:
	if _model:
		remove_child(_model)
		_model.queue_free()
		_model = null
	if _mark:
		remove_child(_mark)
		_mark.queue_free()
		_mark = null
	var s := slot()
	if s.is_empty():
		_mark = Node3D.new()
		_mark.name = "EmptyMark"
		var plus := Node3D.new()
		plus.add_child(MeshKit.box(Vector3(0.5, 0.12, 0.12), Color("#ffd54f"), Vector3(0, 1.0, 0), 0.8))
		plus.add_child(MeshKit.box(Vector3(0.12, 0.5, 0.12), Color("#ffd54f"), Vector3(0, 1.0, 0), 0.8))
		_mark.add_child(BlockKit.bake_blocks(plus))
		var tag := MeshKit.text3d("꾸미기 자리", 26, Color.WHITE, Color("#7e57c2"))
		tag.position = Vector3(0, 1.6, 0)
		_mark.add_child(tag)
		add_child(_mark)
		return
	_model = CloudDecorKit.build(CloudDecorCatalog.model_of(String(s["item"])), CloudDecorRules.color_of(int(s["color"])))
	_model.name = "Model"
	_model.rotation.y = PI / 2.0 * float(int(s["rot"]))
	_model.position.y = 0.14
	add_child(_model)


func model_name() -> String:
	var s := slot()
	return "" if s.is_empty() else CloudDecorCatalog.model_of(String(s["item"]))


func _process(delta: float) -> void:
	_t += delta
	if Settings.reduce_motion:
		return
	if _mark:
		_mark.rotation.y += delta * 1.2
	elif _model and model_name() == "balloons":
		_model.position.y = 0.14 + sin(_t * 1.3 + float(index)) * 0.08


func interact_point() -> Vector3:
	return global_transform * Vector3(0, 0, 1.6)


func interact_radius() -> float:
	return 2.2


func interact_info() -> Dictionary:
	return {"kind": "play", "id": "decor", "label": "꾸미기 자리: %s" % ("소품 놓기" if slot().is_empty() else "소품 바꾸기")}


func interact() -> void:
	EventBus.open_town_play.emit(town_id, "decor:%d" % index)
