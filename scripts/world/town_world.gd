class_name TownWorld
extends Node3D
## MIND TOWN 3D 월드. 땅·길·광장·시설 6곳·장식 자리·나무·울타리·주민과 플레이어·카메라를 코드로 만든다.

const PLOT_COUNT := 8
const SPAWN := Vector3(0, 0, 6)

var player: PlayerController
var rig: CameraRig
var sites := {}            # facility id -> FacilitySite
var npcs := {}             # npc id -> TownNpc
var plots: Array[DecorPlot] = []
var _lamp_core: MeshInstance3D
var _lamp_light: OmniLight3D
var _sun: DirectionalLight3D
var _env: WorldEnvironment


func _ready() -> void:
	name = "TownWorld"
	_build_environment()
	_build_ground()
	_build_plaza()
	for f in Content.facilities():
		var site := FacilitySite.new()
		site.setup(f)
		add_child(site)
		sites[f["id"]] = site
		_build_road(site.position)
	for i in PLOT_COUNT:
		var a := TAU * (float(i) + 0.5) / float(PLOT_COUNT) + deg_to_rad(8)
		var plot := DecorPlot.new()
		plot.setup(i, Vector3(cos(a) * 12.5, 0, sin(a) * 12.5))
		add_child(plot)
		plots.append(plot)
	_build_nature()
	for n in Content.npcs():
		var npc := TownNpc.new()
		npc.setup(n)
		add_child(npc)
		npcs[n["id"]] = npc
	player = PlayerController.new()
	player.position = SPAWN
	add_child(player)
	rig = CameraRig.new()
	rig.target = player
	add_child(rig)
	player.rig = rig
	rig.global_position = player.global_position
	EventBus.facility_stage_changed.connect(_on_stage_changed)
	EventBus.town_grade_changed.connect(func(_g): _refresh_lamp())
	EventBus.decor_changed.connect(_refresh_plots)
	EventBus.mission_updated.connect(refresh_highlights)
	EventBus.mission_completed.connect(func(_m): refresh_highlights())
	EventBus.profile_loaded.connect(refresh_all)
	refresh_all()


func refresh_all() -> void:
	for id in sites.keys():
		sites[id].set_stage(Progression.facility_stage(id) if Game.has_profile() else 0, false)
	_refresh_plots()
	_refresh_lamp()
	refresh_highlights()
	if player:
		player.rebuild_avatar()


func set_input_enabled(on: bool) -> void:
	if player:
		player.set_input_enabled(on)
	if rig:
		rig.input_enabled = on


func _on_stage_changed(facility_id: String, stage: int) -> void:
	if sites.has(facility_id):
		sites[facility_id].set_stage(stage, true)
	_refresh_lamp()


func _refresh_plots() -> void:
	for p in plots:
		p.refresh()


## 메인 미션 대상 NPC 머리 위에 표시
func refresh_highlights() -> void:
	var target := ""
	if Game.has_profile():
		target = String(Missions.current_main().get("target", ""))
	for id in npcs.keys():
		npcs[id].set_highlight(id == target)
	# 시설 대상이면 그 시설의 선생님을 표시
	if sites.has(target):
		var teacher := String(Content.facility(target).get("teacher", ""))
		if npcs.has(teacher):
			npcs[teacher].set_highlight(true)


## 지식의 등불: 마을 등급(0~4)에 따라 밝기가 올라간다.
func _refresh_lamp() -> void:
	var g := 0
	if Game.has_profile():
		g = int(Progression.town_grade()["index"])
	if _lamp_core:
		_lamp_core.material_override = MeshKit.mat(Color("#ffe082") if g > 0 else Color("#b0bec5"), 0.4 + g * 0.6)
	if _lamp_light:
		_lamp_light.light_energy = 0.3 + g * 0.45
		_lamp_light.omni_range = 6.0 + g * 2.5
	if _env:
		_env.environment.ambient_light_energy = 0.5 + g * 0.04
		_env.environment.background_color = Color("#9fd1f2").lerp(Color("#7ec8ff"), g / 4.0)


func _build_environment() -> void:
	_env = WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#9fd1f2")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#ffffff")
	env.ambient_light_energy = 0.5
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	_env.environment = env
	add_child(_env)
	_sun = DirectionalLight3D.new()
	_sun.rotation_degrees = Vector3(-55, -30, 0)
	_sun.light_energy = 0.6
	# 그림자는 끈다(ADR-006): Compatibility 렌더러에서 그림자를 켜면 환경광이 한 번 더 더해져 화면이 하얗게 뜨는
	# 현상을 확인했다. 대신 인물·나무 아래에 동그란 그림자(blob)를 깐다. 저사양 PC에도 유리하다.
	_sun.shadow_enabled = false
	add_child(_sun)


func _build_ground() -> void:
	var ground := MeshKit.cylinder(42.0, 0.4, Color("#9ccc65"), Vector3(0, -0.2, 0), -1.0, 48)
	add_child(ground)
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(90, 0.4, 90)
	cs.shape = sh
	body.add_child(cs)
	body.position = Vector3(0, -0.2, 0)
	add_child(body)


