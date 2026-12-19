class_name AvatarBuilder
extends RefCounted
## 아바타(플레이어 캐릭터)와 펫 모델을 만든다. 아바타는 V1부터 블록 캐릭터(block_avatar_builder.gd).
## avatar dict: skin/hair/outfit = 색(#hex), hat/pet/accessory/shoes = 아이템 id 또는 "none"
## E6: 액세서리는 몸통·머리와 함께 한 메시로 굽고, 신발은 다리에 함께 굽는다(드로우콜이 늘지 않음).

const SKINS := ["#f2c8a0", "#e0ac83", "#c68a62", "#8d5a3c", "#ffe0c4"]
const HAIRS := ["#4a3020", "#1f1f1f", "#a0652c", "#e8c35d", "#c0392b"]
const OUTFITS := ["#4f8ef7", "#e85d5d", "#4caf50", "#f5c542", "#9c6ade"]


static func _col(v, fallback: String) -> Color:
	var s := String(v)
	if s.begins_with("#") and (s.length() == 7 or s.length() == 9):
		return Color(s)
	return Color(fallback)


## 아바타 모델. 그래픽 개편 V1(ADR-019)부터 블록 캐릭터(BlockAvatarBuilder)를 만든다.
## 저장값·노드 구조(Body·Trunk·LegL/R·ArmL/R)는 같아서 부르는 곳은 바꾸지 않는다.
## use_classic을 켜면 2.1.0 모양(build_classic)으로 되돌린다(비교·되돌리기용).
static var use_classic := false


static func build(avatar: Dictionary) -> Node3D:
	if use_classic:
		return build_classic(avatar)
	return BlockAvatarBuilder.build(avatar)


## 2.1.0 모양(공·원기둥). 몸 전체(높이 약 1.6). 원점은 발바닥.
## 구조: Body(걸을 때 들썩임) 아래에 Trunk(몸통+머리+모자를 한 메시로 구움), LegL/LegR(엉덩이 축),
## ArmL/ArmR(어깨 축). 팔다리는 축 노드를 돌려 흔든다(pose_walk). 드로우콜: 몸통 1 + 팔다리 4 + 그림자 1
## (+ 빛나는 모자 조각). 품질 점검(2026-12-16) 뒤 다리 축·입·눈 하이라이트·볼을 고쳤다.
static func build_classic(avatar: Dictionary) -> Node3D:
	var root := Node3D.new()
	root.name = "Avatar"
	var skin := _col(avatar.get("skin", ""), SKINS[0])
	var hair := _col(avatar.get("hair", ""), HAIRS[0])
	var outfit := _col(avatar.get("outfit", ""), OUTFITS[0])
	var body := Node3D.new()
	body.name = "Body"
	root.add_child(body)
	# 몸통·머리·모자: 함께만 움직이므로 하나로 굽는다
	var trunk := Node3D.new()
	trunk.add_child(MeshKit.cylinder(0.3, 0.55, outfit, Vector3(0, 0.75, 0), 0.24, 18))
	trunk.add_child(MeshKit.cylinder(0.305, 0.07, outfit.darkened(0.25), Vector3(0, 0.52, 0), 0.3, 18))  # 허리띠
	trunk.add_child(MeshKit.cylinder(0.13, 0.08, skin.darkened(0.06), Vector3(0, 1.04, 0), 0.12, 12))     # 목
	var head := Node3D.new()
	head.position = Vector3(0, 1.28, 0)
	trunk.add_child(head)
	_face(head, skin, hair)
	var hat_id := String(avatar.get("hat", "none"))
	if hat_id != "none" and hat_id != "":
		var it := Content.item(hat_id)
		if not it.is_empty():
			var hat := hat_model(String(it["params"].get("model", "")), _col(it["params"].get("color", ""), "#e85d5d"))
			hat.position = Vector3(0, 0.22, 0)
			head.add_child(hat)
	var acc_id := String(avatar.get("accessory", "none"))
	if acc_id != "none" and acc_id != "":
		var acc := Content.item(acc_id)
		if String(acc.get("kind", "")) == "accessory":
			_accessory(trunk, head, String(acc["params"].get("model", "")), _col(acc["params"].get("color", ""), "#5c6bc0"))
	var baked := MeshKit.bake(trunk)
	baked.name = "Trunk"
	body.add_child(baked)
	# 다리: 축을 엉덩이(y 0.5)에 두어야 발이 땅에서 앞뒤로 흔들린다(예전엔 다리 가운데가 축이라 발이 땅을 파고들었다)
	var pants := Color("#3d4a66")
	var shoe_it := Content.item(String(avatar.get("shoes", "none")))
	if String(shoe_it.get("kind", "")) != "shoes":
		shoe_it = {}
	for side in [["LegL", -0.14], ["LegR", 0.14]]:
		var x: float = side[1]
		var parts: Array = [MeshKit.cylinder(0.1, 0.46, pants, Vector3(0, -0.23, 0), -1.0, 10)]
		parts.append_array(_shoe_parts(Vector3(0, -0.45, 0.04), shoe_it))
		body.add_child(_limb(String(side[0]), Vector3(x, 0.5, 0), parts))
	# 팔: 어깨 축(약 12도 벌린 상태)
	for side in [["ArmL", -1.0], ["ArmR", 1.0]]:
		var sx: float = side[1]
		var arm := MeshKit.cylinder(0.08, 0.45, outfit.darkened(0.1), Vector3(0.047 * sx, -0.22, 0), -1.0, 10)
		arm.rotation_degrees = Vector3(0, 0, 12.0 * sx)
		body.add_child(_limb(String(side[0]), Vector3(0.313 * sx, 1.0, 0), [
			arm,
			MeshKit.sphere(0.085, skin, Vector3(0.076 * sx, -0.48, 0), 0.0, 10),
		]))
	root.add_child(MeshKit.blob_shadow(0.42))
	return root


