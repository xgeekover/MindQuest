extends SceneTree
## V0 시안 렌더(게임 코드와 따로): 둥근 블록 캐릭터, 고해상도 얼굴 그림, 머리·옷 변형, 블록 배경.
## xvfb-run -a -s "-screen 0 1920x1080x24" godot --rendering-driver opengl3 --resolution 1920x1080 \
##   --path . -s res://tools/spikes/visual/visual_spike.gd -- <출력폴더>
## 얼굴 그림은 먼저 tools/spikes/visual/gen_faces.py로 tools/spikes/visual/faces/에 만든다.

var out_dir := "/tmp/visual_spike"
var world: Node3D
var cam: Camera3D

## 둥근 상자 나눔 수(성능 시험에서 바꾼다).
static var seg_count := 8

const SKIN := ["#f6d2b0", "#e3b08a", "#c68a62", "#8d5a3c", "#5e3b28"]


func _initialize() -> void:
	call_deferred("_go")


# ------------------------------------------------------------------ 메시 도구

## 둥근 모서리 상자. taper: 위쪽 가로·깊이 배율(1이면 곧은 상자, 1보다 작으면 위가 좁다).
static func rbox_mesh(size: Vector3, r: float, taper: float = 1.0, segs: int = -1) -> ArrayMesh:
	if segs < 0:
		segs = seg_count
	var bm := BoxMesh.new()
	bm.size = Vector3(2, 2, 2)
	bm.subdivide_width = segs
	bm.subdivide_height = segs
	bm.subdivide_depth = segs
	var arr: Array = bm.get_mesh_arrays()
	var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var norms: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	var h := size * 0.5
	r = minf(r, minf(h.x, minf(h.y, h.z)) * 0.95)
	var inner := h - Vector3(r, r, r)
	for i in verts.size():
		var u := verts[i]                      # -1..1
		var p := u * h
		var c := p.clamp(-inner, inner)
		var d := p - c
		var n := d.normalized() if d.length() > 0.00001 else norms[i]
		var q := c + n * r
		var t := (u.y + 1.0) * 0.5              # 0 아래, 1 위
		var k := lerpf(1.0, taper, t)
		q.x *= k
		q.z *= k
		verts[i] = q
		norms[i] = n
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = norms
	arr[Mesh.ARRAY_TANGENT] = null
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m


static func plastic(color: Color, rough: float = 0.42) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	m.metallic_specular = 0.55
	return m


