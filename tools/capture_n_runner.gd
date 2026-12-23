extends Node
## tools/capture_n.gd가 부른다. 임시 저장소(user://capture_n)를 쓰고 끝나면 지운다. 드로우콜을 <출력폴더>/n_stats.json에 남긴다.

const Review := preload("res://tools/capture_review_runner.gd")

var rv
var main
var out_dir := "/tmp/nshots"


func _wait(f: int = 6) -> void:
	for i in f:
		await get_tree().process_frame


func _go(region: String) -> void:
	main.close_all_modals()
	await _wait(4)
	main.regions.switch_to(region, "", true)
	await _wait(30)


func _big(tag: String) -> void:
	main.open_region_map()
	await _wait(8)
	await rv._shot(tag)
	main.close_all_modals()
	await _wait(6)


func run() -> void:
	for a in OS.get_cmdline_user_args():
		if not String(a).begins_with("--"):
			out_dir = String(a)
	DirAccess.make_dir_recursive_absolute(out_dir)
	rv = Review.new()
	rv.out_dir = out_dir
	add_child(rv)
	Game.repository = JsonFileRepository.new("user://capture_n")
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)
	Settings.config_path = "user://capture_n_settings.cfg"
	Settings.reduce_motion = true
	Settings.master_volume = 0.0
	Settings.camera_mode = "iso"
	main = load("res://scenes/main.tscn").instantiate()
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
	Game.state.adventure.open_world("w1")
	await _wait(10)
	# ---------------------------------------- 마을
	main.world.player.global_position = Vector3(4, 0, 9)
	await _wait(30)
	await rv._shot("n01_town_minimap", 20)
	await _big("n02_town_map")
	main.world.rig.rotate_by(90)
	await _wait(30)
	await rv._shot("n03_town_rotated", 20)
	await _big("n04_town_map_rotated")
	main.world.rig.rotate_by(-90)
	main.minimap.toggle_collapsed()
	await rv._shot("n05_town_folded", 10)
	main.minimap.toggle_collapsed()
	# ---------------------------------------- 숲·바닷가
	await _go("forest")
	await rv._shot("n06_forest_minimap", 20)
	await _big("n07_forest_map")
	await _go("seashore")
	await rv._shot("n08_seashore_minimap", 20)
	# ---------------------------------------- 탐험 섬
	await _go("isl_w1")
	await _wait(20)
	await rv._shot("n09_island_minimap", 20)
	await _big("n10_island_map")
	main.open_region_map()
	await _wait(8)
	var mp = main.top_modal()
	if mp is RegionMapPanel:
		mp.toggle_upright()
		await _wait(6)
		await rv._shot("n10b_island_map_upright")
	main.close_all_modals()
	await _wait(6)
	# ---------------------------------------- 고대비·큰 글자
	await _go("town")
	Settings.high_contrast = true
	Settings.font_scale_index = 2
	EventBus.settings_changed.emit()
	await _wait(20)
	await rv._shot("n11_town_hc_big", 20)
	await _big("n12_town_map_hc_big")
	Settings.high_contrast = false
	Settings.font_scale_index = 1
	EventBus.settings_changed.emit()
	main.close_all_modals()
	var f := FileAccess.open(out_dir + "/n_stats.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(rv.stats, "  ", true))
	f.close()
	Game.unload()
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Settings.config_path))
	get_tree().quit(0)
