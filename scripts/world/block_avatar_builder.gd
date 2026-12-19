class_name BlockAvatarBuilder
extends RefCounted
## 블록 캐릭터 (그래픽 개편 V1, ADR-019, docs/visual/02). AvatarBuilder.build가 이 함수를 부른다.
## 원점은 발바닥. 구조는 옛 아바타와 같아서 걷기 자세(AvatarBuilder.pose_walk)가 그대로 동작한다:
##   Avatar ─ Body ─ Trunk(몸통·머리·머리카락·모자·장식·치마를 한 메시로 굽고 얼굴 판은 따로)
##                 ├ LegL / LegR(엉덩이 축, 다리·신발)
##                 └ ArmL / ArmR(어깨 축, 소매·손)
##          └ 바닥 그림자
## 그리기: 몸통 1 + 얼굴 1 + 팔다리 4 + 그림자 1 (+ 빛나는 조각). 옛 아바타보다 1 많다.
## 모든 부품은 성별 구분이 없다. 다른 게임의 캐릭터 모양을 따르지 않는다(docs/visual/07).

const HEAD_Y := 1.36
const HEAD_SIZE := Vector3(0.64, 0.58, 0.56)
const HIP_Y := 0.5
const SHOULDER_Y := 0.98
const FACE_Z := 0.2815
## 얼굴 판 크기·높이(머리 중심 기준). 부품 그림 512px가 이 판에 맞는다.
const FACE_SIZE := 0.66
const FACE_Y := -0.035
const DEFAULT_SHOES := "#3b3b4f"
const FACE_PARTS_DIR := "res://assets/faces/"
const FACE_SHADER := "res://assets/shaders/block_face.gdshader"

static var _tex := {}
static var _face_mats := {}
static var _face_mesh: QuadMesh


static func _col(v, fallback: String) -> Color:
	var s := String(v)
	if s.begins_with("#") and (s.length() == 7 or s.length() == 9):
		return Color(s)
	return Color(fallback)


static func _item(id: String, kind: String) -> Dictionary:
	if id == "" or id == "none":
		return {}
	var it := Content.item(id)
	if it.is_empty() or String(it.get("kind", "")) != kind:
		return {}
	return it


## 옛 `accessory` 아이템이 들어갈 칸(아이템 모양으로 정함)
static func legacy_slot(avatar: Dictionary) -> String:
	var it := _item(String(avatar.get("accessory", "none")), "accessory")
	if it.is_empty():
		return ""
	return AvatarLook.slot_for_model(String(it.get("params", {}).get("model", "")))


static func build(avatar: Dictionary) -> Node3D:
	var look := AvatarLook.resolve(avatar, legacy_slot(avatar))
	var skin := _col(look["skin"], "#f2c8a0")
	var hair := _col(look["hair"], "#4a3020")
	var top := _col(look["outfit"], "#4f8ef7")
	var onepiece := String(look["onepiece"])
	var bstyle := String(look["bottom_style"])
	var bottom := top if onepiece == "jumpsuit" else _col(look["bottom"], "#3d4a66")
	var tstyle := String(look["top_style"])

	var root := Node3D.new()
	root.name = "Avatar"
	var body := Node3D.new()
	body.name = "Body"
	root.add_child(body)

	# ---------------- 몸통(함께 굽는 것)
	var trunk := Node3D.new()
	_torso(trunk, look, top, bottom, skin, tstyle, bstyle, onepiece)
	var pat := _item(String(look.get("pattern", "none")), "pattern")
	if not pat.is_empty():
		var pp: Dictionary = pat.get("params", {})
		_pattern(trunk, String(pp.get("model", "")), _col(pp.get("color", ""), "#ffffff"), onepiece == "dress")
	BlockKit.rb(trunk, Vector3(0.16, 0.08, 0.16), skin.darkened(0.06), Vector3(0, 1.04, 0), 0.03)
	var head := Node3D.new()
	head.position = Vector3(0, HEAD_Y, 0)
	trunk.add_child(head)
	BlockKit.rb(head, HEAD_SIZE, skin, Vector3.ZERO, 0.15)
	head.add_child(face_node(look))
	var hat := _item(String(look["hat"]), "hat")
	_hair(head, String(look["hair_style"]), hair, not hat.is_empty())
	if not hat.is_empty():
		var p: Dictionary = hat.get("params", {})
		head.add_child(hat_model(String(p.get("model", "")), _col(p.get("color", ""), "#e85d5d")))
	for slot in ["acc_head", "acc_face", "acc_body"]:
		var acc := _item(String(look[slot]), "accessory")
		if not acc.is_empty():
			var ap: Dictionary = acc.get("params", {})
			_accessory(trunk, head, String(ap.get("model", "")), _col(ap.get("color", ""), "#5c6bc0"))
	var baked := BlockKit.bake(trunk)
	baked.name = "Trunk"
	body.add_child(baked)

	# ---------------- 다리(엉덩이 축)
	var bare_leg := bstyle in ["shorts", "skirt"] or onepiece == "dress"
	var leg_col := skin if bare_leg else bottom
	var shoe := _item(String(look["shoes"]), "shoes")
	for side in [["LegL", -0.12], ["LegR", 0.12]]:
		var x: float = side[1]
		var leg := Node3D.new()
		BlockKit.rb(leg, Vector3(0.19, 0.42, 0.22), leg_col, Vector3(0, -0.21, 0), 0.06)
		if bstyle == "shorts":
			BlockKit.rb(leg, Vector3(0.22, 0.2, 0.25), bottom, Vector3(0, -0.06, 0), 0.05)
		_shoes(leg, shoe)
		body.add_child(_limb(String(side[0]), Vector3(x, HIP_Y, 0), leg))

	# ---------------- 팔(어깨 축)
	for side in [["ArmL", -1.0], ["ArmR", 1.0]]:
		var sx: float = side[1]
		var arm := Node3D.new()
		var tilt := Vector3(0, 0, 6.0 * sx)
		if tstyle == "tee" and onepiece != "jumpsuit":
			BlockKit.rb(arm, Vector3(0.16, 0.18, 0.19), top, Vector3(0.004 * sx, -0.09, 0), 0.06, tilt)
			BlockKit.rb(arm, Vector3(0.13, 0.26, 0.15), skin, Vector3(0.016 * sx, -0.26, 0), 0.05, tilt)
		else:
			var sleeve := top.darkened(0.06) if tstyle == "cardigan" else top
			BlockKit.rb(arm, Vector3(0.15, 0.4, 0.18), sleeve, Vector3(0.012 * sx, -0.18, 0), 0.06, tilt)
		BlockKit.rb(arm, Vector3(0.13, 0.13, 0.14), skin, Vector3(0.028 * sx, -0.43, 0.01), 0.06)
		body.add_child(_limb(String(side[0]), Vector3(0.343 * sx, SHOULDER_Y, 0), arm))

	root.add_child(MeshKit.blob_shadow(0.42))
	return root