static func rb(parent: Node3D, size: Vector3, color, pos: Vector3, r: float = 0.06, rot := Vector3.ZERO, taper := 1.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = rbox_mesh(size, r, taper)
	mi.material_override = plastic(Color(color) if color is String else color)
	mi.position = pos
	mi.rotation_degrees = rot
	parent.add_child(mi)
	return mi


# ------------------------------------------------------------------ 캐릭터 시안

## look: skin, hair, hair_style, top, bottom, bottom_style(pants/shorts/skirt/dress), shoes, face, acc
func block_kid(look: Dictionary) -> Node3D:
	var root := Node3D.new()
	var skin := Color(look.get("skin", SKIN[0]))
	var hair := Color(look.get("hair", "#4a3020"))
	var top := Color(look.get("top", "#4f8ef7"))
	var bottom := Color(look.get("bottom", "#3d4a66"))
	var shoes := Color(look.get("shoes", "#f5f5f5"))
	var style := String(look.get("bottom_style", "pants"))
	# 다리·신발
	for x in [-0.12, 0.12]:
		var leg_col := skin if style in ["skirt", "dress", "shorts"] else bottom
		rb(root, Vector3(0.19, 0.42, 0.22), leg_col, Vector3(x, 0.29, 0), 0.06)
		rb(root, Vector3(0.21, 0.12, 0.3), shoes, Vector3(x, 0.07, 0.03), 0.05)
		rb(root, Vector3(0.215, 0.035, 0.305), shoes.darkened(0.35), Vector3(x, 0.02, 0.03), 0.015)
		if style == "shorts":
			rb(root, Vector3(0.22, 0.2, 0.25), bottom, Vector3(x, 0.44, 0), 0.05)
	# 몸통
	rb(root, Vector3(0.54, 0.5, 0.3), top, Vector3(0, 0.76, 0), 0.09, Vector3.ZERO, 0.92)
	if style == "pants":
		rb(root, Vector3(0.5, 0.14, 0.28), bottom, Vector3(0, 0.52, 0), 0.05)
	elif style == "skirt":
		rb(root, Vector3(0.66, 0.26, 0.42), bottom, Vector3(0, 0.46, 0), 0.06, Vector3.ZERO, 0.72)
	elif style == "dress":
		rb(root, Vector3(0.72, 0.36, 0.46), top, Vector3(0, 0.44, 0), 0.07, Vector3.ZERO, 0.66)
		rb(root, Vector3(0.55, 0.05, 0.31), top.lightened(0.35), Vector3(0, 0.66, 0), 0.02)
	if look.get("collar", false):
		rb(root, Vector3(0.3, 0.06, 0.2), Color.WHITE, Vector3(0, 1.0, 0.07), 0.025)
	# 팔
	for sx in [-1.0, 1.0]:
		rb(root, Vector3(0.15, 0.4, 0.18), top, Vector3(0.355 * sx, 0.8, 0), 0.06, Vector3(0, 0, 6 * sx))
		rb(root, Vector3(0.13, 0.13, 0.14), skin, Vector3(0.375 * sx, 0.55, 0.01), 0.06)
	# 목·머리
	rb(root, Vector3(0.16, 0.08, 0.16), skin.darkened(0.06), Vector3(0, 1.04, 0), 0.03)
	var head := Node3D.new()
	head.position = Vector3(0, 1.36, 0)
	root.add_child(head)
	rb(head, Vector3(0.64, 0.58, 0.56), skin, Vector3.ZERO, 0.15)
	_face(head, String(look.get("face", "face_a")))
	_hair(head, String(look.get("hair_style", "short")), hair)
	match String(look.get("acc", "")):
		"band":
			rb(head, Vector3(0.68, 0.06, 0.6), Color(look.get("acc_col", "#f06292")), Vector3(0, 0.22, -0.01), 0.03)
		"bow":
			var c := Color(look.get("acc_col", "#f06292"))
			rb(head, Vector3(0.14, 0.11, 0.06), c, Vector3(-0.08 + 0.2, 0.31, 0.12), 0.04, Vector3(0, 0, 18))
			rb(head, Vector3(0.14, 0.11, 0.06), c, Vector3(0.08 + 0.2, 0.31, 0.12), 0.04, Vector3(0, 0, -18))
			rb(head, Vector3(0.06, 0.06, 0.07), c.darkened(0.2), Vector3(0.2, 0.31, 0.13), 0.025)
		"glasses":
			var g := Color("#2e2e40")
			for x in [-0.12, 0.12]:
				var ring := MeshInstance3D.new()
				var tm := TorusMesh.new()
				tm.inner_radius = 0.075
				tm.outer_radius = 0.095
				tm.rings = 32
				tm.ring_segments = 10
				ring.mesh = tm
				ring.material_override = plastic(g)
				ring.rotation_degrees = Vector3(90, 0, 0)
				ring.position = Vector3(x, 0.01, 0.295)
				head.add_child(ring)
			rb(head, Vector3(0.07, 0.02, 0.02), g, Vector3(0, 0.02, 0.3), 0.008)
		"cap":
			var c2 := Color(look.get("acc_col", "#e85d5d"))
			rb(head, Vector3(0.68, 0.2, 0.6), c2, Vector3(0, 0.3, -0.01), 0.09)
			rb(head, Vector3(0.5, 0.04, 0.24), c2.darkened(0.15), Vector3(0, 0.22, 0.36), 0.02)
	# 바닥 그림자
	var sh := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.42
	cm.bottom_radius = 0.42
	cm.height = 0.005
	sh.mesh = cm
	var sm := StandardMaterial3D.new()
	sm.albedo_color = Color(0, 0, 0, 0.22)
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sh.material_override = sm
	sh.position.y = 0.004
	root.add_child(sh)
	return root


func _face(head: Node3D, face_id: String) -> void:
	var img := Image.load_from_file(ProjectSettings.globalize_path("res://tools/spikes/visual/faces/%s.png" % face_id))
	img.generate_mipmaps()
	var tex := ImageTexture.create_from_image(img)
	var q := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(0.56, 0.56)
	q.mesh = qm
	var m := StandardMaterial3D.new()
	m.albedo_texture = tex
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	m.alpha_scissor_threshold = 0.4
	m.alpha_antialiasing_mode = BaseMaterial3D.ALPHA_ANTIALIASING_ALPHA_TO_COVERAGE
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	m.roughness = 0.6
	q.material_override = m
	q.position = Vector3(0, -0.04, 0.2815)
	head.add_child(q)


func _hair(head: Node3D, style: String, c: Color) -> void:
	# 공통: 정수리 덮개
	if style != "buzz":
		rb(head, Vector3(0.68, 0.2, 0.6), c, Vector3(0, 0.22, -0.01), 0.09)
	match style:
		"short":
			rb(head, Vector3(0.68, 0.36, 0.14), c, Vector3(0, 0.06, -0.24), 0.06)
			for x in [-0.32, 0.32]:
				rb(head, Vector3(0.07, 0.26, 0.42), c, Vector3(x, 0.08, -0.04), 0.03)
			rb(head, Vector3(0.6, 0.1, 0.1), c, Vector3(0.04, 0.15, 0.25), 0.04, Vector3(0, 0, -6))
		"long":
			rb(head, Vector3(0.7, 0.86, 0.16), c, Vector3(0, -0.15, -0.25), 0.07)
			for x in [-0.33, 0.33]:
				rb(head, Vector3(0.09, 0.62, 0.36), c, Vector3(x, -0.08, -0.02), 0.04)
			rb(head, Vector3(0.62, 0.11, 0.1), c, Vector3(0, 0.15, 0.25), 0.04)
		"bob":
			rb(head, Vector3(0.7, 0.44, 0.16), c, Vector3(0, -0.02, -0.25), 0.07)
			for x in [-0.335, 0.335]:
				rb(head, Vector3(0.1, 0.46, 0.4), c, Vector3(x, -0.02, -0.02), 0.05)
			rb(head, Vector3(0.64, 0.13, 0.1), c, Vector3(0, 0.14, 0.25), 0.04)
		"ponytail":
			rb(head, Vector3(0.68, 0.3, 0.14), c, Vector3(0, 0.06, -0.24), 0.06)
			for x in [-0.32, 0.32]:
				rb(head, Vector3(0.07, 0.3, 0.4), c, Vector3(x, 0.06, -0.04), 0.03)
			rb(head, Vector3(0.6, 0.1, 0.1), c, Vector3(0, 0.15, 0.25), 0.04)
			rb(head, Vector3(0.12, 0.1, 0.1), Color("#ffd54f"), Vector3(0, 0.12, -0.36), 0.04)
			rb(head, Vector3(0.2, 0.46, 0.18), c, Vector3(0, -0.12, -0.44), 0.08, Vector3(-18, 0, 0), 0.75)
		"pigtails":
			rb(head, Vector3(0.68, 0.3, 0.14), c, Vector3(0, 0.06, -0.24), 0.06)
			rb(head, Vector3(0.6, 0.1, 0.1), c, Vector3(0, 0.15, 0.25), 0.04)
			for sx in [-1.0, 1.0]:
				rb(head, Vector3(0.1, 0.1, 0.1), Color("#ff8a80"), Vector3(0.36 * sx, 0.06, -0.08), 0.04)
				rb(head, Vector3(0.17, 0.42, 0.17), c, Vector3(0.43 * sx, -0.16, -0.08), 0.07, Vector3(0, 0, 14 * sx), 0.8)
		"buns":
			rb(head, Vector3(0.68, 0.3, 0.14), c, Vector3(0, 0.06, -0.24), 0.06)
			for x in [-0.32, 0.32]:
				rb(head, Vector3(0.07, 0.3, 0.4), c, Vector3(x, 0.06, -0.04), 0.03)
			rb(head, Vector3(0.6, 0.1, 0.1), c, Vector3(0, 0.15, 0.25), 0.04)
			for x in [-0.22, 0.22]:
				rb(head, Vector3(0.22, 0.2, 0.22), c, Vector3(x, 0.38, -0.06), 0.1)
		"braids":
			rb(head, Vector3(0.68, 0.3, 0.14), c, Vector3(0, 0.06, -0.24), 0.06)
			rb(head, Vector3(0.6, 0.1, 0.1), c, Vector3(0, 0.15, 0.25), 0.04)
			for sx in [-1.0, 1.0]:
				for k in 4:
					rb(head, Vector3(0.12, 0.13, 0.12), c.darkened(0.04 * (k % 2)), Vector3(0.34 * sx, -0.06 - 0.12 * k, 0.02), 0.05)
				rb(head, Vector3(0.08, 0.06, 0.08), Color("#81d4fa"), Vector3(0.34 * sx, -0.55, 0.02), 0.03)
		"curly":
			for i in 9:
				var a := TAU * float(i) / 9.0
				rb(head, Vector3(0.2, 0.2, 0.2), c, Vector3(cos(a) * 0.28, 0.22 + sin(a * 2.0) * 0.02, sin(a) * 0.24 - 0.04), 0.09)
			rb(head, Vector3(0.62, 0.1, 0.1), c, Vector3(0, 0.15, 0.25), 0.04)


# ------------------------------------------------------------------ 배경 시안

func ground_tiles(n: int, origin: Vector3) -> void:
	var g1 := Color("#8fd16a")
	var g2 := Color("#83c75f")
	var path := Color("#ead9b5")
	for x in range(-n, n + 1):
		for z in range(-n, n + 1):
			var col := g1 if (x + z) % 2 == 0 else g2
			if z == 1 or z == 2:
				col = path if (x + z) % 2 == 0 else path.darkened(0.04)
			rb(world, Vector3(0.98, 0.4, 0.98), col, origin + Vector3(x, -0.2, z), 0.06)


func block_tree(pos: Vector3, s: float = 1.0) -> void:
	rb(world, Vector3(0.36, 1.2, 0.36) * s, "#8d6e4e", pos + Vector3(0, 0.6 * s, 0), 0.05)
	var leaf := Color("#5cb85a")
	for p in [Vector3(0, 1.5, 0), Vector3(0.38, 1.3, 0.1), Vector3(-0.36, 1.32, -0.08), Vector3(0.05, 1.32, 0.38), Vector3(0, 1.92, 0)]:
		var sz := 0.62 if p.y < 1.9 else 0.48
		rb(world, Vector3(sz, sz, sz) * s, leaf.lightened(0.05 if p.y > 1.4 else 0.0), pos + p * s, 0.1)


func flower(pos: Vector3, c: String) -> void:
	rb(world, Vector3(0.04, 0.22, 0.04), "#4caf50", pos + Vector3(0, 0.11, 0), 0.015)
	for d in [Vector3(0.06, 0, 0), Vector3(-0.06, 0, 0), Vector3(0, 0, 0.06), Vector3(0, 0, -0.06)]:
		rb(world, Vector3(0.07, 0.04, 0.07), c, pos + Vector3(0, 0.24, 0) + d, 0.02)
	rb(world, Vector3(0.06, 0.05, 0.06), "#ffd54f", pos + Vector3(0, 0.25, 0), 0.02)


# ------------------------------------------------------------------ 렌더

func _env() -> void:
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#a9dcf7")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#ffffff")
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	we.environment = env
	world.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, -35, 0)
	sun.light_energy = 0.75
	world.add_child(sun)
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-20, 150, 0)
	fill.light_energy = 0.18
	world.add_child(fill)


