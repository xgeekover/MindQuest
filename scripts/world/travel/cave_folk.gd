class_name CaveFolk
extends RefCounted
## U2 땅속 마을 친구들(PLAN_U §4): 두더지·고슴도치·토끼·개미·오소리·박쥐·도롱뇽·지렁이. 모두 두 발로 서서 앞(+z)을 본다.
## 둥근 모양 그대로 굽는다(MeshKit.bake). 새로 만든 모양이며 다른 작품의 동물 캐릭터를 본뜨지 않는다(07_ORIGINALITY_GUIDE).
## col은 그 친구 색(옷·목도리, 두더지·박쥐·도롱뇽·지렁이는 몸 색).

const KINDS := ["mole", "hedgehog", "rabbit", "ant", "badger", "bat", "newt", "worm"]
const EYE := Color("#231c26")
const CREAM := Color("#fbeedd")
## 꼬마 친구 크기
const SMALL := {"cv_twin1": 0.74, "cv_twin2": 0.74, "cv_dudi": 0.9}
const HEIGHT := {"mole": 1.75, "hedgehog": 1.85, "rabbit": 2.35, "ant": 2.0, "badger": 1.95, "bat": 2.0, "newt": 1.75, "worm": 1.75}


static func is_kind(kind: String) -> bool:
	return kind in KINDS


static func scale_of(pid: String) -> float:
	return float(SMALL.get(pid, 1.0))


static func tag_height(kind: String, pid := "") -> float:
	return float(HEIGHT.get(kind, 1.8)) * scale_of(pid) + 0.45


## 대화 창 얼굴 그림에 담을 상자(머리)
static func face_box(kind: String) -> AABB:
	match kind:
		"rabbit":
			return AABB(Vector3(-0.6, 0.85, -0.5), Vector3(1.2, 1.5, 1.2))
		"worm":
			return AABB(Vector3(-0.55, 0.75, -0.4), Vector3(1.1, 1.1, 1.1))
	return AABB(Vector3(-0.6, 0.75, -0.5), Vector3(1.2, 1.25, 1.2))


static func _ball(n: Node3D, r: float, c: Color, p: Vector3, s := Vector3.ONE, seg := 24) -> MeshInstance3D:
	var m := MeshKit.sphere(r, c, p, 0.0, seg)
	m.scale = s
	n.add_child(m)
	return m


## 눈 둘(까만 눈 + 흰 반짝점)과 볼
static func _eyes(n: Node3D, y: float, z: float, dx: float, r: float, cheek := true) -> void:
	for sx in [-1.0, 1.0]:
		_ball(n, r, EYE, Vector3(sx * dx, y, z), Vector3(0.9, 1.15, 0.6), 10)
		_ball(n, r * 0.36, Color.WHITE, Vector3(sx * dx + r * 0.3, y + r * 0.42, z + r * 0.52), Vector3.ONE, 6)
		if cheek:
			_ball(n, r * 0.95, Color("#ff9e9e"), Vector3(sx * (dx + r * 1.5), y - r * 1.7, z - r * 0.45), Vector3(1.0, 0.62, 0.4), 8)


static func _smile(n: Node3D, y: float, z: float, w := 0.13) -> void:
	for k in 5:
		var u := lerpf(-1.0, 1.0, float(k) / 4.0)
		_ball(n, 0.02, EYE, Vector3(u * w, y + u * u * 0.045, z - absf(u) * 0.015), Vector3.ONE, 5)


static func _feet(n: Node3D, c: Color, dx := 0.2, r := 0.17) -> void:
	for sx in [-dx, dx]:
		_ball(n, r, c, Vector3(sx, 0.1, 0.1), Vector3(1.0, 0.6, 1.4), 10)


static func _scarf(n: Node3D, y: float, r: float, c: Color) -> void:
	var t := MeshKit.torus(r - 0.09, r + 0.07, c, Vector3(0, y, 0.02))
	n.add_child(t)
	var tail := MeshKit.box(Vector3(0.15, 0.32, 0.06), c.darkened(0.1), Vector3(0.17, y - 0.17, r - 0.02))
	tail.rotation.z = 0.18
	n.add_child(tail)


