extends Node
## tools/capture_y0.gd가 부른다(Y0 그래픽·디자인 품질 계획, Joon 2026-12-22). 지금 화면을 한 번에 찍는다.
## 임시 저장소(user://capture_y0)를 쓰고 끝나면 지운다.

var main
var out_dir := "/tmp/y0shots"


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


func _menu(id: String, name: String) -> void:
	for i in 6:
		main.close_all_modals()
		await _wait(4)
		if main.top_modal() == null:
			break
	main.open_menu(id)
	await _shot(name)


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
	Game.repository = JsonFileRepository.new("user://capture_y0")
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)
	Settings.config_path = "user://capture_y0_settings.cfg"
	Settings.reduce_motion = true
	Settings.master_volume = 0.0
	Settings.camera_mode = "iso"
	main = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	await _wait(30)
	await _shot("y0_01_title")
	Game.new_profile(1, "하늘", 3, {"hair_style": "ponytail", "hair": "#6d4c41", "outfit": "#4caf50", "pet": "pet_puppy"})
	Game.complete_tutorial()
	Game.state.adventure.open_world("w1")
	main.enter_town()
	await _wait(20)
	main.close_all_modals()
	await _idle()
	await _shot("y0_02_town_iso")
	await _cam("third")
	await _shot("y0_03_town_third")
	await _cam("iso")
	await _menu("settings", "y0_04_settings")
	var sc: ScrollContainer = main.top_modal().find_children("*", "ScrollContainer", true, false)[0] if main.top_modal() and not main.top_modal().find_children("*", "ScrollContainer", true, false).is_empty() else null
	if sc:
		sc.scroll_vertical = 600
		await _shot("y0_05_settings_mid")
		sc.scroll_vertical = 100000
		await _shot("y0_06_settings_end")
	main.close_all_modals()
	await _wait(4)
	var d := DialoguePanel.new()
	d.npc_id = "npc_math"
	main.open_modal(d)
	await _shot("y0_07_dialogue")
	main.close_all_modals()
	await _wait(4)
	var qp := QuizPanel.new()
	qp.facility_id = "math"
	qp.topic_id = "m1_addsub"
	main.open_modal(qp)
	await _shot("y0_08_quiz_question")
	main.close_all_modals()
	await _menu("shop", "y0_09_shop")
	await _menu("bag", "y0_10_bag")
	await _menu("missions", "y0_11_missions")
	main.close_all_modals()
	await _wait(4)
	await _go("home")
	await _shot("y0_12_home_iso")
	await _cam("third")
	await _shot("y0_13_home_third")
	await _cam("iso")
	await _go("isl_w1")
	await _shot("y0_14_island")
	await _cam("third")
	await _shot("y0_15_island_third")
	await _cam("iso")
	await _go("isl_w1_boss")
	await _shot("y0_16_boss")
	await _go("forest")
	await _shot("y0_17_forest")
	await _go("adv_map")
	await _shot("y0_18_adv_map")
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Settings.config_path))
	get_tree().quit(0)
