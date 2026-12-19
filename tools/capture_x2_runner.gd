extends Node
## tools/capture_x2.gd가 부른다(X2). 임시 저장소(user://capture_x2)를 쓰고 끝나면 지운다.
## 찍는 것: 내 땅 블록 짓기(손에 든 블록·앞 칸 표시·앞에 놓기 버튼), 쌓은 벽, 너무 먼 곳 표시, 설정의 키 설정.

var main
var out_dir := "/tmp/x2shots"
var h: HomeRegion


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


## 설정 창을 '내 땅 짓기' 제목이 위에 오게 내린다.
func _scroll_to_land(sp) -> void:
	await _wait(2)
	for n in sp.find_children("*", "Label", true, false):
		if (n as Label).text == "내 땅 짓기":
			sp._scroll.scroll_vertical = int((n as Control).position.y)
	await _wait(4)


func run() -> void:
	for a in OS.get_cmdline_user_args():
		if not String(a).begins_with("--"):
			out_dir = String(a)
	DirAccess.make_dir_recursive_absolute(out_dir)
	Game.repository = JsonFileRepository.new("user://capture_x2")
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)
	Settings.config_path = "user://capture_x2_settings.cfg"
	Settings.reduce_motion = true
	Settings.master_volume = 0.0
	Settings.camera_mode = "iso"
	Settings.far_build = false
	Settings.reset_keys()
	main = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	await _wait(20)
	Game.new_profile(1, "하늘", 3, {"hair_style": "ponytail", "hair": "#6d4c41", "outfit": "#4caf50"})
	Game.complete_tutorial()
	main.enter_town()
	await _wait(20)
	main.close_all_modals()
	await _idle()
	main.regions.switch_to("home", "from_town", true)
	await _wait(3)
	await _idle()
	await _wait(10)
	main.close_all_modals()
	h = main.regions.current as HomeRegion
	var bag: Dictionary = h.session.build.bag_for_write()
	for id in ["plank", "brick", "white", "glass", "sand"]:
		bag[id] = 300
	var p: LandPlayer = h.get_player()
	var y := h.session.land.top_y(14, 6)
	p.teleport_local(Vector3(14.5, y, 6.5))
	p.rotation.y = PI * 0.5
	await _wait(10)
	h.choose_block("brick")
	h.place_front()
	h.place_front()
	# 옆으로 한 칸씩 가며 벽 쌓기
	for dz in [1, 2]:
		p.teleport_local(Vector3(14.5, y, 6.5 + dz))
		p.rotation.y = PI * 0.5
		await _wait(2)
		h.place_front()
		h.place_front()
	p.teleport_local(Vector3(14.5, y, 9.5))
	p.rotation.y = PI * 0.5
	h.choose_block("glass")
	await _wait(6)
	await _shot("x2_01_hold_build")
	# 너무 먼 곳: 마우스가 먼 칸 위에 있는 것처럼 빨간 표시
	var far := p.cell() + Vector3i(-7, 0, 3)
	h._update_block_ghost(far)
	h._too_far()
	await _shot("x2_02_too_far")
	# 멀리 짓기 켬
	Settings.far_build = true
	h._update_block_ghost(far)
	h.message = "멀리 짓기가 켜져 있어요. 먼 곳도 눌러서 쌓아요."
	h.build_state_changed.emit()
	await _shot("x2_03_far_build_on")
	Settings.far_build = false
	h.exit_block_mode()
	main.open_menu("settings")
	await _wait(10)
	var sp = main.top_modal()
	await _scroll_to_land(sp)
	await _shot("x2_04_settings_keys")
	sp.start_key_wait("key_place")
	await _wait(6)
	await _shot("x2_05_settings_waiting")
	sp.take_key(KEY_G)
	await _wait(6)
	await _shot("x2_06_settings_changed")
	Settings.high_contrast = true
	Settings.save_settings()
	await _wait(6)
	sp = main.top_modal()
	await _shot("x2_07_settings_high_contrast")
	Settings.high_contrast = false
	Settings.reset_keys()
	Settings.save_settings()
	main.close_all_modals()
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)
	get_tree().quit(0)
