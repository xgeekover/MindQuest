class_name BlockKit
extends RefCounted
## 둥근 블록 도우미 (그래픽 개편 V1, ADR-019, docs/visual/01·04).
## - 모서리 둥근 상자 메시를 (크기, 모서리, 위쪽 좁힘, 나눔 수)별로 한 번만 만들어 공유한다.
## - 굽기(MeshKit.bake) 뒤 플라스틱 광택 재질로 바꾼다(MeshKit의 굽기 재질은 거칠기 0.85라 광택이 없다).
## - 나눔 수는 그래픽 품질 설정이 정한다(낮음 2 · 보통 3 · 높음 4). Settings가 apply_quality로 알려 준다.

const SEGS_BY_QUALITY := [2, 3, 4]
const PLASTIC_ROUGH := 0.42
const PLASTIC_SPEC := 0.55

static var segs := 3
static var _meshes := {}
static var _plastic_vc: StandardMaterial3D
static var _plastic_mats := {}


## 그래픽 품질(0 낮음 · 1 보통 · 2 높음)에 맞춰 나눔 수를 정한다. 이미 만든 메시는 다음에 만드는 모델부터 바뀐다.
static func apply_quality(quality: int) -> void:
	segs = int(SEGS_BY_QUALITY[clampi(quality, 0, SEGS_BY_QUALITY.size() - 1)])


## 작은 조각은 덜 나눠도 화면에서 같아 보인다(삼각형 예산 VP-03). 가장 긴 변 기준.
static func auto_seg(size: Vector3) -> int:
	var m := maxf(size.x, maxf(size.y, size.z))
	if m < 0.12:
		return maxi(1, segs - 2)
	if m < 0.25:
		return maxi(1, segs - 1)
	return segs


## 둥근 상자 메시. seg를 주지 않으면 크기에 맞춰 정한다(auto_seg). taper는 위쪽 가로·깊이 배율(1이면 곧은 상자, 1보다 작으면 위가 좁다).
static func rbox_mesh(size: Vector3, r: float, taper: float = 1.0, seg: int = -1) -> ArrayMesh:
	if seg < 0:
		seg = auto_seg(size)
	var key := "%.3f|%.3f|%.3f|%.3f|%.3f|%d" % [size.x, size.y, size.z, r, taper, seg]
	if _meshes.has(key):
		return _meshes[key]
	var bm := BoxMesh.new()
	bm.size = Vector3(2, 2, 2)
	bm.subdivide_width = seg
	bm.subdivide_height = seg
	bm.subdivide_depth = seg
	var arr: Array = bm.get_mesh_arrays()
	var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var norms: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	var h := size * 0.5
	r = minf(r, minf(h.x, minf(h.y, h.z)) * 0.95)
	var inner := h - Vector3(r, r, r)
	for i in verts.size():
		var u := verts[i]
		var p := u * h
		var c := p.clamp(-inner, inner)
		var d := p - c
		var n := d.normalized() if d.length() > 0.00001 else norms[i]
		var q := c + n * r
		var k := lerpf(1.0, taper, (u.y + 1.0) * 0.5)
		q.x *= k
		q.z *= k
		verts[i] = q
		norms[i] = n
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = norms
	arr[Mesh.ARRAY_TANGENT] = null
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	_meshes[key] = m
	return m


## 플라스틱 단색 재질(굽지 않고 따로 그릴 때). 굽기에는 색만 쓰인다.
static func plastic(color: Color) -> StandardMaterial3D:
	var key := color.to_html()
	if _plastic_mats.has(key):
		return _plastic_mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = PLASTIC_ROUGH
	m.metallic_specular = PLASTIC_SPEC
	_plastic_mats[key] = m
	return m


## 굽은 메시용 플라스틱 재질(꼭짓점 색)
static func plastic_vc() -> StandardMaterial3D:
	if _plastic_vc == null:
		var m := StandardMaterial3D.new()
		m.vertex_color_use_as_albedo = true
		m.vertex_color_is_srgb = true
		m.albedo_color = Color.WHITE
		m.roughness = PLASTIC_ROUGH
		m.metallic_specular = PLASTIC_SPEC
		_plastic_vc = m
	return _plastic_vc


