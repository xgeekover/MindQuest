class_name TunnelKit
extends RefCounted
## U1 지하터널 열차(PLAN_U §2): 둥근 코에 큰 등불 하나를 단 짧은 열차. 마을 지하철역(TunnelDock)과 타기 장면(TunnelRideRegion)이 같이 쓴다.
## - 열차는 +x 쪽으로 달린다. 앞칸(기관차)과 객차 둘을 따로 돌려줘서, 굽은 비탈에서도 칸마다 선로를 따라 기운다.
## - 창에는 유리가 없어 안에 탄 아이가 보인다. 문은 첫 객차 +z 쪽에 있고 +x로 미끄러져 열린다.
## - 얼굴을 그리지 않고 다른 작품·실제 회사의 열차를 본뜨지 않는다(07_ORIGINALITY_GUIDE).

const LEN := 3.7
const GAP := 0.34
const STEP := LEN + GAP
const HALF_W := 0.98
const FLOOR_Y := 0.62
const DOOR_X := 0.95
const DOOR_W := 0.98
## 첫 객차 안 아이·펫 자리(그 칸 가운데 기준)
const SEAT := Vector3(-0.35, 0.63, 0.34)
const PET_SEAT := Vector3(-1.15, 0.63, 0.4)
## 승강장(선로 가운데 기준 z)
const PLATFORM_EDGE := 1.3
const PLATFORM_Y := 0.34

const DARK := Color("#3a3444")


static func palette(active: bool) -> Dictionary:
	var p := {"body": Color("#ee7f59"), "band": Color("#fff0d2"), "roof": Color("#40548f"), "trim": Color("#f6c445"), "seat": Color("#5aa9a0")}
	if not active:
		for k in p.keys():
			var c: Color = p[k]
			var g := c.r * 0.3 + c.g * 0.5 + c.b * 0.2
			p[k] = Color(g, g, g).lerp(Color("#9aa0a6"), 0.5)
	return p


## 돌려주는 사전: root, units(Array[Node3D], 앞칸·객차1·객차2 순서, 이미 곧은 선로 자리에 놓임), door(Node3D), lamp(Vector3, 앞칸 기준 앞 등불 자리)
static func build_train(active := true, cars := 2) -> Dictionary:
	var pal := palette(active)
	var root := Node3D.new()
	root.name = "TunnelTrain"
	var units: Array = []
	var loco := _loco(pal, active)
	root.add_child(loco)
	units.append(loco)
	var door: Node3D = null
	for i in cars:
		var car := _car(pal, i == 0)
		car.name = "Car_%d" % (i + 1)
		car.position.x = -STEP * float(i + 1)
		root.add_child(car)
		units.append(car)
		if i == 0:
			door = _door(pal)
			car.add_child(door)
	return {"root": root, "units": units, "door": door, "lamp": Vector3(LEN * 0.5 + 0.55, 1.3, 0)}


static func set_door(door: Node3D, open: float) -> void:
	if door:
		door.position.x = DOOR_X + 0.92 * clampf(open, 0.0, 1.0)


static func _door(pal: Dictionary) -> Node3D:
	var d := Node3D.new()
	d.name = "Door"
	var n := Node3D.new()
	n.add_child(MeshKit.box(Vector3(DOOR_W, 1.5, 0.08), pal["band"], Vector3(0, FLOOR_Y + 0.78, 0)))
	n.add_child(MeshKit.box(Vector3(0.62, 0.52, 0.1), Color("#c9ecff"), Vector3(0, FLOOR_Y + 1.12, 0)))
	n.add_child(MeshKit.box(Vector3(0.08, 0.26, 0.13), pal["trim"], Vector3(-0.32, FLOOR_Y + 0.62, 0)))
	d.add_child(BlockKit.bake_blocks(n))
	d.position = Vector3(DOOR_X, 0, HALF_W + 0.07)
	return d


## 둥근 지붕: 반원을 따라 놓은 판 일곱 장
static func _roof(n: Node3D, length: float, x: float, pal: Dictionary) -> void:
	for k in 7:
		var a := lerpf(-1.18, 1.18, float(k) / 6.0)
		var p := MeshKit.box(Vector3(length, 0.13, 0.46), (pal["roof"] as Color).lightened(0.05 * float(k % 2)), Vector3(x, 2.02 + cos(a) * 0.62, sin(a) * 1.05))
		p.rotation.x = a * 0.82
		n.add_child(p)


static func _wheels(n: Node3D, x: float, pal: Dictionary) -> void:
	for sz in [-0.8, 0.8]:
		var w := MeshKit.cylinder(0.36, 0.16, Color("#2b2733"), Vector3(x, 0.36, sz), -1.0, 16)
		w.rotation.x = PI / 2.0
		n.add_child(w)
		var hub := MeshKit.cylinder(0.14, 0.19, pal["trim"], Vector3(x, 0.36, sz), -1.0, 10)
		hub.rotation.x = PI / 2.0
		n.add_child(hub)


