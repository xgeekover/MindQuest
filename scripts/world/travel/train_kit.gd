class_name TrainKit
extends RefCounted
## S1: 기차·역·선로 블록 모델(ADR-026). 마을 기차역과 기차 타기 장면(TrainRideRegion)이 같이 쓴다.
## - 기차는 +x 쪽으로 달린다. 기관차 가운데가 원점, 객차 두 칸이 -x 쪽에 이어진다.
## - 문과 창은 +z 쪽(승강장 쪽)에 있다. 창에는 유리가 없어 안에 앉은 아이가 보인다.
## - 모양·색은 새로 만든 장난감 증기 기차다. 얼굴을 그리지 않고 다른 작품의 기차를 본뜨지 않는다(07_ORIGINALITY_GUIDE).

const CAR_LEN := 5.5
const CAR_GAP := 0.35
const LOCO_LEN := 5.0
const CARS := 2
## 첫 객차 가운데(기관차 원점 기준)
const CAR1_X := -(LOCO_LEN * 0.5 + CAR_GAP + CAR_LEN * 0.5)
## 첫 객차 문(기관차 원점 기준). 문은 +x 쪽으로 미끄러져 열린다.
const DOOR_X := CAR1_X + 1.55
const DOOR_W := 1.0
const SIDE_Z := 1.0
## 아이가 앉는 자리(창 옆, 첫 객차 안)
const SEAT := Vector3(CAR1_X - 0.6, 0.62, 0.45)
const PET_SEAT := Vector3(CAR1_X - 1.6, 0.62, 0.5)
## 승강장 가장자리(선로 가운데 기준 z)
const PLATFORM_EDGE := 1.35
const PLATFORM_DEPTH := 3.4
const PLATFORM_Y := 0.16

const DARK := Color("#3b3b4a")
const WHEEL := Color("#2b2b33")


static func palette(active: bool) -> Dictionary:
	var p := {"boiler": Color("#2f6db3"), "cab": Color("#e0574f"), "trim": Color("#f6c445"),
		"car": Color("#2f8f86"), "band": Color("#fff3d6"), "roof": Color("#e0574f"), "hub": Color("#e0574f")}
	if not active:
		for k in p.keys():
			var c: Color = p[k]
			var g := c.r * 0.3 + c.g * 0.5 + c.b * 0.2
			p[k] = Color(g, g, g).lerp(Color("#9aa0a6"), 0.5)
	return p


## 기차 한 줄. 돌려주는 사전: root(Node3D), doors(Array[Node3D], 첫 객차 문만), chimney(Vector3, 굴뚝 끝).
static func build_train(active: bool = true) -> Dictionary:
	var pal := palette(active)
	var root := Node3D.new()
	root.name = "Train"
	var n := Node3D.new()
	# ---- 기관차
	n.add_child(MeshKit.box(Vector3(LOCO_LEN, 0.36, 1.8), DARK, Vector3(0, 0.62, 0)))
	var boiler := MeshKit.cylinder(0.74, 3.0, pal["boiler"], Vector3(0.85, 1.52, 0), -1.0, 14)
	boiler.rotation_degrees = Vector3(0, 0, 90)
	n.add_child(boiler)
	for bx in [0.0, 1.3]:
		var band := MeshKit.cylinder(0.78, 0.14, pal["trim"], Vector3(bx, 1.52, 0), -1.0, 14)
		band.rotation_degrees = Vector3(0, 0, 90)
		n.add_child(band)
	n.add_child(MeshKit.box(Vector3(0.16, 1.2, 1.2), pal["trim"], Vector3(2.4, 1.5, 0)))
	n.add_child(MeshKit.box(Vector3(1.8, 1.9, 1.9), pal["cab"], Vector3(-1.45, 1.75, 0)))
	n.add_child(MeshKit.box(Vector3(2.2, 0.22, 2.2), pal["boiler"], Vector3(-1.45, 2.8, 0)))
	for sz in [-1.0, 1.0]:
		n.add_child(MeshKit.box(Vector3(0.8, 0.6, 0.06), Color("#fff3b0"), Vector3(-1.45, 2.05, sz * 0.96), 0.4))
	n.add_child(MeshKit.cylinder(0.24, 0.9, DARK, Vector3(1.7, 2.6, 0), 0.34, 10))
	n.add_child(MeshKit.cylinder(0.36, 0.14, pal["trim"], Vector3(1.7, 3.1, 0), -1.0, 10))
	n.add_child(MeshKit.sphere(0.3, pal["trim"], Vector3(0.6, 2.35, 0), 0.0, 10))
	n.add_child(MeshKit.box(Vector3(0.5, 0.36, 1.7), pal["cab"], Vector3(2.65, 0.5, 0)))
	n.add_child(MeshKit.sphere(0.2, Color("#fff8e1"), Vector3(2.5, 1.55, 0), 0.8, 10))
	for wx in [-1.6, 0.0, 1.6]:
		_wheels(n, wx, 0.5 if wx != 0.0 else 0.56, pal)
	# ---- 객차
	for i in CARS:
		var cx := CAR1_X - float(i) * (CAR_LEN + CAR_GAP)
		_car(n, cx, pal, i == 0)
		n.add_child(MeshKit.box(Vector3(CAR_GAP + 0.3, 0.16, 0.4), DARK, Vector3(cx + CAR_LEN * 0.5 + CAR_GAP * 0.5, 0.62, 0)))
	root.add_child(BlockKit.bake_blocks(n))
	var doors: Array = []
	var door := Node3D.new()
	door.name = "Door"
	var dn := Node3D.new()
	dn.add_child(MeshKit.box(Vector3(DOOR_W, 1.62, 0.08), pal["band"], Vector3(0, 1.48, 0)))
	dn.add_child(MeshKit.box(Vector3(0.6, 0.5, 0.1), Color("#bfe9ff"), Vector3(0, 1.85, 0)))
	dn.add_child(MeshKit.box(Vector3(0.08, 0.28, 0.12), pal["trim"], Vector3(-0.32, 1.35, 0)))
	door.add_child(BlockKit.bake_blocks(dn))
	door.position = Vector3(DOOR_X, 0, SIDE_Z)
	door.set_meta("closed_x", DOOR_X)
	root.add_child(door)
	doors.append(door)
	return {"root": root, "doors": doors, "chimney": Vector3(1.7, 3.3, 0)}


