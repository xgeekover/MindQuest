class_name SnowResident
extends Node3D
## S2: 눈꽃 마을 사람(towns.json의 people). 마인드 타운 주민(Content.npcs)과 달리 친밀도·부탁이 없고, 누르면 짧은 이야기만 한다.
## 털모자 곰 "포근이"(kind bear)는 블록 곰 모형, 나머지는 블록 사람에 겨울 털모자를 씌운다(새로 만든 모양, 07_ORIGINALITY_GUIDE).
## D2: 사막 마을에서도 쓴다. 낙타 "도담이"(kind camel)는 블록 낙타 모형, 사람은 챙 넓은 햇볕 모자를 쓴다.
## C2: 구름 마을에서도 쓴다. 구름 양 "몽실이"(kind sheep)는 블록 양 모형, 사람은 별 달린 구름 모자를 쓴다.
## O2: 바닷속 마을에서도 쓴다. 바다거북 "느릿이"(kind turtle)는 블록 거북 모형, 사람은 물안경 얹은 수영모를 쓴다.
## J2: 쥐라기 마을에서도 쓴다. 아기 공룡 "콩이"(kind dino)는 DinoKit 아기 공룡 모형, 사람은 둥근 탐험 모자를 쓴다.
## U2: 땅속 마을에서도 쓴다. 두더지·고슴도치·토끼·개미·오소리·박쥐·도롱뇽·지렁이는 CaveFolk 모형.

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
	elif kind == "sheep":
		_model = sheep_model()
	elif kind == "turtle":
		_model = turtle_model()
	elif kind == "dino":
		_model = dino_model(color)
	elif CaveFolk.is_kind(kind):
		_model = CaveFolk.build(kind, color, String(person.get("id", "")))
	else:
		var seed_i := absi(hash(String(person.get("id", ""))))
		_model = AvatarBuilder.build(BlockAvatarBuilder.npc_avatar(seed_i, "#" + color.to_html(false)))
		var th := String(Content.town(town_id).get("theme", ""))
		_model.add_child(sun_hat(color) if th == "desert" else cloud_cap(color) if th == "cloud" else sea_cap(color) if th == "sea" else explorer_hat(color) if th == "dino" else winter_hat(color))
	add_child(_model)
	var tag := MeshKit.name_tag(String(person.get("name", "")), 40, Color.WHITE, Color("#2b2b3a"))
	tag.position = Vector3(0, CaveFolk.tag_height(kind, String(person.get("id", ""))) if CaveFolk.is_kind(kind) else 2.9 if kind == "camel" else 2.05 if kind == "sheep" else 1.75 if kind == "turtle" else 1.95 if kind == "dino" else 2.25, 0)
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


## C2 구름 양 몽실이: 몽글몽글 털 몸통 + 짙은 얼굴 + 작은 다리(블록, 새로 만든 모양)
static func sheep_model() -> Node3D:
	var n := Node3D.new()
	var wool := Color("#fbfbff")
	var face := Color("#4e4a5a")
	for p in [Vector3(0, 0.95, 0), Vector3(0.28, 1.05, 0.25), Vector3(-0.28, 1.05, 0.25), Vector3(0.28, 1.05, -0.3), Vector3(-0.28, 1.05, -0.3), Vector3(0, 1.25, 0)]:
		n.add_child(MeshKit.sphere(0.42, wool, p, 0.0, 10))
	for lx in [-0.22, 0.22]:
		for lz in [-0.28, 0.28]:
			n.add_child(MeshKit.box(Vector3(0.14, 0.6, 0.14), face, Vector3(lx, 0.3, lz)))
	n.add_child(MeshKit.box(Vector3(0.42, 0.42, 0.4), face, Vector3(0, 1.2, 0.62)))
	n.add_child(MeshKit.sphere(0.26, wool, Vector3(0, 1.48, 0.55), 0.0, 10))
	for sx in [-0.12, 0.12]:
		n.add_child(MeshKit.box(Vector3(0.07, 0.07, 0.04), Color("#ffffff"), Vector3(sx, 1.26, 0.83)))
		n.add_child(MeshKit.box(Vector3(0.04, 0.04, 0.03), Color("#1b1b24"), Vector3(sx, 1.26, 0.855)))
	for side in [-1.0, 1.0]:
		var ear := MeshKit.box(Vector3(0.24, 0.1, 0.14), face, Vector3(side * 0.3, 1.32, 0.58))
		ear.rotation.z = side * -0.4
		n.add_child(ear)
	# 목에 무지개 줄무늬 목도리
	for k in 4:
		n.add_child(MeshKit.box(Vector3(0.56, 0.06, 0.1), Color(["#ef5350", "#ffee58", "#66bb6a", "#42a5f5"][k]), Vector3(0, 1.05 - 0.06 * float(k), 0.5)))
	return BlockKit.bake_blocks(n)