static func build(kind: String, col: Color, pid := "") -> Node3D:
	var n := Node3D.new()
	match kind:
		"mole":
			_mole(n, col, pid)
		"hedgehog":
			_hedgehog(n, col)
		"rabbit":
			_rabbit(n, col, pid)
		"ant":
			_ant(n, col)
		"badger":
			_badger(n, col)
		"bat":
			_bat(n, col)
		"newt":
			_newt(n, col)
		_:
			_worm(n, col)
	var out := CaveKit.bake(n)
	out.name = "Folk_" + kind
	var s := scale_of(pid)
	if s != 1.0:
		out.scale = Vector3.ONE * s
		var holder := Node3D.new()   # 흔들림(위아래)은 바깥 노드가 맡는다
		holder.name = "Folk_" + kind
		out.name = "Body"
		holder.add_child(out)
		return holder
	return out


## 두더지: 통통한 몸, 뾰족한 분홍 코, 넓적한 앞발, 등불 달린 노란 안전모
static func _mole(n: Node3D, col: Color, pid: String) -> void:
	_ball(n, 0.52, col, Vector3(0, 0.6, 0), Vector3(1.0, 1.12, 0.92))
	_ball(n, 0.4, col.lightened(0.3), Vector3(0, 0.55, 0.2), Vector3(0.88, 1.08, 0.88))
	_feet(n, Color("#f2b8a8"))
	_ball(n, 0.46, col, Vector3(0, 1.2, 0.02), Vector3(1.02, 0.94, 0.98))
	var snout := MeshKit.cylinder(0.22, 0.34, col.lightened(0.28), Vector3(0, 1.1, 0.5), 0.1, 12)
	snout.rotation.x = PI / 2.0
	n.add_child(snout)
	_ball(n, 0.11, Color("#ff8fa3"), Vector3(0, 1.12, 0.7), Vector3(1.15, 0.9, 0.9), 10)
	_eyes(n, 1.27, 0.4, 0.19, 0.068)
	_smile(n, 0.965, 0.44, 0.09)
	for sx in [-1.0, 1.0]:   # 넓적한 앞발과 발톱
		var arm := _ball(n, 0.2, Color("#f2b8a8"), Vector3(sx * 0.56, 0.66, 0.28), Vector3(1.0, 1.15, 0.5), 12)
		arm.rotation.z = sx * -0.35
		for k in 4:
			var u := -0.12 + 0.08 * float(k)
			_ball(n, 0.036, Color("#fff6ec"), Vector3(sx * 0.6 + u, 0.88 - absf(u) * 0.25, 0.33), Vector3(0.8, 1.7, 0.8), 6)
	if pid == "cv_twin1":
		_scarf(n, 0.92, 0.42, Color("#4fc3f7"))
	else:
		_ball(n, 0.44, Color("#ffca28"), Vector3(0, 1.42, -0.02), Vector3(1.0, 0.62, 1.0))
		n.add_child(MeshKit.cylinder(0.5, 0.05, Color("#ffb300"), Vector3(0, 1.42, 0.03), -1.0, 20))
		var cup := MeshKit.cylinder(0.12, 0.1, Color("#8d6e63"), Vector3(0, 1.52, 0.4), -1.0, 12)
		cup.rotation.x = PI / 2.0
		n.add_child(cup)
		n.add_child(MeshKit.sphere(0.095, Color("#fff6c2"), Vector3(0, 1.52, 0.45), 1.4, 10))
		_scarf(n, 0.92, 0.42, Color("#ef5350"))