static func _wheels(n: Node3D, x: float, r: float, pal: Dictionary) -> void:
	for sz in [-0.86, 0.86]:
		var w := MeshKit.cylinder(r, 0.16, WHEEL, Vector3(x, r, sz), -1.0, 12)
		w.rotation_degrees = Vector3(90, 0, 0)
		n.add_child(w)
		var hub := MeshKit.cylinder(r * 0.36, 0.18, pal["hub"], Vector3(x, r, sz * 1.02), -1.0, 8)
		hub.rotation_degrees = Vector3(90, 0, 0)
		n.add_child(hub)


## 객차 한 칸: 아래 벽·창 기둥·지붕·바닥·의자. 첫 칸은 +z 벽에 문 구멍이 있다.
static func _car(n: Node3D, cx: float, pal: Dictionary, has_door: bool) -> void:
	var half := CAR_LEN * 0.5
	n.add_child(MeshKit.box(Vector3(CAR_LEN, 0.3, 1.9), DARK, Vector3(cx, 0.58, 0)))
	n.add_child(MeshKit.box(Vector3(CAR_LEN - 0.1, 0.1, 1.86), Color("#c8a97a"), Vector3(cx, 0.76, 0)))
	n.add_child(MeshKit.box(Vector3(CAR_LEN, 0.25, 2.16), pal["roof"], Vector3(cx, 2.42, 0)))
	n.add_child(MeshKit.box(Vector3(CAR_LEN - 0.6, 0.2, 1.6), pal["roof"], Vector3(cx, 2.62, 0)))
	for sz in [-SIDE_Z, SIDE_Z]:
		var door_gap: bool = has_door and sz > 0.0
		# 아래 벽(문 구멍을 빼고)
		if door_gap:
			var dl := DOOR_X - cx - DOOR_W * 0.5 - 0.05
			var dr := DOOR_X - cx + DOOR_W * 0.5 + 0.05
			var left_w := dl + half
			n.add_child(MeshKit.box(Vector3(left_w, 0.9, 0.12), pal["car"], Vector3(cx - half + left_w * 0.5, 1.15, sz)))
			var right_w := half - dr
			n.add_child(MeshKit.box(Vector3(right_w, 0.9, 0.12), pal["car"], Vector3(cx + dr + right_w * 0.5, 1.15, sz)))
			n.add_child(MeshKit.box(Vector3(right_w, 0.2, 0.13), pal["band"], Vector3(cx + dr + right_w * 0.5, 1.66, sz)))
			n.add_child(MeshKit.box(Vector3(left_w, 0.2, 0.13), pal["band"], Vector3(cx - half + left_w * 0.5, 1.66, sz)))
			n.add_child(MeshKit.box(Vector3(DOOR_W + 0.2, 0.12, 0.13), pal["band"], Vector3(DOOR_X, 2.32, sz)))
		else:
			n.add_child(MeshKit.box(Vector3(CAR_LEN, 0.9, 0.12), pal["car"], Vector3(cx, 1.15, sz)))
			n.add_child(MeshKit.box(Vector3(CAR_LEN, 0.2, 0.13), pal["band"], Vector3(cx, 1.66, sz)))
		# 창 기둥
		for k in 5:
			var px := cx - half + 0.1 + float(k) * (CAR_LEN - 0.2) / 4.0
			if door_gap and absf(px - DOOR_X) < DOOR_W * 0.5 + 0.1:
				continue
			n.add_child(MeshKit.box(Vector3(0.16, 0.62, 0.12), pal["band"], Vector3(px, 2.02, sz)))
	for ex in [-half, half]:
		n.add_child(MeshKit.box(Vector3(0.12, 1.7, 2.0), pal["car"], Vector3(cx + ex, 1.55, 0)))
	# 의자(창 옆)
	for k in 3:
		var sx := cx - half + 0.9 + float(k) * 1.6
		if has_door and absf(sx - DOOR_X) < 0.9:
			continue
		for sz2 in [-0.55, 0.55]:
			n.add_child(MeshKit.box(Vector3(0.7, 0.3, 0.6), Color("#8d6e63"), Vector3(sx, 0.95, sz2)))
	n.add_child(MeshKit.box(Vector3(0.7, 0.3, 0.6), Color("#8d6e63"), Vector3(SEAT.x, 0.95, -0.55)))
	for wx in [cx - half + 0.9, cx + half - 0.9]:
		_wheels(n, wx, 0.42, {"hub": DARK})


