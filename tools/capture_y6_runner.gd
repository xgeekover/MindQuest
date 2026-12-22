extends Node
## tools/capture_y6.gd가 부른다(Y6). 장소마다 그래픽 품질 낮음·보통·높음으로 프레임 시간을 재고(perf_y6.txt),
## 마지막 모습을 찍는다(모험 지도는 세 품질 모두). 임시 저장소(user://capture_y6)를 쓰고 끝나면 지운다.
## 이 컴퓨터는 소프트웨어 렌더(llvmpipe)라 절대값이 아니라 품질·장소끼리 비교하는 값이다.

var main
var out_dir := "/tmp/y6shots"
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


func _go(region: String) -> void:
	await _idle()
	main.close_all_modals()
	await _wait(1)
	main.regions.switch_to(region, "", true)
	await _wait(3)
	await _idle()
	await _wait(20)


func _measure(label: String, frames: int = 90) -> void:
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


func _set_q(q: int) -> void:
	Settings.graphics_quality = q
	Settings.apply_quality()
	EventBus.settings_changed.emit()
	await _wait(6)


func run() -> void:
	for a in OS.get_cmdline_user_args():
		if not String(a).begins_with("--"):
			out_dir = String(a)
	DirAccess.make_dir_recursive_absolute(out_dir)
	Game.repository = JsonFileRepository.new("user://capture_y6")
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)
	Settings.config_path = "user://capture_y6_settings.cfg"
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
	for q in [0, 1, 2]:
		await _set_q(q)
		await _go("town")
		await _measure("town")
		await _go("isl_w1")
		await _measure("island")
		await _go("isl_w1_boss")
		await _measure("boss")
		await _go("home")
		await _measure("home")
		await _go("adv_map")
		await _measure("adv_map")
		await _shot("y6_adv_map_q%d" % q, 10)
	await _set_q(1)
	await _go("town")
	await _shot("y6_town")
	await _go("isl_w1")
	await _shot("y6_island")
	var f := FileAccess.open("%s/perf_y6.txt" % out_dir, FileAccess.WRITE)
	f.store_string("\n".join(PackedStringArray(_lines)) + "\n")
	f.close()
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Settings.config_path))
	get_tree().quit(0)
