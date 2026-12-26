class_name CaveKit
extends RefCounted
## U1~U3 땅속 마을(PLAN_U)의 바탕 모형: 수정 무리·빛나는 버섯·석순·동굴 벽·굴집·등불·물웅덩이·빛 웅덩이.
## 마을(CaveTownRegion)·열차 장면(TunnelRideRegion)·꾸미기 소품(CaveDecorKit)·꾸미기 창(SnowStage)이 같이 쓴다.
## 모두 새로 만든 모양이다(07_ORIGINALITY_GUIDE). 외부 파일 없이 코드로 만든다.

const GEMS := [Color("#b388eb"), Color("#5fd4e8"), Color("#ffb74d"), Color("#f48fb1"), Color("#8ee3a5")]
const CAPS := [Color("#7fe0d8"), Color("#ff9e80"), Color("#c59bf2"), Color("#ffd76a")]
const ROCK := Color("#7d6b7e")
const ROCK_WARM := Color("#94796c")
const WATER := Color("#5fd0e6")
const LAMP := Color("#ffd98a")
const DUST := Color("#8e8790")


## 수정 하나: 여섯모 기둥 + 뾰족한 끝. dir 쪽으로 자란다.
static func crystal(n: Node3D, p: Vector3, dir: Vector3, h: float, r: float, col: Color, glow := 0.3) -> void:
	var up := dir.normalized()
	var side := up.cross(Vector3.FORWARD)
	if side.length() < 0.05:
		side = up.cross(Vector3.RIGHT)
	side = side.normalized()
	var bs := Basis(side, up, side.cross(up))
	var body := MeshKit.cylinder(r, h * 0.72, col, Vector3.ZERO, r * 0.94, 6, glow)
	body.transform = Transform3D(bs, p + up * h * 0.36)
	n.add_child(body)
	var tip := MeshKit.cylinder(r * 0.94, h * 0.28, col.lightened(0.28), Vector3.ZERO, r * 0.08, 6, glow * 1.3)
	tip.transform = Transform3D(bs, p + up * h * 0.86)
	n.add_child(tip)


## 수정 무리: 가운데 큰 것 하나와 둘레로 벌어진 작은 것들. seed로 모양이 정해진다.
static func crystals(n: Node3D, p: Vector3, sc: float, col: Color, glow := 0.3, seed_i := 0, count := 6) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7100 + seed_i
	crystal(n, p, Vector3(rng.randf_range(-0.12, 0.12), 1, rng.randf_range(-0.12, 0.12)), 1.7 * sc, 0.26 * sc, col, glow)
	for k in count:
		var a := TAU * float(k) / float(count) + rng.randf_range(-0.25, 0.25)
		var lean := rng.randf_range(0.35, 0.75)
		var d := Vector3(cos(a) * lean, 1.0, sin(a) * lean)
		var c := col.lightened(rng.randf_range(0.0, 0.18)) if k % 2 == 0 else col.darkened(rng.randf_range(0.0, 0.12))
		crystal(n, p + Vector3(cos(a), 0, sin(a)) * 0.24 * sc, d, rng.randf_range(0.7, 1.15) * sc, rng.randf_range(0.12, 0.19) * sc, c, glow)


## 빛나는 버섯: 통통한 자루 + 둥근 갓 + 갓 위 점 + 갓 아래 빛 테
static func mushroom(n: Node3D, p: Vector3, sc: float, col: Color, glow := 0.6) -> void:
	n.add_child(MeshKit.cylinder(0.15 * sc, 0.9 * sc, Color("#f3e6d6"), p + Vector3(0, 0.45 * sc, 0), 0.1 * sc, 10))
	var cap := MeshKit.sphere(0.5 * sc, col, p + Vector3(0, 0.88 * sc, 0), glow, 16)
	cap.scale = Vector3(1.0, 0.62, 1.0)
	n.add_child(cap)
	n.add_child(MeshKit.cylinder(0.47 * sc, 0.05 * sc, col.lightened(0.45), p + Vector3(0, 0.84 * sc, 0), -1.0, 16, glow + 0.35))
	for k in 5:
		var a := TAU * float(k) / 5.0
		var q := Vector3(cos(a) * 0.32, 0.88 + 0.235, sin(a) * 0.32) * sc
		n.add_child(MeshKit.sphere(0.065 * sc, Color("#fffaf0"), p + q, glow, 6))
	n.add_child(MeshKit.sphere(0.08 * sc, Color("#fffaf0"), p + Vector3(0, 1.185 * sc, 0), glow, 6))


