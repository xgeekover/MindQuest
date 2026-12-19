class_name HomeKit
extends RefCounted
## 내 집 가구·바닥·벽 모델(E5). 단순 도형으로 만들고, 집에서는 BlockKit.bake_blocks(V4: 둥근 블록)로 한 메시로 굽는다(드로우콜 절약).
## 모델은 칸 크기(1m) 기준으로, 가운데가 원점이고 앞(전시면)이 +z다. 크기는 rot 0일 때 [가로 x, 세로 z].

const WALL_H := 1.25


## 아이템 → 굽기 전 모델(집에서 다른 물건과 함께 굽는다). 광장 장식은 0.8배로 줄인다.
static func parts(it: Dictionary) -> Node3D:
	var p: Dictionary = it.get("params", {})
	var col := Color(String(p.get("color", "#bdbdbd")))
	var kind := String(it.get("kind", ""))
	if kind == "decor":
		var d := MeshKit._decor_parts(String(p.get("model", "")))
		d.scale = Vector3.ONE * 0.8
		var holder := Node3D.new()
		holder.add_child(d)
		return holder
	var sz: Array = it.get("home", {}).get("size", [1, 1])
	return _model(String(p.get("model", "")), col, Vector2(float(sz[0]), float(sz[1])))


## 미리보기 그림·상점용 구운 모델
static func model(it: Dictionary) -> Node3D:
	return BlockKit.bake_blocks(parts(it))