## 얼굴: 머리 중심 기준. 얼굴 구(반지름 0.27, 중심 z 0.1)의 겉면은 정면에서 z 약 0.35다.
## 눈·입·볼은 그 겉면 밖으로 살짝 나오게 둔다(예전 입은 z 0.34에서 끝나 얼굴 속에 묻혔다).
static func _face(head: Node3D, skin: Color, hair: Color) -> void:
	head.add_child(MeshKit.sphere(0.32, skin, Vector3.ZERO, 0.0, 32))
	head.add_child(MeshKit.sphere(0.336, hair, Vector3(0, 0.08, -0.05), 0.0, 32))
	# 앞머리 아래로 얼굴이 드러나게 피부색 구를 겹친다. 분할을 늘려 머리카락 경계의 톱니를 줄였다
	head.add_child(MeshKit.sphere(0.27, skin, Vector3(0, -0.02, 0.1), 0.0, 32))
	# 앞머리: 얼굴과 머리카락이 만나는 선(구 두 개가 비스듬히 겹쳐 톱니처럼 보이던 곳)을 덮는다
	var bangs := MeshKit.sphere(0.3, hair, Vector3(0, 0.15, 0.07), 0.0, 32)
	bangs.scale = Vector3(1.04, 0.42, 0.98)
	head.add_child(bangs)
	# 옆머리: 귀 위를 덮어 얼굴 윤곽을 부드럽게 한다
	for x in [-0.255, 0.255]:
		var side := MeshKit.sphere(0.135, hair, Vector3(x, 0.06, 0.07), 0.0, 16)
		side.scale = Vector3(0.55, 1.25, 1.15)
		head.add_child(side)
	var eye := Color("#1d1d29")
	for x in [-0.1, 0.1]:
		var e := MeshKit.sphere(0.047, eye, Vector3(x, 0.0, 0.33), 0.0, 10)
		e.scale = Vector3(1.0, 1.15, 0.8)
		head.add_child(e)
		# 눈 하이라이트: 어두운 피부에서도 눈이 보이게 한다
		head.add_child(MeshKit.sphere(0.017, Color.WHITE, Vector3(x + 0.016, 0.02, 0.365), 0.0, 6))
		# 볼
		var cheek := MeshKit.sphere(0.05, skin.lerp(Color("#ff6f7d"), 0.45), Vector3(x * 1.7, -0.07, 0.3), 0.0, 8)
		cheek.scale = Vector3(1.0, 0.6, 0.5)
		head.add_child(cheek)
	head.add_child(MeshKit.sphere(0.03, skin.darkened(0.08), Vector3(0, -0.05, 0.355), 0.0, 8))  # 코
	# 웃는 입: 짧은 막대 다섯 개를 아래로 둥근 호(U자)로 잇는다
	var mouth := Color("#8e2b33")
	for k in 5:
		var ang := deg_to_rad(215.0 + 27.5 * k)
		var b := MeshKit.box(Vector3(0.042, 0.018, 0.03), mouth, Vector3(cos(ang) * 0.075, -0.06 + sin(ang) * 0.075, 0.352))
		b.rotation.z = ang + PI / 2.0
		head.add_child(b)