static func _limb(limb_name: String, pivot: Vector3, parts: Node3D) -> Node3D:
	var p := Node3D.new()
	p.name = limb_name
	p.position = pivot
	p.add_child(BlockKit.bake(parts))
	return p


# ================================================================ 몸통·옷

static func _torso(t: Node3D, look: Dictionary, top: Color, bottom: Color, skin: Color, tstyle: String,
		bstyle: String, onepiece: String) -> void:
	BlockKit.rb(t, Vector3(0.54, 0.5, 0.3), top, Vector3(0, 0.76, 0), 0.09, Vector3.ZERO, 0.92)
	# 윗옷 모양
	match tstyle:
		"hoodie":
			BlockKit.rb(t, Vector3(0.46, 0.2, 0.14), top.darkened(0.08), Vector3(0, 1.0, -0.16), 0.06)   # 모자 부분
			BlockKit.rb(t, Vector3(0.3, 0.1, 0.03), top.darkened(0.12), Vector3(0, 0.62, 0.155), 0.02)   # 주머니
			for x in [-0.06, 0.06]:
				BlockKit.rb(t, Vector3(0.025, 0.14, 0.025), Color("#f5f5f5"), Vector3(x, 0.9, 0.155), 0.01)   # 끈
		"collar":
			for sx in [-1.0, 1.0]:
				BlockKit.rb(t, Vector3(0.14, 0.05, 0.16), Color("#ffffff"), Vector3(0.07 * sx, 1.0, 0.07), 0.02,
					Vector3(0, 0, -14.0 * sx))
			BlockKit.rb(t, Vector3(0.03, 0.4, 0.02), top.darkened(0.15), Vector3(0, 0.77, 0.152), 0.01)
		"cardigan":
			BlockKit.rb(t, Vector3(0.16, 0.46, 0.02), Color("#ffffff"), Vector3(0, 0.77, 0.15), 0.02)   # 안 셔츠
			for k in 3:
				BlockKit.rb(t, Vector3(0.04, 0.04, 0.02), top.darkened(0.25), Vector3(0.1, 0.9 - 0.12 * k, 0.155), 0.015)
	# 아래옷·원피스(움직이지 않는 부분만 몸통에 굽는다)
	match onepiece:
		"dress":
			BlockKit.rb(t, Vector3(0.72, 0.36, 0.46), top, Vector3(0, 0.44, 0), 0.07, Vector3.ZERO, 0.66)
			BlockKit.rb(t, Vector3(0.55, 0.05, 0.31), top.lightened(0.35), Vector3(0, 0.62, 0), 0.02)
			return
		"jumpsuit":
			BlockKit.rb(t, Vector3(0.52, 0.16, 0.29), top, Vector3(0, 0.52, 0), 0.05)
			BlockKit.rb(t, Vector3(0.56, 0.05, 0.31), top.darkened(0.3), Vector3(0, 0.6, 0), 0.02)   # 허리띠
			return
	match bstyle:
		"pants", "shorts":
			BlockKit.rb(t, Vector3(0.5, 0.14, 0.28), bottom, Vector3(0, 0.52, 0), 0.05)
		"skirt":
			BlockKit.rb(t, Vector3(0.66, 0.26, 0.42), bottom, Vector3(0, 0.46, 0), 0.06, Vector3.ZERO, 0.72)
		"overalls":
			BlockKit.rb(t, Vector3(0.5, 0.14, 0.28), bottom, Vector3(0, 0.52, 0), 0.05)
			BlockKit.rb(t, Vector3(0.32, 0.24, 0.03), bottom, Vector3(0, 0.7, 0.152), 0.03)
			for x in [-0.13, 0.13]:
				BlockKit.rb(t, Vector3(0.05, 0.22, 0.03), bottom, Vector3(x, 0.9, 0.145), 0.015)
				BlockKit.rb(t, Vector3(0.04, 0.04, 0.02), Color("#ffd54f"), Vector3(x, 0.8, 0.168), 0.012)


static func _shoes(leg: Node3D, it: Dictionary) -> void:
	var p: Dictionary = it.get("params", {})
	var model := String(p.get("model", "")) if not it.is_empty() else ""
	var col := _col(p.get("color", ""), DEFAULT_SHOES)
	var sole := Color("#ffffff") if model in ["sneaker", "star"] else col.darkened(0.35)
	BlockKit.rb(leg, Vector3(0.21, 0.12, 0.3), col, Vector3(0, -0.43, 0.03), 0.05)
	BlockKit.rb(leg, Vector3(0.215, 0.035, 0.305), sole, Vector3(0, -0.48, 0.03), 0.015)
	match model:
		"boot", "rain":
			BlockKit.rb(leg, Vector3(0.22, 0.18, 0.24), col.darkened(0.06), Vector3(0, -0.3, 0), 0.05)
			if model == "rain":
				BlockKit.rb(leg, Vector3(0.225, 0.03, 0.245), Color.WHITE.lerp(col, 0.5), Vector3(0, -0.22, 0), 0.012)
		"star":
			BlockKit.rb(leg, Vector3(0.08, 0.08, 0.03), Color("#ffd54f"), Vector3(0, -0.41, 0.18), 0.02)
		"sneaker":
			BlockKit.rb(leg, Vector3(0.1, 0.02, 0.12), Color.WHITE, Vector3(0, -0.365, 0.06), 0.008)