static func _loco(pal: Dictionary, active: bool) -> Node3D:
	var u := Node3D.new()
	u.name = "Loco"
	var n := Node3D.new()
	var rn := Node3D.new()
	var h := LEN * 0.5
	n.add_child(MeshKit.box(Vector3(LEN, 0.28, 1.8), DARK, Vector3(0, 0.5, 0)))
	n.add_child(MeshKit.box(Vector3(LEN - 0.5, 0.95, HALF_W * 2.0), pal["body"], Vector3(-0.25, 1.08, 0)))
	n.add_child(MeshKit.box(Vector3(LEN - 0.48, 0.16, HALF_W * 2.0 + 0.04), pal["band"], Vector3(-0.25, 1.42, 0)))
	n.add_child(MeshKit.box(Vector3(LEN - 0.6, 0.6, HALF_W * 2.0 - 0.1), pal["body"], Vector3(-0.3, 1.78, 0)))
	_roof(n, LEN - 0.4, -0.3, pal)
	for sz in [-1.0, 1.0]:
		for k in 2:   # 동그란 창 둘
			var wx := -1.15 + 1.15 * float(k)
			var ring := MeshKit.cylinder(0.33, 0.08, pal["trim"], Vector3(wx, 1.8, sz * (HALF_W - 0.03)), -1.0, 20)
			ring.rotation.x = PI / 2.0
			rn.add_child(ring)
			var gl := MeshKit.cylinder(0.25, 0.1, Color("#fff3b0") if active else Color("#b8b8bd"), Vector3(wx, 1.8, sz * (HALF_W - 0.02)), -1.0, 20, 0.7 if active else 0.0)
			gl.rotation.x = PI / 2.0
			rn.add_child(gl)
	# 둥근 코(기관실 앞)
	var nose := MeshKit.sphere(0.98, pal["body"], Vector3(h - 0.45, 1.25, 0), 0.0, 24)
	nose.scale = Vector3(0.95, 0.88, 0.98)
	rn.add_child(nose)
	var shield := MeshKit.sphere(1.0, pal["band"], Vector3(h - 0.42, 0.98, 0), 0.0, 24)
	shield.scale = Vector3(0.93, 0.32, 0.99)
	rn.add_child(shield)
	var glass := MeshKit.sphere(0.78, Color("#a7dcef") if active else Color("#a7adb3"), Vector3(h - 0.62, 1.78, 0), 0.15 if active else 0.0, 22)
	glass.scale = Vector3(0.98, 0.72, 0.98)
	rn.add_child(glass)
	# 큰 앞 등불 하나와 놋 테
	var rim := MeshKit.cylinder(0.34, 0.2, pal["trim"], Vector3(h + 0.42, 1.3, 0), -1.0, 22)
	rim.rotation.z = PI / 2.0
	rn.add_child(rim)
	var lamp := MeshKit.sphere(0.27, Color("#fffbe0") if active else Color("#c3c3c3"), Vector3(h + 0.48, 1.3, 0), 1.6 if active else 0.0, 16)
	lamp.scale = Vector3(0.6, 1, 1)
	rn.add_child(lamp)
	# 앞 받침과 지붕 위 수정 표식
	n.add_child(MeshKit.box(Vector3(0.36, 0.3, 1.6), pal["trim"], Vector3(h + 0.18, 0.46, 0)))
	if active:
		CaveKit.crystal(rn, Vector3(-0.2, 2.68, 0), Vector3(0.12, 1, 0), 0.5, 0.12, CaveKit.GEMS[1], 0.7)
		CaveKit.crystal(rn, Vector3(-0.42, 2.66, 0.04), Vector3(-0.4, 1, 0.1), 0.34, 0.09, CaveKit.GEMS[0], 0.7)
	for wx in [-1.2, 0.0, 1.1]:
		_wheels(rn, wx, pal)
	u.add_child(BlockKit.bake_blocks(n))
	u.add_child(CaveKit.bake(rn))
	return u


