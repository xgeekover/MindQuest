class_name SnowStage
extends SubViewportContainer
## 3.8.1 눈꽃 마을 놀이 창의 3D 무대(눈사람 꾸미기·눈 결정 만들기·고드름 실로폰).
## 하늘·눈 바닥·눈 쌓인 소나무·내리는 눈이 있는 작은 3D 세상을 창 안에 띄운다(FigureStage와 같은 방식).
## - pivot 아래에 모형을 둔다. 마우스로 끌면 돌아가고(draggable), 거의 움직이지 않고 떼면 clicked를 보낸다.
## - spin_mode: "spin" 천천히 한 바퀴씩, "sway" 좌우로 살짝, "none" 멈춤. 움직임 줄이기가 켜져 있으면 저절로 움직이지 않고
##   내리는 눈·반짝이 터짐도 없다.
## - stage_theme "desert"(3.9.0 사막 마을 놀이): 따뜻한 하늘, 모래 바닥, 모래 언덕·선인장, 내리는 눈 없음.
## - stage_theme "cloud"(3.10.0 구름 마을 꾸미기): 연분홍·하늘색 하늘, 구름 바닥, 뒤쪽 구름 더미, 내리는 눈 없음.
## - stage_theme "sea"(3.11.0 바닷속 마을 꾸미기): 위는 밝고 아래로 갈수록 짙은 바다색, 모래 바닥, 뒤쪽 바위·해초, 내리는 눈 없음.
## - stage_theme "dino"(3.12.0 쥐라기 마을 꾸미기): 따뜻한 살굿빛 하늘, 이끼 흙 바닥, 뒤쪽 양치식물·소철·이끼 바위, 내리는 눈 없음.
## - stage_theme "cave"(3.15.0 땅속 마을 꾸미기): 보랏빛 동굴 어둠, 돌바닥, 뒤쪽 수정·버섯·종유석 기둥, 내리는 눈 없음.
## 외부 모델·텍스처 파일 없이 코드로 만든다.

signal clicked(pos: Vector2)

var vp: SubViewport
var world: Node3D
var pivot: Node3D
var cam: Camera3D
var sun: DirectionalLight3D
var night := false
var stage_theme := "snow"
var draggable := true
var spin_mode := "spin"
var spin_speed := 0.35
var _drag := false
var _press := Vector2.ZERO
var _moved := 0.0
var _t := 0.0
var _snow: CPUParticles3D
var _base_yaw := 0.0
var _outline_t := 0.0
var _env: Environment
static var _outline_mat: StandardMaterial3D


func _init(p_night := false, decor := true, p_theme := "snow") -> void:
	night = p_night
	stage_theme = p_theme
	stretch = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	vp = SubViewport.new()
	vp.own_world_3d = true
	vp.size = Vector2i(640, 480)
	vp.msaa_3d = Viewport.MSAA_4X
	add_child(vp)
	world = Node3D.new()
	world.name = "World"
	vp.add_child(world)
	_build_env()
	if decor:
		if stage_theme == "desert":
			_build_sand()
		elif stage_theme == "cloud":
			_build_clouds()
		elif stage_theme == "sea":
			_build_seabed()
		elif stage_theme == "dino":
			_build_jungle()
		elif stage_theme == "cave":
			_build_cavern()
		else:
			_build_ground()
	pivot = Node3D.new()
	pivot.name = "Pivot"
	world.add_child(pivot)
	cam = Camera3D.new()
	world.add_child(cam)
	set_view(Vector3(0, 1.0, 0), 5.0, 1.6)
	if not Settings.reduce_motion and stage_theme == "snow":
		_build_snowfall()
	gui_input.connect(_on_input)


