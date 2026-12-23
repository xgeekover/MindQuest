class_name SnowflakeMesh
extends RefCounted
## 3.8.1 눈 결정 3D 모양. 열두 방향으로 펼친 획(SnowflakeMath.expand)을 얼음 막대로 바꾼다.
## 획 하나 = 마름모 단면(위·옆·아래 모서리)을 가진 관. 면마다 따로 빛을 받아 깎은 얼음처럼 반짝인다.
## 가운데에는 늘 육각 얼음판이 있어서 아무것도 그리지 않아도 작은 결정 씨앗이 보인다.
## 모든 획을 메시 하나로 묶는다(그리기 호출 1~2번).

const RADIUS := 1.6          # 그림 반지름 → 3D 반지름
const MIN_HALF := 0.035      # 가장 가는 막대 반폭


## strokes: [{points: PackedVector2Array, color: Color, width: float}] (캔버스 좌표)
## center: 캔버스 가운데, px_radius: 캔버스에서 결정 반지름(px)
static func build(strokes: Array, center: Vector2, px_radius: float) -> Node3D:
	var root := Node3D.new()
	root.name = "Snowflake"
	root.add_child(_seed())
	var mesh := build_mesh(strokes, center, px_radius)
	if mesh:
		var mi := MeshInstance3D.new()
		mi.name = "Ice"
		mi.mesh = mesh
		mi.material_override = ice_material()
		root.add_child(mi)
	return root


static func to3d(p: Vector2, center: Vector2, k: float) -> Vector3:
	var d := (p - center) * k
	return Vector3(d.x, -d.y, 0.0)


static func build_mesh(strokes: Array, center: Vector2, px_radius: float) -> ArrayMesh:
	var k := RADIUS / maxf(1.0, px_radius)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var any := false
	for s in strokes:
		var pts: PackedVector2Array = s["points"]
		if pts.size() < 2:
			continue
		var col: Color = Color(s.get("color", Color("#4fc3f7"))).lightened(0.18)
		var half := maxf(MIN_HALF, float(s.get("width", 8.0)) * k * 0.5)
		var thick := half * 0.9
		var rings: Array = []
		for i in pts.size():
			var a := pts[maxi(0, i - 1)]
			var b := pts[mini(pts.size() - 1, i + 1)]
			var tan := (b - a)
			if tan.length() < 0.001:
				tan = Vector2.RIGHT
			tan = tan.normalized()
			var perp := Vector2(-tan.y, tan.x)
			var c := to3d(pts[i], center, k)
			var pv := Vector3(perp.x, -perp.y, 0.0)
			# 끝으로 갈수록 살짝 가늘어진다(얼음 가지 끝)
			var taper := 1.0 if i < pts.size() - 1 else 0.45
			rings.append([c + pv * half * taper, c + Vector3(0, 0, thick * taper), c - pv * half * taper, c - Vector3(0, 0, thick * taper)])
		for i in rings.size() - 1:
			var r0: Array = rings[i]
			var r1: Array = rings[i + 1]
			for f in 4:
				var g := (f + 1) % 4
				_quad(st, r0[f], r1[f], r1[g], r0[g], col)
		# 처음 끝 뚜껑
		var r_first: Array = rings[0]
		_tri(st, r_first[0], r_first[1], r_first[2], col)
		_tri(st, r_first[0], r_first[2], r_first[3], col)
		any = true
	if not any:
		return null
	return st.commit()


static func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color) -> void:
	_tri(st, a, b, c, col)
	_tri(st, a, c, d, col)


## 면마다 자기 법선(깎은 면)
static func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, col: Color) -> void:
	var n := (b - a).cross(c - a)
	if n.length() < 0.000001:
		return
	n = n.normalized()
	# 바깥(가운데 면에서 먼 쪽)을 보게 한다
	var mid := (a + b + c) / 3.0
	if n.z * mid.z < 0.0 and absf(mid.z) > 0.0001:
		n = -n
		var t := b
		b = c
		c = t
	for v in [a, b, c]:
		st.set_color(col)
		st.set_normal(n)
		st.add_vertex(v)


static var _ice: StandardMaterial3D


static func ice_material() -> StandardMaterial3D:
	if _ice:
		return _ice
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.albedo_color = Color(1, 1, 1)
	m.roughness = 0.12
	m.metallic = 0.35
	m.metallic_specular = 0.9
	m.rim_enabled = true
	m.rim = 0.7
	m.rim_tint = 0.3
	m.emission_enabled = true
	m.emission = Color("#9fdcff")
	m.emission_energy_multiplier = 0.18
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	_ice = m
	return m


## 가운데 육각 얼음판(씨앗)
static func _seed() -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = "Seed"
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.2
	cyl.bottom_radius = 0.2
	cyl.height = 0.05
	cyl.radial_segments = 6
	cyl.rings = 1
	mi.mesh = cyl
	var m := ice_material().duplicate() as StandardMaterial3D
	m.vertex_color_use_as_albedo = false
	m.albedo_color = Color("#d8f1ff")
	mi.material_override = m
	mi.rotation_degrees.x = 90.0
	return mi
