extends Node
## tools/capture_y3.gd가 부른다(Y3 설정 화면). 탭 6개, 키 기다림, 1~2학년·아주 큰 글자, 고대비를 찍는다.
## 임시 저장소(user://capture_y3)를 쓰고 끝나면 지운다.

var main
var out_dir := "/tmp/y3shots"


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


func _open_settings(tab: String) -> SettingsPanel:
	main.close_all_modals()
	await _wait(4)
	SettingsPanel.last_tab = tab
	main.open_menu("settings")
	await _wait(4)
	return main.top_modal() as SettingsPanel


func _restyle() -> void:
	EventBus.settings_changed.emit()
	await _wait(10)


func run() -> void:
	for a in OS.get_cmdline_user_args():
		if not String(a).begins_with("--"):
			out_dir = String(a)
	DirAccess.make_dir_recursive_absolute(out_dir)
	Game.repository = JsonFileRepository.new("user://capture_y3")
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)
	Settings.config_path = "user://capture_y3_settings.cfg"
	Settings.reduce_motion = true
	Settings.master_volume = 0.0
	Settings.camera_mode = "iso"
	Settings.high_contrast = false
	Settings.font_scale_index = 1
	main = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	await _wait(20)
	Game.new_profile(1, "하늘", 3, {"hair_style": "ponytail", "hair": "#6d4c41", "outfit": "#4caf50", "pet": "pet_puppy"})
	Game.complete_tutorial()
	main.enter_town()
	await _wait(20)
	main.close_all_modals()
	await _idle()
	var i := 1
	for t in SettingsPanel.TABS:
		await _open_settings(String(t[0]))
		await _shot("y3_%02d_%s" % [i, String(t[0])])
		i += 1
	var sp := await _open_settings("control")
	sp.start_key_wait("key_place")
	await _shot("y3_07_key_wait")
	sp.cancel_key_wait()
	main.close_all_modals()
	Game.set_band(1)
	Settings.font_scale_index = 2
	await _restyle()
	await _open_settings("explore")
	await _shot("y3_08_explore_band1_big_font")
	await _open_settings("control")
	await _shot("y3_09_control_band1_big_font")
	Settings.font_scale_index = 1
	Settings.high_contrast = true
	await _restyle()
	await _open_settings("screen")
	await _shot("y3_10_screen_high_contrast")
	main.close_all_modals()
	Settings.high_contrast = false
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Settings.config_path))
	get_tree().quit(0)
