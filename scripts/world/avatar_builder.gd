class_name AvatarBuilder
extends RefCounted
## 아바타(플레이어 캐릭터)와 펫 모델을 단순 도형으로 만든다.
## avatar dict: skin/hair/outfit = 색(#hex), hat/pet = 아이템 id 또는 "none"

const SKINS := ["#f2c8a0", "#e0ac83", "#c68a62", "#8d5a3c", "#ffe0c4"]
const HAIRS := ["#4a3020", "#1f1f1f", "#a0652c", "#e8c35d", "#c0392b"]
const OUTFITS := ["#4f8ef7", "#e85d5d", "#4caf50", "#f5c542", "#9c6ade"]


static func _col(v, fallback: String) -> Color:
	var s := String(v)
	if s.begins_with("#") and (s.length() == 7 or s.length() == 9):
		return Color(s)
	return Color(fallback)


## 몸 전체(높이 약 1.6). 원점은 발바닥.
static func build(avatar: Dictionary) -> Node3D:
	var root := Node3D.new()
	root.name = "Avatar"
	var skin := _col(avatar.get("skin", ""), SKINS[0])
	var hair := _col(avatar.get("hair", ""), HAIRS[0])
	var outfit := _col(avatar.get("outfit", ""), OUTFITS[0])
	var body := Node3D.new()
	body.name = "Body"
	root.add_child(body)
	# 다리
	for x in [-0.14, 0.14]:
		var leg := MeshKit.cylinder(0.1, 0.5, Color("#3d4a66"), Vector3(x, 0.25, 0), -1.0, 8)
		leg.name = "Leg"
		body.add_child(leg)
	# 몸통
	body.add_child(MeshKit.cylinder(0.3, 0.55, outfit, Vector3(0, 0.75, 0), 0.24, 14))
	# 팔
	for x in [-0.36, 0.36]:
		var arm := MeshKit.cylinder(0.08, 0.45, outfit.darkened(0.1), Vector3(x, 0.78, 0), -1.0, 8)
		arm.rotation_degrees = Vector3(0, 0, 12 if x > 0 else -12)
		body.add_child(arm)
		body.add_child(MeshKit.sphere(0.08, skin, Vector3(x * 1.08, 0.52, 0), 0.0, 8))
	# 머리
	var head := Node3D.new()
	head.name = "Head"
	head.position = Vector3(0, 1.28, 0)
	body.add_child(head)
	head.add_child(MeshKit.sphere(0.32, skin, Vector3.ZERO, 0.0, 18))
	head.add_child(MeshKit.sphere(0.335, hair, Vector3(0, 0.08, -0.05), 0.0, 18))
	# 앞머리를 비우기 위해 얼굴 쪽에 피부색 구를 겹친다
	head.add_child(MeshKit.sphere(0.27, skin, Vector3(0, -0.02, 0.1), 0.0, 14))
	for x in [-0.1, 0.1]:
		head.add_child(MeshKit.sphere(0.04, Color("#2b2b3a"), Vector3(x, 0.0, 0.33), 0.0, 6))
	head.add_child(MeshKit.box(Vector3(0.1, 0.025, 0.02), Color("#c0392b"), Vector3(0, -0.12, 0.33)))
	var hat_id := String(avatar.get("hat", "none"))
	if hat_id != "none" and hat_id != "":
		var it := Content.item(hat_id)
		if not it.is_empty():
			var hat := hat_model(String(it["params"].get("model", "")), _col(it["params"].get("color", ""), "#e85d5d"))
			hat.position = Vector3(0, 0.22, 0)
			head.add_child(hat)
	root.add_child(MeshKit.blob_shadow(0.42))
	return root


static func hat_model(model: String, color: Color) -> Node3D:
	var n := Node3D.new()
	match model:
		"cap":
			n.add_child(MeshKit.sphere(0.34, color, Vector3(0, 0.02, 0), 0.0, 14))
			n.get_child(0).scale = Vector3(1, 0.55, 1)
			n.add_child(MeshKit.box(Vector3(0.36, 0.03, 0.3), color.darkened(0.15), Vector3(0, -0.04, 0.3)))
		"beanie":
			n.add_child(MeshKit.sphere(0.35, color, Vector3(0, 0.02, 0), 0.0, 14))
			n.get_child(0).scale = Vector3(1, 0.7, 1)
			n.add_child(MeshKit.sphere(0.09, Color.WHITE, Vector3(0, 0.26, 0), 0.0, 8))
		"flower":
			n.add_child(MeshKit.torus(0.3, 0.36, Color("#81c784"), Vector3(0, -0.02, 0)))
			for i in 5:
				var a := TAU * float(i) / 5.0
				n.add_child(MeshKit.sphere(0.07, color, Vector3(cos(a) * 0.33, 0.02, sin(a) * 0.33), 0.0, 8))
		"helmet":
			n.add_child(MeshKit.sphere(0.37, color, Vector3(0, 0.0, 0), 0.0, 14))
			n.get_child(0).scale = Vector3(1, 0.7, 1)
			n.add_child(MeshKit.sphere(0.07, Color("#fff9c4"), Vector3(0, 0.1, 0.33), 1.5, 8))
		"wizard":
			n.add_child(MeshKit.cylinder(0.45, 0.04, color, Vector3(0, -0.02, 0), -1.0, 16))
			n.add_child(MeshKit.cone(0.3, 0.7, color, Vector3(0, 0.35, 0)))
			n.add_child(MeshKit.sphere(0.05, Color("#ffd54f"), Vector3(0.1, 0.35, 0.2), 1.0, 6))
		"crown":
			n.add_child(MeshKit.cylinder(0.26, 0.16, color, Vector3(0, 0.02, 0), 0.3, 10, 0.3))
			for i in 5:
				var a := TAU * float(i) / 5.0
				n.add_child(MeshKit.cone(0.06, 0.16, color, Vector3(cos(a) * 0.26, 0.16, sin(a) * 0.26), 6))
		"grad":
			n.add_child(MeshKit.cylinder(0.27, 0.12, color, Vector3(0, 0.0, 0), -1.0, 12))
			n.add_child(MeshKit.box(Vector3(0.62, 0.04, 0.62), color, Vector3(0, 0.08, 0)))
			n.add_child(MeshKit.box(Vector3(0.02, 0.22, 0.02), Color("#ffd54f"), Vector3(0.28, -0.02, 0.28)))
		_:
			n.add_child(MeshKit.sphere(0.34, color))
	return n