## 블록 하나를 parent에 붙인다. rot는 도 단위.
static func rb(parent: Node3D, size: Vector3, color: Color, pos: Vector3, r: float = 0.06,
		rot := Vector3.ZERO, taper := 1.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = rbox_mesh(size, r, taper)
	mi.material_override = plastic(color)
	mi.position = pos
	mi.rotation_degrees = rot
	parent.add_child(mi)
	return mi


## MeshKit.bake와 같고, 굽은 몸에 플라스틱 광택 재질을 입힌다.
static func bake(root: Node3D) -> Node3D:
	var out := MeshKit.bake(root)
	var b := out.get_node_or_null("Baked") as MeshInstance3D
	if b:
		b.material_override = plastic_vc()
	return out


# ================================================================ V3 배경 블록 (docs/visual/03)

static var _edge_meshes := {}
static var _glow_mat: ShaderMaterial
static var _tile_meshes := {}


## 큰 블록용 둥근 상자. rbox_mesh는 면 전체를 고르게 나눠 큰 면이 베개처럼 둥글게 보이므로,
## 여기서는 나눔 점을 가장자리 띠(폭 r)로 모아 면 가운데는 평평하고 모서리만 둥글게 만든다.
## s는 홀수(3 = 모서리 한 칸, 5 = 두 칸). taper는 위쪽 가로·깊이 배율.
static func edge_box_mesh(size: Vector3, r: float, taper: float = 1.0, s: int = -1) -> ArrayMesh:
	if s < 0:
		s = 3   # 모서리 띠 한 칸(삼각형 108개). 이 크기에서는 5칸과 화면 차이가 거의 없다(V3 캡처)
	var key := "%.3f|%.3f|%.3f|%.3f|%.3f|%d" % [size.x, size.y, size.z, r, taper, s]
	if _edge_meshes.has(key):
		return _edge_meshes[key]
	var bm := BoxMesh.new()
	bm.size = Vector3(2, 2, 2)
	bm.subdivide_width = s - 1
	bm.subdivide_height = s - 1
	bm.subdivide_depth = s - 1
	var arr: Array = bm.get_mesh_arrays()
	var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var norms: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	var h := size * 0.5
	r = minf(r, minf(h.x, minf(h.y, h.z)) * 0.9)
	var inner := h - Vector3(r, r, r)
	var first := 1.0 / float(s)   # 가운데에서 가장 가까운 나눔 점(홀수 s)
	for i in verts.size():
		var u := verts[i]
		var p := Vector3.ZERO
		for ax in 3:
			var t := absf(u[ax])
			var hh: float = h[ax]
			var tp: float
			if t <= first + 0.0001:
				tp = t / first * (hh - r)
			else:
				tp = (hh - r) + r * (t - first) / (1.0 - first)
			p[ax] = signf(u[ax]) * tp
		var c := p.clamp(-inner, inner)
		var d := p - c
		var n := d.normalized() if d.length() > 0.00001 else norms[i]
		var q := c + n * r
		var k := lerpf(1.0, taper, (u.y + 1.0) * 0.5)
		q.x *= k
		q.z *= k
		verts[i] = q
		norms[i] = n
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = norms
	arr[Mesh.ARRAY_TANGENT] = null
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	_edge_meshes[key] = m
	return m


## 바닥 타일(위가 y=0). 윗면 + 둥근 모서리 띠 + 옆면만 있고 바닥 면은 없다(삼각형 22개).
static func tile_mesh(w: float, height: float = 0.4, bevel: float = 0.1) -> ArrayMesh:
	var key := "%.3f|%.3f|%.3f" % [w, height, bevel]
	if _tile_meshes.has(key):
		return _tile_meshes[key]
	var a := w * 0.5
	var b := a - bevel
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var idx := PackedInt32Array()
	var add := func(p: Vector3, nn: Vector3) -> int:
		v.append(p)
		n.append(nn)
		return v.size() - 1
	# 윗면
	var t0: int = add.call(Vector3(-b, 0, -b), Vector3.UP)
	var t1: int = add.call(Vector3(b, 0, -b), Vector3.UP)
	var t2: int = add.call(Vector3(b, 0, b), Vector3.UP)
	var t3: int = add.call(Vector3(-b, 0, b), Vector3.UP)
	idx.append_array([t0, t1, t2, t0, t2, t3])
	# 네 변: 모서리 띠(안쪽 위 → 바깥 아래) + 옆면
	var dirs := [Vector3(0, 0, 1), Vector3(1, 0, 0), Vector3(0, 0, -1), Vector3(-1, 0, 0)]
	var outer_first: Array = []
	var outer_last: Array = []
	for e in 4:
		var d: Vector3 = dirs[e]
		var side := Vector3(-d.z, 0, d.x)   # 변을 따라가는 방향
		var i0: int = add.call(d * b - side * b, Vector3.UP)
		var i1: int = add.call(d * b + side * b, Vector3.UP)
		var o0: int = add.call(d * a - side * b + Vector3(0, -bevel, 0), d)
		var o1: int = add.call(d * a + side * b + Vector3(0, -bevel, 0), d)
		idx.append_array([i0, o0, o1, i0, o1, i1])
		var s0: int = add.call(d * a - side * b + Vector3(0, -bevel, 0), d)
		var s1: int = add.call(d * a + side * b + Vector3(0, -bevel, 0), d)
		var s2: int = add.call(d * a + side * b + Vector3(0, -height, 0), d)
		var s3: int = add.call(d * a - side * b + Vector3(0, -height, 0), d)
		idx.append_array([s0, s3, s2, s0, s2, s1])
		outer_first.append(o0)
		outer_last.append(o1)
	# 모서리 네 곳(띠 사이 작은 삼각형)
	var corners := [[t3, 3, 0], [t2, 0, 1], [t1, 1, 2], [t0, 2, 3]]
	for c in corners:
		var top := int(c[0])
		idx.append_array([top, int(outer_last[int(c[1])]), int(outer_first[int(c[2])])])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = n
	arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	_tile_meshes[key] = m
	return m


## 꼭짓점 색 + 빛 세기(UV.x) 재질. 굽은 블록 덩어리(bake_blocks)와 MultiMesh가 함께 쓴다.
static func plastic_glow_vc() -> ShaderMaterial:
	if _glow_mat == null:
		_glow_mat = ShaderMaterial.new()
		_glow_mat.shader = load("res://assets/shaders/block_plastic.gdshader")
	return _glow_mat


## 둥근 블록 한 조각(굽기 전 부품). MeshKit.box와 같은 자리에 쓰면 bake_blocks가 그대로 굽는다.
static func box(size: Vector3, color: Color, pos: Vector3 = Vector3.ZERO, emission: float = 0.0, r: float = -1.0, taper: float = 1.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	if r < 0.0:
		r = clampf(minf(size.x, minf(size.y, size.z)) * 0.22, 0.012, 0.12)
	mi.mesh = edge_box_mesh(size, r, taper)
	mi.material_override = MeshKit.mat(color, emission)
	mi.position = pos
	return mi


## 블록 꽃 한 무더기(굽기 전 부품). 줄기 6 + 꽃잎 블록 6.
static func flowers(pos: Vector3, colors: Array) -> Node3D:
	var n := Node3D.new()
	n.position = pos
	for i in 6:
		var a := TAU * float(i) / 6.0
		var p := Vector3(cos(a) * 0.5, 0.0, sin(a) * 0.5)
		n.add_child(box(Vector3(0.07, 0.36, 0.07), Color("#4caf50"), p + Vector3(0, 0.18, 0)))
		n.add_child(box(Vector3(0.24, 0.2, 0.24), colors[i % colors.size()], p + Vector3(0, 0.42, 0)))
	return n


## 단순 도형(MeshKit의 상자·공·원기둥·원뿔·지붕·고리)으로 만든 모형을 둥근 블록으로 바꿔 한 메시로 굽는다.
## - 상자 → 모서리 둥근 상자, 공 → 많이 둥근 블록, 원기둥 → 네모 기둥(얇으면 네모 판), 원뿔·큰 지붕 → 층층이 쌓은 블록,
##   고리 → 네모 테두리.
## - 빛나는 조각도 같은 메시에 넣어(빛 세기는 UV.x) 모형 하나를 한 번에 그린다. 투명한 조각만 따로 남는다.
## - 이미 구운 메시(꼭짓점 색)는 그대로 붙인다. 글자(Label3D)는 버린다(MeshKit.bake와 같음).
static func bake_blocks(root: Node3D) -> Node3D:
	var out := Node3D.new()
	out.transform = root.transform
	var acc := {"v": PackedVector3Array(), "n": PackedVector3Array(), "c": PackedColorArray(),
		"u": PackedVector2Array(), "i": PackedInt32Array()}
	_blocks_walk(root, Transform3D.IDENTITY, out, acc)
	if acc["v"].size() > 0:
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = acc["v"]
		arr[Mesh.ARRAY_NORMAL] = acc["n"]
		arr[Mesh.ARRAY_COLOR] = acc["c"]
		arr[Mesh.ARRAY_TEX_UV] = acc["u"]
		arr[Mesh.ARRAY_INDEX] = acc["i"]
		var am := ArrayMesh.new()
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		var mi := MeshInstance3D.new()
		mi.mesh = am
		mi.material_override = plastic_glow_vc()
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.name = "Baked"
		out.add_child(mi)
		out.move_child(mi, 0)
	root.free()
	return out


static func _blocks_walk(node: Node, xf: Transform3D, out: Node3D, acc: Dictionary) -> void:
	for ch in node.get_children():
		if not (ch is Node3D):
			continue
		var cxf: Transform3D = xf * (ch as Node3D).transform
		if ch is MeshInstance3D:
			var mi := ch as MeshInstance3D
			var m := mi.material_override as BaseMaterial3D
			var opaque := m != null and m.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED \
				and mi.mesh != null and mi.mesh.get_surface_count() == 1
			if opaque:
				var em := m.emission_energy_multiplier if m.emission_enabled else 0.0
				var own := m.vertex_color_use_as_albedo
				for piece in _blockify(mi.mesh):
					_append(piece[0], cxf * (piece[1] as Transform3D), m.albedo_color, em, own, acc)
			elif mi.material_override == _glow_mat and _glow_mat != null:
				_append(mi.mesh, cxf, Color.WHITE, 0.0, true, acc)
			else:
				var keep := MeshInstance3D.new()
				keep.mesh = mi.mesh
				keep.material_override = mi.material_override
				keep.cast_shadow = mi.cast_shadow
				keep.transform = cxf
				keep.name = mi.name
				out.add_child(keep)
		if ch.get_child_count() > 0:
			_blocks_walk(ch, cxf, out, acc)


## 도형 메시 하나를 [메시, 놓을 자리] 목록으로 바꾼다.
static func _blockify(mesh: Mesh) -> Array:
	if mesh is BoxMesh:
		var s: Vector3 = (mesh as BoxMesh).size
		var r := clampf(minf(s.x, minf(s.y, s.z)) * 0.22, 0.012, 0.12)
		return [[edge_box_mesh(s, r), Transform3D.IDENTITY]]
	if mesh is SphereMesh:
		var sp := mesh as SphereMesh
		if sp.radius >= 1.4:   # 큰 공(관측 돔 등) → 층층이 쌓은 블록 공
			var out_s: Array = []
			var fac := [0.55, 0.86, 1.0, 0.86, 0.55]
			var lh := sp.height / 5.0
			for k in 5:
				var w: float = sp.radius * 1.9 * fac[k]
				out_s.append([edge_box_mesh(Vector3(w, lh, w), minf(w, lh) * 0.25),
					Transform3D(Basis.IDENTITY, Vector3(0, -sp.height * 0.5 + lh * (k + 0.5), 0))])
			return out_s
		var side := sp.radius * 1.72
		var hgt := sp.height * 0.86
		return [[edge_box_mesh(Vector3(side, hgt, side), minf(side, hgt) * 0.3), Transform3D.IDENTITY]]
	if mesh is CylinderMesh:
		var cy := mesh as CylinderMesh
		var rb := cy.bottom_radius
		var rt := cy.top_radius
		var hh := cy.height
		var rmax := maxf(rb, rt)
		if rt < rb * 0.35 and hh >= 0.8 and rb >= 0.45:
			return _steps(rb * 1.8, hh, 3)   # 큰 원뿔 → 층층 블록
		var side_b := rmax * 1.78
		var taper := (rt / rb) if rb > 0.0001 else 1.0
		taper = clampf(taper, 0.15, 2.0) if rb >= rt else 1.0
		var r := clampf(minf(side_b, hh) * 0.22, 0.012, 0.12)
		return [[edge_box_mesh(Vector3(side_b, hh, side_b), r, taper if rb >= rt else 1.0), Transform3D.IDENTITY]]
	if mesh is PrismMesh:
		var ps: Vector3 = (mesh as PrismMesh).size
		if ps.y >= 0.8 and ps.x >= 2.0:
			return _gable(ps, 3)
		return [[edge_box_mesh(ps, clampf(minf(ps.x, minf(ps.y, ps.z)) * 0.2, 0.01, 0.08), 0.25), Transform3D.IDENTITY]]
	if mesh is TorusMesh:
		var to := mesh as TorusMesh
		var th := maxf(0.04, to.outer_radius - to.inner_radius)
		var mid := (to.outer_radius + to.inner_radius) * 0.5
		var span := mid * 1.8 + th
		var out: Array = []
		var bar := edge_box_mesh(Vector3(span, th, th), th * 0.25)
		for k in 4:
			var basis := Basis(Vector3.UP, PI * 0.5 * k)
			out.append([bar, Transform3D(basis, basis * Vector3(0, 0, mid * 0.9))])
		return out
	return [[mesh, Transform3D.IDENTITY]]   # 이미 구운 메시 등은 그대로


## 층층 블록(원뿔·뾰족 지붕 대신): 아래가 넓고 위로 갈수록 좁다.
static func _steps(width: float, height: float, n: int) -> Array:
	var out: Array = []
	var lh := height / float(n)
	for k in n:
		var w := width * (1.0 - float(k) / float(n) * 0.78)
		var y := -height * 0.5 + lh * (k + 0.5)
		out.append([edge_box_mesh(Vector3(w, lh, w), minf(w, lh) * 0.2), Transform3D(Basis.IDENTITY, Vector3(0, y, 0))])
	return out


## 박공지붕(PrismMesh: x 방향 폭, z 방향 길이) → 층층이 좁아지는 블록 지붕.
static func _gable(size: Vector3, n: int) -> Array:
	var out: Array = []
	var lh := size.y / float(n)
	for k in n:
		var w := size.x * (1.0 - float(k) / float(n) * 0.82)
		var y := -size.y * 0.5 + lh * (k + 0.5)
		out.append([edge_box_mesh(Vector3(w, lh, size.z), minf(w, lh) * 0.2), Transform3D(Basis.IDENTITY, Vector3(0, y, 0))])
	return out


static func _append(mesh: Mesh, xf: Transform3D, color: Color, emission: float, own_colors: bool, acc: Dictionary) -> void:
	var a := mesh.surface_get_arrays(0)
	var src_c: PackedColorArray = a[Mesh.ARRAY_COLOR] if own_colors and a[Mesh.ARRAY_COLOR] != null else PackedColorArray()
	var src_u: PackedVector2Array = a[Mesh.ARRAY_TEX_UV] if own_colors and a[Mesh.ARRAY_TEX_UV] != null else PackedVector2Array()
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL] if a[Mesh.ARRAY_NORMAL] != null else PackedVector3Array()
	var base: int = acc["v"].size()
	var nb := xf.basis.inverse().transposed()
	var vv: PackedVector3Array = acc["v"]
	var nn: PackedVector3Array = acc["n"]
	var cc: PackedColorArray = acc["c"]
	var uu: PackedVector2Array = acc["u"]
	var ii: PackedInt32Array = acc["i"]
	var uv := Vector2(emission, 0)
	for k in v.size():
		vv.append(xf * v[k])
		nn.append((nb * n[k]).normalized() if k < n.size() else Vector3.UP)
		cc.append(src_c[k] * color if k < src_c.size() else color)
		uu.append(src_u[k] if k < src_u.size() else uv)
	if a[Mesh.ARRAY_INDEX] != null:
		for k in (a[Mesh.ARRAY_INDEX] as PackedInt32Array):
			ii.append(base + k)
	else:
		for k in v.size():
			ii.append(base + k)
	acc["v"] = vv
	acc["n"] = nn
	acc["c"] = cc
	acc["u"] = uu
	acc["i"] = ii
