extends Node
## tools/capture_y1.gd가 부른다(Y1 디자인 바탕). 스타일 견본(보통·고대비)과 바뀐 창 몇 개를 찍는다.
## 임시 저장소(user://capture_y1)를 쓰고 끝나면 지운다.

var main
var out_dir := "/tmp/y1shots"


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


func _menu(id: String, name: String) -> void:
	for i in 6:
		main.close_all_modals()
		await _wait(4)
		if main.top_modal() == null:
			break
	main.open_menu(id)
	await _shot(name)


func run() -> void:
	for a in OS.get_cmdline_user_args():
		if not String(a).begins_with("--"):
			out_dir = String(a)
	DirAccess.make_dir_recursive_absolute(out_dir)
	Game.repository = JsonFileRepository.new("user://capture_y1")
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)
	Settings.config_path = "user://capture_y1_settings.cfg"
	Settings.reduce_motion = true
	Settings.master_volume = 0.0
	Settings.camera_mode = "iso"
	Settings.high_contrast = false
	main = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	await _wait(20)
	Game.new_profile(1, "하늘", 3, {"hair_style": "ponytail", "hair": "#6d4c41", "outfit": "#4caf50", "pet": "pet_puppy"})
	Game.complete_tutorial()
	main.enter_town()
	await _wait(20)
	main.close_all_modals()
	await _idle()
	var sample = load("res://tools/style_sample.gd").new()
	main.open_modal(sample)
	await _shot("y1_01_style_sample")
	main.close_all_modals()
	await _menu("settings", "y1_02_settings")
	await _menu("shop", "y1_03_shop")
	await _menu("bag", "y1_04_bag")
	await _menu("missions", "y1_05_missions")
	main.close_all_modals()
	await _wait(4)
	var d := DialoguePanel.new()
	d.npc_id = "npc_math"
	main.open_modal(d)
	await _shot("y1_06_dialogue")
	main.close_all_modals()
	await _wait(4)
	Settings.high_contrast = true
	EventBus.settings_changed.emit()
	await _wait(10)
	var sample2 = load("res://tools/style_sample.gd").new()
	main.open_modal(sample2)
	await _shot("y1_07_style_sample_hc")
	main.close_all_modals()
	Settings.high_contrast = false
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Settings.config_path))
	get_tree().quit(0)