static func _shoe(pos: Vector3) -> MeshInstance3D:
	return MeshKit.box(Vector3(0.17, 0.09, 0.26), Color("#2b2b3a"), pos)


## 신발 조각(E6). 신발 아이템이 없으면 1.x와 같은 검은 신발 하나.
## pos는 발바닥 가운데(다리 축 기준). 모양: sneaker 흰 밑창 · boot/rain 발목까지 · star 앞코 별.
static func _shoe_parts(pos: Vector3, it: Dictionary) -> Array:
	if it.is_empty():
		return [_shoe(pos)]
	var p: Dictionary = it.get("params", {})
	var col := _col(p.get("color", ""), "#2b2b3a")
	var out: Array = []
	match String(p.get("model", "")):
		"boot", "rain":
			out.append(MeshKit.box(Vector3(0.18, 0.1, 0.27), col, pos))
			out.append(MeshKit.cylinder(0.11, 0.16, col.darkened(0.08), pos + Vector3(0, 0.11, -0.02), -1.0, 10))
			if String(p.get("model", "")) == "rain":
				out.append(MeshKit.box(Vector3(0.185, 0.03, 0.275), Color.WHITE.lerp(col, 0.5), pos + Vector3(0, -0.035, 0)))
		"star":
			out.append(MeshKit.box(Vector3(0.17, 0.09, 0.26), col, pos))
			out.append(MeshKit.box(Vector3(0.175, 0.03, 0.27), Color.WHITE, pos + Vector3(0, -0.04, 0)))
			out.append(MeshKit.sphere(0.035, Color("#ffd54f"), pos + Vector3(0, 0.02, 0.13), 0.0, 6))
		_:
			out.append(MeshKit.box(Vector3(0.17, 0.09, 0.26), col, pos))
			out.append(MeshKit.box(Vector3(0.175, 0.03, 0.27), Color.WHITE, pos + Vector3(0, -0.04, 0)))
			out.append(MeshKit.box(Vector3(0.08, 0.015, 0.1), Color.WHITE, pos + Vector3(0, 0.05, 0.05)))
	return out