## 고슴도치 기관사: 등과 머리 뒤 가시, 기관사 모자와 놋 단추
static func _hedgehog(n: Node3D, col: Color) -> void:
	var skin := Color("#f0d2ae")
	var quill := Color("#7a5a48")
	_ball(n, 0.52, quill, Vector3(0, 0.68, -0.08), Vector3(1.05, 1.1, 0.95))
	_ball(n, 0.44, col, Vector3(0, 0.6, 0.12), Vector3(1.0, 1.08, 0.86))
	_feet(n, Color("#b98563"))
	_ball(n, 0.43, skin, Vector3(0, 1.24, 0.1), Vector3(1.0, 0.95, 0.95))
	var rng := RandomNumberGenerator.new()
	rng.seed = 41
	for i in 46:   # 가시(뒤쪽 반구)
		var y := 1.0 - 2.0 * (float(i) + 0.5) / 46.0
		var a := float(i) * 2.399
		var d := Vector3(cos(a) * sqrt(1.0 - y * y), y, sin(a) * sqrt(1.0 - y * y))
		if d.z > 0.12:
			continue
		for part in 2:
			var c := Vector3(0, 0.72, -0.08) if part == 0 else Vector3(0, 1.26, 0.02)
			var rr := 0.5 if part == 0 else 0.4
			var spike := MeshKit.cylinder(0.075, 0.26, quill.lerp(Color("#c9a27e"), rng.randf() * 0.6), Vector3.ZERO, 0.01, 6)
			var side := d.cross(Vector3.FORWARD)
			side = Vector3.RIGHT if side.length() < 0.05 else side.normalized()
			spike.transform = Transform3D(Basis(side, d, side.cross(d)), c + d * (rr + 0.08))
			n.add_child(spike)
	_ball(n, 0.17, skin.lightened(0.15), Vector3(0, 1.16, 0.5), Vector3(1.0, 0.8, 0.9), 12)
	_ball(n, 0.07, EYE, Vector3(0, 1.21, 0.66), Vector3.ONE, 8)
	_eyes(n, 1.31, 0.45, 0.18, 0.07)
	_smile(n, 1.08, 0.62, 0.07)
	for sx in [-1.0, 1.0]:
		_ball(n, 0.11, skin.darkened(0.1), Vector3(sx * 0.36, 1.5, 0.08), Vector3(1, 1, 0.5), 10)
		_ball(n, 0.13, col, Vector3(sx * 0.48, 0.72, 0.18), Vector3(0.8, 1.5, 0.8), 10)
		_ball(n, 0.1, skin, Vector3(sx * 0.52, 0.52, 0.26), Vector3.ONE, 8)
		for k in 2:
			_ball(n, 0.04, Color("#ffd54f"), Vector3(sx * 0.1, 0.78 - 0.2 * float(k), 0.49), Vector3(1, 1, 0.5), 6)
	n.add_child(MeshKit.cylinder(0.33, 0.24, col.darkened(0.2), Vector3(0, 1.68, 0.06), 0.36, 18))
	n.add_child(MeshKit.cylinder(0.335, 0.07, Color("#ffd54f"), Vector3(0, 1.6, 0.06), -1.0, 18))
	var brim := _ball(n, 0.27, col.darkened(0.45), Vector3(0, 1.57, 0.34), Vector3(1.0, 0.16, 0.8), 14)
	brim.rotation.x = 0.2


