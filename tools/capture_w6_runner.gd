extends Node
## tools/capture_w6.gd가 부른다. 임시 저장소(user://capture_w6)를 쓰고 끝나면 지운다.

var main
var out_dir := "/tmp/w6shots"


func _wait(f: int = 6) -> void:
	for i in f:
		await get_tree().process_frame


func _idle() -> void:
	for i in 300:
		if not main.regions.busy:
			return
		await get_tree().process_frame


func _shot(name: String) -> void:
	await _wait(24)
	await RenderingServer.frame_post_draw
	get_tree().root.get_texture().get_image().save_png("%s/%s.png" % [out_dir, name])
	print("saved ", name)


func run() -> void:
	for a in OS.get_cmdline_user_args():
		if not String(a).begins_with("--"):
			out_dir = String(a)
	DirAccess.make_dir_recursive_absolute(out_dir)
	Game.repository = JsonFileRepository.new("user://capture_w6")
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)
	Settings.config_path = "user://capture_w6_settings.cfg"
	Settings.reduce_motion = true
	Settings.master_volume = 0.0
	Settings.camera_mode = "iso"
	main = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	await _wait(20)
	Game.new_profile(1, "하늘", 3, {"hair_style": "ponytail", "hair": "#6d4c41", "outfit": "#4caf50"})
	Game.complete_tutorial()
	main.enter_town()
	await _wait(20)
	await _idle()
	main.regions.switch_to("home", "from_town", true)
	await _wait(3)
	await _idle()
	await _wait(10)
	var h := main.regions.current as HomeRegion
	# 집 앞에 작은 탑과 꽃밭을 짓는다(사진에 담을 것)
	var land := h.session.land
	var t := Content.block_types()
	var p := h.player.position
	var base := Vector3i(floori(p.x) - 3, floori(p.y), floori(p.z) + 2)
	var cols := ["c_red", "c_orange", "c_yellow", "c_green", "c_sky", "c_blue", "c_purple"]
	for i in cols.size():
		var num := t.num_of(cols[i]) if t.num_of(cols[i]) > 0 else t.num_of("plank")
		for y in range(0, 1 + i % 4):
			land.set_block(base + Vector3i(i, y, 0), num)
	for i in 6:
		land.set_block(base + Vector3i(i, 0, 2), t.num_of("grass"))
		land.set_block(base + Vector3i(i, 1, 2), t.num_of(["flower_pink", "flower_yellow", "mushroom"][i % 3]))
	land.set_block(base + Vector3i(3, 4, 0), t.num_of("star_lamp"))
	h.player.teleport_local(Vector3(base.x + 3.5, base.y, base.z - 2.5))
	await _wait(10)
	await _shot("01_home_panel_photo_button")
	h.take_photo()
	for i in 120:
		if not h.photo_busy:
			break
		await get_tree().process_frame
	await _shot("02_after_photo_message")
	var ids: Array = Studio.photo_ids()
	print("photos ", ids)
	if not ids.is_empty():
		var src := Studio.photo_store().path_for(1, String(ids[0]))
		DirAccess.copy_absolute(ProjectSettings.globalize_path(src), "%s/photo_%s.jpg" % [out_dir, ids[0]])
	main._on_request_screen("creations")
	await _wait(4)
	var m = main.top_modal()
	if m is CreationsPanel:
		m._set_kind("photo")
	await _shot("03_creations_photo_tab")
	if not ids.is_empty():
		m._view_photo(String(ids[0]))
		await _shot("04_photo_view")
	main.close_all_modals()
	Game.unload()
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)
	get_tree().quit()