# ================================================================ 얼굴

static func _texture(part: String) -> Texture2D:
	if _tex.has(part):
		return _tex[part]
	var path := FACE_PARTS_DIR + part + ".png"
	var t: Texture2D = load(path) if ResourceLoader.exists(path) else null
	_tex[part] = t
	return t


## 얼굴 판(얼굴 부품을 셰이더로 겹친 사각형). 같은 조합은 재질을 함께 쓴다.
static func face_node(look: Dictionary) -> MeshInstance3D:
	var eyes := String(look["eyes"])
	var marks := AvatarLook.marks_of(String(look["face_marks"]))
	var brow_col := _col(look["hair"], "#4a3020").darkened(0.45)
	var key := "%s|%s|%s|%s|%s|%s|%s" % [eyes, look["brows"], look["mouth"], look["eye_color"],
		",".join(PackedStringArray(marks)), brow_col.to_html(), look["skin"]]
	if not _face_mats.has(key):
		var m := ShaderMaterial.new()
		m.shader = load(FACE_SHADER)
		m.set_shader_parameter("blush_tex", _texture("blush"))
		m.set_shader_parameter("freckles_tex", _texture("freckles"))
		m.set_shader_parameter("iris_tex", _texture("iris_" + eyes))
		m.set_shader_parameter("eyes_tex", _texture("eyes_" + eyes))
		m.set_shader_parameter("lashes_tex", _texture("lashes_" + eyes))
		m.set_shader_parameter("brows_tex", _texture("brows_" + String(look["brows"])))
		m.set_shader_parameter("mouth_tex", _texture("mouth_" + String(look["mouth"])))
		m.set_shader_parameter("eye_color", _col(look["eye_color"], "#3b2a20"))
		m.set_shader_parameter("brow_color", brow_col)
		m.set_shader_parameter("skin_color", _col(look["skin"], "#f2c8a0"))
		m.set_shader_parameter("use_blush", 1.0 if "blush" in marks else 0.0)
		m.set_shader_parameter("use_freckles", 1.0 if "freckles" in marks else 0.0)
		m.set_shader_parameter("use_lashes", 1.0 if "lashes" in marks else 0.0)
		_face_mats[key] = m
	if _face_mesh == null:
		_face_mesh = QuadMesh.new()
		_face_mesh.size = Vector2(FACE_SIZE, FACE_SIZE)
	var q := MeshInstance3D.new()
	q.name = "Face"
	q.mesh = _face_mesh
	q.material_override = _face_mats[key]
	q.position = Vector3(0, FACE_Y, FACE_Z)
	q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return q


## 머리카락 블록: col을 주지 않으면 머리색
static func _hp(parent: Node3D, c: Color, size: Vector3, pos: Vector3, r: float = 0.05, rot := Vector3.ZERO,
		taper := 1.0, col = null) -> void:
	BlockKit.rb(parent, size, c if col == null else col, pos, r, rot, taper)


## 모자 블록: col을 주지 않으면 모자 색
static func _tp(parent: Node3D, c: Color, size: Vector3, pos: Vector3, r: float = 0.05, col = null,
		rot := Vector3.ZERO, taper := 1.0) -> void:
	BlockKit.rb(parent, size, c if col == null else col, pos, r, rot, taper)


# ================================================================ 머리카락
# 머리 중심 기준. 머리 상자 위면은 y 0.29, 앞면 z 0.28, 옆면 x ±0.32.
# hat이 있으면 모자에 가려질 정수리 위 부분(만두·뽀글·삐죽)은 만들지 않는다.

