extends Node
## tools/capture_x9b.gd가 부른다(X9 덧붙임, Joon 2026-12-20 15:16·16:11). 블록 친구 만들기에서 끌어 돌린 모습, 글자 크게.
## 임시 저장소(user://capture_x9b)를 쓰고 끝나면 지운다.

var main
var out_dir := "/tmp/x9bshots"


func _wait(f: int = 6) -> void:
	for i in f:
		await get_tree().process_frame


func _idle() -> void:
	for i in 300:
		if not main.regions.busy:
			return
		await get_tree().process_frame


func _shot(name: String) -> void:
	await _wait(24)
	for i in 3:
		await RenderingServer.frame_post_draw
	get_tree().root.get_texture().get_image().save_png("%s/%s.png" % [out_dir, name])
	print("saved ", name)


func _drag(g, from: Vector2, rel: Vector2) -> void:
	var d := InputEventMouseButton.new()
	d.button_index = MOUSE_BUTTON_LEFT
	d.pressed = true
	d.position = from
	d.button_mask = MOUSE_BUTTON_MASK_LEFT
	g._on_view_input(d)
	for i in 6:
		var m := InputEventMouseMotion.new()
		m.relative = rel / 6.0
		m.position = from + rel * (i + 1) / 6.0
		m.button_mask = MOUSE_BUTTON_MASK_LEFT
		g._on_view_input(m)
		await _wait(1)
	var u := d.duplicate()
	u.pressed = false
	u.button_mask = 0
	u.position = from + rel
	g._on_view_input(u)


func run() -> void:
	for a in OS.get_cmdline_user_args():
		if not String(a).begins_with("--"):
			out_dir = String(a)
	DirAccess.make_dir_recursive_absolute(out_dir)
	Game.repository = JsonFileRepository.new("user://capture_x9b")
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)
	Settings.config_path = "user://capture_x9b_settings.cfg"
	Settings.reduce_motion = true
	Settings.master_volume = 0.0
	Settings.camera_mode = "iso"
	Settings.reset_keys()
	main = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	await _wait(20)
	Game.new_profile(1, "하늘", 1, {"hair_style": "ponytail", "hair": "#6d4c41", "outfit": "#4caf50", "pet": "pet_puppy"})
	Game.complete_tutorial()
	Game.state.adventure.open_world("w1")
	main.enter_town()
	await _wait(20)
	main.close_all_modals()
	await _idle()
	var mh := MinigameHost.new()
	mh.minigame_id = "act_figure"
	main.open_modal(mh)
	await _wait(10)
	var g = mh._game
	g.load_template("person")
	await _wait(4)
	await _shot("x9_07_figure_before_drag")
	# 친구 몸 위를 잡고 끈다(16:11 "3번": 어디서나 끌면 돌리기, 블록은 붙지 않음) → 옆·위에서 본 모습
	var body: Vector2 = g._view.size * Vector2(0.5, 0.5)
	var n0: int = FigureData.block_count(g.cells)
	await _drag(g, body, Vector2(-150, 70))
	print("blocks same: ", FigureData.block_count(g.cells) == n0)
	await _shot("x9_08_figure_after_left_drag")
	main.close_all_modals()
	await _wait(4)
	# 글자 크게·5학년: 오른쪽 판이 "완성!"까지 들어가는지
	Settings.font_scale_index = 2
	Game.set_band(3)
	EventBus.settings_changed.emit()
	var mh2 := MinigameHost.new()
	mh2.minigame_id = "act_figure"
	main.open_modal(mh2)
	await _wait(10)
	await _shot("x9_09_figure_bigfont")
	main.close_all_modals()
	Settings.font_scale_index = 1
	Game.set_band(1)
	EventBus.settings_changed.emit()
	await _wait(4)
	# 1~2학년·글자 크게
	Settings.font_scale_index = 2
	EventBus.settings_changed.emit()
	var mh3 := MinigameHost.new()
	mh3.minigame_id = "act_figure"
	main.open_modal(mh3)
	await _wait(10)
	await _shot("x9_10_figure_band1_bigfont")
	Settings.font_scale_index = 1
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Settings.config_path))
	get_tree().quit(0)