## 선로: 레일 두 줄(굽기) + 침목(MultiMesh 한 번 그리기). 길이 방향은 +x, 가운데가 원점.
static func build_track(length: float, theme: String = "meadow") -> Node3D:
	var root := Node3D.new()
	root.name = "Track"
	var n := Node3D.new()
	var bed: Color = {"snow": Color("#d7dde6"), "desert": Color("#e2c98f")}.get(theme, Color("#b9a98f"))
	n.add_child(MeshKit.box(Vector3(length, 0.08, 2.6), bed, Vector3(0, 0.04, 0)))
	for sz in [-0.72, 0.72]:
		n.add_child(MeshKit.box(Vector3(length, 0.12, 0.12), Color("#8a8f99"), Vector3(0, 0.26, sz)))
	root.add_child(BlockKit.bake_blocks(n))
	var xs: Array = []
	var cs: Array = []
	var count := int(length / 1.1)
	for i in count:
		xs.append(Transform3D(Basis.IDENTITY, Vector3(-length * 0.5 + 0.55 + float(i) * 1.1, 0.12, 0)))
		cs.append(Color("#7b5e4a"))
	var sleeper := BoxMesh.new()
	sleeper.size = Vector3(0.36, 0.1, 2.1)
	root.add_child(MeshKit.multimesh(sleeper, xs, cs))
	return root


