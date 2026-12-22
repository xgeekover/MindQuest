extends Node
## tools/capture_y5.gd가 부른다(Y5 3D 빛·재질). Y0와 같은 자리(마을·내 땅·섬·보스 마당·숲)를 위에서·뒤에서 찍고,
## 그래픽 품질 "높음"(빛 번짐)도 찍는다. 임시 저장소(user://capture_y5)를 쓰고 끝나면 지운다.

var main
var out_dir := "/tmp/y5shots"


func _wait(f: int = 6) -> void:
	for i in f:
		await get_tree().process_frame


func _idle() -> void:
	for i in 300:
		if not main.regions.busy:
			return
		await get_tree().process_frame


func _shot(name: String, settle: int = 40) -> void:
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
	await _wait(10)


func _cam(mode: String) -> void:
	Settings.camera_mode = mode
	for n in get_tree().root.find_children("*", "Node3D", true, false):
		if n is CameraRig and n.is_inside_tree():
			n.set_mode(mode)
	await _wait(10)


func run() -> void:
	for a in OS.get_cmdline_user_args():
		if not String(a).begins_with("--"):
			out_dir = String(a)
	DirAccess.make_dir_recursive_absolute(out_dir)
	Game.repository = JsonFileRepository.new("user://capture_y5")
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)
	Settings.config_path = "user://capture_y5_settings.cfg"
	Settings.reduce_motion = true
	Settings.master_volume = 0.0
	Settings.camera_mode = "iso"
	Settings.graphics_quality = 1
	Settings.apply_quality()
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
	await _shot("y5_02_town_iso")
	await _cam("third")
	await _shot("y5_03_town_third")
	await _cam("iso")
	await _go("home")
	await _shot("y5_12_home_iso")
	await _cam("third")
	await _shot("y5_13_home_third")
	await _cam("iso")
	await _go("isl_w1")
	await _shot("y5_14_island")
	await _cam("third")
	await _shot("y5_15_island_third")
	await _cam("iso")
	await _go("isl_w1_boss")
	await _shot("y5_16_boss")
	await _go("forest")
	await _shot("y5_17_forest")
	# 그래픽 품질 높음(빛 번짐)
	Settings.graphics_quality = 2
	Settings.apply_quality()
	EventBus.settings_changed.emit()
	await _go("isl_w1")
	await _shot("y5_20_island_high")
	await _go("town")
	await _shot("y5_21_town_high")
	Settings.graphics_quality = 1
	Settings.apply_quality()
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Settings.config_path))
	get_tree().quit(0)