static func _car(pal: Dictionary, has_door: bool) -> Node3D:
	var u := Node3D.new()
	var n := Node3D.new()
	var rn := Node3D.new()
	var h := LEN * 0.5
	n.add_child(MeshKit.box(Vector3(LEN, 0.26, 1.8), DARK, Vector3(0, 0.46, 0)))
	n.add_child(MeshKit.box(Vector3(LEN - 0.1, 0.06, 1.86), Color("#caa57a"), Vector3(0, FLOOR_Y - 0.03, 0)))
	_roof(n, LEN, 0.0, pal)
	for sz in [-HALF_W, HALF_W]:
		var gap: bool = has_door and sz > 0.0
		var spans: Array = [[-h, h]]
		if gap:
			spans = [[-h, DOOR_X - DOOR_W * 0.5 - 0.03], [DOOR_X + DOOR_W * 0.5 + 0.03, h]]
		for s in spans:
			var w: float = s[1] - s[0]
			var cx: float = (s[0] + s[1]) * 0.5
			n.add_child(MeshKit.box(Vector3(w, 0.74, 0.12), pal["body"], Vector3(cx, FLOOR_Y + 0.37, sz)))
			n.add_child(MeshKit.box(Vector3(w, 0.13, 0.15), pal["band"], Vector3(cx, FLOOR_Y + 0.78, sz)))
		n.add_child(MeshKit.box(Vector3(LEN, 0.16, 0.13), pal["band"], Vector3(0, 2.2, sz)))
		for k in 4:
			var px := -h + 0.09 + float(k) * (LEN - 0.18) / 3.0
			if gap and absf(px - DOOR_X) < DOOR_W * 0.5 + 0.12:
				px = DOOR_X - DOOR_W * 0.5 - 0.1
			n.add_child(MeshKit.box(Vector3(0.14, 0.8, 0.12), pal["body"], Vector3(px, 1.78, sz)))
	for ex in [-h, h]:
		n.add_child(MeshKit.box(Vector3(0.12, 1.6, 1.9), pal["body"], Vector3(ex, FLOOR_Y + 0.78, 0)))
	for sx in [-1.2, -0.3, 0.6, 1.4]:   # 안쪽 긴 의자
		n.add_child(MeshKit.box(Vector3(0.78, 0.3, 0.44), pal["seat"], Vector3(sx, FLOOR_Y + 0.17, -0.62)))
		n.add_child(MeshKit.box(Vector3(0.78, 0.4, 0.1), (pal["seat"] as Color).darkened(0.12), Vector3(sx, FLOOR_Y + 0.5, -0.84)))
	rn.add_child(MeshKit.sphere(0.13, Color("#fff6cf"), Vector3(0, 2.3, 0), 1.2, 10))
	for wx in [-1.15, 1.15]:
		_wheels(rn, wx, pal)
	u.add_child(BlockKit.bake_blocks(n))
	u.add_child(CaveKit.bake(rn))
	return u


## 곧은 선로 한 토막(+x 방향, 가운데 원점). 침목·레일·자갈
static func track(n: Node3D, length: float, p: Vector3, turn := 0.0) -> void:
	var t := Node3D.new()
	t.position = p
	t.rotation.y = turn
	t.add_child(MeshKit.box(Vector3(length, 0.08, 2.2), Color("#8d7b6c"), Vector3(0, 0.02, 0)))
	for k in int(length / 0.8):
		t.add_child(MeshKit.box(Vector3(0.28, 0.08, 1.9), Color("#6b4d38"), Vector3(-length * 0.5 + 0.4 + 0.8 * float(k), 0.08, 0)))
	for sz in [-0.72, 0.72]:
		t.add_child(MeshKit.box(Vector3(length, 0.1, 0.1), Color("#b7bcc6"), Vector3(0, 0.15, sz)))
	n.add_child(t)


## 터널 문: 돌을 둥글게 두른 아치와 어두운 안쪽. +z가 밖이다.
static func portal(n: Node3D, p: Vector3, turn: float, stone: Color, r := 1.95) -> void:
	var h := Node3D.new()
	h.position = p
	h.rotation.y = turn
	var hole := MeshKit.cylinder(r, 0.1, Color("#231b2b"), Vector3(0, 1.05, -0.12), -1.0, 26)
	hole.rotation.x = PI / 2.0
	h.add_child(hole)
	h.add_child(MeshKit.box(Vector3(r * 2.0, 1.1, 0.1), Color("#231b2b"), Vector3(0, 0.55, -0.12)))
	for k in 11:
		var a := PI * (float(k) + 0.5) / 11.0
		var s := MeshKit.box(Vector3(0.5, r * PI / 11.0 + 0.06, 0.62), stone.lightened(0.07 * float(k % 2)), Vector3(cos(a) * (r + 0.2), 1.05 + sin(a) * (r + 0.2), 0))
		s.rotation.z = a
		h.add_child(s)
	for sx in [-1.0, 1.0]:
		for k in 2:
			h.add_child(MeshKit.box(Vector3(0.52, 0.54, 0.64), stone.lightened(0.07 * float((k + 1) % 2)), Vector3(sx * (r + 0.2), 0.27 + 0.53 * float(k), 0)))
	h.add_child(MeshKit.box(Vector3(0.6, 0.66, 0.74), stone.lightened(0.18), Vector3(0, 1.05 + r + 0.24, 0.02)))
	n.add_child(h)
