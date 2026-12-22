class_name MakerProps
extends RefCounted
## 공방 거리 모형(M2). 만드는 판과 놀이 판(M3)이 같은 모습을 쓴다. 블록 장난감 모양, 다른 게임을 본뜨지 않음.
## 모형의 원점 = 거리가 서는 칸의 바닥 가운데(칸 좌표 + (0.5, 0, 0.5)).

const START_COLOR := Color("#42a5f5")
const GOAL_POLE := Color("#8d6e63")
const GOAL_FLAG := Color("#ff7043")
const LAMP_POST := Color("#6d5a4a")
const LAMP_OFF := Color("#c9b98f")
const CHEST_WOOD := Color("#a1714f")
const CHEST_BAND := Color("#f2c14e")
const SIGN_WOOD := Color("#c8a27a")
const PATH_DOT := Color("#ffffff")
const THORN_BUSH := Color("#3f7d3a")
const THORN_SPIKE := Color("#e8dcc0")
const FOG_BALL := Color("#b8b2d6")
const CLOUD := Color("#fbfdff")
const DOOR_STONE := Color("#8e8aa8")
const DOOR_GLOW := Color("#ffe27a")
const PORTAL_RING := Color("#7e57c2")
const PORTAL_GLOW := Color("#b39ddb")
const BALL_R := 0.38


static func origin(p: Dictionary) -> Vector3:
	var a := MakerRules.v3(p.get("a"))
	return Vector3(a.x + 0.5, a.y, a.z + 0.5)


## 거리 하나의 굳은 부분(움직이지 않는 도형, 원점 기준). editor면 흐림이·안개 공도 블록 모형으로 넣는다(그리기 호출 줄이기, M4).
static func parts_of(p: Dictionary, editor: bool = false) -> Node3D:
	var k := int(p.get("k", 0))
	var n := int(p.get("n", 0))
	var parts := Node3D.new()
	match k:
		MakerCatalog.P_START:
			parts.add_child(MeshKit.cylinder(0.44, 0.1, START_COLOR, Vector3(0, 0.05, 0), -1.0, 16))
			parts.add_child(MeshKit.cylinder(0.26, 0.12, Color.WHITE, Vector3(0, 0.08, 0), -1.0, 16))
		MakerCatalog.P_GOAL:
			parts.add_child(MeshKit.cylinder(0.06, 2.2, GOAL_POLE, Vector3(0, 1.1, 0), -1.0, 8))
			parts.add_child(MeshKit.box(Vector3(0.75, 0.5, 0.06), GOAL_FLAG, Vector3(0.4, 1.9, 0)))
			parts.add_child(MeshKit.sphere(0.12, CHEST_BAND, Vector3(0, 2.25, 0), 0.4, 10))
		MakerCatalog.P_LAMP:
			parts.add_child(MeshKit.cylinder(0.1, 1.8, LAMP_POST, Vector3(0, 0.9, 0), -1.0, 8))
			parts.add_child(MeshKit.box(Vector3(0.56, 0.56, 0.56), LAMP_OFF, Vector3(0, 2.05, 0)))
		MakerCatalog.P_CHEST:
			parts.add_child(MeshKit.box(Vector3(0.9, 0.55, 0.62), CHEST_WOOD, Vector3(0, 0.28, 0)))
			parts.add_child(MeshKit.box(Vector3(0.94, 0.12, 0.66), CHEST_BAND, Vector3(0, 0.5, 0)))
		MakerCatalog.P_SIGN:
			parts.add_child(MeshKit.box(Vector3(0.12, 1.1, 0.12), SIGN_WOOD.darkened(0.2), Vector3(0, 0.55, 0)))
			parts.add_child(MeshKit.box(Vector3(0.9, 0.5, 0.08), SIGN_WOOD, Vector3(0, 1.05, 0)))
		MakerCatalog.P_ENEMY, MakerCatalog.P_GATE:
			if editor:
				_enemy_model(parts, k, n)
		MakerCatalog.P_FOG_BALL:
			if editor:
				parts.add_child(MeshKit.sphere(BALL_R, FOG_BALL, Vector3(0, BALL_R, 0), 0.25, 14))
		MakerCatalog.P_THORN:
			parts.add_child(MeshKit.box(Vector3(0.8, 0.34, 0.8), THORN_BUSH, Vector3(0, 0.17, 0)))
			parts.add_child(MeshKit.box(Vector3(0.56, 0.22, 0.56), THORN_BUSH.lightened(0.12), Vector3(0, 0.44, 0)))
			for i in 8:
				var ang := TAU * float(i) / 8.0
				var r := 0.36 if i % 2 == 0 else 0.22
				parts.add_child(MeshKit.cylinder(0.06, 0.3, THORN_SPIKE, Vector3(cos(ang) * r, 0.62 if i % 2 else 0.42, sin(ang) * r), 0.0, 6))
		MakerCatalog.P_CLOUD:
			parts.add_child(MeshKit.box(Vector3(0.98, 0.34, 0.98), CLOUD, Vector3(0, 0.83, 0)))
			parts.add_child(MeshKit.box(Vector3(0.7, 0.2, 0.7), CLOUD.darkened(0.06), Vector3(0, 0.58, 0)))
		MakerCatalog.P_BOSS_DOOR:
			parts.add_child(MeshKit.box(Vector3(0.22, 2.2, 0.3), DOOR_STONE, Vector3(-0.46, 1.1, 0)))
			parts.add_child(MeshKit.box(Vector3(0.22, 2.2, 0.3), DOOR_STONE, Vector3(0.46, 1.1, 0)))
			parts.add_child(MeshKit.box(Vector3(1.16, 0.26, 0.34), DOOR_STONE.darkened(0.15), Vector3(0, 2.3, 0)))
			parts.add_child(MeshKit.box(Vector3(0.7, 1.9, 0.08), DOOR_GLOW, Vector3(0, 0.98, 0)))
		MakerCatalog.P_PORTAL:
			var a := MakerRules.v3(p.get("a"))
			for c in MakerRules.cells_of(p):
				var d := Vector3(c - a)
				parts.add_child(MeshKit.box(Vector3(0.16, 1.9, 0.16), PORTAL_RING, d + Vector3(-0.42, 0.95, 0)))
				parts.add_child(MeshKit.box(Vector3(0.16, 1.9, 0.16), PORTAL_RING, d + Vector3(0.42, 0.95, 0)))
				parts.add_child(MeshKit.box(Vector3(1.0, 0.16, 0.16), PORTAL_RING, d + Vector3(0, 1.9, 0)))
				parts.add_child(MeshKit.box(Vector3(0.68, 1.7, 0.06), PORTAL_GLOW, d + Vector3(0, 0.95, 0)))
		_:
			parts.add_child(MeshKit.box(Vector3(0.6, 0.6, 0.6), Color("#b0bec5"), Vector3(0, 0.3, 0)))
	return parts


