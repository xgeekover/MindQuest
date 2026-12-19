extends Node
## V1 캡처 실행기. 줄 세우기 장면(게임과 따로) → 실제 게임 마을·가방·모험.
## 임시 저장소(user://capture_v1)에 프로필을 만들고 끝나면 지운다. 결과 수치는 <출력폴더>/v1_stats.json.

var out_dir := "user://screens_v1"
var main
var stats := {}

const LOOKS := [
	{},
	{"skin": "#e0ac83", "hair": "#1f1f1f", "hair_style": "long", "outfit": "#ff8fb1", "bottom_style": "skirt", "bottom": "#5c6bc0", "eyes": "big", "mouth": "open", "face_marks": "blush,lashes", "eye_color": "#8a5ac8"},
	{"skin": "#8d5a3c", "hair": "#1f1f1f", "hair_style": "puff", "outfit": "#f5c542", "bottom_style": "shorts", "bottom": "#26a69a", "eyes": "smile", "mouth": "grin"},
	{"skin": "#ffe0c4", "hair": "#e8c35d", "hair_style": "pigtails", "outfit": "#9c6ade", "onepiece": "dress", "eyes": "round", "mouth": "small", "face_marks": "blush,freckles,lashes", "eye_color": "#5a8ad6"},
	{"skin": "#c68a62", "hair": "#4a3020", "hair_style": "ponytail", "outfit": "#26a69a", "top_style": "hoodie", "bottom_style": "pants", "bottom": "#f5f5f5", "eyes": "gentle", "eye_color": "#4fa36a", "face_marks": "blush,lashes"},
	{"skin": "#4f3222", "hair": "#1f1f1f", "hair_style": "buns", "outfit": "#e85d5d", "top_style": "cardigan", "bottom_style": "skirt", "bottom": "#ffd54f", "eyes": "big", "mouth": "smile", "face_marks": "blush,lashes"},
	{"skin": "#f2c8a0", "hair": "#c0392b", "hair_style": "bob", "outfit": "#80deea", "onepiece": "dress", "eyes": "wink", "mouth": "side", "face_marks": "blush,lashes"},
	{"skin": "#a8714b", "hair": "#6d4c41", "hair_style": "braids", "outfit": "#4caf50", "top_style": "collar", "bottom_style": "overalls", "bottom": "#1e88e5", "eyes": "dot", "mouth": "oh"},
	{"skin": "#6b4430", "hair": "#2b2b3a", "hair_style": "curly", "outfit": "#ff9f43", "top_style": "tee", "bottom_style": "pants", "bottom": "#34405e", "brows": "thick"},
	{"skin": "#f2c8a0", "hair": "#d08a3c", "hair_style": "halfup", "outfit": "#b39ddb", "onepiece": "jumpsuit", "eyes": "round", "face_marks": "lashes", "brows": "thin"},
	{"skin": "#e0ac83", "hair": "#4a3020", "hair_style": "side", "outfit": "#5c6bc0", "top_style": "collar", "bottom_style": "pants", "bottom": "#795548", "brows": "raised"},
	{"skin": "#8d5a3c", "hair": "#1f1f1f", "hair_style": "spiky", "outfit": "#e85d5d", "top_style": "hoodie", "bottom_style": "shorts", "bottom": "#2b2b3a", "mouth": "open"},
]
const HATS := ["hat_cap", "hat_beanie", "hat_flower", "hat_helmet", "hat_wizard", "hat_crown", "hat_grad"]
const ACCS := ["acc_glasses", "acc_ribbon", "acc_scarf", "acc_backpack", "acc_headphones", "acc_badge"]
const SHOES := ["shoes_sneaker_red", "shoes_sneaker_blue", "shoes_boot", "shoes_rain", "shoes_star"]


func _wait(f: int = 6) -> void:
	for i in f:
		await get_tree().process_frame


func _shot(name: String) -> void:
	await _wait(8)
	await RenderingServer.frame_post_draw
	var img := get_tree().root.get_texture().get_image()
	var path := "%s/%s.png" % [out_dir, name]
	img.save_png(path)
	print("saved ", path, " ", img.get_size())


func _dc() -> int:
	var dc := 0
	for i in 10:
		await RenderingServer.frame_post_draw
		dc = maxi(dc, int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))
	return dc


func _stage() -> Node3D:
	var w := Node3D.new()
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#a9dcf7")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color.WHITE
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	we.environment = env
	w.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, -35, 0)
	sun.light_energy = 0.75
	w.add_child(sun)
	var cam := Camera3D.new()
	cam.name = "Cam"
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.rotation_degrees = Vector3(-6, 0, 0)
	w.add_child(cam)
	return w