static func _hair(head: Node3D, style: String, c: Color, hat: bool) -> void:
	# 공통: 정수리 덮개와 앞머리
	if not (style in ["puff", "curly"]) or hat:
		_hp(head, c, Vector3(0.68, 0.2, 0.6), Vector3(0, 0.22, -0.01), 0.09)
	match style:
		"short":
			_hp(head, c, Vector3(0.68, 0.36, 0.14), Vector3(0, 0.06, -0.24), 0.06)
			for x in [-0.32, 0.32]:
				_hp(head, c, Vector3(0.07, 0.26, 0.42), Vector3(x, 0.08, -0.04), 0.03)
			_hp(head, c, Vector3(0.6, 0.1, 0.1), Vector3(0.04, 0.15, 0.25), 0.04, Vector3(0, 0, -6))
		"side":
			_hp(head, c, Vector3(0.68, 0.36, 0.14), Vector3(0, 0.06, -0.24), 0.06)
			for x in [-0.32, 0.32]:
				_hp(head, c, Vector3(0.07, 0.28, 0.42), Vector3(x, 0.07, -0.04), 0.03)
			_hp(head, c, Vector3(0.46, 0.13, 0.11), Vector3(-0.1, 0.16, 0.25), 0.05, Vector3(0, 0, 10))
			_hp(head, c, Vector3(0.18, 0.2, 0.11), Vector3(0.24, 0.12, 0.25), 0.05, Vector3(0, 0, -18))
		"spiky":
			_hp(head, c, Vector3(0.68, 0.32, 0.14), Vector3(0, 0.08, -0.24), 0.06)
			for x in [-0.32, 0.32]:
				_hp(head, c, Vector3(0.07, 0.22, 0.42), Vector3(x, 0.1, -0.04), 0.03)
			_hp(head, c, Vector3(0.6, 0.09, 0.1), Vector3(0, 0.16, 0.25), 0.04)
			if not hat:
				var spikes := [[-0.2, 0.06, -10.0], [0.0, 0.08, 0.0], [0.2, 0.06, 10.0], [-0.1, -0.16, -6.0], [0.12, -0.16, 6.0]]
				for sp in spikes:
					_hp(head, c, Vector3(0.16, 0.2, 0.16), Vector3(sp[0], 0.38, sp[1]), 0.04, Vector3(0, 0, sp[2]), 0.35)
		"curly":
			# 곱슬머리: 둥근 덩어리를 고리와 위층으로 쌓는다
			for i in 10:
				var a := TAU * float(i) / 10.0
				_hp(head, c, Vector3(0.22, 0.22, 0.22), Vector3(cos(a) * 0.3, 0.2 + sin(a * 2.0) * 0.02, sin(a) * 0.26 - 0.04), 0.1)
			_hp(head, c, Vector3(0.6, 0.34, 0.16), Vector3(0, 0.02, -0.25), 0.08)
			for x in [-0.17, 0.0, 0.17]:
				_hp(head, c, Vector3(0.15, 0.14, 0.12), Vector3(x, 0.18, 0.25), 0.06)
			if not hat:
				for p in [Vector3(-0.13, 0.36, 0.08), Vector3(0.13, 0.36, 0.08), Vector3(-0.13, 0.36, -0.16), Vector3(0.13, 0.36, -0.16)]:
					_hp(head, c, Vector3(0.24, 0.2, 0.24), p, 0.1)
		"puff":
			# 뽀글 머리: 정수리 뒤쪽에 큰 둥근 덩어리
			_hp(head, c, Vector3(0.68, 0.3, 0.16), Vector3(0, 0.06, -0.23), 0.07)
			for x in [-0.325, 0.325]:
				_hp(head, c, Vector3(0.08, 0.24, 0.4), Vector3(x, 0.08, -0.04), 0.035)
			_hp(head, c, Vector3(0.62, 0.1, 0.1), Vector3(0, 0.17, 0.25), 0.045)
			if hat:
				pass
			else:
				_hp(head, c, Vector3(0.62, 0.36, 0.58), Vector3(0, 0.3, -0.06), 0.17)
				_hp(head, c, Vector3(0.5, 0.2, 0.5), Vector3(0, 0.46, -0.06), 0.1)
		"long":
			_hp(head, c, Vector3(0.7, 0.86, 0.16), Vector3(0, -0.15, -0.25), 0.07)
			for x in [-0.33, 0.33]:
				_hp(head, c, Vector3(0.09, 0.62, 0.36), Vector3(x, -0.08, -0.02), 0.04)
			_hp(head, c, Vector3(0.62, 0.11, 0.1), Vector3(0, 0.15, 0.25), 0.04)
		"bob":
			_hp(head, c, Vector3(0.7, 0.44, 0.16), Vector3(0, -0.02, -0.25), 0.07)
			for x in [-0.335, 0.335]:
				_hp(head, c, Vector3(0.1, 0.46, 0.4), Vector3(x, -0.02, -0.02), 0.05)
			_hp(head, c, Vector3(0.64, 0.13, 0.1), Vector3(0, 0.14, 0.25), 0.04)
		"ponytail":
			_hp(head, c, Vector3(0.68, 0.3, 0.14), Vector3(0, 0.06, -0.24), 0.06)
			for x in [-0.32, 0.32]:
				_hp(head, c, Vector3(0.07, 0.3, 0.4), Vector3(x, 0.06, -0.04), 0.03)
			_hp(head, c, Vector3(0.6, 0.1, 0.1), Vector3(0, 0.15, 0.25), 0.04)
			_hp(head, c, Vector3(0.12, 0.1, 0.1), Vector3(0, 0.12, -0.36), 0.04, Vector3.ZERO, 1.0, Color("#ffd54f"))
			_hp(head, c, Vector3(0.2, 0.46, 0.18), Vector3(0, -0.12, -0.44), 0.08, Vector3(-18, 0, 0), 0.75)
		"pigtails":
			_hp(head, c, Vector3(0.68, 0.3, 0.14), Vector3(0, 0.06, -0.24), 0.06)
			_hp(head, c, Vector3(0.6, 0.1, 0.1), Vector3(0, 0.15, 0.25), 0.04)
			for sx in [-1.0, 1.0]:
				_hp(head, c, Vector3(0.07, 0.24, 0.4), Vector3(0.32 * sx, 0.1, -0.04), 0.03)
				_hp(head, c, Vector3(0.1, 0.1, 0.1), Vector3(0.36 * sx, 0.06, -0.08), 0.04, Vector3.ZERO, 1.0, Color("#ff8a80"))
				_hp(head, c, Vector3(0.17, 0.42, 0.17), Vector3(0.43 * sx, -0.16, -0.08), 0.07, Vector3(0, 0, 14 * sx), 0.8)
		"buns":
			_hp(head, c, Vector3(0.68, 0.3, 0.14), Vector3(0, 0.06, -0.24), 0.06)
			for x in [-0.32, 0.32]:
				_hp(head, c, Vector3(0.07, 0.3, 0.4), Vector3(x, 0.06, -0.04), 0.03)
			_hp(head, c, Vector3(0.6, 0.1, 0.1), Vector3(0, 0.15, 0.25), 0.04)
			if not hat:
				for x in [-0.22, 0.22]:
					_hp(head, c, Vector3(0.22, 0.2, 0.22), Vector3(x, 0.38, -0.06), 0.1)
		"braids":
			_hp(head, c, Vector3(0.68, 0.3, 0.14), Vector3(0, 0.06, -0.24), 0.06)
			_hp(head, c, Vector3(0.6, 0.1, 0.1), Vector3(0, 0.15, 0.25), 0.04)
			for sx in [-1.0, 1.0]:
				for k in 4:
					_hp(head, c, Vector3(0.12, 0.13, 0.12), Vector3(0.34 * sx, -0.06 - 0.12 * k, 0.02), 0.05,
						Vector3.ZERO, 1.0, c.darkened(0.05 * (k % 2)))
				_hp(head, c, Vector3(0.08, 0.06, 0.08), Vector3(0.34 * sx, -0.55, 0.02), 0.03, Vector3.ZERO, 1.0, Color("#81d4fa"))
		"halfup":
			_hp(head, c, Vector3(0.7, 0.74, 0.16), Vector3(0, -0.1, -0.25), 0.07)
			for x in [-0.33, 0.33]:
				_hp(head, c, Vector3(0.09, 0.5, 0.36), Vector3(x, -0.04, -0.02), 0.04)
			_hp(head, c, Vector3(0.62, 0.11, 0.1), Vector3(0, 0.15, 0.25), 0.04)
			_hp(head, c, Vector3(0.18, 0.16, 0.14), Vector3(0, 0.2, -0.36), 0.07)
			_hp(head, c, Vector3(0.2, 0.05, 0.05), Vector3(0, 0.2, -0.29), 0.02, Vector3.ZERO, 1.0, Color("#f48fb1"))


