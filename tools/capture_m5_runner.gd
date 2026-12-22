extends Node
## tools/capture_m5.gd가 부른다(M5). 친구 섬 목록(같은 컴퓨터·받은 섬), 내 섬 목록(파일로 단추), 친구 섬을 끝까지 간 화면을 찍는다.

var main
var out_dir := "/tmp/m5shots"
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


func _island(title: Array) -> String:
	var r: Dictionary = Maker.create(0, MakerCatalog.GROUND_FLAT, 0, title)
	var m: MakerMap = r["map"]
	m.pieces.append({"k": MakerCatalog.P_START, "a": [3, 2, 3], "b": [3, 2, 3], "n": 0})
	m.pieces.append({"k": MakerCatalog.P_SIGN, "a": [6, 2, 4], "b": [6, 2, 4], "n": 13})
	m.pieces.append({"k": MakerCatalog.P_CHEST, "a": [12, 2, 8], "b": [12, 2, 8], "n": 0})
	m.pieces.append({"k": MakerCatalog.P_GOAL, "a": [8, 2, 8], "b": [8, 2, 8], "n": 0})
	m.cleared = true
	Maker.save_map(String(r["id"]), m)
	return String(r["id"])


func run() -> void:
	for a in OS.get_cmdline_user_args():
		if not String(a).begins_with("--"):
			out_dir = String(a)
	DirAccess.make_dir_recursive_absolute(out_dir)
	Game.repository = JsonFileRepository.new("user://capture_m5")
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)
	Settings.config_path = "user://capture_m5_settings.cfg"
	Settings.reduce_motion = true
	Settings.master_volume = 0.0
	Settings.camera_mode = "iso"
	main = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	await _wait(30)
	# 2번·3번 칸 친구 섬
	Game.new_profile(2, "둘", 2, {})
	Game.complete_tutorial()
	Game.state.adventure.record_clear("w1_s1", {})
	var f2 := _island([4, 11, 0])
	_island([20, 5, 2])
	var f2_path := Game.repository.maker_store().path_for(2, f2)
	Game.save_now()
	Game.unload()
	Game.new_profile(3, "셋", 2, {})
	Game.complete_tutorial()
	Game.state.adventure.record_clear("w1_s1", {})
	var f3 := _island([9, 30, 7])
	var f3_bytes := FileAccess.get_file_as_bytes(Game.repository.maker_store().path_for(3, f3))
	Game.save_now()
	Game.unload()
	Game.repository.delete_slot(3)
	# 1번 칸: 나
	Game.new_profile(1, "하늘", 3, {})
	Game.complete_tutorial()
	Game.state.adventure.open_world("w1")
	Game.state.adventure.record_clear("w1_s1", {})
	_island([5, 3, 0])
	var tmp := "user://capture_m5_in.mqisle"
	var fw := FileAccess.open(tmp, FileAccess.WRITE)
	fw.store_buffer(f3_bytes)
	fw.close()
	Maker.import_file(tmp)
	DirAccess.remove_absolute(tmp)
	main.enter_town()
	await _wait(20)
	main.close_all_modals()
	await _idle()
	main.regions.switch_to(MakerRegion.ID, "from_town", true)
	await _wait(3)
	await _idle()
	var r: MakerRegion = main.regions.current
	r.ui.list_tab = "mine"
	r.ui.show_list()
	await _shot("m5_mine")
	r.ui.list_tab = "friends"
	r.ui.show_list()
	r.ui.set_list_note("'%s' 섬을 받았어요!" % MakerCatalog.title_text([9, 30, 7]))
	await _shot("m5_friends")
	r.play_friend("slot2:" + f2)
	await _wait(10)
	r.play.player.teleport_local(Vector3(8.5, 2, 8.5))
	await _wait(30)
	await _shot("m5_friend_cleared")
	r.stop_play()
	_lines.append("friend file %s bytes %d" % [f2_path.get_file(), FileAccess.get_file_as_bytes(f2_path).size()])
	var f := FileAccess.open("%s/notes_m5.txt" % out_dir, FileAccess.WRITE)
	f.store_string("\n".join(PackedStringArray(_lines)) + "\n")
	f.close()
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Settings.config_path))
	get_tree().quit(0)