func _build_plaza() -> void:
	add_child(MeshKit.cylinder(7.5, 0.1, Color("#e8dcc4"), Vector3(0, 0.03, 0), -1.0, 40))
	add_child(MeshKit.torus(7.2, 7.6, Color("#cbb994"), Vector3(0, 0.06, 0)))
	# 지식의 등불
	add_child(MeshKit.cylinder(1.3, 0.6, Color("#b0bec5"), Vector3(0, 0.3, 0), 1.0, 16))
	add_child(MeshKit.cylinder(0.25, 3.4, Color("#78909c"), Vector3(0, 2.0, 0), 0.18, 12))
	MeshKit.static_box(self, Vector3(2.2, 2, 2.2), Vector3(0, 1, 0))
	_lamp_core = MeshKit.sphere(0.75, Color("#b0bec5"), Vector3(0, 4.3, 0), 0.4, 20)
	add_child(_lamp_core)
	add_child(MeshKit.torus(0.8, 0.95, Color("#ffd54f"), Vector3(0, 4.3, 0), 0.5))
	_lamp_light = OmniLight3D.new()
	_lamp_light.position = Vector3(0, 4.3, 0)
	_lamp_light.light_color = Color("#ffe082")
	add_child(_lamp_light)
	var label := MeshKit.text3d("지식의 등불", 48, Color("#fff8e1"), Color("#5d4037"))
	label.position = Vector3(0, 5.6, 0)
	add_child(label)


func _build_road(to: Vector3) -> void:
	var flat := Vector3(to.x, 0, to.z)
	var length := flat.length() - 7.0
	var dir := flat.normalized()
	var road := MeshKit.box(Vector3(3.2, 0.06, length), Color("#d7c7a5"), dir * (7.0 + length * 0.5) + Vector3(0, 0.02, 0))
	road.rotation.y = atan2(dir.x, dir.z)
	add_child(road)


func _build_nature() -> void:
	# 나무·덤불·울타리는 수가 많아 MultiMesh로 묶는다(드로우콜 약 300 → 7, NFR-02).
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261216
	var shadow_x: Array = []
	var shadow_c: Array = []
	var trunk_x: Array = []
	var trunk_c: Array = []
	var low_x: Array = []
	var low_c: Array = []
	var top_x: Array = []
	var top_c: Array = []
	var placed := 0
	var guard := 0
	while placed < 46 and guard < 600:
		guard += 1
		var a := rng.randf() * TAU
		var r := rng.randf_range(27.0, 39.0)
		var p := Vector3(cos(a) * r, 0, sin(a) * r)
		var ok := true
		for id in sites.keys():
			if (sites[id] as Node3D).position.distance_to(p) < 7.5:
				ok = false
				break
		if not ok:
			continue
		var leaf := Color("#5cae5a").lerp(Color("#3e8e41"), rng.randf())
		var sc := rng.randf_range(0.9, 1.4)
		var b := Basis.from_scale(Vector3.ONE * sc)
		shadow_x.append(Transform3D(Basis.from_scale(Vector3(sc, 1, sc)), p + Vector3(0, 0.035, 0)))
		shadow_c.append(Color(0.1, 0.12, 0.1, 0.28))
		trunk_x.append(Transform3D(b, p + Vector3(0, 0.6 * sc, 0)))
		trunk_c.append(Color("#8d6e4f"))
		low_x.append(Transform3D(b, p + Vector3(0, 1.7 * sc, 0)))
		low_c.append(leaf)
		top_x.append(Transform3D(b, p + Vector3(0, 2.4 * sc, 0)))
		top_c.append(leaf.lightened(0.08))
		placed += 1
	var blob := MeshKit.cylinder_mesh(1.0, 0.01, -1.0, 20)
	blob.rings = 1
	add_child(MeshKit.multimesh(blob, shadow_x, shadow_c, true, true))
	add_child(MeshKit.multimesh(MeshKit.cylinder_mesh(0.18, 1.2, -1.0, 8), trunk_x, trunk_c))
	add_child(MeshKit.multimesh(MeshKit.cylinder_mesh(1.0, 1.6, 0.0, 12), low_x, low_c))
	add_child(MeshKit.multimesh(MeshKit.cylinder_mesh(0.75, 1.3, 0.0, 12), top_x, top_c))
	var bush_x: Array = []
	var bush_c: Array = []
	for i in 20:
		var a := rng.randf() * TAU
		var r := rng.randf_range(16.0, 25.0)
		var p := Vector3(cos(a) * r, 0, sin(a) * r)
		var ok := true
		for id in sites.keys():
			if (sites[id] as Node3D).position.distance_to(p) < 6.5:
				ok = false
		if ok:
			bush_x.append(Transform3D(Basis.IDENTITY, p + Vector3(0, 0.35, 0)))
			bush_c.append(Color("#7cc36f").lerp(Color("#5aa65a"), rng.randf()))
	var bush_mesh := SphereMesh.new()
	bush_mesh.radius = 0.55
	bush_mesh.height = 1.1
	bush_mesh.radial_segments = 10
	bush_mesh.rings = 5
	add_child(MeshKit.multimesh(bush_mesh, bush_x, bush_c))
	# 울타리
	var post_x: Array = []
	var post_c: Array = []
	for i in 72:
		var a := TAU * float(i) / 72.0
		post_x.append(Transform3D(Basis.IDENTITY, Vector3(cos(a) * 40.5, 0.45, sin(a) * 40.5)))
		post_c.append(Color("#a1887f"))
	var post_mesh := BoxMesh.new()
	post_mesh.size = Vector3(0.18, 0.9, 0.18)
	add_child(MeshKit.multimesh(post_mesh, post_x, post_c))
	var rail := MeshKit.torus(40.4, 40.6, Color("#bcaaa4"), Vector3(0, 0.7, 0))
	add_child(rail)
