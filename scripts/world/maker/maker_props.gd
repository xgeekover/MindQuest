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


static func origin(p: Dictionary) -> Vector3:
	var a := MakerRules.v3(p.get("a"))
	return Vector3(a.x + 0.5, a.y, a.z + 0.5)


## 거리 하나의 모형(만드는 판). 흐림이는 옆 시점과 같은 모습(AdvEnemy).
static func build(p: Dictionary) -> Node3D:
	var k := int(p.get("k", 0))
	var n := int(p.get("n", 0))
	var root := Node3D.new()
	root.name = "Piece_%d" % k
	root.position = origin(p)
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
			pass
		_:
			parts.add_child(MeshKit.box(Vector3(0.6, 0.6, 0.6), Color("#b0bec5"), Vector3(0, 0.3, 0)))
	if parts.get_child_count() > 0:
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
			var a := MakerRules.v3(p.get("a"))
			var xs: Array = []
			var cs: Array = []
			for c in MakerRules.path_cells(p):
				var d: Vector3i = c - a
				xs.append(Transform3D(Basis.from_scale(Vector3(0.18, 0.04, 0.18)), Vector3(d.x, 0.03, d.z)))
				cs.append(PATH_DOT)
			var dot := CylinderMesh.new()
			dot.height = 1.0
			dot.top_radius = 1.0
			dot.bottom_radius = 1.0
			root.add_child(MeshKit.multimesh(dot, xs, cs, false, true))
	if k == MakerCatalog.P_SIGN:
		var t := MeshKit.text3d(String(MakerCatalog.SIGNS[clampi(n, 0, MakerCatalog.SIGNS.size() - 1)]), 26, Color("#3e2723"), Color("#fff8e1"))
		t.position = Vector3(0, 1.6, 0)
		root.add_child(t)
	return root