func _build_env() -> void:
	var env := WorldEnvironment.new()
	var e := Environment.new()
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	var desert := stage_theme == "desert"
	var cloud := stage_theme == "cloud"
	var sea := stage_theme == "sea"
	var dino := stage_theme == "dino"
	var cave := stage_theme == "cave"
	var hc := Settings.high_contrast
	if sea:
		sm.sky_top_color = Color("#3fa7c9")
		sm.sky_horizon_color = Color("#16607e")
		sm.ground_horizon_color = Color("#16607e")
		sm.ground_bottom_color = Color("#0d3f57")
	elif cave:
		sm.sky_top_color = Color("#3a2f5e")
		sm.sky_horizon_color = Color("#6b5590")
		sm.ground_horizon_color = Color("#6b5590")
		sm.ground_bottom_color = Color("#3b3050")
	elif dino:
		sm.sky_top_color = Color("#6fb3d9")
		sm.sky_horizon_color = Color("#f5d9a8")
		sm.ground_horizon_color = Color("#f5d9a8")
		sm.ground_bottom_color = Color("#c9b78a")
	elif cloud:
		sm.sky_top_color = Color("#7fb6ef")
		sm.sky_horizon_color = Color("#fbe3f1")
		sm.ground_horizon_color = Color("#fbe3f1")
		sm.ground_bottom_color = Color("#eae4f7")
	elif desert:
		sm.sky_top_color = Color("#3f8fd0")
		sm.sky_horizon_color = Color("#f6d39b")
		sm.ground_horizon_color = Color("#f6d39b")
		sm.ground_bottom_color = Color("#e8c48a")
	elif night:
		sm.sky_top_color = Color("#0e2a52")
		sm.sky_horizon_color = Color("#3f6f9e")
		sm.ground_horizon_color = Color("#3f6f9e")
		sm.ground_bottom_color = Color("#1c3a5e")
	else:
		sm.sky_top_color = Color("#4f8fcf")
		sm.sky_horizon_color = Color("#cfe4f5")
		sm.ground_horizon_color = Color("#cfe4f5")
		sm.ground_bottom_color = Color("#cfe0ee")
	sm.sun_angle_max = 0.0
	sky.sky_material = sm
	e.background_mode = Environment.BG_SKY
	e.sky = sky
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("#e6d8f5") if cave else Color("#f2e6c8") if dino else Color("#bfe9f2") if sea else Color("#f3e8ff") if cloud else (Color("#ffe6c4") if desert else (Color("#9fc3e8") if night else Color("#dcecfa")))
	e.ambient_light_energy = 0.42 if cave else 0.36 if dino else 0.42 if sea else 0.34 if cloud else (0.3 if desert else (0.55 if night else 0.75))   # 3.10.1 사막 0.42→0.3: 진한 색이 바래지 않게
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	e.glow_enabled = true
	e.glow_intensity = 0.12 if cloud else (0.25 if desert else 0.6)   # 모래·유리·흰 구름이 하얗게 바래지 않게
	e.glow_bloom = 0.05
	if cloud or desert or sea or dino or cave:
		# 밝은 하늘이 반들반들한 블록에 비쳐 색이 바래지 않게: 하늘 반사를 끄고 선형 톤으로 살짝 낮춘다
		# (3.10.0 구름, 3.10.1 사막에도. 모래 병의 파랑이 연보라로, 물길 판이 하얗게 뜨던 것)
		e.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
		e.glow_enabled = false
		e.tonemap_mode = Environment.TONE_MAPPER_LINEAR
		e.tonemap_exposure = 0.9 if cloud else 0.95
	if hc:
		# 3.10.1 고대비: 하늘을 어둡게 해 밝은 모형이 또렷이 떠 보이게(모형에는 검은 윤곽선)
		for k in ["sky_top_color", "sky_horizon_color", "ground_horizon_color", "ground_bottom_color"]:
			sm.set(k, (sm.get(k) as Color).lerp(Color("#141a2e"), 0.7))
	env.environment = e
	_env = e
	world.add_child(env)
	sun = DirectionalLight3D.new()
	sun.rotation = Vector3(deg_to_rad(-48), deg_to_rad(35), 0)
	sun.light_energy = 0.82 if cave else 0.85 if dino else 0.8 if sea else 0.72 if cloud else (0.8 if desert else (0.55 if night else 1.0))
	sun.light_color = Color("#ffe6c0") if cave else Color("#fff0d0") if dino else Color("#e6fbff") if sea else Color("#fff0d4") if desert else (Color("#cfe2ff") if night else Color("#fff6e8"))
	sun.shadow_enabled = true
	world.add_child(sun)
	# 뒤쪽 테두리 빛: 얼음·눈 가장자리가 반짝이게
	var rim := DirectionalLight3D.new()
	rim.rotation = Vector3(deg_to_rad(-20), deg_to_rad(200), 0)
	rim.light_energy = 0.45 if night else 0.35
	rim.light_color = Color("#a99cff") if cave else Color("#c8e6a0") if dino else Color("#7fe0d8") if sea else Color("#ffd8a0") if desert else (Color("#ffc8e8") if cloud else Color("#a8d8ff"))
	world.add_child(rim)