# ================================================================ 모자(머리 중심 기준, 아이템 id·모양은 그대로)

static func hat_model(model: String, color: Color) -> Node3D:
	var n := Node3D.new()
	n.name = "Hat"
	match model:
		"cap":
			_tp(n, color, Vector3(0.7, 0.2, 0.62), Vector3(0, 0.33, -0.01), 0.09)
			_tp(n, color, Vector3(0.52, 0.04, 0.26), Vector3(0, 0.24, 0.38), 0.02, color.darkened(0.15))
		"beanie":
			_tp(n, color, Vector3(0.72, 0.28, 0.64), Vector3(0, 0.36, -0.01), 0.13)
			_tp(n, color, Vector3(0.74, 0.08, 0.66), Vector3(0, 0.24, -0.01), 0.04, color.darkened(0.15))
			_tp(n, color, Vector3(0.14, 0.14, 0.14), Vector3(0, 0.54, 0), 0.06, Color.WHITE)
		"flower":
			for i in 8:
				var a := TAU * float(i) / 8.0
				_tp(n, color, Vector3(0.12, 0.06, 0.12), Vector3(cos(a) * 0.33, 0.3, sin(a) * 0.3), 0.025, Color("#81c784"))
			for i in 5:
				var a2 := TAU * float(i) / 5.0 + 0.3
				_tp(n, color, Vector3(0.1, 0.08, 0.1), Vector3(cos(a2) * 0.33, 0.33, sin(a2) * 0.3), 0.035)
		"helmet":
			_tp(n, color, Vector3(0.74, 0.32, 0.66), Vector3(0, 0.33, -0.01), 0.15)
			_tp(n, color, Vector3(0.76, 0.05, 0.68), Vector3(0, 0.2, -0.01), 0.02, color.darkened(0.2))
			var lamp := MeshInstance3D.new()
			lamp.mesh = BlockKit.rbox_mesh(Vector3(0.12, 0.09, 0.04), 0.02)
			lamp.material_override = MeshKit.mat(Color("#fff9c4"), 1.5)
			lamp.position = Vector3(0, 0.36, 0.33)
			n.add_child(lamp)
		"wizard":
			_tp(n, color, Vector3(0.86, 0.04, 0.8), Vector3(0, 0.27, -0.01), 0.02)
			_tp(n, color, Vector3(0.52, 0.3, 0.48), Vector3(0, 0.43, -0.01), 0.08, color, Vector3.ZERO, 0.62)
			_tp(n, color, Vector3(0.3, 0.28, 0.28), Vector3(0, 0.68, -0.04), 0.06, color, Vector3(-10, 0, 0), 0.4)
			_tp(n, color, Vector3(0.08, 0.08, 0.03), Vector3(0.12, 0.44, 0.22), 0.02, Color("#ffd54f"))
		"crown":
			var band := MeshInstance3D.new()
			band.mesh = BlockKit.rbox_mesh(Vector3(0.6, 0.14, 0.54), 0.04)
			band.material_override = MeshKit.mat(color, 0.3)
			band.position = Vector3(0, 0.35, -0.01)
			n.add_child(band)
			for p in [Vector3(-0.24, 0, 0.22), Vector3(0, 0, 0.24), Vector3(0.24, 0, 0.22), Vector3(-0.24, 0, -0.24), Vector3(0.24, 0, -0.24)]:
				_tp(n, color, Vector3(0.1, 0.14, 0.1), Vector3(p.x, 0.48, p.z), 0.02, color, Vector3.ZERO, 0.3)
			_tp(n, color, Vector3(0.07, 0.07, 0.03), Vector3(0, 0.36, 0.28), 0.02, Color("#e53935"))
		"grad":
			_tp(n, color, Vector3(0.6, 0.14, 0.56), Vector3(0, 0.32, -0.01), 0.05)
			_tp(n, color, Vector3(0.86, 0.04, 0.86), Vector3(0, 0.41, -0.01), 0.015)
			_tp(n, color, Vector3(0.03, 0.22, 0.03), Vector3(0.36, 0.3, 0.36), 0.01, Color("#ffd54f"))
		_:
			_tp(n, color, Vector3(0.7, 0.2, 0.62), Vector3(0, 0.33, -0.01), 0.09)
	return n


# ================================================================ 장식(아이템 id·모양은 그대로)