## 액세서리(E6). trunk는 몸통 좌표(발바닥 원점), head는 머리 중심(trunk 안 y 1.28) 노드다.
static func _accessory(trunk: Node3D, head: Node3D, model: String, color: Color) -> void:
	match model:
		"glasses":
			for x in [-0.1, 0.1]:
				var ring := MeshKit.torus(0.05, 0.068, color, Vector3(x, 0.0, 0.36))
				ring.rotation_degrees = Vector3(90, 0, 0)
				head.add_child(ring)
			head.add_child(MeshKit.box(Vector3(0.07, 0.016, 0.016), color, Vector3(0, 0.01, 0.37)))
			for x in [-0.2, 0.2]:
				head.add_child(MeshKit.box(Vector3(0.016, 0.016, 0.2), color, Vector3(x * 1.05, 0.01, 0.25)))
		"ribbon":
			for x in [-0.08, 0.08]:
				var wing := MeshKit.sphere(0.07, color, Vector3(0.2 + x, 0.26, 0.06), 0.0, 10)
				wing.scale = Vector3(1.0, 0.75, 0.5)
				head.add_child(wing)
			head.add_child(MeshKit.sphere(0.035, color.darkened(0.2), Vector3(0.2, 0.26, 0.08), 0.0, 8))
		"scarf":
			var wrap := MeshKit.torus(0.11, 0.2, color, Vector3(0, 1.04, 0))
			wrap.scale = Vector3(1.0, 1.6, 1.0)
			trunk.add_child(wrap)
			var tail := MeshKit.box(Vector3(0.09, 0.26, 0.05), color.darkened(0.1), Vector3(0.1, 0.88, 0.27))
			tail.rotation_degrees = Vector3(-12, 0, 8)
			trunk.add_child(tail)
		"backpack":
			trunk.add_child(MeshKit.box(Vector3(0.4, 0.44, 0.18), color, Vector3(0, 0.8, -0.33)))
			trunk.add_child(MeshKit.box(Vector3(0.41, 0.14, 0.2), color.darkened(0.2), Vector3(0, 0.98, -0.33)))
			trunk.add_child(MeshKit.box(Vector3(0.22, 0.12, 0.05), color.lightened(0.15), Vector3(0, 0.7, -0.44)))
			for x in [-0.15, 0.15]:
				trunk.add_child(MeshKit.box(Vector3(0.05, 0.4, 0.03), color.darkened(0.25), Vector3(x, 0.82, 0.24)))
		"headphones":
			var band := MeshKit.torus(0.33, 0.37, color, Vector3(0, 0.02, 0))
			band.rotation_degrees = Vector3(90, 0, 0)   # 귀에서 귀로 머리 위를 지나는 고리
			head.add_child(band)
			for x in [-0.33, 0.33]:
				var cup := MeshKit.cylinder(0.1, 0.08, color.darkened(0.15), Vector3(x, 0.0, 0.0), -1.0, 12)
				cup.rotation_degrees = Vector3(0, 0, 90)
				head.add_child(cup)
		"badge":
			var coin := MeshKit.cylinder(0.065, 0.02, color, Vector3(-0.13, 0.86, 0.3), -1.0, 10)
			coin.rotation_degrees = Vector3(90, 0, 0)
			trunk.add_child(coin)
			for i in 5:
				var a := TAU * float(i) / 5.0 + PI / 2.0
				trunk.add_child(MeshKit.sphere(0.022, color.lightened(0.3), Vector3(-0.13 + cos(a) * 0.05, 0.86 + sin(a) * 0.05, 0.315), 0.0, 6))


## 축 노드 하나에 조각들을 구워 붙인다.
static func _limb(limb_name: String, pivot: Vector3, parts: Array) -> Node3D:
	var p := Node3D.new()
	p.name = limb_name
	p.position = pivot
	var g := Node3D.new()
	for m in parts:
		g.add_child(m)
	p.add_child(MeshKit.bake(g))
	return p


