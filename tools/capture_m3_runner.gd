extends Node
## tools/capture_m3.gd가 부른다(M3). 완성 검사의 빨간 표시, 해 보기(놀이 판), 완성 섬 놀기를 찍고 그리기 호출을 잰다(perf_m3.txt).

var main
var out_dir := "/tmp/m3shots"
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
	Game.repository = JsonFileRepository.new("user://capture_m3")
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)
	Settings.config_path = "user://capture_m3_settings.cfg"
	Settings.reduce_motion = true
	Settings.master_volume = 0.0
	Settings.camera_mode = "iso"
	main = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	await _wait(30)
	Game.new_profile(1, "하늘", 3, {})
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
	r.create_and_open(0, MakerCatalog.GROUND_FLAT, 0, [5, 3, 0])
	var leaves := "leaves"
	r.choose_block(leaves)
	r.fill_box(Vector3i(16, 2, 0), Vector3i(16, 4, 13), false)
	r.fill_box(Vector3i(16, 2, 16), Vector3i(16, 4, 31), false)
	r.place_piece({"k": MakerCatalog.P_START, "a": [4, 2, 14]})
	r.place_piece({"k": MakerCatalog.P_SIGN, "a": [7, 2, 12], "n": 3})
	r.place_piece({"k": MakerCatalog.P_ENEMY, "a": [9, 2, 6], "b": [9, 2, 11]})
	r.place_piece({"k": MakerCatalog.P_ENEMY, "a": [11, 2, 20], "b": [14, 2, 20]})
	r.place_piece({"k": MakerCatalog.P_LAMP, "a": [13, 2, 15]})
	r.place_piece({"k": MakerCatalog.P_GATE, "a": [16, 2, 14]})
	r.place_piece({"k": MakerCatalog.P_CHEST, "a": [22, 2, 8]})
	r.apply_stamp(Vector3i(24, 2, 22), "hill")
	r.apply_stamp(Vector3i(21, 2, 14), "stairs", Vector3i(1, 0, 0))
	r.place_piece({"k": MakerCatalog.P_GOAL, "a": [27, 2, 16]})
	r.choose_block("plank")
	for c in [Vector3i(26, 2, 16), Vector3i(28, 2, 16), Vector3i(27, 2, 15), Vector3i(27, 2, 17)]:
		r.fill_box(c, c + Vector3i(0, 2, 0), false)
	r.complete()
	r.view.rebuild_now()
	await _shot("m3_complete_blocked")
	for i in 4:
		r.undo()
	r.start_play("test")
	await _wait(10)
	r.play.player.teleport_local(Vector3(11.5, 2, 15.5))
	await _measure("maker_play")
	await _shot("m3_play")
	r.stop_play()
	r.complete()
	await _wait(5)
	r.play.player.teleport_local(Vector3(27.5, 2, 16.5))
	await _wait(30)
	await _shot("m3_cleared")
	r.stop_play()
	r.show_list()
	await _shot("m3_list")
	var f := FileAccess.open("%s/perf_m3.txt" % out_dir, FileAccess.WRITE)
	f.store_string("\n".join(PackedStringArray(_lines)) + "\n")
	f.close()
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Settings.config_path))
	get_tree().quit(0)