## 만드는 판의 흐림이 모형: 놀이 판의 흐림이(AdvEnemy)와 같은 자리·색의 도형을 블록으로 굳힌다(눈·무늬 포함, 숫자 글자는 뺌).
static func _enemy_model(parts: Node3D, k: int, n: int) -> void:
	var holder := Node3D.new()
	var sc := 2.0 if k == MakerCatalog.P_GATE else 1.0
	holder.scale = Vector3.ONE * sc
	if k == MakerCatalog.P_GATE:
		holder.position = (Vector3(1, 0, 0) if MakerCatalog.gate_axis(n) == 1 else Vector3(0, 0, 1)) * 0.5
	for q in [[Vector3(0, 0.45, 0), 0.42], [Vector3(-0.3, 0.32, 0.05), 0.28], [Vector3(0.3, 0.34, 0.05), 0.3]]:
		holder.add_child(MeshKit.sphere(float(q[1]), AdvEnemy.GREY, q[0], 0.0, 12))
	for x in [-0.13, 0.13]:
		var e := MeshKit.sphere(0.07, AdvEnemy.EYE, Vector3(x, 0.52, 0.38), 0.0, 8)
		e.scale = Vector3(1.0, 0.55, 1.0)
		holder.add_child(e)
	match MakerCatalog.enemy_look(n):
		0:
			holder.add_child(MeshKit.box(Vector3(0.2, 0.22, 0.04), Color.WHITE, Vector3(0, 0.3, 0.44)))
		1:
			for i in 3:
				holder.add_child(MeshKit.sphere(0.05, AdvEnemy.DOT, Vector3(-0.12 + 0.12 * i, 0.72, 0.3), 1.2, 6))
		2:
			var leaf := MeshKit.sphere(0.16, AdvEnemy.LEAF, Vector3(0.12, 0.98, 0.05), 0.0, 8)
			leaf.scale = Vector3(1.0, 0.4, 0.6)
			holder.add_child(leaf)
	parts.add_child(holder)