func _shot(name: String) -> void:
	for i in 10:
		await process_frame
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	img.save_png("%s/%s.png" % [out_dir, name])
	print("saved ", name, " ", img.get_size())


const LOOKS := [
	{"skin": "#f6d2b0", "hair": "#3b2618", "hair_style": "short", "top": "#4f8ef7", "bottom": "#34405e", "face": "face_a", "shoes": "#e53935"},
	{"skin": "#e3b08a", "hair": "#2a1c14", "hair_style": "long", "top": "#ff8fb1", "bottom": "#5c6bc0", "bottom_style": "skirt", "face": "face_b", "acc": "band", "acc_col": "#ffffff"},
	{"skin": "#8d5a3c", "hair": "#161012", "hair_style": "curly", "top": "#ffca28", "bottom": "#26a69a", "bottom_style": "shorts", "face": "face_c", "shoes": "#ffffff"},
	{"skin": "#f6d2b0", "hair": "#e3a857", "hair_style": "pigtails", "top": "#9c6ade", "bottom_style": "dress", "face": "face_d", "shoes": "#7e57c2", "collar": true},
	{"skin": "#c68a62", "hair": "#4a2a1a", "hair_style": "ponytail", "top": "#26a69a", "bottom": "#f5f5f5", "bottom_style": "pants", "face": "face_e", "acc": "glasses"},
	{"skin": "#5e3b28", "hair": "#1d1d24", "hair_style": "buns", "top": "#ef5350", "bottom": "#ffd54f", "bottom_style": "skirt", "face": "face_b", "acc": "bow", "acc_col": "#ffd54f"},
	{"skin": "#e3b08a", "hair": "#c0392b", "hair_style": "bob", "top": "#ffffff", "bottom": "#1e88e5", "bottom_style": "dress", "face": "face_a", "collar": true},
	{"skin": "#f6d2b0", "hair": "#6d4c41", "hair_style": "braids", "top": "#66bb6a", "bottom": "#795548", "bottom_style": "pants", "face": "face_c", "acc": "cap", "acc_col": "#1e88e5"},
]


