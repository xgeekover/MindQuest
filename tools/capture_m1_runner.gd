extends Node
## tools/capture_m1.gd가 부른다(M1). 마을 공방 문, 목록·새 섬·만드는 판을 찍고 마을 드로우콜을 잰다(perf_m1.txt).
## 임시 저장소(user://capture_m1)를 쓰고 끝나면 지운다.

var main
var out_dir := "/tmp/m1shots"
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


func _go(region: String, gate: String = "") -> void:
	await _idle()
	main.close_all_modals()
	await _wait(1)
	main.regions.switch_to(region, gate, true)
	await _wait(3)
	await _idle()
	await _wait(20)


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
	Game.repository = JsonFileRepository.new("user://capture_m1")
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)
	Settings.config_path = "user://capture_m1_settings.cfg"
	Settings.reduce_motion = true
	Settings.master_volume = 0.0
	Settings.camera_mode = "iso"
	main = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	await _wait(30)
	Game.new_profile(1, "하늘", 3, {"hair_style": "ponytail", "hair": "#6d4c41", "outfit": "#4caf50"})
	Game.complete_tutorial()
	Game.state.adventure.open_world("w1")
	Game.state.adventure.record_clear("w1_s1", {})
	Game.state.build.note_got({"c_red": 1, "c_yellow": 1, "c_blue": 1, "lamp_warm": 1})
	main.enter_town()
	await _wait(20)
	main.close_all_modals()
	await _idle()
	main.town_region.town.refresh_region_gates()
	await _go("town")
	await _measure("town")
	var p: Node3D = main.regions.current.get_player()
	p.global_position = TownWorld.MAKER_GATE_POS - Vector3(TownWorld.MAKER_GATE_POS.x, 0, TownWorld.MAKER_GATE_POS.z).normalized() * 3.0
	await _shot("m1_town_gate", 40)
	await _go(MakerRegion.ID, "from_town")
	var r: MakerRegion = main.regions.current
	await _shot("m1_list_empty")
	r.show_new()
	r.ui.new_size = 1
	r.ui.new_ground = MakerCatalog.GROUND_HILLS
	r.ui.new_title = [0, 1, 0]
	r.ui.show_new()
	await _shot("m1_new")
	r.create_and_open(1, MakerCatalog.GROUND_HILLS, 0, [0, 1, 0])
	r.choose_block("brick")
	r.fill_box(Vector3i(20, 2, 20), Vector3i(26, 6, 26), false)
	r.fill_box(Vector3i(21, 2, 21), Vector3i(25, 5, 25), true)
	r.choose_block("c_red")
	r.fill_box(Vector3i(20, 7, 20), Vector3i(26, 7, 26), false)
	r.choose_block("glass")
	r.fill_box(Vector3i(23, 3, 20), Vector3i(23, 4, 20), false)
	r.choose_block("plank")
	for i in 8:
		r.place_at(Vector3i(14 + i, 2 + i / 2, 23))
	r.view.rebuild_now()
	await _measure("maker_edit")
	await _shot("m1_edit")
	r.toggle_whole()
	await _shot("m1_edit_whole")
	r.toggle_whole()
	r.save()
	r.show_list()
	await _shot("m1_list")
	var f := FileAccess.open("%s/perf_m1.txt" % out_dir, FileAccess.WRITE)
	f.store_string("\n".join(PackedStringArray(_lines)) + "\n")
	f.close()
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Settings.config_path))
	get_tree().quit(0)
