class_name CloudDecorSpot
extends Node3D
## C3: 구름 마을 꾸미기 자리 하나. 비어 있으면 연보라 구름 받침 위에 반짝이는 "＋" 표지, 소품을 놓으면 그 소품(CloudDecorKit)이 선다.
## 누르면 꾸미기 창(CloudDecorPanel)이 열린다(EventBus.open_town_play(마을, "decor:번호")).
## 풍선 다발은 살짝 떠오르고 가라앉는다(움직임 줄이기면 멈춤).

## 마을에 놓인 소품 크기(꾸미기 창 미리 보기는 1배)
const MODEL_SCALE := 1.3

var town_id := "cloud_town"
var index := 0
var _model: Node3D
var _mark: Node3D
var _t := 0.0


func setup(i: int, pos: Vector3, p_town := "cloud_town") -> void:
	town_id = p_town
	index = i
	name = "Decor_%d" % i
	position = pos
	rotation.y = atan2(-pos.x, -pos.z)   # 앞이 광장을 본다
	add_to_group("interactable")


func _ready() -> void:
	var n := Node3D.new()
	var round_base := town_id == CloudDecorRules.CAVE_TOWN   # U3: 둥근 돌판 그대로 굽는다
	if town_id == CloudDecorRules.SEA_TOWN:
		# O3 바닷속 받침: 모래색 판 + 둘레 작은 조약돌·조개
		n.add_child(MeshKit.cylinder(1.25, 0.14, Color("#e6dcc2"), Vector3(0, 0.07, 0), -1.0, 20))   # 3.11.1: 차가운 옅은 모래
		for k in 7:
			var a2 := TAU * float(k) / 7.0
			var pc: Color = [Color("#8fa3ad"), Color("#f3c9b5"), Color("#b0bec5")][k % 3]
			var pb := MeshKit.sphere(0.22, pc, Vector3(cos(a2) * 1.18, 0.12, sin(a2) * 1.18), 0.0, 8)
			pb.scale = Vector3(1.3, 0.55, 1.0)
			n.add_child(pb)
	elif town_id == CloudDecorRules.DINO_TOWN:
		# J3 쥐라기 받침: 흙빛 둥근 판 + 둘레 이끼 돌·작은 양치식물 잎
		n.add_child(MeshKit.cylinder(1.25, 0.14, Color("#d9c49b"), Vector3(0, 0.07, 0), -1.0, 20))
		for k in 7:
			var a3 := TAU * float(k) / 7.0
			var pc3: Color = [Color("#8f8576"), Color("#7fae5a"), Color("#a89880")][k % 3]
			var pb3 := MeshKit.sphere(0.22, pc3, Vector3(cos(a3) * 1.18, 0.12, sin(a3) * 1.18), 0.0, 8)
			pb3.scale = Vector3(1.3, 0.55, 1.0)
			n.add_child(pb3)
	elif town_id == CloudDecorRules.CAVE_TOWN:
		# U3 땅속 받침: 반들반들한 돌판 + 둘레 작은 수정·조약돌
		n.add_child(MeshKit.cylinder(1.32, 0.12, Color("#8d7c92"), Vector3(0, 0.06, 0), 1.26, 28))
		n.add_child(MeshKit.cylinder(1.12, 0.03, Color("#d6c6da"), Vector3(0, 0.13, 0), -1.0, 28))
		for k in 8:
			var a4 := TAU * float(k) / 8.0
			var q4 := Vector3(cos(a4) * 1.18, 0.12, sin(a4) * 1.18)
			if k % 2 == 0:
				n.add_child(MeshKit.cylinder(0.11, 0.32, Color(CloudDecorRules.CAVE_COLORS[(k / 2) % 4]), q4 + Vector3(0, 0.06, 0), 0.03, 6, 0.35))
			else:
				var pb4 := MeshKit.sphere(0.2, Color("#8b7d70"), q4, 0.0, 8)
				pb4.scale = Vector3(1.3, 0.55, 1.0)
				n.add_child(pb4)
	else:
		n.add_child(MeshKit.cylinder(1.25, 0.14, Color("#e1d7f5"), Vector3(0, 0.07, 0), -1.0, 20))
		for k in 6:
			var a := TAU * float(k) / 6.0
			var s := MeshKit.sphere(0.32, Color("#ffffff"), Vector3(cos(a) * 1.2, 0.12, sin(a) * 1.2), 0.0, 10)
			s.scale = Vector3(1.3, 0.6, 1.0)
			n.add_child(s)
	add_child(CaveKit.bake(n) if round_base else BlockKit.bake_blocks(n))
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
	return s if not s.is_empty() and CloudDecorCatalog.is_decor_id(String(s["item"]), town_id) else {}   # 없어진 소품은 빈 자리로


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
		# 3.10.1: 알약 바탕을 깔고 키우되, 아이가 가까이 올 때만 보인다(멀리 있는 여덟 개가 화면을 덮지 않게)
		var tag := MeshKit.name_tag("꾸미기 자리", 32, Color.WHITE, Color("#4a3a7a"))
		tag.name = "Tag"
		tag.position = Vector3(0, 1.7, 0)
		tag.visible = false
		_mark.add_child(tag)
		add_child(_mark)
		return
	_model = CloudDecorKit.build(CloudDecorCatalog.model_of(String(s["item"])), CloudDecorRules.color_of(int(s["color"]), town_id))
	_model.name = "Model"
	_model.rotation.y = PI / 2.0 * float(int(s["rot"]))
	_model.position.y = 0.14
	_model.scale = Vector3.ONE * MODEL_SCALE   # 3.10.1: 받침보다 작아 보이지 않게 키운다
	add_child(_model)


func model_name() -> String:
	var s := slot()
	return "" if s.is_empty() else CloudDecorCatalog.model_of(String(s["item"]))


func _process(delta: float) -> void:
	_t += delta
	if _mark:
		var tag := _mark.get_node_or_null("Tag") as Node3D
		if tag:
			tag.visible = near_player(8.0)
	if Settings.reduce_motion:
		return
	if _mark:
		_mark.rotation.y += delta * 1.2
	elif _model and model_name() in ["balloons", "bubble_pillar"]:
		_model.position.y = 0.14 + sin(_t * 1.3 + float(index)) * 0.08


## 이 자리 가까이(dist 안)에 아이가 있는지
func near_player(dist: float) -> bool:
	for p in get_tree().get_nodes_in_group("player"):
		if p is Node3D and (p as Node3D).is_visible_in_tree() and (p as Node3D).global_position.distance_to(global_position) <= dist:
			return true
	return false


func interact_point() -> Vector3:
	return global_transform * Vector3(0, 0, 1.6)


func interact_radius() -> float:
	return 2.2


func interact_info() -> Dictionary:
	return {"kind": "play", "id": "decor", "label": "꾸미기 자리: %s" % ("소품 놓기" if slot().is_empty() else "소품 바꾸기")}


func interact() -> void:
	EventBus.open_town_play.emit(town_id, "decor:%d" % index)