static func _accessory(trunk: Node3D, head: Node3D, model: String, color: Color) -> void:
	match model:
		"glasses":
			var k := FACE_SIZE / 512.0
			var ey := FACE_Y + 6.0 * k
			var ex := 80.0 * k
			var z := FACE_Z + 0.02
			for x in [-ex, ex]:
				BlockKit.rb(head, Vector3(0.17, 0.03, 0.03), color, Vector3(x, ey + 0.075, z), 0.012)
				BlockKit.rb(head, Vector3(0.17, 0.03, 0.03), color, Vector3(x, ey - 0.075, z), 0.012)
				for dx in [-0.07, 0.07]:
					BlockKit.rb(head, Vector3(0.03, 0.18, 0.03), color, Vector3(x + dx, ey, z), 0.012)
			BlockKit.rb(head, Vector3(0.05, 0.025, 0.025), color, Vector3(0, ey + 0.02, z), 0.01)
			for x in [-0.33, 0.33]:
				BlockKit.rb(head, Vector3(0.025, 0.025, 0.3), color, Vector3(x, ey + 0.04, 0.14), 0.01)
		"ribbon":
			BlockKit.rb(head, Vector3(0.14, 0.11, 0.06), color, Vector3(0.12, 0.33, 0.12), 0.04, Vector3(0, 0, 18))
			BlockKit.rb(head, Vector3(0.14, 0.11, 0.06), color, Vector3(0.28, 0.33, 0.12), 0.04, Vector3(0, 0, -18))
			BlockKit.rb(head, Vector3(0.06, 0.06, 0.07), color.darkened(0.2), Vector3(0.2, 0.33, 0.13), 0.025)
		"headphones":
			BlockKit.rb(head, Vector3(0.74, 0.06, 0.1), color, Vector3(0, 0.36, 0), 0.03)
			for sx in [-1.0, 1.0]:
				BlockKit.rb(head, Vector3(0.06, 0.26, 0.1), color, Vector3(0.37 * sx, 0.2, 0), 0.025)
				BlockKit.rb(head, Vector3(0.1, 0.18, 0.18), color.darkened(0.15), Vector3(0.37 * sx, 0.0, 0), 0.05)
		"scarf":
			BlockKit.rb(trunk, Vector3(0.44, 0.1, 0.36), color, Vector3(0, 1.03, 0), 0.05)
			BlockKit.rb(trunk, Vector3(0.1, 0.26, 0.05), color.darkened(0.1), Vector3(0.1, 0.88, 0.17), 0.025, Vector3(-8, 0, 8))
		"backpack":
			BlockKit.rb(trunk, Vector3(0.42, 0.46, 0.18), color, Vector3(0, 0.8, -0.25), 0.07)
			BlockKit.rb(trunk, Vector3(0.43, 0.14, 0.2), color.darkened(0.2), Vector3(0, 0.98, -0.25), 0.05)
			BlockKit.rb(trunk, Vector3(0.24, 0.12, 0.05), color.lightened(0.15), Vector3(0, 0.7, -0.36), 0.03)
			for x in [-0.15, 0.15]:
				BlockKit.rb(trunk, Vector3(0.05, 0.4, 0.03), color.darkened(0.25), Vector3(x, 0.82, 0.155), 0.012)
		"badge":
			BlockKit.rb(trunk, Vector3(0.1, 0.1, 0.025), color, Vector3(-0.14, 0.86, 0.155), 0.03)
			BlockKit.rb(trunk, Vector3(0.05, 0.05, 0.02), color.lightened(0.35), Vector3(-0.14, 0.86, 0.168), 0.015)
		# ---- V2 상점 새 장식
		"hairpin":
			_star(head, color, Vector3(-0.22, 0.2, 0.27), 0.11)
		"headband":
			BlockKit.rb(head, Vector3(0.7, 0.07, 0.62), color, Vector3(0, 0.24, -0.01), 0.03)
			BlockKit.rb(head, Vector3(0.12, 0.09, 0.06), color.lightened(0.2), Vector3(0.18, 0.3, 0.27), 0.03, Vector3(0, 0, -15))
		"headscarf":
			# 머리를 감싸는 천(머리 위·뒤를 덮고 앞이마는 드러냄)
			BlockKit.rb(head, Vector3(0.74, 0.24, 0.66), color, Vector3(0, 0.25, -0.03), 0.1)
			BlockKit.rb(head, Vector3(0.74, 0.5, 0.2), color, Vector3(0, 0.02, -0.25), 0.08)
			BlockKit.rb(head, Vector3(0.18, 0.2, 0.08), color.darkened(0.15), Vector3(0, -0.06, -0.38), 0.04, Vector3(-10, 0, 0))
		"star_glasses":
			var k := FACE_SIZE / 512.0
			var ey := FACE_Y + 6.0 * k
			var ex := 80.0 * k
			for x in [-ex, ex]:
				_star(head, color, Vector3(x, ey, FACE_Z + 0.02), 0.18)
			BlockKit.rb(head, Vector3(0.05, 0.025, 0.025), color.darkened(0.2), Vector3(0, ey + 0.02, FACE_Z + 0.03), 0.01)
			for x in [-0.33, 0.33]:
				BlockKit.rb(head, Vector3(0.025, 0.025, 0.3), color.darkened(0.2), Vector3(x, ey + 0.04, 0.14), 0.01)
		"bowtie":
			BlockKit.rb(trunk, Vector3(0.11, 0.09, 0.04), color, Vector3(-0.06, 0.97, 0.15), 0.025, Vector3(0, 0, 12))
			BlockKit.rb(trunk, Vector3(0.11, 0.09, 0.04), color, Vector3(0.06, 0.97, 0.15), 0.025, Vector3(0, 0, -12))
			BlockKit.rb(trunk, Vector3(0.05, 0.05, 0.05), color.darkened(0.2), Vector3(0, 0.97, 0.16), 0.015)