func _build_ground() -> void:
	var g := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 9.0
	cyl.bottom_radius = 9.0
	cyl.height = 0.1
	cyl.radial_segments = 40
	g.mesh = cyl
	g.material_override = MeshKit.mat(Color("#dfe9f3") if night else Color("#f4f8fc"), 0.0, 0.9)
	g.position.y = -0.05
	world.add_child(g)
	# 둥근 눈 더미와 눈 쌓인 소나무(뒤쪽). 한 메시로 구워 그리기 호출을 줄인다.
	var decor := Node3D.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 381
	for k in 7:
		var a := lerpf(-2.4, -0.7, float(k) / 6.0)
		var r := rng.randf_range(4.8, 6.5)
		var mound := MeshKit.sphere(rng.randf_range(0.5, 0.9), Color("#f7fbff"), Vector3(cos(a) * r, -0.15, sin(a) * r), 0.0, 14)
		mound.scale = Vector3(1.6, 0.55, 1.2)
		decor.add_child(mound)
	for p in [Vector3(-4.2, 0, -4.6), Vector3(3.6, 0, -5.4), Vector3(-1.2, 0, -7.2), Vector3(5.6, 0, -2.6), Vector3(-6.0, 0, -1.8)]:
		_pine(decor, p, rng.randf_range(0.8, 1.15))
	var baked := MeshKit.bake(decor)
	baked.name = "Decor"
	world.add_child(baked)


## 3.9.0 사막 바닥: 모래 원판, 뒤쪽 모래 언덕과 선인장·바위(한 메시로 굽기)
func _build_sand() -> void:
	var g := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 9.0
	cyl.bottom_radius = 9.0
	cyl.height = 0.1
	cyl.radial_segments = 40
	g.mesh = cyl
	g.material_override = MeshKit.mat(Color("#e3c08a"), 0.0, 0.95)
	g.position.y = -0.05
	world.add_child(g)
	var decor := Node3D.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 390
	for k in 6:
		var a := lerpf(-2.5, -0.6, float(k) / 5.0)
		var r := rng.randf_range(5.6, 7.4)
		var dune := MeshKit.sphere(rng.randf_range(1.0, 1.6), Color("#e9c88f").darkened(rng.randf_range(0.0, 0.06)), Vector3(cos(a) * r, -0.3, sin(a) * r), 0.0, 14)
		dune.scale = Vector3(1.8, 0.5, 1.1)
		decor.add_child(dune)
	for p in [Vector3(-4.8, 0, -5.0), Vector3(4.2, 0, -5.6), Vector3(7.0, 0, -4.2)]:
		TrainRideRegion.cactus(decor, p, rng.randf_range(0.8, 1.1))
	for p in [Vector3(-6.2, 0, -3.4), Vector3(1.6, 0, -6.6)]:
		var rock := MeshKit.box(Vector3(0.9, 0.5, 0.7), Color("#c8915a"), p + Vector3(0, 0.22, 0))
		rock.rotation.y = rng.randf() * TAU
		decor.add_child(rock)
	var baked := MeshKit.bake(decor)
	baked.name = "Decor"
	world.add_child(baked)