## 버섯 무리(크기가 다른 셋)
static func mushroom_patch(n: Node3D, p: Vector3, sc: float, col: Color, glow := 0.6) -> void:
	mushroom(n, p, sc, col, glow)
	mushroom(n, p + Vector3(0.62, 0, 0.3) * sc, sc * 0.62, col.lightened(0.12), glow)
	mushroom(n, p + Vector3(-0.5, 0, 0.45) * sc, sc * 0.48, col, glow)


## 석순: 물방울이 떨어져 자란 듯 마디가 진 뾰족한 돌
static func stalagmite(n: Node3D, p: Vector3, h: float, col: Color) -> void:
	var r := h * 0.26
	for k in 3:
		var hh: float = h * [0.42, 0.34, 0.34][k]
		var y: float = [0.0, h * 0.36, h * 0.66][k]
		var r0: float = r * [1.0, 0.68, 0.42][k]
		var r1: float = r * [0.66, 0.4, 0.06][k]
		n.add_child(MeshKit.cylinder(r0, hh, col.lightened(0.07 * float(k)), p + Vector3(0, y + hh * 0.5, 0), r1, 9))


## 종유석: 위(p)에서 아래로 늘어진 돌
static func stalactite(n: Node3D, p: Vector3, h: float, col: Color) -> void:
	var c := MeshKit.cylinder(h * 0.02, h, col, p - Vector3(0, h * 0.5, 0), h * 0.16, 8)
	n.add_child(c)


## 둥근 바위(이끼 덮개가 있기도 하다)
static func rock(n: Node3D, p: Vector3, r: float, col: Color, moss := false) -> void:
	var s := MeshKit.sphere(r, col, p + Vector3(0, r * 0.22, 0), 0.0, 10)
	s.scale = Vector3(1.3, 0.75, 1.1)
	n.add_child(s)
	if moss:
		var m := MeshKit.sphere(r * 0.86, Color("#7fae6f"), p + Vector3(0, r * 0.44, 0), 0.0, 10)
		m.scale = Vector3(1.2, 0.62, 1.0)
		n.add_child(m)


## 줄에 매단 등불(기둥 없이): 놋 뚜껑 + 빛나는 유리
static func lantern(n: Node3D, p: Vector3, sc := 1.0, lit := true) -> void:
	n.add_child(MeshKit.cylinder(0.17 * sc, 0.32 * sc, LAMP if lit else DUST, p, 0.15 * sc, 8, 1.2 if lit else 0.0))
	n.add_child(MeshKit.cylinder(0.21 * sc, 0.07 * sc, Color("#7a5230"), p + Vector3(0, 0.19 * sc, 0), 0.12 * sc, 8))
	n.add_child(MeshKit.cylinder(0.19 * sc, 0.05 * sc, Color("#7a5230"), p - Vector3(0, 0.18 * sc, 0), -1.0, 8))


## 기둥 등불: 나무 기둥에 가로대, 그 끝에 등불
static func lamp_post(n: Node3D, p: Vector3, turn := 0.0, lit := true) -> void:
	var h := Node3D.new()
	h.position = p
	h.rotation.y = turn
	h.add_child(MeshKit.cylinder(0.1, 2.5, Color("#8a5f3c"), Vector3(0, 1.25, 0), 0.08, 8))
	h.add_child(MeshKit.box(Vector3(0.9, 0.1, 0.1), Color("#8a5f3c"), Vector3(0.3, 2.4, 0)))
	h.add_child(MeshKit.box(Vector3(0.03, 0.22, 0.03), Color("#5d4037"), Vector3(0.62, 2.27, 0)))
	lantern(h, Vector3(0.62, 1.98, 0), 1.0, lit)
	rock(h, Vector3.ZERO, 0.28, ROCK_WARM)
	n.add_child(h)