func _lineup() -> void:
	var w := _stage()
	get_tree().root.add_child(w)
	var cam: Camera3D = w.get_node("Cam")
	cam.current = true
	# 1) 꾸미기 12명
	var t0 := Time.get_ticks_usec()
	for i in LOOKS.size():
		var a := AvatarBuilder.build(LOOKS[i])
		a.position = Vector3((i - 5.5) * 0.95, 0, 0)
		a.rotation_degrees.y = 12
		w.add_child(a)
	stats["build_ms_per_avatar"] = snappedf(float(Time.get_ticks_usec() - t0) / 1000.0 / LOOKS.size(), 0.01)
	cam.size = 4.6
	cam.position = Vector3(0, 1.0 + 10.0 * tan(deg_to_rad(6.0)), 10)
	await _shot("01_lineup_looks")
	for c in w.get_children():
		if c.name.begins_with("Avatar") or c is Node3D and c.has_node("Body"):
			c.queue_free()
	await _wait(2)
	# 2) 모자 7·장식 6·신발 5 (기존 아이템 id 그대로)
	var row := 0
	var col := 0
	var items: Array = []
	for h in HATS:
		items.append({"hat": h, "hair_style": ["short", "long", "buns", "puff", "ponytail", "curly", "bob"][HATS.find(h)]})
	for a2 in ACCS:
		items.append({"accessory": a2, "hair_style": ["bob", "pigtails", "short", "side", "curly", "long"][ACCS.find(a2)]})
	for s2 in SHOES:
		items.append({"shoes": s2, "bottom_style": "shorts"})
	for i in items.size():
		var av: Dictionary = items[i]
		av["skin"] = AvatarLook.SKINS[i % 8]
		var a := AvatarBuilder.build(av)
		a.position = Vector3((col - 4.5) * 0.95, -row * 2.05, 0)
		a.rotation_degrees.y = 20
		w.add_child(a)
		col += 1
		if col >= 10:
			col = 0
			row += 1
	cam.size = 4.6 * 1.05
	cam.position = Vector3(0, -0.05 + 10.0 * tan(deg_to_rad(6.0)), 10)
	await _shot("02_lineup_items")
	w.queue_free()
	await _wait(4)


func run() -> void:
	DirAccess.make_dir_recursive_absolute(out_dir)
	Game.repository = JsonFileRepository.new("user://capture_v1")
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)
	Settings.config_path = "user://capture_v1_settings.cfg"
	Settings.reduce_motion = true
	Settings.master_volume = 0.0
	Settings.graphics_quality = 1
	Settings.apply_quality()
	get_tree().root.size = Vector2i(1920, 1080)
	await _wait(4)
	await _lineup()
	main = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	await _wait(20)
	Game.new_profile(1, "하늘", 2, LOOKS[1])
	Game.complete_tutorial()
	main.enter_town()
	await _wait(10)
	main.close_all_modals()
	while Quests.has_story():
		Quests.take_story()
	main.close_all_modals()
	for iid in ["hat_flower", "acc_ribbon", "shoes_sneaker_red", "pet_puppy"]:
		Game.add_item(iid)
	Game.set_avatar_value("accessory", "acc_ribbon")
	Game.set_avatar_value("shoes", "shoes_sneaker_red")
	Game.set_avatar_value("pet", "pet_puppy")
	await _wait(20)
	stats["town_zoom14_draw_calls"] = await _dc()
	await _shot("03_town_zoom14_fhd")
	main.world.rig.zoom = 8.0
	await _wait(40)
	await _shot("04_town_zoom8_fhd")
	main.world.rig.zoom = CameraRig.ZOOM_DEFAULT
	get_tree().root.size = Vector2i(1280, 720)
	await _wait(40)
	await _shot("05_town_zoom14_720p")
	get_tree().root.size = Vector2i(1920, 1080)
	await _wait(10)
	main.open_menu("bag")
	await _wait(20)
	await _shot("06_bag_preview")
	main.close_all_modals()
	await _wait(6)
	Settings.graphics_quality = 0
	Settings.apply_quality()
	main.world.player.rebuild_avatar()
	await _wait(20)
	stats["town_low_draw_calls"] = await _dc()
	await _shot("07_town_quality_low")
	Settings.graphics_quality = 1
	Settings.apply_quality()
	main.world.player.rebuild_avatar()
	for w2 in ["w1", "w2", "w3"]:
		Game.state.adventure.open_world(w2)
	main.regions.switch_to("w1_s1", "from_map", true)
	for i in 300:
		await _wait()
		if not main.regions.busy:
			break
	await _wait(30)
	stats["stage_w1_draw_calls"] = await _dc()
	await _shot("08_adventure_w1")
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)
	var f := FileAccess.open(out_dir + "/v1_stats.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(stats, "  "))
	f.close()
	print("V1 STATS ", stats)
	print("CAPTURE_V1 DONE")
	get_tree().quit()
