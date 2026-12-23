extends Node
## tools/capture_o.gd가 부른다. 임시 저장소(user://capture_o)를 쓰고 끝나면 지운다. 드로우콜을 <출력폴더>/o_stats.json에 남긴다.

const Review := preload("res://tools/capture_review_runner.gd")

var rv
var main
var out_dir := "/tmp/oshots"


func _wait(f: int = 6) -> void:
	for i in f:
		await get_tree().process_frame


func _pad(tag: String, example: String, run: bool) -> void:
	main.close_all_modals()
	await _wait(4)
	var host := MinigameHost.new()
	host.minigame_id = "act_music"
	main.open_modal(host)
	await _wait(8)
	await rv._shot("%s_empty" % tag)
	var g = host._game
	if g == null:
		return
	if example != "":
		g.load_example(example)
		await _wait(4)
		await rv._shot("%s_example" % tag)
	if run:
		g.wind()
		g.wind()
		g.wind()
		g.run_box()
		for i in 14:
			g._player.tick(float(MusicBox.TEMPO[g.tempo]))
			await _wait(1)
		await rv._shot("%s_running" % tag, 6)
		g.stop_song()
		g._grid.set_page(1)
		await rv._shot("%s_page2" % tag, 6)


func run() -> void:
	for a in OS.get_cmdline_user_args():
		if not String(a).begins_with("--"):
			out_dir = String(a)
	DirAccess.make_dir_recursive_absolute(out_dir)
	rv = Review.new()
	rv.out_dir = out_dir
	add_child(rv)
	Game.repository = JsonFileRepository.new("user://capture_o")
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)
	Settings.config_path = "user://capture_o_settings.cfg"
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
	await _wait(10)
	await _pad("o1_band1", "twinkle", true)
	Game.set_grade(4)
	EventBus.settings_changed.emit()
	await _wait(10)
	await _pad("o2_band2", "mq_waltz", false)
	Game.set_grade(6)
	EventBus.settings_changed.emit()
	await _wait(10)
	await _pad("o3_band3", "mq_waltz", true)
	Settings.high_contrast = true
	Settings.font_scale_index = 2
	EventBus.settings_changed.emit()
	await _wait(10)
	await _pad("o4_hc_big", "ode_to_joy", false)
	Settings.high_contrast = false
	Settings.font_scale_index = 1
	main.close_all_modals()
	var f := FileAccess.open(out_dir + "/o_stats.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(rv.stats, "  ", true))
	f.close()
	Game.unload()
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Settings.config_path))
	get_tree().quit(0)