## 굴집: 둥근 흙 언덕 앞면에 동그란 나무 문, 둥근 창 둘, 굴뚝. +z가 앞이다.
static func burrow(n: Node3D, p: Vector3, face: float, col: Color, sc := 1.0, lit := true) -> void:
	var h := Node3D.new()
	h.position = p
	h.rotation.y = face
	h.scale = Vector3.ONE * sc
	var mound := MeshKit.sphere(2.4, Color("#a5836a"), Vector3(0, 0.0, -0.5), 0.0, 18)
	mound.scale = Vector3(1.15, 1.05, 0.95)
	h.add_child(mound)
	var moss := MeshKit.sphere(2.3, Color("#86ab6c"), Vector3(0, 0.36, -0.62), 0.0, 18)
	moss.scale = Vector3(1.08, 1.0, 0.88)
	h.add_child(moss)
	var face_wall := MeshKit.cylinder(1.45, 0.5, Color("#e8d3b4"), Vector3(0, 0.95, 1.5), -1.0, 22)
	face_wall.rotation.x = PI / 2.0
	h.add_child(face_wall)
	var frame := MeshKit.torus(0.72, 0.9, col.darkened(0.25), Vector3(0, 0.82, 1.78))
	frame.rotation.x = PI / 2.0
	h.add_child(frame)
	var door := MeshKit.cylinder(0.74, 0.1, col, Vector3(0, 0.82, 1.78), -1.0, 20)
	door.rotation.x = PI / 2.0
	h.add_child(door)
	h.add_child(MeshKit.sphere(0.08, Color("#ffd54f"), Vector3(0.42, 0.82, 1.88), 0.3, 8))
	for sx in [-1.08, 1.08]:
		var win := MeshKit.cylinder(0.24, 0.1, Color("#fff0a8") if lit else DUST, Vector3(sx, 1.35, 1.74), -1.0, 14, 1.1 if lit else 0.0)
		win.rotation.x = PI / 2.0
		h.add_child(win)
		h.add_child(MeshKit.box(Vector3(0.44, 0.05, 0.05), col.darkened(0.3), Vector3(sx, 1.35, 1.81)))
		h.add_child(MeshKit.box(Vector3(0.05, 0.44, 0.05), col.darkened(0.3), Vector3(sx, 1.35, 1.81)))
	h.add_child(MeshKit.cylinder(0.2, 0.8, Color("#8d6e63"), Vector3(-1.0, 2.35, -0.6), 0.17, 8))
	h.add_child(MeshKit.cylinder(0.26, 0.12, Color("#6d4c41"), Vector3(-1.0, 2.78, -0.6), -1.0, 8))
	h.add_child(MeshKit.cylinder(0.95, 0.08, Color("#c9b59b"), Vector3(0, 0.04, 2.5), -1.0, 14))
	n.add_child(h)


# ================================================================ 빛과 물

static var _pool_tex: GradientTexture2D


static func pool_texture() -> GradientTexture2D:
	if _pool_tex:
		return _pool_tex
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1.0))
	g.set_color(1, Color(1, 1, 1, 0.0))
	g.add_point(0.45, Color(1, 1, 1, 0.38))
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.0, 0.5)
	t.width = 128
	t.height = 128
	_pool_tex = t
	return t


## 바닥에 번지는 불빛 웅덩이 여러 개를 한 번에 그린다. spots: [[자리, 반지름, 색], …] (진짜 조명 대신, 그리기 1번)
static func light_pools(spots: Array, y := 0.03) -> MultiMeshInstance3D:
	var pm := PlaneMesh.new()
	pm.size = Vector2(2, 2)
	var xs: Array = []
	var cs: Array = []
	for i in spots.size():
		var s: Array = spots[i]
		var p: Vector3 = s[0]
		var r: float = s[1]
		xs.append(Transform3D(Basis.from_scale(Vector3(r, 1, r)), Vector3(p.x, p.y + y + 0.0015 * float(i % 9), p.z)))
		cs.append(s[2])
	var mm := MeshKit.multimesh(pm, xs, cs, true, true)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = pool_texture()
	mm.material_override = m
	mm.name = "LightPools"
	mm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mm


## 물 한 판(둥근 웅덩이). glow는 스스로 내는 옅은 빛.
static func water_disc(r: float, p: Vector3, col := WATER, glow := 0.12, alpha := 0.82) -> MeshInstance3D:
	var w := MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = r
	c.bottom_radius = r
	c.height = 0.04
	c.radial_segments = 36
	c.rings = 1
	w.mesh = c
	w.position = p
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(col.r, col.g, col.b, alpha)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.roughness = 0.12
	m.metallic_specular = 0.7
	m.emission_enabled = true
	m.emission = col
	m.emission_energy_multiplier = glow
	w.material_override = m
	w.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return w


static var _shaft_tex: ImageTexture


## 빛기둥 무늬: 옆으로 부드럽게 사라지고 아래로 갈수록 옅어진다.
static func shaft_texture() -> ImageTexture:
	if _shaft_tex:
		return _shaft_tex
	var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	for y in 64:
		var v := float(y) / 63.0
		var half := lerpf(0.42, 0.95, v)   # 위는 좁고 아래는 넓다
		for x in 64:
			var u := absf(float(x) / 31.5 - 1.0) / half
			var a := pow(clampf(1.0 - u, 0.0, 1.0), 1.5) * (1.0 - v * 0.55) * smoothstep(1.0, 0.86, v)
			img.set_pixel(x, y, Color(1, 1, 1, a))
	_shaft_tex = ImageTexture.create_from_image(img)
	return _shaft_tex