## 거리 하나의 모형(놀이 판). 흐림이는 옆 시점과 같은 모습(AdvEnemy), 안개 공은 움직이는 "Ball".
static func build(p: Dictionary) -> Node3D:
	var k := int(p.get("k", 0))
	var n := int(p.get("n", 0))
	var root := Node3D.new()
	root.name = "Piece_%d" % k
	root.position = origin(p)
	var parts := parts_of(p)
	if parts.get_child_count() > 0 and not (k in [MakerCatalog.P_ENEMY, MakerCatalog.P_GATE, MakerCatalog.P_FOG_BALL]):
		root.add_child(BlockKit.bake_blocks(parts))
	else:
		parts.free()
	if k in [MakerCatalog.P_ENEMY, MakerCatalog.P_GATE]:
		var kinds: Array = MakerCatalog.GATE_KINDS if k == MakerCatalog.P_GATE else MakerCatalog.ENEMY_KINDS
		var kind_id := String(kinds[MakerCatalog.enemy_look(n)])
		var role := EncounterRules.GATE if k == MakerCatalog.P_GATE else EncounterRules.NORMAL
		var look := AdvEnemy.new().setup(kind_id, role, Vector2.ZERO, String(Content.adv_enemy(kind_id).get("look", "")))
		if k == MakerCatalog.P_GATE:
			var step := Vector3(1, 0, 0) if MakerCatalog.gate_axis(n) == 1 else Vector3(0, 0, 1)
			look.position = step * 0.5
		root.add_child(look)
		if k == MakerCatalog.P_ENEMY:
			root.add_child(path_dots(p, PATH_DOT))
	if k == MakerCatalog.P_FOG_BALL:
		var ball := MeshKit.sphere(BALL_R, FOG_BALL, Vector3(0, BALL_R, 0), 0.25, 14)
		ball.name = "Ball"
		ball.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(ball)
		root.add_child(path_dots(p, Color("#d8d2f0")))
	if k == MakerCatalog.P_SIGN:
		root.add_child(sign_label(n))
	return root


static func sign_label(n: int) -> Label3D:
	var t := MeshKit.text3d(String(MakerCatalog.SIGNS[clampi(n, 0, MakerCatalog.SIGNS.size() - 1)]), 26, Color("#3e2723"), Color("#fff8e1"))
	t.position = Vector3(0, 1.6, 0)
	return t


## 만드는 판의 거리 전부를 한 덩어리로(M4 성능): 굳은 도형은 한 메시로 굽고, 길 점은 멀티메시 하나, 표지판 글만 따로.
## 가장 큰 섬에 거리를 한도까지 놓아도 그리기 호출이 몇 개만 는다.
static func build_all(pieces: Array) -> Node3D:
	var root := Node3D.new()
	root.name = "MakerPieces"
	var parts := Node3D.new()
	var xs: Array = []
	var cs: Array = []
	for p in pieces:
		var k := int(p.get("k", 0))
		var sub := parts_of(p, true)
		sub.position = origin(p)
		parts.add_child(sub)
		if k in MakerCatalog.PATHS:
			var col := PATH_DOT if k == MakerCatalog.P_ENEMY else Color("#d8d2f0")
			for c in MakerRules.path_cells(p):
				xs.append(Transform3D(Basis.from_scale(Vector3(0.18, 0.04, 0.18)), Vector3(c.x + 0.5, c.y + 0.03, c.z + 0.5)))
				cs.append(col)
		if k == MakerCatalog.P_SIGN:
			var t := sign_label(int(p.get("n", 0)))
			t.position += origin(p)
			root.add_child(t)
	if parts.get_child_count() > 0:
		var baked := BlockKit.bake_blocks(parts)
		baked.name = "Baked"
		root.add_child(baked)
	else:
		parts.free()
	if not xs.is_empty():
		var dot := CylinderMesh.new()
		dot.height = 1.0
		dot.top_radius = 1.0
		dot.bottom_radius = 1.0
		var mm := MeshKit.multimesh(dot, xs, cs, false, true)
		mm.name = "PathDots"
		root.add_child(mm)
	return root


## 길 점(흐림이·안개 공이 오가는 칸)
static func path_dots(p: Dictionary, color: Color) -> Node3D:
	var a := MakerRules.v3(p.get("a"))
	var xs: Array = []
	var cs: Array = []
	for c in MakerRules.path_cells(p):
		var d: Vector3i = c - a
		xs.append(Transform3D(Basis.from_scale(Vector3(0.18, 0.04, 0.18)), Vector3(d.x, 0.03, d.z)))
		cs.append(color)
	var dot := CylinderMesh.new()
	dot.height = 1.0
	dot.top_radius = 1.0
	dot.bottom_radius = 1.0
	return MeshKit.multimesh(dot, xs, cs, false, true)