## O2 블록 바다거북: 둥근 등딱지(육각 무늬 블록)·앞뒤 지느러미발·머리·웃는 얼굴(새로 만든 모양).
static func turtle_model() -> Node3D:
	var n := Node3D.new()
	var skin := Color("#8bc49a")
	var shell := Color("#2e8b6e")
	var s := MeshKit.sphere(0.62, shell, Vector3(0, 0.55, 0), 0.0, 16)
	s.scale = Vector3(1.0, 0.62, 1.2)
	n.add_child(s)
	n.add_child(MeshKit.cylinder(0.64, 0.1, Color("#d9c88f"), Vector3(0, 0.32, 0), -1.0, 18))
	for p in [Vector3(0, 0.92, 0), Vector3(0.3, 0.84, 0.28), Vector3(-0.3, 0.84, 0.28), Vector3(0.3, 0.84, -0.3), Vector3(-0.3, 0.84, -0.3)]:
		n.add_child(MeshKit.box(Vector3(0.28, 0.06, 0.28), shell.lightened(0.2), p))
	n.add_child(MeshKit.sphere(0.27, skin, Vector3(0, 0.62, 0.85), 0.0, 12))
	for sx in [-0.11, 0.11]:
		n.add_child(MeshKit.box(Vector3(0.07, 0.08, 0.04), Color("#ffffff"), Vector3(sx, 0.7, 1.09)))
		n.add_child(MeshKit.box(Vector3(0.04, 0.05, 0.03), Color("#1b1b24"), Vector3(sx, 0.7, 1.11)))
	n.add_child(MeshKit.box(Vector3(0.14, 0.03, 0.03), Color("#5d4037"), Vector3(0, 0.57, 1.11)))
	for side in [-1.0, 1.0]:
		var ff := MeshKit.box(Vector3(0.55, 0.08, 0.26), skin, Vector3(side * 0.66, 0.36, 0.42))
		ff.rotation.y = side * -0.5
		n.add_child(ff)
		var bf := MeshKit.box(Vector3(0.3, 0.08, 0.2), skin, Vector3(side * 0.48, 0.34, -0.62))
		bf.rotation.y = side * 0.5
		n.add_child(bf)
	# 목에 진주 목걸이
	for k in 5:
		n.add_child(MeshKit.sphere(0.05, Color("#fff8f0"), Vector3(-0.16 + 0.08 * float(k), 0.46, 0.7), 0.2, 6))
	return BlockKit.bake_blocks(n)


## J2 쥐라기 마을 아기 공룡 콩이: DinoKit 아기 공룡(둥근 머리·큰 눈·짧은 팔, 새로 만든 모양). color는 몸 색.
static func dino_model(color := Color("#8fd16a")) -> Node3D:
	var parts := DinoKit.build("baby", color)
	return parts["root"]


## J2 쥐라기 마을 사람의 탐험 모자: 둥근 모래색 모자 + 그 사람 색 띠 + 작은 잎 장식
static func explorer_hat(color: Color) -> Node3D:
	var n := Node3D.new()
	n.add_child(MeshKit.cylinder(0.5, 0.05, Color("#e6d3a3"), Vector3(0, 1.72, 0), -1.0, 14))
	var dome := MeshKit.sphere(0.34, Color("#e6d3a3"), Vector3(0, 1.8, 0), 0.0, 12)
	dome.scale = Vector3(1.0, 0.75, 1.05)
	n.add_child(dome)
	n.add_child(MeshKit.cylinder(0.345, 0.07, color, Vector3(0, 1.79, 0), -1.0, 14))
	var leaf := MeshKit.box(Vector3(0.06, 0.03, 0.22), Color("#6fae4f"), Vector3(0.3, 1.86, 0.06))
	leaf.rotation.z = -0.6
	n.add_child(leaf)
	return MeshKit.bake(n)


## O2 바닷속 마을 사람의 수영모: 그 사람 색 수영모 + 이마 위에 올린 물안경
static func sea_cap(color: Color) -> Node3D:
	var n := Node3D.new()
	n.add_child(MeshKit.box(Vector3(0.62, 0.2, 0.62), color, Vector3(0, 1.79, 0)))
	n.add_child(MeshKit.box(Vector3(0.5, 0.08, 0.5), color.lightened(0.2), Vector3(0, 1.92, 0)))
	n.add_child(MeshKit.box(Vector3(0.66, 0.05, 0.05), Color("#37474f"), Vector3(0, 1.72, 0.31)))
	for sx in [-0.14, 0.14]:
		n.add_child(MeshKit.box(Vector3(0.18, 0.13, 0.06), Color("#80deea"), Vector3(sx, 1.73, 0.33), 0.2))
	return BlockKit.bake_blocks(n)


## C2 구름 마을 사람의 구름 모자: 몽글몽글 흰 모자 + 그 사람 색 별
static func cloud_cap(color: Color) -> Node3D:
	var n := Node3D.new()
	n.add_child(MeshKit.cylinder(0.4, 0.12, Color("#f3f1fb"), Vector3(0, 1.74, 0), -1.0, 12))
	for p in [Vector3(0, 1.92, 0), Vector3(0.18, 1.86, 0.06), Vector3(-0.18, 1.86, 0.06)]:
		n.add_child(MeshKit.sphere(0.2, Color("#ffffff"), p, 0.0, 10))
	n.add_child(MeshKit.box(Vector3(0.16, 0.16, 0.05), color, Vector3(0, 1.85, 0.36), 0.3))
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