## 3.10.0 구름 바닥: 연보라빛 흰 구름 원판, 뒤쪽 구름 더미와 작은 무지개 조각(한 메시로 굽기)
func _build_clouds() -> void:
	var g := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 9.0
	cyl.bottom_radius = 9.0
	cyl.height = 0.1
	cyl.radial_segments = 40
	g.mesh = cyl
	# 3.10.1 보완: 이 무대 빛(해·둘레빛·주변광)에서는 밝은 바닥색이 하얗게 넘쳐 보여서(#cdc4e3 → 흰색),
	# 바닥과 구름 덩이는 한 단계 진한 색으로 칠해 화면에서 연보라·분홍·하늘 파스텔로 보이게 한다.
	g.material_override = MeshKit.mat(Color("#a59cbd"), 0.0, 0.95)
	g.position.y = -0.05
	world.add_child(g)
	var decor := Node3D.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 3100
	for k in 9:
		var a := lerpf(-2.6, -0.5, float(k) / 8.0)
		var r := rng.randf_range(5.2, 7.2)
		var puff := MeshKit.sphere(rng.randf_range(0.8, 1.4), [Color("#c9c0dd"), Color("#d8c3d3"), Color("#bfc9df")][k % 3], Vector3(cos(a) * r, -0.1, sin(a) * r), 0.0, 14)
		puff.scale = Vector3(1.5, 0.7, 1.1)
		decor.add_child(puff)
	# 멀리 작은 무지개 조각
	for b in 4:
		var rr := 3.0 - 0.25 * float(b)
		for k in 8:
			var am := PI * (float(k) + 0.5) / 8.0
			var seg := MeshKit.box(Vector3(0.24, rr * PI / 8.0 + 0.04, 0.2), Color(["#ef9a9a", "#ffe082", "#a5d6a7", "#90caf9"][b]), Vector3(4.2 + cos(am) * rr, sin(am) * rr - 0.4, -6.4))
			seg.rotation.z = am
			decor.add_child(seg)
	var baked := MeshKit.bake(decor)
	baked.name = "Decor"
	world.add_child(baked)


## 3.11.0 바닷속 무대: 모래 바닥(빛에 하얗게 넘치지 않게 한 단계 진한 모래색), 뒤쪽 둥근 바위·해초·산호.
func _build_seabed() -> void:
	var g := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 9.0
	cyl.bottom_radius = 9.0
	cyl.height = 0.1
	cyl.radial_segments = 40
	g.mesh = cyl
	g.material_override = MeshKit.mat(Color("#85603a"), 0.0, 0.95)   # 물빛 주변광에 올리브색으로 보이지 않게 따뜻한 모래색
	g.position.y = -0.05
	world.add_child(g)
	var decor := Node3D.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 3110
	for k in 8:
		var a := lerpf(-2.6, -0.5, float(k) / 7.0)
		var r := rng.randf_range(5.0, 7.0)
		var p := Vector3(cos(a) * r, 0, sin(a) * r)
		if k % 3 == 0:
			var rock := MeshKit.sphere(rng.randf_range(0.7, 1.2), Color("#5f7d86"), p + Vector3(0, -0.1, 0), 0.0, 12)
			rock.scale = Vector3(1.4, 0.7, 1.1)
			decor.add_child(rock)
		elif k % 3 == 1:
			for j in 3:
				var h := rng.randf_range(1.6, 2.6)
				var kelp := MeshKit.box(Vector3(0.14, h, 0.1), Color("#3f8f5a"), p + Vector3(0.25 * float(j - 1), h * 0.5, 0), 0.3)
				kelp.rotation.z = rng.randf_range(-0.15, 0.15)
				decor.add_child(kelp)
		else:
			var cc: Color = [Color("#ef7a6d"), Color("#f2a65a"), Color("#c47ad1")][k % 3]
			decor.add_child(MeshKit.cylinder(0.12, 0.9, cc, p + Vector3(0, 0.45, 0), -1.0, 8))
			for q in [Vector3(0.3, 0.9, 0), Vector3(-0.25, 1.05, 0.1), Vector3(0.05, 1.25, -0.1)]:
				decor.add_child(MeshKit.sphere(0.22, cc, p + q, 0.0, 8))
	var baked := MeshKit.bake(decor)
	baked.name = "Decor"
	world.add_child(baked)