## 걷기 자세. phase는 걸음 위상, amount는 0(서 있음)~1(걷는 중). 팔은 같은 쪽 다리와 반대로 흔든다.
static func pose_walk(body: Node3D, phase: float, amount: float) -> void:
	if body == null:
		return
	var s := sin(phase) * amount
	for ch in body.get_children():
		var n := ch as Node3D
		if n == null:
			continue
		match String(n.name):
			"LegL":
				n.rotation.x = s * 0.55
			"LegR":
				n.rotation.x = -s * 0.55
			"ArmL":
				n.rotation.x = -s * 0.5
			"ArmR":
				n.rotation.x = s * 0.5
	body.position.y = absf(sin(phase)) * 0.07 * amount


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
## 모든 펫에 눈(하이라이트 포함)을 달고 강아지·고양이에는 꼬리를 달았다(품질 점검 2026-12-16). 그림자 빼고 한 메시로 굽는다.
## E6: stage(0 아기 · 1 어린이 · 2 어른)마다 크기가 커지고, 어린이는 리본, 어른은 금메달을 단다(함께 구워 드로우콜 같음).
static func pet_model(pet_id: String, stage: int = 0) -> Node3D:
	if not use_classic:
		return BlockAvatarBuilder.pet_model(pet_id, stage)   # V2: 블록 모양 펫
	var it := Content.item(pet_id)
	if it.is_empty():
		return null
	var model := String(it["params"].get("model", ""))
	var color := _col(it["params"].get("color", ""), "#ffca28")
	var g := Node3D.new()
	match model:
		"bird":
			g.add_child(MeshKit.sphere(0.22, color, Vector3(0, 0.25, 0), 0.0, 14))
			var beak := MeshKit.cone(0.06, 0.15, Color("#ff9800"), Vector3(0, 0.27, 0.24), 8)
			beak.rotation_degrees = Vector3(90, 0, 0)
			g.add_child(beak)
			for x in [-0.2, 0.2]:
				g.add_child(MeshKit.sphere(0.1, color.darkened(0.15), Vector3(x, 0.27, -0.03), 0.0, 8))
			var tail := MeshKit.cone(0.08, 0.2, color.darkened(0.2), Vector3(0, 0.32, -0.24), 8)
			tail.rotation_degrees = Vector3(-70, 0, 0)
			g.add_child(tail)
			_pet_eyes(g, 0.08, 0.31, 0.18, 0.035)
		"puppy", "kitty":
			var torso := MeshKit.sphere(0.25, color, Vector3(0, 0.3, 0), 0.0, 14)
			torso.scale = Vector3(0.9, 0.8, 1.3)
			g.add_child(torso)
			g.add_child(MeshKit.sphere(0.18, color, Vector3(0, 0.5, 0.25), 0.0, 14))
			for x in [-0.1, 0.1]:
				var ear: MeshInstance3D
				if model == "kitty":
					ear = MeshKit.cone(0.06, 0.14, color.darkened(0.2), Vector3(x, 0.68, 0.24), 6)
				else:
					ear = MeshKit.sphere(0.07, color.darkened(0.3), Vector3(x * 1.5, 0.52, 0.22), 0.0, 8)
					ear.scale = Vector3(0.7, 1.3, 0.8)
				g.add_child(ear)
			for x in [-0.12, 0.12]:
				for z in [-0.15, 0.15]:
					g.add_child(MeshKit.cylinder(0.05, 0.18, color.darkened(0.1), Vector3(x, 0.09, z), -1.0, 6))
			var tail: MeshInstance3D
			if model == "kitty":
				tail = MeshKit.cylinder(0.03, 0.34, color.darkened(0.15), Vector3(0, 0.48, -0.38), 0.025, 6)
				tail.rotation_degrees = Vector3(-25, 0, 0)
				g.add_child(MeshKit.sphere(0.018, Color("#f48fb1"), Vector3(0, 0.485, 0.425), 0.0, 6))   # 코
			else:
				tail = MeshKit.cylinder(0.045, 0.22, color.darkened(0.1), Vector3(0, 0.42, -0.36), 0.03, 6)
				tail.rotation_degrees = Vector3(-35, 0, 0)
				var snout := MeshKit.sphere(0.085, color.lightened(0.25), Vector3(0, 0.46, 0.37), 0.0, 10)
				snout.scale = Vector3(1.0, 0.75, 1.0)
				g.add_child(snout)
				g.add_child(MeshKit.sphere(0.03, Color("#2b2b3a"), Vector3(0, 0.485, 0.45), 0.0, 6))   # 코
			g.add_child(tail)
			_pet_eyes(g, 0.07, 0.53, 0.4, 0.032)
		"robot":
			g.add_child(MeshKit.box(Vector3(0.36, 0.32, 0.3), color, Vector3(0, 0.3, 0)))
			g.add_child(MeshKit.box(Vector3(0.28, 0.22, 0.24), color.lightened(0.2), Vector3(0, 0.58, 0)))
			g.add_child(MeshKit.box(Vector3(0.22, 0.1, 0.02), Color("#263238"), Vector3(0, 0.6, 0.121)))
			g.add_child(MeshKit.cylinder(0.015, 0.1, Color("#90a4ae"), Vector3(0, 0.74, 0), -1.0, 6))
			g.add_child(MeshKit.sphere(0.05, Color("#ff5252"), Vector3(0, 0.8, 0), 1.5, 8))
			for x in [-0.06, 0.06]:
				g.add_child(MeshKit.sphere(0.03, Color("#e3f2fd"), Vector3(x, 0.6, 0.13), 1.5, 6))
		_:
			g.add_child(MeshKit.sphere(0.22, color, Vector3(0, 0.22, 0)))
	_pet_stage_mark(g, model, stage)
	var k := PetRules.scale_for(stage)
	g.scale = Vector3(k, k, k)
	var holder := Node3D.new()
	holder.add_child(g)
	var n := MeshKit.bake(holder)
	n.name = "Pet"
	n.set_meta("stage", stage)
	n.add_child(MeshKit.blob_shadow(0.3 * k))
	return n


