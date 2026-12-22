extends Node
## tools/capture_x5.gd가 부른다(X5). 임시 저장소(user://capture_x5)를 쓰고 끝나면 지운다.
## 찍는 것: 기본 카메라에서 W(화면 위쪽)를 짧게 눌러 대각선 앞 칸을 보는 모습(들고 있는 팔·노란 상자),
## 그 칸에 쌓은 기둥, 제자리에서 돌며 둘레에 쌓은 모습, 1인칭이 아닌 뒤에서 보기.

var main
var out_dir := "/tmp/x5shots"
var h: HomeRegion
var p: LandPlayer


func _wait(f: int = 6) -> void:
	for i in f:
		await get_tree().process_frame


func _phys(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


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


func _tap(action: String) -> void:
	Input.action_press(action)
	await _phys(3)
	Input.action_release(action)
	await _phys(12)


func run() -> void:
	for a in OS.get_cmdline_user_args():
		if not String(a).begins_with("--"):
			out_dir = String(a)
	DirAccess.make_dir_recursive_absolute(out_dir)
	Game.repository = JsonFileRepository.new("user://capture_x5")
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)
	Settings.config_path = "user://capture_x5_settings.cfg"
	Settings.reduce_motion = false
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
	for id in ["brick", "c_blue", "c_yellow", "glass"]:
		bag[id] = 300
	p = h.get_player()
	var y := h.session.land.top_y(-6, 8)
	p.teleport_local(Vector3(-5.5, y, 8.5))
	h.rig.zoom = 10.0
	h.enter_block_mode()
	h.choose_block("c_blue")
	await _phys(10)
	# 1) W를 짧게: 화면 위쪽(칸의 대각선)을 보고, 노란 상자가 그 칸에
	await _tap("move_up")
	await _shot("x5_01_tap_up_diagonal")
	# 2) 앞에 놓기 3번: 그 대각선 칸에 기둥
	for i in 3:
		h.place_front()
		await _phys(8)
	await _shot("x5_02_pillar_where_facing")
	# 3) 제자리에서 오른쪽·아래·왼쪽으로 돌며 하나씩
	h.choose_block("c_yellow")
	for act in ["move_right", "move_down", "move_left"]:
		await _tap(act)
		h.place_front()
		await _phys(6)
	await _tap("move_up")
	await _shot("x5_03_turn_in_place_ring")
	# 4) 길게 눌러 걷고 떼면 칸 가운데
	Input.action_press("move_right")
	await _phys(40)
	Input.action_release("move_right")
	await _phys(40)
	h.choose_block("brick")
	h.place_front()
	await _phys(4)
	await _shot("x5_04_walk_then_center_place")
	print("center ", snappedf(p.position.x - floorf(p.position.x), 0.01), " ", snappedf(p.position.z - floorf(p.position.z), 0.01))
	h.exit_block_mode()
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)
	get_tree().quit(0)