## 역: 승강장(선로 +z 쪽)·지붕 있는 쉼터·의자·가로등·이름판. 선로 가운데가 원점, 승강장 길이 방향은 +x.
## theme "snow"면 지붕과 승강장에 눈이 덮인다. "desert"(D1)면 모래색 승강장에 청록 천 지붕. 이름판 글은 따로(Label3D) 붙인다.
static func build_station(theme: String = "meadow", length: float = 16.0) -> Node3D:
	var snow := theme == "snow"
	var desert := theme == "desert"
	var n := Node3D.new()
	var plat := Color("#eef3f8") if snow else (Color("#f0d9a8") if desert else Color("#e8dcc4"))
	var edge := Color("#f6c445")
	var zc := PLATFORM_EDGE + PLATFORM_DEPTH * 0.5
	n.add_child(MeshKit.box(Vector3(length, PLATFORM_Y, PLATFORM_DEPTH), plat, Vector3(0, PLATFORM_Y * 0.5, zc)))
	n.add_child(MeshKit.box(Vector3(length, 0.04, 0.25), edge, Vector3(0, PLATFORM_Y + 0.02, PLATFORM_EDGE + 0.2)))
	# 쉼터: 기둥 네 개 + 지붕
	var post := Color("#8d6e63")
	var roof := Color("#5c7fb8") if snow else (Color("#26a69a") if desert else Color("#e0574f"))
	for px in [-3.0, 3.0]:
		for pz in [zc - 0.6, zc + 1.3]:
			n.add_child(MeshKit.box(Vector3(0.22, 2.7, 0.22), post, Vector3(px, PLATFORM_Y + 1.35, pz)))
	n.add_child(MeshKit.box(Vector3(7.4, 0.22, 3.2), roof, Vector3(0, PLATFORM_Y + 2.8, zc + 0.35)))
	n.add_child(MeshKit.box(Vector3(6.6, 0.22, 2.4), roof.darkened(0.08), Vector3(0, PLATFORM_Y + 3.0, zc + 0.35)))
	if desert:
		# 천 지붕 끝 줄무늬 술
		for k in 8:
			n.add_child(MeshKit.box(Vector3(0.5, 0.3, 0.06), Color("#fff3e0") if k % 2 == 0 else Color("#ef6c00"), Vector3(-3.3 + float(k) * 0.94, PLATFORM_Y + 2.56, zc - 1.26)))
	if snow:
		n.add_child(MeshKit.box(Vector3(7.5, 0.16, 3.3), Color("#ffffff"), Vector3(0, PLATFORM_Y + 3.2, zc + 0.35)))
		for k in 7:
			n.add_child(MeshKit.cone(0.07, 0.35, Color("#dff3ff"), Vector3(-3.3 + float(k) * 1.1, PLATFORM_Y + 2.52, zc - 1.2), 6))
	# 의자 두 개
	for bx in [-1.6, 1.6]:
		n.add_child(MeshKit.box(Vector3(1.5, 0.14, 0.5), Color("#a1887f"), Vector3(bx, PLATFORM_Y + 0.5, zc + 1.0)))
		n.add_child(MeshKit.box(Vector3(1.5, 0.5, 0.1), Color("#a1887f"), Vector3(bx, PLATFORM_Y + 0.78, zc + 1.28)))
		for lx in [-0.6, 0.6]:
			n.add_child(MeshKit.box(Vector3(0.1, 0.45, 0.4), DARK, Vector3(bx + lx, PLATFORM_Y + 0.22, zc + 1.0)))
	# 이름판 틀(글은 Label3D)
	n.add_child(MeshKit.box(Vector3(3.2, 0.9, 0.14), Color("#fff8e1"), Vector3(0, PLATFORM_Y + 3.7, zc + 0.35)))
	n.add_child(MeshKit.box(Vector3(3.4, 1.06, 0.1), Color("#5d4037"), Vector3(0, PLATFORM_Y + 3.7, zc + 0.3)))
	for sx in [-1.2, 1.2]:
		n.add_child(MeshKit.box(Vector3(0.1, 0.5, 0.1), post, Vector3(sx, PLATFORM_Y + 3.15, zc + 0.35)))
	# 가로등
	for lx in [-length * 0.5 + 1.0, length * 0.5 - 1.0]:
		n.add_child(MeshKit.box(Vector3(0.16, 2.6, 0.16), DARK, Vector3(lx, PLATFORM_Y + 1.3, zc + 1.2)))
		n.add_child(MeshKit.sphere(0.26, Color("#fff3b0"), Vector3(lx, PLATFORM_Y + 2.7, zc + 1.2), 0.9, 10))
	# 선로 끝 멈춤 받침
	for ex in [-length * 0.5 - 6.0, length * 0.5 + 6.0]:
		n.add_child(MeshKit.box(Vector3(0.4, 0.7, 2.0), Color("#c62828"), Vector3(ex, 0.35, 0)))
	return BlockKit.bake_blocks(n)


## 승강장 위 이름판 글 자리(역 원점 기준)
static func sign_pos() -> Vector3:
	return Vector3(0, PLATFORM_Y + 3.7, PLATFORM_EDGE + PLATFORM_DEPTH * 0.5 + 0.48)


## 증기 연기: 굴뚝에서 오르는 흰 구름(입자 한 묶음, 그리기 1번). 움직임 줄이기면 쓰지 않는다.
static func steam(at: Vector3) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.name = "Steam"
	var m := SphereMesh.new()
	m.radius = 0.32
	m.height = 0.64
	m.radial_segments = 10
	m.rings = 5
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(1, 1, 1, 0.85)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	m.material = mat
	p.mesh = m
	p.amount = 14
	p.lifetime = 1.4
	p.position = at
	p.direction = Vector3(0, 1, 0)
	p.spread = 18.0
	p.gravity = Vector3(0, 0.6, 0)
	p.initial_velocity_min = 1.2
	p.initial_velocity_max = 1.8
	p.scale_amount_min = 0.7
	p.scale_amount_max = 1.2
	var curve := Curve.new()
	curve.add_point(Vector2(0, 0.5))
	curve.add_point(Vector2(1, 1.8))
	p.scale_amount_curve = curve
	var grad := Gradient.new()
	grad.set_color(0, Color(1, 1, 1, 0.9))
	grad.set_color(1, Color(1, 1, 1, 0.0))
	p.color_ramp = grad
	p.local_coords = false
	return p
