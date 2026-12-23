class_name SnowResident
extends Node3D
## S2: 눈꽃 마을 사람(towns.json의 people). 마인드 타운 주민(Content.npcs)과 달리 친밀도·부탁이 없고, 누르면 짧은 이야기만 한다.
## 털모자 곰 "포근이"(kind bear)는 블록 곰 모형, 나머지는 블록 사람에 겨울 털모자를 씌운다(새로 만든 모양, 07_ORIGINALITY_GUIDE).
## D2: 사막 마을에서도 쓴다. 낙타 "도담이"(kind camel)는 블록 낙타 모형, 사람은 챙 넓은 햇볕 모자를 쓴다.

var town_id := ""
var person: Dictionary = {}
var _model: Node3D
var _t := 0.0


func setup(p_town_id: String, data: Dictionary) -> void:
	town_id = p_town_id
	person = data
	name = "Resident_%s" % String(data.get("id", ""))
	var p: Array = data.get("pos", [0, 0])
	position = Vector3(float(p[0]), 0, float(p[1]))
	rotation.y = float(data.get("face", 0.0))
	add_to_group("interactable")


func _ready() -> void:
	var color := Color(String(person.get("color", "#888888")))
	var kind := String(person.get("kind", "person"))
	if kind == "bear":
		_model = bear_model()
	elif kind == "camel":
		_model = camel_model()
	else:
		var seed_i := absi(hash(String(person.get("id", ""))))
		_model = AvatarBuilder.build(BlockAvatarBuilder.npc_avatar(seed_i, "#" + color.to_html(false)))
		var desert := String(Content.town(town_id).get("theme", "")) == "desert"
		_model.add_child(sun_hat(color) if desert else winter_hat(color))
	add_child(_model)
	var tag := MeshKit.name_tag(String(person.get("name", "")), 40, Color.WHITE, Color("#2b2b3a"))
	tag.position = Vector3(0, 2.9 if kind == "camel" else 2.25, 0)
	add_child(tag)


## 블록 곰: 몸·머리·귀·주둥이·빨간 털모자.
static func bear_model() -> Node3D:
	var n := Node3D.new()
	var fur := Color("#a1887f")
	var light := Color("#d7ccc8")
	n.add_child(MeshKit.box(Vector3(0.9, 0.9, 0.7), fur, Vector3(0, 0.75, 0)))
	n.add_child(MeshKit.box(Vector3(0.55, 0.5, 0.1), light, Vector3(0, 0.75, 0.36)))
	for sx in [-0.28, 0.28]:
		n.add_child(MeshKit.box(Vector3(0.3, 0.32, 0.36), fur.darkened(0.1), Vector3(sx, 0.16, 0.05)))
		n.add_child(MeshKit.box(Vector3(0.22, 0.5, 0.26), fur, Vector3(sx * 1.85, 0.85, 0.05)))
	n.add_child(MeshKit.box(Vector3(0.8, 0.7, 0.7), fur, Vector3(0, 1.55, 0)))
	n.add_child(MeshKit.box(Vector3(0.36, 0.26, 0.2), light, Vector3(0, 1.45, 0.4)))
	n.add_child(MeshKit.box(Vector3(0.14, 0.1, 0.08), Color("#3e2723"), Vector3(0, 1.52, 0.5)))
	for sx in [-0.2, 0.2]:
		n.add_child(MeshKit.box(Vector3(0.09, 0.09, 0.05), Color("#2b2b3a"), Vector3(sx, 1.68, 0.36)))
	for sx in [-0.34, 0.34]:
		n.add_child(MeshKit.box(Vector3(0.22, 0.22, 0.14), fur.darkened(0.12), Vector3(sx, 1.98, 0.05)))
	n.add_child(MeshKit.box(Vector3(0.86, 0.26, 0.76), Color("#e53935"), Vector3(0, 1.98, 0)))
	n.add_child(MeshKit.box(Vector3(0.9, 0.12, 0.8), Color("#fff8e1"), Vector3(0, 1.86, 0)))
	n.add_child(MeshKit.sphere(0.13, Color("#fff8e1"), Vector3(0, 2.2, 0), 0.0, 8))
	n.add_child(MeshKit.box(Vector3(0.95, 0.16, 0.75), Color("#43a047"), Vector3(0, 1.22, 0)))
	return BlockKit.bake_blocks(n)