## 네모 두 개를 45도 엇갈려 겹친 작은 별(머리핀·별 안경·별무늬). size는 가로 길이.
static func _star(parent: Node3D, color: Color, pos: Vector3, size: float) -> void:
	var t := maxf(0.02, size * 0.25)
	BlockKit.rb(parent, Vector3(size * 0.7, size * 0.7, t), color, pos, size * 0.12, Vector3(0, 0, 0))
	BlockKit.rb(parent, Vector3(size * 0.7, size * 0.7, t), color.lightened(0.15), pos + Vector3(0, 0, 0.004), size * 0.12, Vector3(0, 0, 45))


## 옷 무늬(V2 상점). 몸통 앞뒤에 얇은 블록을 얹어 함께 굽는다(그리기가 늘지 않음).
static func _pattern(t: Node3D, model: String, color: Color, dress: bool) -> void:
	match model:
		"stripes":
			for y in [0.62, 0.74, 0.86]:
				var w := lerpf(0.55, 0.51, (y - 0.51) / 0.5)
				BlockKit.rb(t, Vector3(w, 0.045, lerpf(0.31, 0.285, (y - 0.51) / 0.5)), color, Vector3(0, y, 0), 0.02)
			if dress:
				BlockKit.rb(t, Vector3(0.66, 0.05, 0.42), color, Vector3(0, 0.4, 0), 0.02, Vector3.ZERO, 0.85)
		"dots":
			for p in [Vector2(-0.14, 0.64), Vector2(0.0, 0.7), Vector2(0.14, 0.64), Vector2(-0.08, 0.84), Vector2(0.1, 0.86)]:
				for z in [0.153, -0.153]:
					BlockKit.rb(t, Vector3(0.06, 0.06, 0.012), color, Vector3(p.x, p.y, z), 0.02)
		"stars":
			for p in [Vector3(-0.13, 0.66, 0.155), Vector3(0.12, 0.8, 0.152), Vector3(0.0, 0.6, -0.155)]:
				_star(t, color, p, 0.1)


# ================================================================ 마을 사람 모습

## 마을 사람(NPC) 모습: 이름에서 만든 수로 머리 모양·옷·피부를 고르게 섞는다(같은 사람은 늘 같은 모습).
static func npc_avatar(seed_i: int, outfit_hex: String) -> Dictionary:
	var n := absi(seed_i)
	var styles := AvatarLook.HAIR_STYLES
	var hs := String(styles[n % styles.size()])
	var one := "dress" if (n / 13) % 5 == 0 else "none"
	var bottoms := ["pants", "shorts", "skirt", "overalls"]
	return {
		"skin": AvatarLook.SKINS[(n / 7) % AvatarLook.SKINS.size()],
		"hair": AvatarLook.HAIRS[(n / 11) % 7],
		"outfit": outfit_hex,
		"hair_style": hs,
		"eyes": AvatarLook.EYES[(n / 3) % 4],
		"brows": AvatarLook.BROWS[(n / 5) % AvatarLook.BROWS.size()],
		"mouth": AvatarLook.MOUTHS[(n / 17) % 3],
		"face_marks": "blush,lashes" if (n / 19) % 2 == 0 else "blush",
		"top_style": AvatarLook.TOP_STYLES[(n / 23) % AvatarLook.TOP_STYLES.size()],
		"bottom_style": bottoms[(n / 29) % bottoms.size()],
		"bottom": AvatarLook.BOTTOMS[(n / 31) % 6],
		"onepiece": one,
		"hat": "none",
	}


# ================================================================ 펫(V2, 블록 모양). 종류·단계·크기 규칙은 2.1.0과 같다.

static func _glow(parent: Node3D, size: Vector3, color: Color, pos: Vector3, energy: float = 1.5) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = BlockKit.rbox_mesh(size, minf(size.x, size.y) * 0.3)
	mi.material_override = MeshKit.mat(color, energy)
	mi.position = pos
	parent.add_child(mi)


static func _pet_eyes(g: Node3D, dx: float, y: float, z: float, s: float) -> void:
	for x in [-dx, dx]:
		BlockKit.rb(g, Vector3(s, s * 1.2, 0.03), Color("#1d1d29"), Vector3(x, y, z), s * 0.35)
		BlockKit.rb(g, Vector3(s * 0.38, s * 0.38, 0.02), Color.WHITE, Vector3(x + s * 0.18, y + s * 0.25, z + 0.018), s * 0.12)