## 토끼: 긴 귀와 앞니. 박사는 흰 겉옷과 동그란 안경, 꼬마는 목도리.
static func _rabbit(n: Node3D, col: Color, pid: String) -> void:
	var fur := CREAM if pid != "cv_twin2" else Color("#e9c9a4")
	var kid := pid == "cv_twin2"
	_ball(n, 0.46, fur if kid else Color("#fdfdff"), Vector3(0, 0.62, 0), Vector3(0.98, 1.2, 0.86))
	if not kid:
		_ball(n, 0.36, col, Vector3(0, 0.68, 0.12), Vector3(0.8, 1.1, 0.98))
		for k in 3:
			_ball(n, 0.035, Color("#8d6e63"), Vector3(0, 0.86 - 0.16 * float(k), 0.44), Vector3(1, 1, 0.6), 6)
	_feet(n, fur.darkened(0.04), 0.19, 0.18)
	_ball(n, 0.43, fur, Vector3(0, 1.26, 0.04), Vector3(1.0, 0.96, 0.94))
	_ball(n, 0.17, Color.WHITE, Vector3(0, 0.45, -0.42), Vector3.ONE, 10)
	for sx in [-1.0, 1.0]:
		var ear := _ball(n, 0.15, fur, Vector3(sx * 0.19, 1.88, -0.02), Vector3(0.85, 2.5, 0.55), 14)
		ear.rotation.z = sx * (-0.12 if not kid else -0.3)
		var inner := _ball(n, 0.1, Color("#ffb3bd"), Vector3(sx * 0.19, 1.86, 0.055), Vector3(0.75, 2.5, 0.35), 12)
		inner.rotation.z = ear.rotation.z
		_ball(n, 0.13, Color.WHITE, Vector3(sx * 0.09, 1.13, 0.42), Vector3(1.0, 0.8, 0.7), 10)
		var sleeve := _ball(n, 0.13, fur if kid else Color("#fdfdff"), Vector3(sx * 0.44, 0.76, 0.14), Vector3(0.8, 1.6, 0.8), 10)
		sleeve.rotation.z = sx * 0.3
		_ball(n, 0.095, fur, Vector3(sx * 0.5, 0.56, 0.22), Vector3.ONE, 8)
	_ball(n, 0.06, Color("#f48fb1"), Vector3(0, 1.21, 0.52), Vector3(1.2, 0.8, 0.8), 8)
	n.add_child(MeshKit.box(Vector3(0.1, 0.1, 0.03), Color.WHITE, Vector3(0, 1.02, 0.47)))
	_eyes(n, 1.34, 0.38, 0.17, 0.075, kid)
	if kid:
		_scarf(n, 0.95, 0.38, col.darkened(0.1))
	else:
		for sx in [-1.0, 1.0]:
			var g := MeshKit.torus(0.115, 0.145, Color("#5d4037"), Vector3(sx * 0.17, 1.33, 0.45))
			g.rotation.x = PI / 2.0
			n.add_child(g)
		n.add_child(MeshKit.box(Vector3(0.09, 0.025, 0.025), Color("#5d4037"), Vector3(0, 1.35, 0.46)))


## 개미 선생님: 세 마디 몸, 더듬이, 다리 여섯(걷는 다리 둘·팔 넷), 나비넥타이와 자
static func _ant(n: Node3D, col: Color) -> void:
	var body := Color("#8a4b3a")
	_ball(n, 0.38, body.darkened(0.08), Vector3(0, 0.44, -0.3), Vector3(0.95, 0.95, 1.2))
	_ball(n, 0.24, body, Vector3(0, 0.78, 0.0), Vector3(1.0, 1.25, 0.95))
	_ball(n, 0.42, body, Vector3(0, 1.32, 0.06), Vector3(1.08, 0.95, 0.95))
	_feet(n, body.darkened(0.25), 0.16, 0.12)
	for sx in [-1.0, 1.0]:
		DinoKit.seg(n, Vector3(sx * 0.1, 0.62, 0.02), Vector3(sx * 0.17, 0.12, 0.08), 0.05, 0.045, body.darkened(0.15), 8)
		for k in 2:
			var y0 := 0.94 - 0.18 * float(k)
			var hand := Vector3(sx * (0.52 - 0.06 * float(k)), y0 - 0.12, 0.26)
			DinoKit.seg(n, Vector3(sx * 0.18, y0, 0.04), hand, 0.045, 0.04, body.darkened(0.15), 8)
			_ball(n, 0.06, body.darkened(0.25), hand, Vector3.ONE, 8)
		DinoKit.seg(n, Vector3(sx * 0.16, 1.64, 0.1), Vector3(sx * 0.3, 1.98, 0.22), 0.028, 0.022, body.darkened(0.25), 6)
		_ball(n, 0.065, col, Vector3(sx * 0.3, 2.0, 0.23), Vector3.ONE, 8)
	for sx in [-1.0, 1.0]:   # 큰 눈
		_ball(n, 0.14, Color.WHITE, Vector3(sx * 0.17, 1.38, 0.39), Vector3(0.95, 1.1, 0.5), 12)
		_ball(n, 0.075, EYE, Vector3(sx * 0.16, 1.37, 0.46), Vector3(0.9, 1.1, 0.4), 8)
		_ball(n, 0.026, Color.WHITE, Vector3(sx * 0.16 + 0.025, 1.41, 0.495), Vector3.ONE, 5)
		_ball(n, 0.065, Color("#ff9e80"), Vector3(sx * 0.32, 1.2, 0.36), Vector3(1.0, 0.6, 0.4), 8)
	_smile(n, 1.13, 0.44, 0.1)
	for sx in [-1.0, 1.0]:   # 나비넥타이
		_ball(n, 0.1, col, Vector3(sx * 0.1, 0.99, 0.24), Vector3(1.1, 0.8, 0.4), 8)
	_ball(n, 0.045, col.darkened(0.25), Vector3(0, 0.99, 0.28), Vector3.ONE, 6)
	var ruler := MeshKit.box(Vector3(0.09, 0.72, 0.03), Color("#ffe082"), Vector3(0.52, 0.98, 0.3))
	ruler.rotation.z = -0.15
	n.add_child(ruler)
	for k in 5:
		var tick := MeshKit.box(Vector3(0.045, 0.014, 0.034), Color("#8d6e63"), Vector3(0.485 + 0.018 * float(k), 0.74 + 0.12 * float(k), 0.302))
		tick.rotation.z = -0.15
		n.add_child(tick)


