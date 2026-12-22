extends Node
## tools/capture_m4.gd가 부른다(M4). 함정·보스 문·순간이동 문을 놓은 섬(만드는 판·놀이 판·보스 문제)을 찍고,
## 가장 큰 섬(64)에 거리를 한도까지 놓아 그리기 호출을 잰다(perf_m4.txt, 예산 150).

var main
var out_dir := "/tmp/m4shots"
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
	Game.repository = JsonFileRepository.new("user://capture_m4")
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)
	Settings.config_path = "user://capture_m4_settings.cfg"
	Settings.reduce_motion = true
	Settings.master_volume = 0.0
	Settings.camera_mode = "iso"
	main = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	await _wait(30)
	Game.new_profile(1, "하늘", 3, {})
	Game.complete_tutorial()
	for w in ["w1", "w2", "w3"]:
		Game.state.adventure.open_world(w)
		for s in ["s1", "s2", "s3"]:
			Game.state.adventure.record_clear("%s_%s" % [w, s], {})
		Game.state.adventure.mark_boss(w)
	Game.state.build.note_got({"portal": 1})
	main.enter_town()
	await _wait(20)
	main.close_all_modals()
	await _idle()
	main.regions.switch_to(MakerRegion.ID, "from_town", true)
	await _wait(3)
	await _idle()
	var r: MakerRegion = main.regions.current
	# 1) 보여 주기 섬(32)
	r.create_and_open(0, MakerCatalog.GROUND_FLAT, 2, [8, 12, 1])
	r.place_piece({"k": MakerCatalog.P_START, "a": [3, 2, 15]})
	for z in [12, 13, 17, 18]:
		r.place_piece({"k": MakerCatalog.P_THORN, "a": [9, 2, z]})
	r.place_piece({"k": MakerCatalog.P_SIGN, "a": [7, 2, 14], "n": 19})
	r.place_piece({"k": MakerCatalog.P_FOG_BALL, "a": [12, 2, 10], "b": [12, 2, 20]})
	for x in range(16, 21):
		for z in 32:
			r.dig_at(Vector3i(x, 1, z))
			r.dig_at(Vector3i(x, 0, z))
	for x in range(16, 21):
		r.place_piece({"k": MakerCatalog.P_CLOUD, "a": [x, 1, 15]})
	r.place_piece({"k": MakerCatalog.P_LAMP, "a": [14, 2, 15]})
	r.place_piece({"k": MakerCatalog.P_PORTAL, "a": [14, 2, 25], "b": [25, 2, 25]})
	r.place_piece({"k": MakerCatalog.P_CHEST, "a": [27, 2, 27]})
	r.place_piece({"k": MakerCatalog.P_BOSS_DOOR, "a": [27, 2, 15], "n": 2})
	r.set_side_tab("pieces")
	r.choose_piece(MakerCatalog.P_BOSS_DOOR, 2)
	r.view.rebuild_now()
	await _shot("m4_pieces")
	r.start_play("test")
	await _wait(10)
	r.play.player.teleport_local(Vector3(15.5, 2, 15.5))
	await _wait(20)
	await _shot("m4_play")
	r.play.player.teleport_local(Vector3(27.5, 2, 15.5))
	await _wait(20)
	await _shot("m4_boss")
	main.close_all_modals()
	r.stop_play()
	await _wait(5)
	# 2) 가장 큰 섬(64)에 거리를 한도까지
	r.show_list()
	r.create_and_open(2, MakerCatalog.GROUND_FLAT, 3, [1, 1, 1])
	r.place_piece({"k": MakerCatalog.P_START, "a": [2, 2, 2]})
	r.place_piece({"k": MakerCatalog.P_BOSS_DOOR, "a": [60, 2, 60], "n": 0})
	r.choose_block("stone")
	for i in 4:
		var gx := 50
		var gz := 6 + i * 8
		r.fill_box(Vector3i(gx, 2, gz), Vector3i(gx, 5, gz), false)
		r.fill_box(Vector3i(gx, 2, gz + 3), Vector3i(gx, 5, gz + 3), false)
		r.place_piece({"k": MakerCatalog.P_GATE, "a": [gx, 2, gz + 1]})
	for i in 24:
		r.place_piece({"k": MakerCatalog.P_ENEMY, "a": [8 + (i % 6) * 6, 2, 8 + (i / 6) * 6], "b": [12 + (i % 6) * 6, 2, 8 + (i / 6) * 6]})
	for i in 14:
		r.place_piece({"k": MakerCatalog.P_THORN, "a": [8 + i * 3, 2, 36]})
	for i in 13:
		r.place_piece({"k": MakerCatalog.P_FOG_BALL, "a": [8 + i * 3, 2, 40], "b": [8 + i * 3, 2, 46]})
	for i in 13:
		r.place_piece({"k": MakerCatalog.P_CLOUD, "a": [8 + i * 3, 5, 50]})
	for i in 4:
		r.place_piece({"k": MakerCatalog.P_LAMP, "a": [6 + i * 12, 2, 32]})
	for i in 6:
		r.place_piece({"k": MakerCatalog.P_CHEST, "a": [7 + i * 8, 2, 56]})
	for i in 8:
		r.place_piece({"k": MakerCatalog.P_SIGN, "a": [9 + i * 5, 2, 60], "n": i})
	for i in 3:
		r.place_piece({"k": MakerCatalog.P_PORTAL, "a": [56, 2, 8 + i * 6], "b": [62, 2, 40 + i * 6]})
	var counts := {}
	for p in r.map.pieces:
		counts[int(p["k"])] = int(counts.get(int(p["k"]), 0)) + 1
	_lines.append("max island 64: pieces %d %s traps %d" % [r.map.pieces.size(), str(counts), MakerRules.count_traps(r.map)])
	print(_lines[-1])
	r.view.rebuild_now()
	await _measure("maker_edit_max")
	r.toggle_whole()
	await _measure("maker_edit_max_whole")
	await _shot("m4_max_whole")
	r.toggle_whole()
	r.start_play("test")
	await _wait(10)
	r.play.player.teleport_local(Vector3(24.5, 2, 30.5))
	await _measure("maker_play_max")
	await _shot("m4_max_play")
	r.stop_play()
	var f := FileAccess.open("%s/perf_m4.txt" % out_dir, FileAccess.WRITE)
	f.store_string("\n".join(PackedStringArray(_lines)) + "\n")
	f.close()
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Settings.config_path))
	get_tree().quit(0)