## 위에서 비쳐 드는 빛기둥(늘 화면을 보는 판 한 장, 가장자리가 부드럽게 사라진다). 땅 위로 난 구멍에서 내려온 햇살이다.
static func light_shaft(r: float, h: float, col: Color, strength := 0.2) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = "LightShaft"
	var q := QuadMesh.new()
	q.size = Vector2(r * 2.0, h)
	mi.mesh = q
	mi.position = Vector3(0, h * 0.5, 0)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	m.albedo_texture = shaft_texture()
	m.albedo_color = Color(col.r, col.g, col.b, strength)
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


## 떠다니는 반딧불·빛 알갱이(입자 한 묶음). 움직임 줄이기면 쓰지 않는다.
static func motes(r: float, h: float, amount: int, col: Color) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.name = "Motes"
	p.amount = amount
	p.lifetime = 6.0
	p.preprocess = 6.0
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(r, h * 0.5, r)
	p.position = Vector3(0, h * 0.5 + 0.4, 0)
	p.direction = Vector3(0.3, 1, 0.2)
	p.spread = 60.0
	p.gravity = Vector3.ZERO
	p.initial_velocity_min = 0.08
	p.initial_velocity_max = 0.3
	var grad := Gradient.new()
	grad.set_color(0, Color(col.r, col.g, col.b, 0.0))
	grad.set_color(1, Color(col.r, col.g, col.b, 0.0))
	grad.add_point(0.3, Color(col.r, col.g, col.b, 0.9))
	grad.add_point(0.7, Color(col.r, col.g, col.b, 0.7))
	p.color_ramp = grad
	var q := QuadMesh.new()
	q.size = Vector2(0.24, 0.24)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = pool_texture()
	q.material = m
	p.mesh = q
	return p


## 따뜻한 김(온천): 천천히 오르는 옅은 흰 김
static func steam(p: Vector3, r: float) -> CPUParticles3D:
	var s := CPUParticles3D.new()
	s.name = "Steam"
	s.amount = 12
	s.lifetime = 3.2
	s.position = p
	s.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	s.emission_sphere_radius = r
	s.direction = Vector3(0, 1, 0)
	s.spread = 10.0
	s.gravity = Vector3(0, 0.12, 0)
	s.initial_velocity_min = 0.25
	s.initial_velocity_max = 0.5
	s.scale_amount_min = 0.8
	s.scale_amount_max = 1.6
	var grad := Gradient.new()
	grad.set_color(0, Color(1, 1, 1, 0.0))
	grad.set_color(1, Color(1, 1, 1, 0.0))
	grad.add_point(0.35, Color(1, 1, 1, 0.32))
	s.color_ramp = grad
	var q := QuadMesh.new()
	q.size = Vector2(1.1, 1.1)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = pool_texture()
	q.material = m
	s.mesh = q
	return s


## MeshKit.bake처럼 굽되, 빛나는 조각도 색마다 나누지 않고 한 메시로 묶는다(수정·버섯·등불 색이 수백 가지라 그리기 횟수가 늘었음).
## 둥근 모양은 그대로 둔다(BlockKit.bake_blocks는 둥근 블록으로 바꾼다).
static func bake(root: Node3D) -> Node3D:
	var acc := {"v": PackedVector3Array(), "n": PackedVector3Array(), "c": PackedColorArray(),
		"u": PackedVector2Array(), "i": PackedInt32Array()}
	_take_glow(root, Transform3D.IDENTITY, acc)
	var out := MeshKit.bake(root)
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
		mi.name = "Glow"
		mi.mesh = am
		mi.material_override = BlockKit.plastic_glow_vc()
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		out.add_child(mi)
	return out


## 빛나는 불투명 조각을 acc에 옮겨 담고, 원래 조각은 비운다(뒤따르는 MeshKit.bake가 건너뛴다).
static func _take_glow(node: Node, xf: Transform3D, acc: Dictionary) -> void:
	for ch in node.get_children():
		if not (ch is Node3D):
			continue
		var cxf: Transform3D = xf * (ch as Node3D).transform
		_take_glow(ch, cxf, acc)
		var mi := ch as MeshInstance3D
		var m := (mi.material_override as StandardMaterial3D) if mi else null
		if m == null or not m.emission_enabled or m.vertex_color_use_as_albedo or mi.mesh == null or mi.transparency != 0.0 \
				or m.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED or mi.mesh.get_surface_count() != 1 or m.emission != m.albedo_color:
			continue
		BlockKit._append(mi.mesh, cxf, m.albedo_color, m.emission_energy_multiplier, false, acc)
		var hold := Node3D.new()
		hold.transform = mi.transform
		for c2 in mi.get_children():
			mi.remove_child(c2)
			hold.add_child(c2)
		node.add_child(hold)
		node.remove_child(mi)
		mi.free()