## 오소리 관장: 흰 얼굴에 까만 줄 둘, 조끼와 열쇠 꾸러미
static func _badger(n: Node3D, col: Color) -> void:
	var fur := Color("#8f8f9b")
	_ball(n, 0.54, fur, Vector3(0, 0.66, 0), Vector3(1.0, 1.15, 0.9))
	_ball(n, 0.56, col, Vector3(0, 0.76, 0.0), Vector3(0.99, 0.86, 0.92))   # 조끼
	_ball(n, 0.32, Color("#f7f4ef"), Vector3(0, 0.72, 0.3), Vector3(0.62, 1.2, 0.86))
	for k in 3:
		_ball(n, 0.035, Color("#ffd54f"), Vector3(0.27, 0.92 - 0.15 * float(k), 0.475 - 0.01 * float(k)), Vector3(1, 1, 0.6), 7)
	_feet(n, Color("#4a4652"), 0.21, 0.18)
	_ball(n, 0.45, Color("#fbf8f3"), Vector3(0, 1.32, 0.03), Vector3(1.0, 0.92, 0.95))
	for sx in [-1.0, 1.0]:
		var stripe := _ball(n, 0.36, Color("#3a3642"), Vector3(sx * 0.19, 1.36, 0.1), Vector3(0.34, 0.95, 1.02), 14)
		stripe.rotation.y = sx * 0.12
		_ball(n, 0.13, Color("#3a3642"), Vector3(sx * 0.34, 1.67, -0.04), Vector3(1, 1, 0.55), 10)
		_ball(n, 0.075, Color("#fbf8f3"), Vector3(sx * 0.34, 1.67, 0.03), Vector3(1, 1, 0.4), 8)
		var arm := _ball(n, 0.15, fur, Vector3(sx * 0.52, 0.8, 0.12), Vector3(0.8, 1.7, 0.85), 10)
		arm.rotation.z = sx * 0.25
		_ball(n, 0.11, Color("#4a4652"), Vector3(sx * 0.58, 0.56, 0.2), Vector3.ONE, 8)
		_ball(n, 0.062, Color.WHITE, Vector3(sx * 0.19, 1.4, 0.45), Vector3(1.0, 1.1, 0.5), 8)
		_ball(n, 0.04, EYE, Vector3(sx * 0.185, 1.395, 0.485), Vector3(1, 1.1, 0.5), 7)
	_ball(n, 0.2, Color("#fbf8f3"), Vector3(0, 1.22, 0.44), Vector3(0.9, 0.75, 0.9), 12)
	_ball(n, 0.08, EYE, Vector3(0, 1.28, 0.62), Vector3(1.2, 0.85, 0.8), 8)
	_smile(n, 1.12, 0.6, 0.08)
	var ring := MeshKit.torus(0.09, 0.115, Color("#ffd54f"), Vector3(-0.3, 0.46, 0.48))
	ring.rotation.x = PI / 2.0
	n.add_child(ring)
	for k in 2:
		n.add_child(MeshKit.box(Vector3(0.03, 0.15, 0.025), Color("#ffd54f"), Vector3(-0.33 + 0.07 * float(k), 0.32, 0.49)))