## 펫 모델(원점은 바닥). 2.1.0과 같이 이름 "Pet", 단계 메타, 바닥 그림자를 가진다. 그림자 빼고 한 번에 굽는다.
static func pet_model(pet_id: String, stage: int = 0) -> Node3D:
	var it := Content.item(pet_id)
	if it.is_empty():
		return null
	var model := String(it["params"].get("model", ""))
	var color := _col(it["params"].get("color", ""), "#ffca28")
	var g := Node3D.new()
	match model:
		"bird":
			BlockKit.rb(g, Vector3(0.4, 0.36, 0.4), color, Vector3(0, 0.25, 0), 0.14)
			BlockKit.rb(g, Vector3(0.1, 0.07, 0.12), Color("#ff9800"), Vector3(0, 0.27, 0.24), 0.03, Vector3.ZERO, 0.6)
			for x in [-0.21, 0.21]:
				BlockKit.rb(g, Vector3(0.08, 0.2, 0.26), color.darkened(0.15), Vector3(x, 0.26, -0.02), 0.04)
			BlockKit.rb(g, Vector3(0.16, 0.06, 0.18), color.darkened(0.2), Vector3(0, 0.36, -0.24), 0.03, Vector3(25, 0, 0), 0.6)
			BlockKit.rb(g, Vector3(0.12, 0.06, 0.12), Color("#ff9800"), Vector3(0, 0.04, 0.02), 0.03)
			_pet_eyes(g, 0.08, 0.31, 0.205, 0.06)
		"puppy", "kitty":
			BlockKit.rb(g, Vector3(0.36, 0.3, 0.52), color, Vector3(0, 0.3, 0), 0.12)
			BlockKit.rb(g, Vector3(0.36, 0.32, 0.32), color, Vector3(0, 0.52, 0.24), 0.11)
			for x in [-1.0, 1.0]:
				if model == "kitty":
					BlockKit.rb(g, Vector3(0.11, 0.14, 0.07), color.darkened(0.2), Vector3(0.11 * x, 0.72, 0.24), 0.02, Vector3.ZERO, 0.25)
				else:
					BlockKit.rb(g, Vector3(0.08, 0.2, 0.13), color.darkened(0.3), Vector3(0.2 * x, 0.5, 0.22), 0.04)
			for x in [-0.11, 0.11]:
				for z in [-0.17, 0.17]:
					BlockKit.rb(g, Vector3(0.1, 0.18, 0.1), color.darkened(0.1), Vector3(x, 0.09, z), 0.035)
			if model == "kitty":
				BlockKit.rb(g, Vector3(0.06, 0.34, 0.06), color.darkened(0.15), Vector3(0, 0.46, -0.34), 0.025, Vector3(-25, 0, 0))
				BlockKit.rb(g, Vector3(0.04, 0.03, 0.02), Color("#f48fb1"), Vector3(0, 0.49, 0.405), 0.01)
			else:
				BlockKit.rb(g, Vector3(0.08, 0.2, 0.08), color.darkened(0.1), Vector3(0, 0.42, -0.3), 0.03, Vector3(-35, 0, 0))
				BlockKit.rb(g, Vector3(0.17, 0.11, 0.1), color.lightened(0.25), Vector3(0, 0.46, 0.43), 0.04)
				BlockKit.rb(g, Vector3(0.06, 0.04, 0.03), Color("#2b2b3a"), Vector3(0, 0.5, 0.48), 0.015)
			_pet_eyes(g, 0.075, 0.56, 0.4, 0.06)
		"robot":
			BlockKit.rb(g, Vector3(0.36, 0.32, 0.3), color, Vector3(0, 0.3, 0), 0.07)
			BlockKit.rb(g, Vector3(0.28, 0.22, 0.24), color.lightened(0.2), Vector3(0, 0.58, 0), 0.06)
			BlockKit.rb(g, Vector3(0.22, 0.1, 0.02), Color("#263238"), Vector3(0, 0.6, 0.121), 0.02)
			BlockKit.rb(g, Vector3(0.03, 0.1, 0.03), Color("#90a4ae"), Vector3(0, 0.74, 0), 0.01)
			_glow(g, Vector3(0.09, 0.09, 0.09), Color("#ff5252"), Vector3(0, 0.81, 0))
			for x in [-0.06, 0.06]:
				_glow(g, Vector3(0.05, 0.05, 0.02), Color("#e3f2fd"), Vector3(x, 0.6, 0.133))
		_:
			BlockKit.rb(g, Vector3(0.4, 0.4, 0.4), color, Vector3(0, 0.22, 0), 0.15)
	_pet_stage_mark(g, model, stage)
	var k := PetRules.scale_for(stage)
	g.scale = Vector3(k, k, k)
	var holder := Node3D.new()
	holder.add_child(g)
	var n := BlockKit.bake(holder)
	n.name = "Pet"
	n.set_meta("stage", stage)
	n.add_child(MeshKit.blob_shadow(0.3 * k))
	return n


## 단계 표시: 어린이(1) 리본, 어른(2) 금메달과 리본(2.1.0과 같은 규칙).
static func _pet_stage_mark(g: Node3D, model: String, stage: int) -> void:
	if stage <= 0:
		return
	var at := Vector3(0, 0.36, 0.33)
	match model:
		"bird":
			at = Vector3(0, 0.17, 0.21)
		"robot":
			at = Vector3(0, 0.36, 0.16)
	var ribbon := Color("#e53935") if stage == 1 else Color("#1e88e5")
	for x in [-0.045, 0.045]:
		BlockKit.rb(g, Vector3(0.07, 0.055, 0.03), ribbon, at + Vector3(x, 0.02, 0), 0.02, Vector3(0, 0, -15.0 if x < 0 else 15.0))
	if stage >= 2:
		BlockKit.rb(g, Vector3(0.08, 0.08, 0.02), Color("#ffc107"), at + Vector3(0, -0.06, 0.01), 0.03)


## 안내 로봇(미미) 블록 모양(V2). 크기·이름표 높이는 2.1.0과 비슷하게(머리 위 약 1.65).
static func robot_npc(color: Color) -> Node3D:
	var n := Node3D.new()
	BlockKit.rb(n, Vector3(0.62, 0.18, 0.62), color.darkened(0.2), Vector3(0, 0.09, 0), 0.07)
	BlockKit.rb(n, Vector3(0.56, 0.68, 0.5), color, Vector3(0, 0.54, 0), 0.12, Vector3.ZERO, 0.85)
	BlockKit.rb(n, Vector3(0.6, 0.5, 0.54), color.lightened(0.15), Vector3(0, 1.15, 0), 0.16)
	BlockKit.rb(n, Vector3(0.42, 0.16, 0.04), Color("#263238"), Vector3(0, 1.17, 0.27), 0.04)
	for x in [-0.09, 0.09]:
		_glow(n, Vector3(0.07, 0.07, 0.03), Color("#80deea"), Vector3(x, 1.17, 0.295), 2.0)
	BlockKit.rb(n, Vector3(0.04, 0.2, 0.04), Color("#90a4ae"), Vector3(0, 1.5, 0), 0.015)
	_glow(n, Vector3(0.12, 0.12, 0.12), Color("#ffd54f"), Vector3(0, 1.63, 0), 2.0)
	var out := BlockKit.bake(n)
	out.add_child(MeshKit.blob_shadow(0.42))
	return out