## 단계 표시: 어린이(1) 리본, 어른(2) 금메달과 리본. 가슴 앞(모델마다 자리)에 단다.
static func _pet_stage_mark(g: Node3D, model: String, stage: int) -> void:
	if stage <= 0:
		return
	var at := Vector3(0, 0.36, 0.33)
	match model:
		"bird":
			at = Vector3(0, 0.17, 0.2)
		"robot":
			at = Vector3(0, 0.36, 0.16)
	var ribbon := Color("#e53935") if stage == 1 else Color("#1e88e5")
	for x in [-0.045, 0.045]:
		var w := MeshKit.sphere(0.04, ribbon, at + Vector3(x, 0.02, 0), 0.0, 8)
		w.scale = Vector3(1.0, 0.7, 0.5)
		g.add_child(w)
	if stage >= 2:
		var medal := MeshKit.cylinder(0.045, 0.015, Color("#ffc107"), at + Vector3(0, -0.06, 0.01), -1.0, 10)
		medal.rotation_degrees = Vector3(90, 0, 0)
		g.add_child(medal)


## 펫 눈: 검은 눈 + 흰 하이라이트.
static func _pet_eyes(g: Node3D, dx: float, y: float, z: float, r: float) -> void:
	for x in [-dx, dx]:
		g.add_child(MeshKit.sphere(r, Color("#1d1d29"), Vector3(x, y, z), 0.0, 8))
		g.add_child(MeshKit.sphere(r * 0.38, Color.WHITE, Vector3(x + r * 0.35, y + r * 0.4, z + r * 0.85), 0.0, 6))


## 로봇형 NPC 모델(안내 로봇 미미)
static func robot_npc(color: Color) -> Node3D:
	if not use_classic:
		return BlockAvatarBuilder.robot_npc(color)   # V2: 블록 모양
	var n := Node3D.new()
	n.add_child(MeshKit.cylinder(0.32, 0.18, color.darkened(0.2), Vector3(0, 0.09, 0), -1.0, 16))
	n.add_child(MeshKit.cylinder(0.3, 0.7, color, Vector3(0, 0.55, 0), 0.25, 16))
	n.add_child(MeshKit.sphere(0.3, color.lightened(0.15), Vector3(0, 1.15, 0), 0.0, 18))
	n.add_child(MeshKit.box(Vector3(0.36, 0.14, 0.05), Color("#263238"), Vector3(0, 1.17, 0.27)))
	for x in [-0.08, 0.08]:
		n.add_child(MeshKit.sphere(0.035, Color("#80deea"), Vector3(x, 1.17, 0.3), 2.0, 6))
	n.add_child(MeshKit.cylinder(0.02, 0.2, Color("#90a4ae"), Vector3(0, 1.5, 0), -1.0, 6))
	n.add_child(MeshKit.sphere(0.06, Color("#ffd54f"), Vector3(0, 1.62, 0), 2.0, 8))
	var out := MeshKit.bake(n)
	out.add_child(MeshKit.blob_shadow(0.42))
	return out