## 박쥐 선생님: 큰 귀, 접은 날개, 펼친 책
static func _bat(n: Node3D, col: Color) -> void:
	_ball(n, 0.42, col, Vector3(0, 0.66, 0), Vector3(1.0, 1.2, 0.9))
	_ball(n, 0.32, col.lightened(0.35), Vector3(0, 0.66, 0.15), Vector3(0.9, 1.15, 0.85))
	_feet(n, col.darkened(0.3), 0.15, 0.13)
	_ball(n, 0.43, col, Vector3(0, 1.32, 0.03), Vector3(1.02, 0.95, 0.95))
	_ball(n, 0.3, col.lightened(0.35), Vector3(0, 1.26, 0.18), Vector3(1.05, 0.85, 0.85))
	for sx in [-1.0, 1.0]:
		var ear := MeshKit.cylinder(0.21, 0.52, col, Vector3(sx * 0.29, 1.78, 0.0), 0.02, 10)
		ear.rotation.z = sx * -0.28
		n.add_child(ear)
		var inner := MeshKit.cylinder(0.13, 0.36, Color("#ffb3c7"), Vector3(sx * 0.28, 1.74, 0.1), 0.01, 10)
		inner.rotation.z = sx * -0.28
		n.add_child(inner)
		for k in 4:   # 접은 날개: 겹친 막 넷
			var w := _ball(n, 0.34, col.darkened(0.12 + 0.05 * float(k)), Vector3(sx * (0.46 + 0.075 * float(k)), 0.74 - 0.07 * float(k), -0.05 - 0.035 * float(k)), Vector3(0.24, 1.45 - 0.1 * float(k), 0.8), 12)
			w.rotation.z = sx * (0.12 + 0.07 * float(k))
		_ball(n, 0.09, col.lightened(0.15), Vector3(sx * 0.3, 0.72, 0.42), Vector3.ONE, 8)
		# 책
		var page := MeshKit.box(Vector3(0.3, 0.035, 0.36), Color("#fffdf5"), Vector3(sx * 0.15, 0.78, 0.55))
		page.rotation = Vector3(0.45, 0, sx * 0.2)
		n.add_child(page)
		var cover := MeshKit.box(Vector3(0.32, 0.03, 0.39), Color("#ef8354"), Vector3(sx * 0.155, 0.75, 0.55))
		cover.rotation = Vector3(0.45, 0, sx * 0.2)
		n.add_child(cover)
	_ball(n, 0.055, Color("#ff8fa3"), Vector3(0, 1.26, 0.45), Vector3(1.3, 0.8, 0.7), 8)
	_eyes(n, 1.38, 0.38, 0.17, 0.08)
	_smile(n, 1.13, 0.42, 0.09)
	for sx in [-0.05, 0.05]:
		n.add_child(MeshKit.cylinder(0.018, 0.05, Color.WHITE, Vector3(sx, 1.1, 0.425), 0.022, 5))


