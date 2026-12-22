extends Node
## tools/capture_y2.gd가 부른다(Y2 HUD·처음 화면). 처음 화면, 마을 HUD(카메라 판 펼침·접힘),
## 알림(평소·창 열림), 큰 글자, 고대비를 찍는다. 임시 저장소(user://capture_y2)를 쓰고 끝나면 지운다.

var main
var out_dir := "/tmp/y2shots"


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


func _restyle() -> void:
	EventBus.settings_changed.emit()
	await _wait(10)


func run() -> void:
	for a in OS.get_cmdline_user_args():
		if not String(a).begins_with("--"):
			out_dir = String(a)
	DirAccess.make_dir_recursive_absolute(out_dir)
	Game.repository = JsonFileRepository.new("user://capture_y2")
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)
	Settings.config_path = "user://capture_y2_settings.cfg"
	Settings.reduce_motion = true
	Settings.master_volume = 0.0
	Settings.camera_mode = "iso"
	Settings.high_contrast = false
	Settings.font_scale_index = 1
	main = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	await _shot("y2_01_title", 40)
	Game.new_profile(1, "하늘", 3, {"hair_style": "ponytail", "hair": "#6d4c41", "outfit": "#4caf50", "pet": "pet_puppy"})
	Game.complete_tutorial()
	main.enter_town()
	await _wait(20)
	main.close_all_modals()
	await _idle()
	Hud.camera_open = true
	main.hud.rebuild()
	await _shot("y2_02_hud")
	EventBus.toast.emit("업적: 첫 걸음을 내디뎠어요", "achievement")
	EventBus.toast.emit("새 도감 카드: 덧셈과 뺄셈", "codex")
	await _shot("y2_03_toasts", 12)
	main.hud.toggle_camera_panel()
	await _shot("y2_04_hud_camera_folded", 90)
	main.hud.toggle_camera_panel()
	main.open_menu("shop")
	await _wait(10)
	EventBus.toast.emit("코인 20개를 받았어요", "info")
	await _shot("y2_05_toast_in_modal", 12)
	main.close_all_modals()
	await _wait(6)
	Settings.font_scale_index = 2
	await _restyle()
	await _shot("y2_06_hud_big_font", 90)
	Settings.font_scale_index = 1
	Settings.high_contrast = true
	await _restyle()
	await _shot("y2_07_hud_high_contrast")
	main.show_title()
	await _shot("y2_08_title_high_contrast", 30)
	Settings.high_contrast = false
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Settings.config_path))
	get_tree().quit(0)
