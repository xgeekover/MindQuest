extends Node
## tools/capture_m6.gd가 부른다(M6). 공방 도움말, 두 줄 위 띠의 만드는 판을 찍는다.

var main
var out_dir := "/tmp/m6shots"
var _lines: Array = []


func _wait(f: int = 6) -> void:
	for i in f:
		await get_tree().process_frame


func _idle() -> void:
	for i in 300:
		if not main.regions.busy:
			return
		await get_tree().process_frame


func _shot(name: String, settle: int = 30) -> void:
	await _wait(settle)
	for i in 3:
		await RenderingServer.frame_post_draw
	get_tree().root.get_texture().get_image().save_png("%s/%s.png" % [out_dir, name])
	print("saved ", name)


func _measure(label: String, frames: int = 60) -> void:
	await _wait(20)
	var t0 := Time.get_ticks_usec()
	for i in frames:
		await RenderingServer.frame_post_draw
	var ms := float(Time.get_ticks_usec() - t0) / 1000.0 / frames
	var line := "%s q%d  %.1f ms/frame  draw %d  prims %d" % [label, Settings.graphics_quality, ms,
		int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)),
		int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))]
	_lines.append(line)
	print(line)


func run() -> void:
	for a in OS.get_cmdline_user_args():
		if not String(a).begins_with("--"):
			out_dir = String(a)
	DirAccess.make_dir_recursive_absolute(out_dir)
	Game.repository = JsonFileRepository.new("user://capture_m6")
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)
	Settings.config_path = "user://capture_m6_settings.cfg"
	Settings.reduce_motion = true
	Settings.master_volume = 0.0
	Settings.camera_mode = "iso"
	main = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	await _wait(30)
	Game.new_profile(1, "하늘", 1, {})
	Game.complete_tutorial()
	Game.state.adventure.open_world("w1")
	for st in ["w1_s1", "w1_s2", "w1_s3"]:
		Game.state.adventure.record_clear(st, {})
	main.enter_town()
	await _wait(20)
	main.close_all_modals()
	await _idle()
	main.regions.switch_to(MakerRegion.ID, "from_town", true)
	await _wait(3)
	await _idle()
	var r: MakerRegion = main.regions.current
	r.ui.show_help()
	await _shot("m6_help")
	r.ui.hide_help()
	r.create_and_open(1, MakerCatalog.GROUND_HILLS, 3, [12, 22, 4])
	r.place_piece({"k": MakerCatalog.P_START, "a": [4, 2, 4]})
	r.view.rebuild_now()
	await _shot("m6_edit")
	get_tree().quit(0)