## 도롱뇽 샘물지기: 매끈한 몸, 긴 꼬리, 점무늬, 물통
static func _newt(n: Node3D, col: Color) -> void:
	_ball(n, 0.36, col, Vector3(0, 0.6, 0), Vector3(1.0, 1.35, 0.9))
	_ball(n, 0.28, Color("#ffe9a8"), Vector3(0, 0.58, 0.13), Vector3(0.85, 1.3, 0.8))
	_feet(n, col.darkened(0.12), 0.18, 0.14)
	var prev := Vector3(0, 0.36, -0.2)
	for k in 6:   # 꼬리
		var u := float(k + 1) / 6.0
		var q := Vector3(sin(u * 2.6) * 0.3, 0.36 - 0.24 * u + u * u * 0.12, -0.2 - 0.85 * u)
		DinoKit.seg(n, prev, q, 0.17 * (1.05 - u * 0.8), 0.17 * (1.05 - (u + 0.16) * 0.8), col, 10)
		prev = q
	_ball(n, 0.42, col, Vector3(0, 1.25, 0.08), Vector3(1.12, 0.82, 1.0))
	for sx in [-1.0, 1.0]:   # 위로 볼록한 눈
		_ball(n, 0.14, col.lightened(0.12), Vector3(sx * 0.25, 1.52, 0.18), Vector3.ONE, 10)
		_ball(n, 0.09, EYE, Vector3(sx * 0.26, 1.54, 0.28), Vector3(1, 1.1, 0.6), 9)
		_ball(n, 0.032, Color.WHITE, Vector3(sx * 0.26 + 0.03, 1.58, 0.335), Vector3.ONE, 5)
		_ball(n, 0.075, Color("#ffab91"), Vector3(sx * 0.33, 1.18, 0.42), Vector3(1.0, 0.6, 0.4), 8)
		var arm := _ball(n, 0.1, col, Vector3(sx * 0.4, 0.8, 0.16), Vector3(0.8, 1.7, 0.8), 9)
		arm.rotation.z = sx * 0.5
		_ball(n, 0.085, col.darkened(0.1), Vector3(sx * 0.52, 0.64, 0.24), Vector3.ONE, 8)
	_smile(n, 1.12, 0.5, 0.16)
	for p in [Vector3(0.0, 1.6, -0.04), Vector3(-0.22, 1.5, -0.12), Vector3(0.22, 1.48, -0.14), Vector3(0.1, 0.95, -0.28), Vector3(-0.14, 0.72, -0.31)]:
		_ball(n, 0.06, Color("#ffd76a"), p, Vector3(1, 0.7, 1), 7)
	# 물통(맑은 샘물이 찰랑)
	n.add_child(MeshKit.cylinder(0.14, 0.26, Color("#a1784f"), Vector3(0.6, 0.36, 0.28), 0.17, 12))
	n.add_child(MeshKit.cylinder(0.155, 0.03, Color("#8fe6f5"), Vector3(0.6, 0.48, 0.28), -1.0, 12, 0.4))
	var handle := MeshKit.torus(0.135, 0.16, Color("#6d4c41"), Vector3(0.6, 0.5, 0.28))
	handle.rotation.x = PI / 2.0
	n.add_child(handle)


## 지렁이 농부: 마디진 몸이 흙에서 솟아 있고, 밀짚모자와 새싹
static func _worm(n: Node3D, col: Color) -> void:
	var soil := _ball(n, 0.55, Color("#7a573f"), Vector3(0, 0.02, 0), Vector3(1.2, 0.38, 1.1))
	soil.name = "Soil"
	var pts: Array = []
	for k in 12:
		var u := float(k) / 11.0
		pts.append(Vector3(sin(u * 3.0) * 0.16, 0.1 + u * 1.05, -0.12 + sin(u * PI) * -0.12 + u * 0.16))
	for k in 12:
		var r := 0.235 - 0.02 * absf(float(k) - 6.0) / 6.0
		_ball(n, r, col if k % 2 == 0 else col.lightened(0.14), pts[k], Vector3(1.0, 0.62, 1.0), 14)
	_ball(n, 0.265, col.lightened(0.4), pts[5], Vector3(1.0, 0.72, 1.0), 14)
	var h: Vector3 = pts[11] + Vector3(0, 0.12, 0.05)
	_ball(n, 0.3, col, h, Vector3(1.0, 0.95, 1.0))
	_eyes(n, h.y + 0.04, h.z + 0.25, 0.12, 0.062)
	_smile(n, h.y - 0.1, h.z + 0.275, 0.08)
	n.add_child(MeshKit.cylinder(0.46, 0.045, Color("#f0d48a"), h + Vector3(0, 0.23, -0.02), -1.0, 20))
	_ball(n, 0.27, Color("#f0d48a"), h + Vector3(0, 0.25, -0.02), Vector3(1.0, 0.75, 1.0))
	n.add_child(MeshKit.cylinder(0.275, 0.06, Color("#66bb6a"), h + Vector3(0, 0.28, -0.02), -1.0, 18))
	for sx in [-1.0, 1.0]:   # 옆에 돋은 새싹
		var leaf := _ball(n, 0.12, Color("#81c784"), Vector3(0.46 + sx * 0.1, 0.36, 0.16), Vector3(1.1, 0.35, 0.7), 8)
		leaf.rotation.z = sx * 0.5
	n.add_child(MeshKit.cylinder(0.022, 0.24, Color("#66bb6a"), Vector3(0.46, 0.24, 0.16), -1.0, 6))