## 3.12.0 쥐라기 무대: 이끼 흙 바닥(빛에 바래지 않게 한 단계 진한 흙색), 뒤쪽 양치식물·소철·나무고사리·이끼 바위(꽃·풀 없음).
func _build_jungle() -> void:
	var g := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 9.0
	cyl.bottom_radius = 9.0
	cyl.height = 0.1
	cyl.radial_segments = 40
	g.mesh = cyl
	g.material_override = MeshKit.mat(Color("#7d6a40"), 0.0, 0.95)
	g.position.y = -0.05
	world.add_child(g)
	var decor := Node3D.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 3120
	for k in 8:
		var a := lerpf(-2.6, -0.5, float(k) / 7.0)
		var r := rng.randf_range(5.0, 7.0)
		var p := Vector3(cos(a) * r, 0, sin(a) * r)
		match k % 4:
			0:
				DinoFlora.rock(decor, p, rng.randf_range(0.8, 1.1))
			1:
				DinoFlora.fern(decor, p, rng.randf_range(1.0, 1.4), rng.randf() * TAU)
			2:
				DinoFlora.cycad(decor, p, rng.randf_range(0.9, 1.2))
			_:
				DinoFlora.tree_fern(decor, p, rng.randf_range(0.8, 1.0))
	var baked := MeshKit.bake(decor)
	baked.name = "Decor"
	world.add_child(baked)


## 3.15.0 땅속 무대: 돌바닥, 뒤쪽 수정 무리·빛나는 버섯·석순과 돌기둥(한 메시로 굽기)
func _build_cavern() -> void:
	var g := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 9.0
	cyl.bottom_radius = 9.0
	cyl.height = 0.1
	cyl.radial_segments = 40
	g.mesh = cyl
	g.material_override = MeshKit.mat(Color("#6f6076"), 0.0, 0.95)
	g.position.y = -0.05
	world.add_child(g)
	var decor := Node3D.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 3150
	for k in 9:
		var a := lerpf(-2.6, -0.5, float(k) / 8.0)
		var r := rng.randf_range(5.0, 7.0)
		var p := Vector3(cos(a) * r, 0, sin(a) * r)
		match k % 3:
			0:
				CaveKit.crystals(decor, p, rng.randf_range(0.9, 1.3), CaveKit.GEMS[k % CaveKit.GEMS.size()], 0.35, k)
			1:
				CaveKit.stalagmite(decor, p, rng.randf_range(1.4, 2.4), Color("#8a7a8f"))
			_:
				CaveKit.mushroom(decor, p, rng.randf_range(0.9, 1.3), CaveKit.CAPS[k % CaveKit.CAPS.size()], 0.5)
	var baked := MeshKit.bake(decor)
	baked.name = "Decor"
	world.add_child(baked)


## 눈 쌓인 소나무(층층 원뿔 + 흰 눈 모자)
static func _pine(n: Node3D, p: Vector3, sc: float) -> void:
	n.add_child(MeshKit.cylinder(0.14 * sc, 0.8 * sc, Color("#6d4c41"), p + Vector3(0, 0.4 * sc, 0), -1.0, 8))
	for k in 3:
		var r := (1.1 - 0.28 * k) * sc
		var y := (0.75 + 0.7 * k) * sc
		n.add_child(MeshKit.cone(r, 1.05 * sc, Color("#2e6b4f"), p + Vector3(0, y + 0.52 * sc, 0), 10))
		n.add_child(MeshKit.cone(r * 0.6, 0.48 * sc, Color("#ffffff"), p + Vector3(0, y + 0.92 * sc, 0), 10))


func _build_snowfall() -> void:
	_snow = CPUParticles3D.new()
	_snow.name = "Snowfall"
	_snow.amount = 140
	_snow.lifetime = 7.0
	_snow.preprocess = 7.0
	_snow.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_snow.emission_box_extents = Vector3(6.0, 0.1, 4.0)
	_snow.position = Vector3(0, 4.6, -0.5)
	_snow.direction = Vector3(0.2, -1, 0)
	_snow.spread = 12.0
	_snow.gravity = Vector3(0, -0.35, 0)
	_snow.initial_velocity_min = 0.35
	_snow.initial_velocity_max = 0.7
	_snow.scale_amount_min = 0.6
	_snow.scale_amount_max = 1.3
	# 둥근 눈송이(작은 구)
	var q := SphereMesh.new()
	q.radius = 0.028
	q.height = 0.056
	q.radial_segments = 6
	q.rings = 3
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(1, 1, 1, 0.92)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	q.material = m
	_snow.mesh = q
	world.add_child(_snow)


