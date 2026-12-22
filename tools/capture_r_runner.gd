extends Node
## tools/capture_r.gd가 부른다. 임시 저장소(user://capture_r)를 쓰고 끝나면 지운다. 드로우콜을 <출력폴더>/r_stats.json에 남긴다.

const Review := preload("res://tools/capture_review_runner.gd")

var rv
var out_dir := "/tmp/rshots"


func _wait(f: int = 6) -> void:
	for i in f:
		await get_tree().process_frame


func run() -> void:
	for a in OS.get_cmdline_user_args():
		if not String(a).begins_with("--"):
			out_dir = String(a)
	DirAccess.make_dir_recursive_absolute(out_dir)
	rv = Review.new()
	rv.out_dir = out_dir
	add_child(rv)
	Game.repository = JsonFileRepository.new("user://capture_r")
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)
	Settings.config_path = "user://capture_r_settings.cfg"
	Settings.reduce_motion = true
	Settings.master_volume = 0.0
	Settings.camera_mode = "iso"
	var main = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	rv.main = main
	await _wait(30)
	main.show_slots()
	await _wait(6)
	main._on_slot_chosen(1, false)
	await _wait(6)
	var cs: CreateScreen = main.current_screen as CreateScreen
	if cs:
		cs._name_edit.text = "별빛"
		cs._next_from_name()
		await _wait(4)
		cs._pick_grade(2)
		await _wait(4)
		cs._finish()
	await _wait(20)
	Game.complete_tutorial()
	await _wait(10)
	# ---------------------------------------- 영어 회관 건물(입구 앞, 시설 쪽을 보며)
	var site: Node3D = main.world.sites["english"]
	main.world.player.global_position = site.global_position + (site.interact_point() - site.global_position).normalized() * 8.0
	main.world.rig.zoom = 26.0
	await _wait(30)
	await rv._shot("r01_english_hall", 40)
	site.set_stage(3, false)   # 완전 복구 모습(촬영용, 저장하지 않음)
	await rv._shot("r01b_english_hall_lit", 20)
	site.set_stage(0, false)
	main.world.rig.zoom = CameraRig.ZOOM_DEFAULT
	main.world.player.global_position = Vector3(-8, 0, -8)
	await _wait(30)
	await rv._shot("r02_english_hall_far", 40)
	EventBus.open_facility.emit("english")
	await rv._shot("r03_english_inside")
	main.close_all_modals()
	await _wait(4)
	main.open_modal(MapPanel.new())
	await rv._shot("r04_town_map")
	main.close_all_modals()
	await _wait(4)
	main.open_menu("codex")
	await rv._shot("r05_codex")
	# ---------------------------------------- 퀴즈: 1~2학년
	await rv._quiz("english", "e1_alphabet", "r1_eng_alpha")
	await rv._quiz("museum", "h1_korea", "r1_korea")
	await rv._quiz("science", "s1_daynight", "r1_daynight")
	# ---------------------------------------- 3~4학년
	Game.set_grade(4)
	EventBus.settings_changed.emit()
	await _wait(10)
	await rv._quiz("english", "e2_greeting", "r2_eng_greet")
	await rv._quiz("library", "l2_dictionary", "r2_dictionary")
	# ---------------------------------------- 5~6학년
	Game.set_grade(6)
	EventBus.settings_changed.emit()
	await _wait(10)
	await rv._quiz("english", "e3_reading", "r3_eng_read")
	await rv._quiz("english", "e3_sentence", "r3_eng_sentence")
	await rv._quiz("library", "l3_figurative", "r3_figurative")
	await rv._quiz("science", "s3_light", "r3_light")
	await rv._quiz("museum", "h3_figures", "r3_figures")
	EventBus.open_facility.emit("english")
	await rv._shot("r3_english_inside_g6")
	main.close_all_modals()
	var f := FileAccess.open(out_dir + "/r_stats.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(rv.stats, "  ", true))
	f.close()
	Game.unload()
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Settings.config_path))
	get_tree().quit(0)
