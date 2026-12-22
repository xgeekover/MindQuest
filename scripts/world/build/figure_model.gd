class_name FigureModel
extends RefCounted
## X8 블록 친구 모양 만들기. FigureData 칸 → 겉으로 보이는 면만 그린 ArrayMesh(꼭짓점 색).
## 크기: 채운 높이가 플레이어 키(약 1.7)에 맞게. 다만 넓은 모양이 너무 커지지 않게 가로·깊이는 1.15까지.
## 블록이 레고처럼 하나하나 보이게 칸마다 색을 아주 조금씩 다르게 하고, 윗면은 밝게·옆면은 조금 어둡게 굽는다.

const TARGET_H := 1.7
const MAX_SPAN := 1.15

const _FACES := [
	[Vector3i(1, 0, 0), [Vector3(1, 0, 0), Vector3(1, 1, 0), Vector3(1, 1, 1), Vector3(1, 0, 1)], 0.86],
	[Vector3i(-1, 0, 0), [Vector3(0, 0, 1), Vector3(0, 1, 1), Vector3(0, 1, 0), Vector3(0, 0, 0)], 0.86],
	[Vector3i(0, 1, 0), [Vector3(0, 1, 0), Vector3(0, 1, 1), Vector3(1, 1, 1), Vector3(1, 1, 0)], 1.0],
	[Vector3i(0, -1, 0), [Vector3(0, 0, 1), Vector3(0, 0, 0), Vector3(1, 0, 0), Vector3(1, 0, 1)], 0.62],
	[Vector3i(0, 0, 1), [Vector3(1, 0, 1), Vector3(1, 1, 1), Vector3(0, 1, 1), Vector3(0, 0, 1)], 0.94],
	[Vector3i(0, 0, -1), [Vector3(0, 0, 0), Vector3(0, 1, 0), Vector3(1, 1, 0), Vector3(1, 0, 0)], 0.78],
]

static var _mat: StandardMaterial3D


static func material() -> StandardMaterial3D:
	if _mat == null:
		_mat = StandardMaterial3D.new()
		_mat.vertex_color_use_as_albedo = true
		_mat.roughness = 0.55
		_mat.metallic_specular = 0.35
	return _mat


## 한 칸의 크기(미터). 비었으면 0.
static func voxel_size(cells: PackedByteArray) -> float:
	var b := FigureData.bounds(cells)
	if b.is_empty():
		return 0.0
	var span: Vector3i = b["max"] - b["min"] + Vector3i.ONE
	return minf(TARGET_H / float(span.y), MAX_SPAN / float(maxi(span.x, span.z)))


## 칸 → 메시. 바닥 가운데가 원점(0,0,0), 앞이 +z. size가 0이면 voxel_size를 쓴다.
## grid_frame이면 옮기지 않고 판 좌표 그대로(칸 하나 = size)다(만들기 화면).
static func mesh(cells: PackedByteArray, size: float = 0.0, grid_frame: bool = false) -> ArrayMesh:
	var b := FigureData.bounds(cells)
	if b.is_empty():
		return null
	var s := size if size > 0.0 else voxel_size(cells)
	var lo: Vector3i = b["min"]
	var hi: Vector3i = b["max"]
	var center := Vector3.ZERO if grid_frame else Vector3((lo.x + hi.x + 1) * 0.5, lo.y, (lo.z + hi.z + 1) * 0.5)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_material(material())
	for y in range(lo.y, hi.y + 1):
		for z in range(lo.z, hi.z + 1):
			for x in range(lo.x, hi.x + 1):
				var v := int(cells[FigureData.idx(x, y, z)])
				if v == 0:
					continue
				var base := FigureData.color_of(v)
				# 칸마다 아주 조금 밝기를 바꿔 블록 경계가 보이게(체크무늬)
				var tint := 1.0 if (x + y + z) % 2 == 0 else 0.93
				for f in _FACES:
					var n: Vector3i = f[0]
					var nx := x + n.x
					var ny := y + n.y
					var nz := z + n.z
					if FigureData.inside(nx, ny, nz) and cells[FigureData.idx(nx, ny, nz)] != 0:
						continue
					var shade: float = f[2] * tint
					var col := Color(base.r * shade, base.g * shade, base.b * shade, 1.0)
					var q: Array = f[1]
					var pts: Array = []
					for c in q:
						var p: Vector3 = c
						pts.append((Vector3(x, y, z) + p - center) * s)
					st.set_normal(Vector3(n))
					st.set_color(col)
					for i in [0, 2, 1, 0, 3, 2]:
						st.add_vertex(pts[i])
	return st.commit()


## 블록 친구 노드. 이름 "Figure", 그 아래 "Mesh"(통통 뛰는 건 Mesh만 움직인다).
static func build(cells: PackedByteArray) -> Node3D:
	var root := Node3D.new()
	root.name = "Figure"
	var mi := MeshInstance3D.new()
	mi.name = "Mesh"
	mi.mesh = mesh(cells)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)
	return root