## 카메라: target을 바라보며 distance만큼 떨어지고 height만큼 위에서 본다.
func set_view(target: Vector3, distance: float, height: float, fov := 35.0) -> void:
	cam.fov = fov
	var p := target + Vector3(0, height, distance)
	cam.look_at_from_position(p, target, Vector3.UP)


## pivot 아래 모형을 바꾼다(앞 모형은 지운다).
func set_model(m: Node3D) -> void:
	for ch in pivot.get_children():
		pivot.remove_child(ch)
		ch.queue_free()
	if m:
		pivot.add_child(m)


## 3.10.1 고대비: 무대 위 모형마다 검은 윤곽선(안팎을 뒤집어 조금 부풀린 껍질을 겹쳐 그림)
static func outline_material() -> StandardMaterial3D:
	if _outline_mat == null:
		_outline_mat = StandardMaterial3D.new()
		_outline_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_outline_mat.albedo_color = Color("#0b0b12")
		_outline_mat.cull_mode = BaseMaterial3D.CULL_FRONT
		_outline_mat.grow = true
		_outline_mat.grow_amount = 0.025
	return _outline_mat


static func apply_outline(root: Node) -> void:
	for ch in root.get_children():
		if ch is MeshInstance3D and (ch as MeshInstance3D).material_overlay == null:
			(ch as MeshInstance3D).material_overlay = outline_material()
		apply_outline(ch)


## 3.10.1: 무대 뒤를 한 가지 색으로(물길 판처럼 밝은 판이 밝은 하늘에 묻히지 않게). 고대비면 더 어둡게.
func set_backdrop(col: Color) -> void:
	if _env == null:
		return
	_env.background_mode = Environment.BG_COLOR
	_env.background_color = col.lerp(Color("#141a2e"), 0.7) if Settings.high_contrast else col


## 처음 바라보는 각도(흔들기 가운데)
func set_yaw(y: float) -> void:
	_base_yaw = y
	pivot.rotation.y = y


func model() -> Node3D:
	return pivot.get_child(0) if pivot.get_child_count() > 0 else null


## 3D 자리 → 이 무대 위 화면 자리(클릭 판정용)
func screen_of(p: Vector3) -> Vector2:
	var s := cam.unproject_position(p)
	var k := Vector2(size.x / maxf(1.0, float(vp.size.x)), size.y / maxf(1.0, float(vp.size.y)))
	return s * k


## 반짝이 한 번 터뜨리기(완성·두드림). 움직임 줄이기면 하지 않는다.
func burst(at: Vector3, color := Color("#e8f7ff"), count := 26) -> void:
	if Settings.reduce_motion:
		return
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.emitting = false
	p.amount = count
	p.lifetime = 0.9
	p.explosiveness = 0.95
	p.direction = Vector3(0, 1, 0)
	p.spread = 180.0
	p.initial_velocity_min = 0.6
	p.initial_velocity_max = 1.6
	p.gravity = Vector3(0, -1.2, 0)
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.2
	var q := QuadMesh.new()
	q.size = Vector2(0.07, 0.07)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.albedo_color = color
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = 2.0
	q.material = m
	p.mesh = q
	p.position = at
	world.add_child(p)
	p.emitting = true
	get_tree().create_timer(1.4).timeout.connect(p.queue_free)


func _process(delta: float) -> void:
	_t += delta
	_outline_t -= delta
	if Settings.high_contrast and _outline_t <= 0.0:
		_outline_t = 0.3
		apply_outline(pivot)
	if _drag or Settings.reduce_motion:
		return
	match spin_mode:
		"spin":
			pivot.rotation.y = wrapf(pivot.rotation.y + delta * spin_speed, -PI, PI)
		"sway":
			pivot.rotation.y = _base_yaw + sin(_t * 0.6) * 0.45


func _on_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_drag = true
			_press = event.position
			_moved = 0.0
		else:
			_drag = false
			if _moved < 8.0:
				clicked.emit(event.position)
		accept_event()
	elif event is InputEventMouseMotion and _drag:
		_moved += event.relative.length()
		if draggable and _moved >= 8.0:
			pivot.rotation.y = wrapf(pivot.rotation.y + event.relative.x * 0.01, -PI, PI)
			_base_yaw = pivot.rotation.y - sin(_t * 0.6) * 0.45
		accept_event()