static func _model(m: String, col: Color, size: Vector2) -> Node3D:
	var n := Node3D.new()
	var wood := Color("#8d6e4f")
	match m:
		"floor":
			n.add_child(MeshKit.box(Vector3(0.98, 0.04, 0.98), col, Vector3(0, 0.02, 0)))
		"wall":
			n.add_child(MeshKit.box(Vector3(1.0, WALL_H, 0.3), col, Vector3(0, WALL_H * 0.5, 0)))
			n.add_child(MeshKit.box(Vector3(1.02, 0.08, 0.34), col.lightened(0.25), Vector3(0, WALL_H, 0)))
		"fence":
			for x in [-0.4, 0.4]:
				n.add_child(MeshKit.box(Vector3(0.12, 1.0, 0.12), col, Vector3(x, 0.5, 0)))
			for y in [0.35, 0.75]:
				n.add_child(MeshKit.box(Vector3(1.0, 0.1, 0.06), col.lightened(0.1), Vector3(0, y, 0)))
		"bed":
			n.add_child(MeshKit.box(Vector3(0.95, 0.35, 1.9), wood, Vector3(0, 0.18, 0)))
			n.add_child(MeshKit.box(Vector3(0.9, 0.16, 1.4), col, Vector3(0, 0.43, 0.22)))
			n.add_child(MeshKit.box(Vector3(0.7, 0.14, 0.32), Color("#fafafa"), Vector3(0, 0.45, -0.7)))
			n.add_child(MeshKit.box(Vector3(0.95, 0.7, 0.1), wood, Vector3(0, 0.35, -0.92)))
		"desk":
			n.add_child(MeshKit.box(Vector3(1.8, 0.08, 0.8), col, Vector3(0, 0.72, 0)))
			for x in [-0.8, 0.8]:
				n.add_child(MeshKit.box(Vector3(0.1, 0.7, 0.7), col.darkened(0.2), Vector3(x, 0.35, 0)))
			n.add_child(MeshKit.box(Vector3(0.36, 0.05, 0.26), Color("#fafafa"), Vector3(-0.35, 0.79, 0.05)))
			n.add_child(MeshKit.cylinder(0.05, 0.16, Color("#e53935"), Vector3(0.5, 0.84, -0.1), -1.0, 8))
		"chair":
			n.add_child(MeshKit.box(Vector3(0.55, 0.08, 0.55), col, Vector3(0, 0.45, 0)))
			n.add_child(MeshKit.box(Vector3(0.55, 0.5, 0.08), col, Vector3(0, 0.72, -0.24)))
			for x in [-0.22, 0.22]:
				for z in [-0.22, 0.22]:
					n.add_child(MeshKit.box(Vector3(0.06, 0.45, 0.06), wood, Vector3(x, 0.22, z)))
		"bookshelf":
			n.add_child(MeshKit.box(Vector3(1.8, 1.6, 0.4), col, Vector3(0, 0.8, -0.25)))
			var bcols := [Color("#e53935"), Color("#1e88e5"), Color("#43a047"), Color("#fdd835"), Color("#8e24aa")]
			for shelf in 3:
				for i in 6:
					n.add_child(MeshKit.box(Vector3(0.18, 0.36, 0.28), bcols[(i + shelf) % bcols.size()],
							Vector3(-0.65 + i * 0.26, 0.3 + shelf * 0.5, -0.12)))
		"sofa":
			n.add_child(MeshKit.box(Vector3(1.8, 0.4, 0.8), col, Vector3(0, 0.25, 0)))
			n.add_child(MeshKit.box(Vector3(1.8, 0.55, 0.2), col.darkened(0.12), Vector3(0, 0.6, -0.32)))
			for x in [-0.85, 0.85]:
				n.add_child(MeshKit.box(Vector3(0.16, 0.6, 0.8), col.darkened(0.12), Vector3(x, 0.32, 0)))
		"table":
			n.add_child(MeshKit.cylinder(0.45, 0.06, col, Vector3(0, 0.62, 0), -1.0, 16))
			n.add_child(MeshKit.cylinder(0.06, 0.6, wood, Vector3(0, 0.3, 0), -1.0, 8))
			n.add_child(MeshKit.cylinder(0.25, 0.04, wood, Vector3(0, 0.02, 0), -1.0, 12))
		"plant":
			n.add_child(MeshKit.cylinder(0.22, 0.4, Color("#d4734f"), Vector3(0, 0.2, 0), 0.28, 10))
			n.add_child(MeshKit.sphere(0.32, col, Vector3(0, 0.65, 0), 0.0, 10))
			n.add_child(MeshKit.sphere(0.22, col.lightened(0.15), Vector3(0.12, 0.9, 0.05), 0.0, 8))
		"standlamp":
			n.add_child(MeshKit.cylinder(0.2, 0.05, Color("#455a64"), Vector3(0, 0.03, 0), -1.0, 12))
			n.add_child(MeshKit.cylinder(0.03, 1.3, Color("#455a64"), Vector3(0, 0.68, 0), -1.0, 6))
			n.add_child(MeshKit.cylinder(0.28, 0.32, col, Vector3(0, 1.4, 0), 0.16, 12, 0.6))
		"rug":
			n.add_child(MeshKit.cylinder(minf(size.x, size.y) * 0.47, 0.03, col, Vector3(0, 0.015, 0), -1.0, 24))
			n.add_child(MeshKit.cylinder(minf(size.x, size.y) * 0.3, 0.035, col.lightened(0.25), Vector3(0, 0.02, 0), -1.0, 24))
		"frame":
			# 이젤 위 액자. 그림은 HomeRegion이 앞면(+z)에 붙인다.
			n.add_child(MeshKit.box(Vector3(0.06, 1.3, 0.06), wood, Vector3(-0.3, 0.65, -0.1)))
			n.add_child(MeshKit.box(Vector3(0.06, 1.3, 0.06), wood, Vector3(0.3, 0.65, -0.1)))
			n.add_child(MeshKit.box(Vector3(0.06, 1.2, 0.06), wood, Vector3(0, 0.6, -0.35)))
			n.add_child(MeshKit.box(Vector3(0.86, 0.66, 0.05), col, Vector3(0, 1.05, 0)))
			n.add_child(MeshKit.box(Vector3(0.74, 0.54, 0.02), Color("#fafafa"), Vector3(0, 1.05, 0.03)))
		"musicbox":
			n.add_child(MeshKit.box(Vector3(0.6, 0.4, 0.45), col, Vector3(0, 0.45, 0)))
			n.add_child(MeshKit.box(Vector3(0.62, 0.06, 0.47), col.darkened(0.2), Vector3(0, 0.68, 0)))
			n.add_child(MeshKit.box(Vector3(0.7, 0.25, 0.55), wood, Vector3(0, 0.12, 0)))
			n.add_child(MeshKit.cylinder(0.05, 0.2, Color("#fafafa"), Vector3(0.2, 0.8, 0), -1.0, 8))
			for i in 3:
				n.add_child(MeshKit.box(Vector3(0.06, 0.05, 0.02), Color("#2b2b3a"), Vector3(-0.15 + i * 0.12, 0.5, 0.235)))
		"projector":
			n.add_child(MeshKit.box(Vector3(0.12, 0.7, 0.12), Color("#455a64"), Vector3(0, 0.35, 0)))
			n.add_child(MeshKit.box(Vector3(0.5, 0.3, 0.4), col, Vector3(0, 0.85, 0)))
			n.add_child(MeshKit.cylinder(0.1, 0.18, Color("#263238"), Vector3(0, 0.85, 0.26), -1.0, 10))
			n.get_child(n.get_child_count() - 1).rotation_degrees = Vector3(90, 0, 0)
			n.add_child(MeshKit.cylinder(0.12, 0.06, Color("#b0bec5"), Vector3(-0.12, 1.06, 0), -1.0, 10))
			n.add_child(MeshKit.cylinder(0.12, 0.06, Color("#b0bec5"), Vector3(0.12, 1.06, 0), -1.0, 10))
		"globe":
			n.add_child(MeshKit.cylinder(0.2, 0.06, wood, Vector3(0, 0.6, 0), -1.0, 12))
			n.add_child(MeshKit.box(Vector3(0.5, 0.6, 0.5), wood.lightened(0.1), Vector3(0, 0.3, 0)))
			n.add_child(MeshKit.sphere(0.28, col, Vector3(0, 0.95, 0), 0.0, 14))
			n.add_child(MeshKit.sphere(0.14, Color("#66bb6a"), Vector3(0.12, 1.02, 0.18), 0.0, 8))
		"microscope":
			n.add_child(MeshKit.box(Vector3(0.5, 0.6, 0.5), wood.lightened(0.1), Vector3(0, 0.3, 0)))
			n.add_child(MeshKit.box(Vector3(0.3, 0.06, 0.24), col.darkened(0.2), Vector3(0, 0.63, 0)))
			n.add_child(MeshKit.box(Vector3(0.06, 0.4, 0.06), col, Vector3(0, 0.85, -0.08)))
			var tube := MeshKit.cylinder(0.05, 0.36, col, Vector3(0, 1.0, 0.02), -1.0, 8)
			tube.rotation_degrees = Vector3(25, 0, 0)
			n.add_child(tube)
		"robot":
			n.add_child(MeshKit.box(Vector3(0.4, 0.45, 0.3), col, Vector3(0, 0.45, 0)))
			n.add_child(MeshKit.box(Vector3(0.3, 0.26, 0.26), col.lightened(0.15), Vector3(0, 0.82, 0)))
			n.add_child(MeshKit.sphere(0.04, Color("#4fc3f7"), Vector3(-0.07, 0.84, 0.14), 1.2, 8))
			n.add_child(MeshKit.sphere(0.04, Color("#4fc3f7"), Vector3(0.07, 0.84, 0.14), 1.2, 8))
			for x in [-0.12, 0.12]:
				n.add_child(MeshKit.box(Vector3(0.1, 0.24, 0.12), col.darkened(0.2), Vector3(x, 0.12, 0)))
		_:
			n.add_child(MeshKit.box(Vector3(size.x * 0.8, 0.6, size.y * 0.8), col, Vector3(0, 0.3, 0)))
	return n
