extends Node
## tools/capture_y0_spike.gd가 부른다(Y0 시험 렌더). 게임 코드는 바꾸지 않고, 찍는 동안만 빛·하늘·안개 값을 바꿔 본다.
## A = 지금, B = 톤 매핑·하늘 그라데이션·먼 안개·빛 번짐, C = B + 해 그림자.

var main
var out_dir := "/tmp/y0spike"
var only_gentle := false


func _wait(f: int = 6) -> void:
	for i in f:
		await get_tree().process_frame


func _idle() -> void:
	for i in 300:
		if not main.regions.busy:
			return
		await get_tree().process_frame


func _shot(name: String) -> void:
	await _wait(30)
	for i in 3:
		await RenderingServer.frame_post_draw
	get_tree().root.get_texture().get_image().save_png("%s/%s.png" % [out_dir, name])
	print("saved ", name)


func _go(region: String) -> void:
	await _idle()
	main.close_all_modals()
	main.regions.switch_to(region, "", true)
	await _wait(3)
	await _idle()
	await _wait(10)


func _env() -> Environment:
	for n in get_tree().root.find_children("*", "WorldEnvironment", true, false):
		if n.is_inside_tree() and (n as WorldEnvironment).environment:
			return (n as WorldEnvironment).environment
	return null


func _sun() -> DirectionalLight3D:
	for n in get_tree().root.find_children("*", "DirectionalLight3D", true, false):
		if n.is_inside_tree() and n.is_visible_in_tree():
			return n
	return null


func _look_b(env: Environment, sun: DirectionalLight3D, shadows: bool, fog: bool = true, filmic: bool = true) -> void:
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color("#5fb4ee")
	sm.sky_horizon_color = Color("#d9f0ff")
	sm.ground_horizon_color = Color("#d9f0ff")
	sm.ground_bottom_color = Color("#a8d8a0")
	sm.sun_angle_max = 30.0
	sky.sky_material = sm
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	if filmic:
		env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
		env.tonemap_exposure = 1.05
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.ambient_light_color = Color("#e6f2ff")
		env.ambient_light_energy = 0.55
	env.fog_enabled = fog
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_light_color = Color("#d9f0ff")
	env.fog_depth_begin = 45.0
	env.fog_depth_end = 140.0
	env.fog_density = 1.0
	env.glow_enabled = true
	env.glow_intensity = 0.6
	env.glow_bloom = 0.05
	env.glow_hdr_threshold = 1.0
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.08
	env.adjustment_contrast = 1.06
	if sun:
		sun.light_color = Color("#fff4e0")
		sun.light_energy = 0.75
		sun.shadow_enabled = shadows
		sun.shadow_opacity = 0.55
		sun.directional_shadow_max_distance = 60.0


func _abc(prefix: String) -> void:
	var env := _env()
	var sun := _sun()
	print(prefix, " env=", env != null, " sun=", sun != null)
	await _shot(prefix + "_A_now")
	if env == null:
		return
	var keep := env.duplicate()
	var keep_sun := {}
	if sun:
		keep_sun = {"c": sun.light_color, "e": sun.light_energy, "s": sun.shadow_enabled}
	if only_gentle:
		_look_b(env, sun, false, false, false)
		await _shot(prefix + "_D_sky_glow_only")
		_look_b(env, sun, false, true, false)
		env.fog_depth_begin = 90.0
		env.fog_depth_end = 260.0
		await _shot(prefix + "_E_sky_glow_far_fog")
	else:
		_look_b(env, sun, false)
		await _shot(prefix + "_B_sky_fog_tone")
		_look_b(env, sun, true)
		await _shot(prefix + "_C_plus_shadow")
	# 되돌리기
	for k in ["background_mode", "sky", "tonemap_mode", "tonemap_exposure", "ambient_light_color", "ambient_light_energy",
			"fog_enabled", "glow_enabled", "adjustment_enabled"]:
		env.set(k, keep.get(k))
	if sun:
		sun.light_color = keep_sun["c"]
		sun.light_energy = keep_sun["e"]
		sun.shadow_enabled = keep_sun["s"]


func run() -> void:
	for a in OS.get_cmdline_user_args():
		if a == "gentle":
			only_gentle = true
		elif not String(a).begins_with("--"):
			out_dir = String(a)
	DirAccess.make_dir_recursive_absolute(out_dir)
	Game.repository = JsonFileRepository.new("user://capture_y0s")
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)
	Settings.config_path = "user://capture_y0s_settings.cfg"
	Settings.reduce_motion = true
	Settings.master_volume = 0.0
	Settings.camera_mode = "iso"
	main = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	await _wait(30)
	Game.new_profile(1, "하늘", 3, {"hair_style": "ponytail", "hair": "#6d4c41", "outfit": "#4caf50", "pet": "pet_puppy"})
	Game.complete_tutorial()
	Game.state.adventure.open_world("w1")
	main.enter_town()
	await _wait(20)
	main.close_all_modals()
	await _idle()
	await _abc("s1_town")
	await _go("isl_w1")
	Settings.camera_mode = "third"
	for n in get_tree().root.find_children("*", "Node3D", true, false):
		if n is CameraRig and n.is_inside_tree():
			n.set_mode("third")
	await _wait(10)
	await _abc("s2_island_third")
	await _go("forest")
	await _abc("s3_forest")
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)
	get_tree().quit(0)