## 펫 모델(원점은 바닥). 펫은 플레이어를 따라다니는 별도 노드다.
static func pet_model(pet_id: String) -> Node3D:
	var it := Content.item(pet_id)
	if it.is_empty():
		return null
	var model := String(it["params"].get("model", ""))
	var color := _col(it["params"].get("color", ""), "#ffca28")
	var n := Node3D.new()
	n.name = "Pet"
	match model:
		"bird":
			n.add_child(MeshKit.sphere(0.22, color, Vector3(0, 0.25, 0), 0.0, 12))
			n.add_child(MeshKit.cone(0.06, 0.15, Color("#ff9800"), Vector3(0, 0.27, 0.24), 6))
			n.get_child(1).rotation_degrees = Vector3(90, 0, 0)
			for x in [-0.2, 0.2]:
				n.add_child(MeshKit.sphere(0.1, color.darkened(0.15), Vector3(x, 0.27, -0.03), 0.0, 8))
		"puppy", "kitty":
			n.add_child(MeshKit.sphere(0.25, color, Vector3(0, 0.3, 0), 0.0, 12))
			n.get_child(0).scale = Vector3(0.9, 0.8, 1.3)
			n.add_child(MeshKit.sphere(0.18, color, Vector3(0, 0.5, 0.25), 0.0, 12))
			for x in [-0.1, 0.1]:
				var ear: MeshInstance3D
				if model == "kitty":
					ear = MeshKit.cone(0.06, 0.14, color.darkened(0.2), Vector3(x, 0.68, 0.24), 6)
				else:
					ear = MeshKit.sphere(0.07, color.darkened(0.3), Vector3(x * 1.5, 0.52, 0.22), 0.0, 6)
				n.add_child(ear)
			for x in [-0.12, 0.12]:
				for z in [-0.15, 0.15]:
					n.add_child(MeshKit.cylinder(0.05, 0.18, color.darkened(0.1), Vector3(x, 0.09, z), -1.0, 6))
		"robot":
			n.add_child(MeshKit.box(Vector3(0.36, 0.32, 0.3), color, Vector3(0, 0.3, 0)))
			n.add_child(MeshKit.box(Vector3(0.28, 0.22, 0.24), color.lightened(0.2), Vector3(0, 0.58, 0)))
			n.add_child(MeshKit.sphere(0.05, Color("#ff5252"), Vector3(0, 0.78, 0), 1.5, 6))
			for x in [-0.06, 0.06]:
				n.add_child(MeshKit.sphere(0.035, Color("#e3f2fd"), Vector3(x, 0.6, 0.13), 1.5, 6))
		_:
			n.add_child(MeshKit.sphere(0.22, color, Vector3(0, 0.22, 0)))
	n.add_child(MeshKit.blob_shadow(0.3))
	return n


## 로봇형 NPC 모델(안내 로봇 미미)
static func robot_npc(color: Color) -> Node3D:
	var n := Node3D.new()
	n.add_child(MeshKit.cylinder(0.32, 0.18, color.darkened(0.2), Vector3(0, 0.09, 0), -1.0, 16))
	n.add_child(MeshKit.cylinder(0.3, 0.7, color, Vector3(0, 0.55, 0), 0.25, 16))
	var head := MeshKit.sphere(0.3, color.lightened(0.15), Vector3(0, 1.15, 0), 0.0, 16)
	n.add_child(head)
	n.add_child(MeshKit.box(Vector3(0.36, 0.14, 0.05), Color("#263238"), Vector3(0, 1.17, 0.27)))
	for x in [-0.08, 0.08]:
		n.add_child(MeshKit.sphere(0.035, Color("#80deea"), Vector3(x, 1.17, 0.3), 2.0, 6))
	n.add_child(MeshKit.cylinder(0.02, 0.2, Color("#90a4ae"), Vector3(0, 1.5, 0), -1.0, 6))
	n.add_child(MeshKit.sphere(0.06, Color("#ffd54f"), Vector3(0, 1.62, 0), 2.0, 8))
	n.add_child(MeshKit.blob_shadow(0.42))
	return n
