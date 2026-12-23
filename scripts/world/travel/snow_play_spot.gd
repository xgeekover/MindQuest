class_name SnowPlaySpot
extends Node3D
## S4: 눈꽃 마을 놀이 자리. kind "snowman"은 광장 눈사람 자리(세운 눈사람이 서 있고, 누르면 꾸미기 창),
## "icicle"은 역 옆 고드름 실로폰(나무 틀에 고드름 여덟 개, 누르면 실로폰 창).

var town_id := "snow_town"
var kind := "snowman"
var _model: Node3D


func setup(p_kind: String, pos: Vector3, face: float) -> void:
	kind = p_kind
	name = "Play_" + kind
	position = pos
	rotation.y = face
	add_to_group("interactable")


func _ready() -> void:
	var tag := MeshKit.name_tag("눈사람 꾸미기" if kind == "snowman" else "고드름 실로폰", 34, Color.WHITE, Color("#2b5f8a"))
	tag.position = Vector3(0, 3.4 if kind == "snowman" else 3.2, 0)
	add_child(tag)
	if kind == "icicle":
		add_child(BlockKit.bake_blocks(icicle_frame()))
		MeshKit.static_box(self, Vector3(3.6, 2.4, 0.5), Vector3(0, 1.2, 0))
	else:
		refresh()
		if not EventBus.snowman_changed.is_connected(_on_snowman):
			EventBus.snowman_changed.connect(_on_snowman)


func _on_snowman(t: String) -> void:
	if t == town_id:
		refresh()


## 세운 눈사람이 있으면 그 모양, 없으면 눈 더미와 작은 팻말.
func refresh() -> void:
	if kind != "snowman":
		return
	if _model:
		remove_child(_model)
		_model.queue_free()
	var d := Game.state.towns.snowman(town_id) if Game.has_profile() else {}
	if d.is_empty():
		_model = Node3D.new()
		_model.add_child(MeshKit.sphere(0.7, Color("#fbfdff"), Vector3(0, 0.35, 0), 0.0, 14))
		_model.add_child(MeshKit.sphere(0.45, Color("#fbfdff"), Vector3(0.7, 0.25, 0.3), 0.0, 12))
		_model.add_child(MeshKit.box(Vector3(0.08, 1.1, 0.08), Color("#6d4c41"), Vector3(-0.9, 0.55, 0.4)))
		_model.add_child(MeshKit.box(Vector3(0.8, 0.5, 0.06), Color("#fff3e0"), Vector3(-0.9, 1.1, 0.44)))
	else:
		_model = SnowmanKit.build(d)
	_model.name = "Model"
	add_child(_model)


func has_snowman() -> bool:
	return Game.has_profile() and not Game.state.towns.snowman(town_id).is_empty()


## 나무 틀 + 길이가 다른 고드름 여덟 개(왼쪽이 가장 긺 = 낮은 도)
static func icicle_frame() -> Node3D:
	var n := Node3D.new()
	var wood := Color("#8d6e63")
	for x in [-1.7, 1.7]:
		n.add_child(MeshKit.box(Vector3(0.18, 2.6, 0.18), wood, Vector3(x, 1.3, 0)))
	n.add_child(MeshKit.box(Vector3(3.8, 0.22, 0.3), wood, Vector3(0, 2.55, 0)))
	n.add_child(MeshKit.box(Vector3(3.9, 0.12, 0.4), Color.WHITE, Vector3(0, 2.72, 0)))
	# 3.8.1: 실로폰 창과 같은 모양(얼음 마디 + 뾰족한 끝, 들보 위 울퉁불퉁 눈)
	for k in 13:
		var sn := MeshKit.sphere(0.16, Color("#fbfdff"), Vector3(-1.8 + 0.3 * float(k), 2.8, 0), 0.0, 8)
		sn.scale = Vector3(1.3, 0.7, 1.2)
		n.add_child(sn)
	for i in 8:
		var h := 1.5 * (1.0 - 0.07 * float(i))
		var col := Color(IciclePanel.COLORS[i]).darkened(0.05)
		var x := -1.4 + 0.4 * float(i)
		var body := h * 0.75
		var r_top := 0.15
		var y := 2.44
		for k in 3:
			var sh := body / 3.0
			var r_bot := r_top * 0.8
			n.add_child(MeshKit.cylinder(r_bot, sh, col, Vector3(x, y - sh * 0.5, 0), r_top, 7))
			y -= sh
			r_top = r_bot
		n.add_child(MeshKit.cylinder(0.005, h - body, col, Vector3(x, y - (h - body) * 0.5, 0), r_top, 7))
	return n


func interact_point() -> Vector3:
	return global_transform * Vector3(0, 0, 1.6)


func interact_radius() -> float:
	return 2.4


func interact_info() -> Dictionary:
	return {"kind": "play", "id": kind, "label": "눈사람 꾸미기" if kind == "snowman" else "고드름 실로폰 치기"}


func interact() -> void:
	EventBus.open_town_play.emit(town_id, kind)