## 탐험 도구 모델(E6, 가방·상점 그림용). 원점은 바닥.
static func tool_model(model: String, color: Color) -> Node3D:
	var g := Node3D.new()
	match model:
		"magnifier":
			var ring := MeshKit.torus(0.2, 0.26, color, Vector3(0, 0.55, 0))
			ring.rotation_degrees = Vector3(90, 0, 0)
			g.add_child(ring)
			var lens := MeshKit.cylinder(0.205, 0.02, Color("#b3e5fc"), Vector3(0, 0.55, 0), -1.0, 20)
			lens.rotation_degrees = Vector3(90, 0, 0)
			g.add_child(lens)
			var handle := MeshKit.cylinder(0.045, 0.34, Color("#6d4c41"), Vector3(0.14, 0.18, 0), -1.0, 10)
			handle.rotation_degrees = Vector3(0, 0, 25)
			g.add_child(handle)
		"map":
			g.add_child(MeshKit.box(Vector3(0.62, 0.02, 0.46), Color("#fff3e0"), Vector3(0, 0.05, 0)))
			g.add_child(MeshKit.box(Vector3(0.5, 0.025, 0.05), Color("#81c784"), Vector3(-0.02, 0.06, 0.1)))
			g.add_child(MeshKit.box(Vector3(0.05, 0.025, 0.36), Color("#bcaaa4"), Vector3(0.08, 0.06, 0)))
			g.add_child(MeshKit.sphere(0.04, Color("#e53935"), Vector3(0.18, 0.08, -0.12), 0.0, 8))
			for x in [-0.33, 0.33]:
				g.add_child(MeshKit.cylinder(0.04, 0.48, color, Vector3(x, 0.06, 0), -1.0, 10))
				g.get_child(g.get_child_count() - 1).rotation_degrees = Vector3(90, 0, 0)
		"jar":
			g.add_child(MeshKit.cylinder(0.2, 0.42, Color("#e1f5fe"), Vector3(0, 0.21, 0), -1.0, 18))
			g.add_child(MeshKit.cylinder(0.215, 0.08, color, Vector3(0, 0.46, 0), -1.0, 18))
			g.add_child(MeshKit.torus(0.06, 0.09, color.darkened(0.2), Vector3(0, 0.52, 0)))
			for i in 3:
				var a := TAU * float(i) / 3.0
				g.add_child(MeshKit.box(Vector3(0.1, 0.13, 0.01), Color("#ffd54f").lerp(Color("#81c784"), float(i) / 2.0),
					Vector3(cos(a) * 0.08, 0.2 + 0.05 * i, sin(a) * 0.08)))
		"boots":
			# 구름 장화(A4): 장화 두 짝, 발목에 구름 방울.
			for x in [-0.15, 0.15]:
				g.add_child(MeshKit.box(Vector3(0.2, 0.32, 0.2), color, Vector3(x, 0.2, -0.02)))
				g.add_child(MeshKit.box(Vector3(0.22, 0.1, 0.34), color.darkened(0.12), Vector3(x, 0.05, 0.05)))
				for k in 3:
					g.add_child(MeshKit.sphere(0.07, Color("#ffffff"), Vector3(x - 0.07 + 0.07 * k, 0.38, -0.02), 0.0, 8))
		"lantern":
			# 등불 랜턴(A5): 손잡이 고리, 노란 빛 유리, 지붕과 받침.
			g.add_child(MeshKit.box(Vector3(0.3, 0.06, 0.3), color.darkened(0.25), Vector3(0, 0.03, 0)))
			g.add_child(MeshKit.cylinder(0.12, 0.3, Color("#ffe27a"), Vector3(0, 0.21, 0), -1.0, 12, 1.2))
			for x in [-0.12, 0.12]:
				g.add_child(MeshKit.box(Vector3(0.03, 0.32, 0.03), color.darkened(0.25), Vector3(x, 0.21, 0.12)))
			g.add_child(MeshKit.cone(0.2, 0.14, color, Vector3(0, 0.43, 0), 10))
			g.add_child(MeshKit.torus(0.05, 0.08, color.darkened(0.25), Vector3(0, 0.54, 0)))
		"gloves":
			# 덩굴 장갑(A5): 장갑 두 짝, 손등에 잎 하나씩.
			for x in [-0.17, 0.17]:
				g.add_child(MeshKit.box(Vector3(0.22, 0.26, 0.1), color, Vector3(x, 0.16, 0)))
				for k in 3:
					g.add_child(MeshKit.box(Vector3(0.05, 0.1, 0.08), color, Vector3(x - 0.07 + 0.07 * k, 0.33, 0)))
				var leaf := MeshKit.sphere(0.07, Color("#5fae4f"), Vector3(x, 0.17, 0.06), 0.0, 8)
				leaf.scale = Vector3(1.0, 0.5, 0.4)
				g.add_child(leaf)
		_:
			g.add_child(MeshKit.sphere(0.2, color, Vector3(0, 0.2, 0)))
	return MeshKit.bake(g)