func _go() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		out_dir = args[0]
	DirAccess.make_dir_recursive_absolute(out_dir)
	root.size = Vector2i(1920, 1080)
	root.msaa_3d = Viewport.MSAA_4X
	world = Node3D.new()
	root.add_child(world)
	_env()
	# 1) 8명 줄 세우기(옷장 화면 크기)
	for i in LOOKS.size():
		var k := block_kid(LOOKS[i])
		k.position = Vector3((i - 3.5) * 0.95, 0, 0)
		k.rotation_degrees.y = 12
		world.add_child(k)
	cam = Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.position = Vector3(0, 1.0 + 10.0 * tan(deg_to_rad(6.0)), 10)
	cam.rotation_degrees = Vector3(-6, 0, 0)
	world.add_child(cam)
	cam.current = true
	cam.size = 4.7
	await _shot("01_lineup_front")
	# 2) 지금 아바타와 나란히(같은 배율)
	for c in world.get_children():
		if c is Node3D and c != cam and not (c is WorldEnvironment) and not (c is DirectionalLight3D):
			c.queue_free()
	await process_frame
	var ab = load("res://scripts/world/avatar_builder.gd")
	var old: Node3D = ab.build({"skin": "#f2c8a0", "hair": "#4a3020", "outfit": "#4f8ef7", "hat": "none"})
	old.position = Vector3(-0.8, 0, 0)
	old.rotation_degrees.y = 12
	world.add_child(old)
	var nk := block_kid(LOOKS[0])
	nk.position = Vector3(0.8, 0, 0)
	nk.rotation_degrees.y = 12
	world.add_child(nk)
	cam.size = 2.3
	cam.position = Vector3(0, 0.9 + 10.0 * tan(deg_to_rad(6.0)), 10)
	await _shot("02_old_vs_new")
	# 3) 마을 시점(아이소, 기본 확대 20과 제안 14)
	for c in world.get_children():
		if c is Node3D and c != cam and not (c is WorldEnvironment) and not (c is DirectionalLight3D):
			c.queue_free()
	await process_frame
	ground_tiles(9, Vector3.ZERO)
	for p in [Vector3(-4, 0, -3), Vector3(4, 0, -4), Vector3(-6, 0, 4), Vector3(6, 0, 3), Vector3(-2, 0, -6), Vector3(7, 0, -1)]:
		block_tree(p, 1.0)
	for i in 14:
		flower(Vector3(-5 + i * 0.8, 0, 3.4 + (i % 3) * 0.3), ["#f06292", "#ffca28", "#ba68c8", "#ffffff"][i % 4])
	for i in 4:
		var k2 := block_kid(LOOKS[i * 2 + (1 if i % 2 == 0 else 0)])
		k2.position = Vector3(-1.5 + i * 1.1, 0, 1.4 + (i % 2) * 0.4)
		k2.rotation_degrees.y = 25 + i * 20
		world.add_child(k2)
	var rig := Node3D.new()
	rig.rotation_degrees = Vector3(0, 45, 0)
	world.add_child(rig)
	cam.get_parent().remove_child(cam)
	rig.add_child(cam)
	var pitch := deg_to_rad(-35.0)
	cam.position = Vector3(0, -sin(pitch) * 40.0, cos(pitch) * 40.0)
	cam.rotation = Vector3(pitch, 0, 0)
	rig.position = Vector3(0.3, 0, 1.6)
	cam.size = 20.0
	await _shot("03_town_zoom20")
	cam.size = 12.0
	await _shot("04_town_zoom12")
	print("VISUAL_SPIKE DONE")
	quit()