## D2 블록 낙타: 몸통·혹 하나·긴 목·머리·네 다리·안장 천(새로 만든 모양).
static func camel_model() -> Node3D:
	var n := Node3D.new()
	var fur := Color("#d7a86e")
	var dark := fur.darkened(0.18)
	n.add_child(MeshKit.box(Vector3(0.8, 0.75, 1.6), fur, Vector3(0, 1.35, -0.1)))
	n.add_child(MeshKit.sphere(0.42, fur, Vector3(0, 1.85, -0.2), 0.0, 10))
	for lx in [-0.26, 0.26]:
		for lz in [-0.65, 0.45]:
			n.add_child(MeshKit.box(Vector3(0.2, 1.0, 0.2), fur, Vector3(lx, 0.5, lz)))
			n.add_child(MeshKit.box(Vector3(0.26, 0.12, 0.3), dark, Vector3(lx, 0.06, lz + 0.03)))
	var neck := MeshKit.box(Vector3(0.32, 0.9, 0.32), fur, Vector3(0, 1.9, 0.75))
	neck.rotation.x = -0.45
	n.add_child(neck)
	n.add_child(MeshKit.box(Vector3(0.42, 0.42, 0.7), fur, Vector3(0, 2.35, 1.05)))
	n.add_child(MeshKit.box(Vector3(0.36, 0.26, 0.2), fur.lightened(0.15), Vector3(0, 2.25, 1.42)))
	for sx in [-0.16, 0.16]:
		n.add_child(MeshKit.box(Vector3(0.08, 0.08, 0.05), Color("#2b2b3a"), Vector3(sx, 2.45, 1.38)))
		n.add_child(MeshKit.box(Vector3(0.09, 0.14, 0.08), dark, Vector3(sx * 1.5, 2.6, 0.85)))
	# 안장 천(줄무늬)
	n.add_child(MeshKit.box(Vector3(0.95, 0.08, 0.8), Color("#26a69a"), Vector3(0, 1.75, 0.35)))
	n.add_child(MeshKit.box(Vector3(0.97, 0.3, 0.12), Color("#ef6c00"), Vector3(0, 1.6, 0.35)))
	n.add_child(MeshKit.box(Vector3(0.1, 0.5, 0.1), dark, Vector3(0, 1.1, -0.95)))
	return BlockKit.bake_blocks(n)


## D2 챙 넓은 햇볕 모자(사막 마을 사람). 색은 그 사람 색 띠.
static func sun_hat(color: Color) -> Node3D:
	var n := Node3D.new()
	n.add_child(MeshKit.cylinder(0.62, 0.06, Color("#f3d9a4"), Vector3(0, 1.72, 0), -1.0, 12))
	n.add_child(MeshKit.cylinder(0.34, 0.3, Color("#f3d9a4"), Vector3(0, 1.88, 0), 0.3, 12))
	n.add_child(MeshKit.cylinder(0.35, 0.08, color, Vector3(0, 1.79, 0), -1.0, 12))
	return BlockKit.bake_blocks(n)


## 겨울 털모자(사람 머리 위). 색은 그 사람 색.
static func winter_hat(color: Color) -> Node3D:
	var n := Node3D.new()
	n.add_child(MeshKit.box(Vector3(0.64, 0.22, 0.64), color, Vector3(0, 1.78, 0)))
	n.add_child(MeshKit.box(Vector3(0.68, 0.1, 0.68), Color("#fff8e1"), Vector3(0, 1.69, 0)))
	n.add_child(MeshKit.sphere(0.11, Color("#fff8e1"), Vector3(0, 1.95, 0), 0.0, 8))
	return BlockKit.bake_blocks(n)


func _process(delta: float) -> void:
	if Settings.reduce_motion or _model == null:
		return
	_t += delta
	_model.position.y = absf(sin(_t * 1.6)) * 0.03


func interact_point() -> Vector3:
	return global_position


func interact_radius() -> float:
	return 2.2


func interact_info() -> Dictionary:
	return {"kind": "npc", "id": String(person.get("id", "")), "label": "%s 이야기하기" % Josa.wa(String(person.get("name", "")))}


func interact() -> void:
	EventBus.talk_to_resident.emit(town_id, String(person.get("id", "")))
