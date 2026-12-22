class_name MeshKit
extends RefCounted
## 단순 도형으로 3D 소품을 만드는 도우미. 외부 모델 파일 없이 코드로 마을을 짓는다(라이선스·용량 부담 없음).

static var _mats := {}


static func mat(color: Color, emission: float = 0.0, rough: float = 0.85) -> StandardMaterial3D:
	var key := "%s|%.2f|%.2f" % [color.to_html(), emission, rough]
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	if color.a < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if emission > 0.0:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = emission
	_mats[key] = m
	return m


static func _inst(mesh: Mesh, color: Color, pos: Vector3, emission: float = 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat(color, emission)
	mi.position = pos
	return mi


## Q6: 섬 아래 넓은 바다 판(섬이 빈 하늘에 떠 보이지 않게). 그림자는 만들지 않는다.
const SEA := Color("#5aaee0")


static func sea_plane(center: Vector3, size: float = 600.0) -> MeshInstance3D:
	var m := PlaneMesh.new()
	m.size = Vector2(size, size)
	var mi := _inst(m, SEA, center)
	mi.name = "Sea"
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


static func box(size: Vector3, color: Color, pos: Vector3 = Vector3.ZERO, emission: float = 0.0) -> MeshInstance3D:
	var m := BoxMesh.new()
	m.size = size
	return _inst(m, color, pos, emission)


static func sphere(radius: float, color: Color, pos: Vector3 = Vector3.ZERO, emission: float = 0.0, segs: int = 16) -> MeshInstance3D:
	var m := SphereMesh.new()
	m.radius = radius
	m.height = radius * 2.0
	m.radial_segments = segs
	m.rings = maxi(4, segs / 2)
	return _inst(m, color, pos, emission)


static func cylinder(radius: float, height: float, color: Color, pos: Vector3 = Vector3.ZERO, top_radius: float = -1.0, segs: int = 16, emission: float = 0.0) -> MeshInstance3D:
	var m := CylinderMesh.new()
	m.bottom_radius = radius
	m.top_radius = radius if top_radius < 0.0 else top_radius
	m.height = height
	m.radial_segments = segs
	return _inst(m, color, pos, emission)


static func cone(radius: float, height: float, color: Color, pos: Vector3 = Vector3.ZERO, segs: int = 12) -> MeshInstance3D:
	return cylinder(radius, height, color, pos, 0.0, segs)


static func prism(size: Vector3, color: Color, pos: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var m := PrismMesh.new()
	m.size = size
	return _inst(m, color, pos)


static func torus(inner: float, outer: float, color: Color, pos: Vector3 = Vector3.ZERO, emission: float = 0.0) -> MeshInstance3D:
	var m := TorusMesh.new()
	m.inner_radius = inner
	m.outer_radius = outer
	return _inst(m, color, pos, emission)


static func static_box(parent: Node3D, size: Vector3, pos: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	cs.shape = shape
	body.add_child(cs)
	body.position = pos
	parent.add_child(body)
	return body


## Q4: 큰 글자 설정을 월드 글자(이름표·간판)에도 준다. 보통·크게·아주 크게 = 0.9·1.0·1.3배.
const LABEL_SCALES := [0.9, 1.0, 1.3]
const SCALED_LABEL := "mq_scaled_label3d"
static var _pill_tex: ImageTexture


static func label_scale() -> float:
	return float(LABEL_SCALES[clampi(Settings.font_scale_index, 0, 2)])


## 글자 크기 설정이 바뀌면 살아 있는 월드 글자를 모두 다시 맞춘다(main이 부른다).
static func rescale_labels(tree: SceneTree) -> void:
	if tree == null:
		return
	for n in tree.get_nodes_in_group(SCALED_LABEL):
		var l := n as Label3D
		if l != null:
			l.font_size = int(round(float(l.get_meta("base_font", l.font_size)) * label_scale()))
			fit_pill(l)


static func text3d(text: String, size: int = 64, color: Color = Color.WHITE, outline: Color = Color("#2B2B3A")) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font = UiTheme.font("bold")
	l.set_meta("base_font", size)
	l.add_to_group(SCALED_LABEL)
	l.font_size = int(round(size * label_scale()))
	l.pixel_size = 0.01
	l.modulate = color
	l.outline_modulate = outline
	l.outline_size = 12
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true   # 이름표는 건물·나무에 가리지 않게 항상 위에 그린다
	l.render_priority = 10
	l.double_sided = true
	return l


## Q4: 알약 바탕을 깐 이름표(밝은 땅·하늘 위에서도 글자가 읽히게). 바탕은 글자 폭에 맞춰 늘어난다.
static func name_tag(text: String, size: int = 40, color: Color = Color.WHITE, outline: Color = Color("#2b2b3a")) -> Label3D:
	var l := text3d(text, size, color, outline)
	var s := Sprite3D.new()
	s.name = "Pill"
	s.texture = _pill_texture()
	s.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	s.no_depth_test = true
	s.render_priority = 9
	s.shaded = false
	s.double_sided = true
	s.modulate = Color(0.10, 0.10, 0.16, 0.62)
	l.add_child(s)
	fit_pill(l)
	return l


## 이름표 바탕 크기를 글자 폭에 맞춘다(글자가 바뀌거나 크기 설정이 바뀌면 다시 부른다)
static func fit_pill(l: Label3D) -> void:
	var s := l.get_node_or_null("Pill") as Sprite3D
	if s == null:
		return
	s.visible = l.text != ""
	var w := UiTheme.font("bold").get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, l.font_size).x
	var h := float(l.font_size) * 1.35
	s.pixel_size = l.pixel_size
	s.scale = Vector3((w + l.font_size * 0.9) / 64.0, h / 32.0, 1.0)


static func _pill_texture() -> ImageTexture:
	if _pill_tex != null:
		return _pill_tex
	var img := Image.create(64, 32, false, Image.FORMAT_RGBA8)
	for y in 32:
		for x in 64:
			# 반지름 16인 둥근 끝
			var cx := clampf(float(x) + 0.5, 16.0, 48.0)
			var d := Vector2(float(x) + 0.5 - cx, float(y) + 0.5 - 16.0).length()
			img.set_pixel(x, y, Color(1, 1, 1, clampf(16.0 - d, 0.0, 1.0)))
	_pill_tex = ImageTexture.create_from_image(img)
	return _pill_tex


static var _blob_mats := {}


## 발밑 동그란 그림자. 투명도는 머티리얼 알파로 준다: Compatibility 렌더러는 GeometryInstance3D.transparency를
## 반영하지 않아(품질 점검 2026-12-16) 불투명 검정 원판으로 그려졌다.
static func blob_shadow(radius: float, alpha: float = 0.28) -> MeshInstance3D:
	var key := "%.2f" % alpha
	if not _blob_mats.has(key):
		var bm := StandardMaterial3D.new()
		bm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		bm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		bm.albedo_color = Color(0.1, 0.12, 0.1, alpha)
		bm.render_priority = -1
		_blob_mats[key] = bm
	var m := CylinderMesh.new()
	m.top_radius = radius
	m.bottom_radius = radius
	m.height = 0.01
	m.radial_segments = 20
	m.rings = 1
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = _blob_mats[key]
	mi.position = Vector3(0, 0.035, 0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


static var _vc_mats := {}


## 같은 모양을 여러 번 그릴 때 한 번의 드로우콜로 묶는다(성능, NFR-02). 색은 인스턴스마다 다를 수 있다.
static func multimesh(mesh: Mesh, xforms: Array, colors: Array, transparent: bool = false, unshaded: bool = false) -> MultiMeshInstance3D:
	var key := "%s|%s" % [transparent, unshaded]
	if not _vc_mats.has(key):
		var m := StandardMaterial3D.new()
		m.vertex_color_use_as_albedo = true
		m.albedo_color = Color.WHITE
		m.roughness = 0.85
		m.vertex_color_is_srgb = true
		if transparent:
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		if unshaded:
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_vc_mats[key] = m
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = xforms.size()
	for i in xforms.size():
		mm.set_instance_transform(i, xforms[i])
		mm.set_instance_color(i, colors[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = _vc_mats[key]
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mmi


## 여러 단순 도형을 한 메시로 굽는다(드로우콜 절약, NFR-02). 빛나거나 투명한 조각은 따로 둔다.
static func bake(root: Node3D) -> Node3D:
	var out := Node3D.new()
	out.transform = root.transform
	var acc := _new_acc()
	var glow := {}   # 같은 빛나는 재질끼리도 하나로 묶는다
	_bake_walk(root, Transform3D.IDENTITY, out, acc, glow)
	if acc["v"].size() > 0:
		var mi := _acc_instance(acc, vc_mat())
		mi.name = "Baked"
		out.add_child(mi)
		out.move_child(mi, 0)
	for m in glow.keys():
		out.add_child(_acc_instance(glow[m], m))
	root.free()
	return out


static func _new_acc() -> Dictionary:
	return {"v": PackedVector3Array(), "n": PackedVector3Array(), "c": PackedColorArray(), "i": PackedInt32Array()}


static func _acc_instance(acc: Dictionary, material: Material) -> MeshInstance3D:
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = acc["v"]
	arr[Mesh.ARRAY_NORMAL] = acc["n"]
	arr[Mesh.ARRAY_COLOR] = acc["c"]
	arr[Mesh.ARRAY_INDEX] = acc["i"]
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var mi := MeshInstance3D.new()
	mi.mesh = am
	mi.material_override = material
	return mi


static func vc_mat() -> StandardMaterial3D:
	if not _vc_mats.has("bake"):
		var m := StandardMaterial3D.new()
		m.vertex_color_use_as_albedo = true
		m.vertex_color_is_srgb = true
		m.albedo_color = Color.WHITE
		m.roughness = 0.85
		_vc_mats["bake"] = m
	return _vc_mats["bake"]


static func _bake_walk(node: Node, xf: Transform3D, out: Node3D, acc: Dictionary, glow: Dictionary) -> void:
	for ch in node.get_children():
		if not (ch is Node3D):
			continue
		var cxf: Transform3D = xf * (ch as Node3D).transform
		if ch is MeshInstance3D:
			var mi := ch as MeshInstance3D
			var m := mi.material_override as StandardMaterial3D
			var opaque := m != null and m.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED \
				and mi.mesh != null and mi.mesh.get_surface_count() == 1 and mi.transparency == 0.0
			if opaque and not m.emission_enabled:
				_bake_append(mi.mesh, cxf, m.albedo_color, acc, m.vertex_color_use_as_albedo)
			elif opaque and not m.vertex_color_use_as_albedo:
				if not glow.has(m):
					glow[m] = _new_acc()
				_bake_append(mi.mesh, cxf, Color.WHITE, glow[m])
			else:
				var keep := MeshInstance3D.new()
				keep.mesh = mi.mesh
				keep.material_override = mi.material_override
				keep.transparency = mi.transparency
				keep.cast_shadow = mi.cast_shadow
				keep.transform = cxf
				keep.name = mi.name
				out.add_child(keep)
		if ch.get_child_count() > 0:
			_bake_walk(ch, cxf, out, acc, glow)


static func _bake_append(mesh: Mesh, xf: Transform3D, color: Color, acc: Dictionary, own_colors: bool = false) -> void:
	var a := mesh.surface_get_arrays(0)
	var src_c: PackedColorArray = a[Mesh.ARRAY_COLOR] if own_colors and a[Mesh.ARRAY_COLOR] != null else PackedColorArray()
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL] if a[Mesh.ARRAY_NORMAL] != null else PackedVector3Array()
	var base: int = acc["v"].size()
	var nb := xf.basis.inverse().transposed()
	var vv: PackedVector3Array = acc["v"]
	var nn: PackedVector3Array = acc["n"]
	var cc: PackedColorArray = acc["c"]
	var ii: PackedInt32Array = acc["i"]
	for k in v.size():
		vv.append(xf * v[k])
		nn.append((nb * n[k]).normalized() if k < n.size() else Vector3.UP)
		cc.append(src_c[k] * color if k < src_c.size() else color)
	if a[Mesh.ARRAY_INDEX] != null:
		for k in (a[Mesh.ARRAY_INDEX] as PackedInt32Array):
			ii.append(base + k)
	else:
		for k in v.size():
			ii.append(base + k)
	acc["v"] = vv
	acc["n"] = nn
	acc["c"] = cc
	acc["i"] = ii


static func cylinder_mesh(radius: float, height: float, top_radius: float = -1.0, segs: int = 16) -> CylinderMesh:
	var m := CylinderMesh.new()
	m.bottom_radius = radius
	m.top_radius = radius if top_radius < 0.0 else top_radius
	m.height = height
	m.radial_segments = segs
	return m


static func tree(pos: Vector3, scale: float = 1.0, leaf: Color = Color("#5cae5a")) -> Node3D:
	var t := Node3D.new()
	t.position = pos
	t.add_child(blob_shadow(1.0 * scale))
	t.add_child(cylinder(0.18 * scale, 1.2 * scale, Color("#8d6e4f"), Vector3(0, 0.6 * scale, 0), -1.0, 8))
	t.add_child(cone(1.0 * scale, 1.6 * scale, leaf, Vector3(0, 1.7 * scale, 0)))
	t.add_child(cone(0.75 * scale, 1.3 * scale, leaf.lightened(0.08), Vector3(0, 2.4 * scale, 0)))
	return t


static func bush(pos: Vector3, color: Color = Color("#6dbb63")) -> MeshInstance3D:
	return sphere(0.55, color, pos + Vector3(0, 0.35, 0), 0.0, 10)


static func flower_patch(pos: Vector3, colors: Array) -> Node3D:
	var n := Node3D.new()
	n.position = pos
	for i in 6:
		var a := TAU * float(i) / 6.0
		var p := Vector3(cos(a) * 0.5, 0.2, sin(a) * 0.5)
		n.add_child(cylinder(0.03, 0.4, Color("#4caf50"), p - Vector3(0, 0.05, 0), -1.0, 4))
		n.add_child(sphere(0.12, colors[i % colors.size()], p + Vector3(0, 0.18, 0), 0.0, 8))
	return bake(n)


## 장식 아이템 모델(items.json params.model)
## V3: 둥근 블록으로 바꿔 한 메시로 굽는다(BlockKit.bake_blocks, docs/visual/03 VR-37). 같은 id·같은 크기.
static func decor_model(model: String) -> Node3D:
	return BlockKit.bake_blocks(_decor_parts(model))


static func _decor_parts(model: String) -> Node3D:
	var n := Node3D.new()
	match model:
		"bench":
			n.add_child(box(Vector3(1.8, 0.12, 0.6), Color("#a1785a"), Vector3(0, 0.5, 0)))
			n.add_child(box(Vector3(1.8, 0.5, 0.1), Color("#a1785a"), Vector3(0, 0.85, -0.28)))
			for x in [-0.75, 0.75]:
				n.add_child(box(Vector3(0.1, 0.5, 0.5), Color("#555555"), Vector3(x, 0.25, 0)))
		"flowerbed":
			n.add_child(box(Vector3(1.8, 0.3, 1.2), Color("#8d6e4f"), Vector3(0, 0.15, 0)))
			n.add_child(BlockKit.flowers(Vector3(-0.4, 0.2, 0), [Color("#ff6f91"), Color("#ffd54f")]))
			n.add_child(BlockKit.flowers(Vector3(0.45, 0.2, 0), [Color("#ba68c8"), Color("#ffffff")]))
		"lamp":
			n.add_child(cylinder(0.08, 2.6, Color("#37474f"), Vector3(0, 1.3, 0), -1.0, 8))
			n.add_child(sphere(0.3, Color("#fff3b0"), Vector3(0, 2.7, 0), 2.0))
		"cherry":
			n.add_child(cylinder(0.2, 1.6, Color("#6d4c41"), Vector3(0, 0.8, 0), -1.0, 8))
			n.add_child(sphere(1.1, Color("#f8bbd0"), Vector3(0, 2.2, 0), 0.0, 12))
			n.add_child(sphere(0.8, Color("#f48fb1"), Vector3(0.5, 2.6, 0.3), 0.0, 10))
		"snowman":
			n.add_child(sphere(0.6, Color("#fafafa"), Vector3(0, 0.6, 0)))
			n.add_child(sphere(0.42, Color("#fafafa"), Vector3(0, 1.45, 0)))
			n.add_child(cone(0.08, 0.35, Color("#ff9800"), Vector3(0, 1.45, 0.45)))
			n.get_child(2).rotation_degrees = Vector3(90, 0, 0)
		"balloon":
			var cols := [Color("#ef5350"), Color("#ffca28"), Color("#42a5f5"), Color("#66bb6a"), Color("#ab47bc")]
			for i in 7:
				var a := PI * float(i) / 6.0
				n.add_child(sphere(0.32, cols[i % cols.size()], Vector3(cos(a) * 1.3, 0.3 + sin(a) * 1.9, 0)))
		"swing":
			n.add_child(box(Vector3(2.2, 0.12, 0.12), Color("#8d6e4f"), Vector3(0, 2.2, 0)))
			for x in [-1.05, 1.05]:
				n.add_child(box(Vector3(0.12, 2.2, 0.12), Color("#8d6e4f"), Vector3(x, 1.1, 0)))
			for x in [-0.3, 0.3]:
				n.add_child(box(Vector3(0.03, 1.5, 0.03), Color("#9e9e9e"), Vector3(x, 1.45, 0)))
			n.add_child(box(Vector3(0.8, 0.08, 0.35), Color("#ef5350"), Vector3(0, 0.7, 0)))
		"telescope":
			n.add_child(cylinder(0.05, 1.2, Color("#455a64"), Vector3(0, 0.6, 0), -1.0, 6))
			var tube := cylinder(0.15, 1.2, Color("#5c6bc0"), Vector3(0, 1.3, 0.2), 0.1)
			tube.rotation_degrees = Vector3(55, 0, 0)
			n.add_child(tube)
		"fountain":
			n.add_child(cylinder(1.2, 0.5, Color("#b0bec5"), Vector3(0, 0.25, 0), -1.0, 20))
			n.add_child(cylinder(1.0, 0.1, Color("#4fc3f7"), Vector3(0, 0.48, 0), -1.0, 20, 0.3))
			n.add_child(cylinder(0.15, 1.2, Color("#b0bec5"), Vector3(0, 0.9, 0), -1.0, 10))
			n.add_child(sphere(0.3, Color("#81d4fa"), Vector3(0, 1.55, 0), 0.6))
		"statue":
			n.add_child(box(Vector3(1.2, 0.8, 1.2), Color("#9e9e9e"), Vector3(0, 0.4, 0)))
			n.add_child(cylinder(0.3, 1.0, Color("#ffd54f"), Vector3(0, 1.3, 0), 0.25, 10, 0.3))
			n.add_child(sphere(0.32, Color("#ffd54f"), Vector3(0, 2.0, 0), 0.4))
			n.add_child(box(Vector3(0.6, 0.08, 0.45), Color("#ffecb3"), Vector3(0, 1.75, 0.25)))
		_:
			n.add_child(box(Vector3(0.8, 0.8, 0.8), Color("#bdbdbd"), Vector3(0, 0.4, 0)))
	return n
