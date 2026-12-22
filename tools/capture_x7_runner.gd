extends Node
## tools/capture_x7.gd가 부른다(X7). 임시 저장소(user://capture_x7)를 쓰고 끝나면 지운다.
## 찍는 것: 블록 타일 창과 머리 높이 노란 상자, 키로 만든 문(가로대), 너무 멀어요 알림, 마우스가 가리킨 곳 표시(초록·주황), 구덩이 가장자리에서 멈추고 다리 놓기.

var main
var out_dir := "/tmp/x7shots"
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
	Game.repository = JsonFileRepository.new("user://capture_x7")
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)
	Settings.config_path = "user://capture_x7_settings.cfg"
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
	for id in ["brick", "c_blue", "c_yellow", "glass", "grass", "plank", "stone"]:
		bag[id] = 64
	p = h.get_player()
	var land := h.session.land
	var y := land.top_y(-6, 8)
	p.teleport_local(Vector3(-5.5, y, 8.5))
	h.rig.zoom = 10.0
	h.enter_block_mode()
	h.choose_block("brick")
	await _phys(10)
	# 1) 오른쪽(+x)을 보고 두 기둥, 머리 높이 노란 상자
	var c0 := p.cell()
	p.face_to(Vector2i(1, 0))
	var t := Content.block_types().num_of("brick")
	for dz in [-1, 1]:
		for yy in 3:
			land.set_block(c0 + Vector3i(1, yy, dz), t)
	h.view.rebuild_now()
	h.level_up()
	await _phys(6)
	await _shot("x7_01_tiles_and_level")
	# 2) 머리 위 높이에서 앞에 놓기 = 가로대
	h.level_up()
	h.choose_block("c_yellow")
	h.place_front()
	await _phys(4)
	h.level_auto()
	p.teleport_local(Vector3(-7.5, y, 8.5))
	await _phys(6)
	await _shot("x7_02_door_lintel")
	print("lintel ", land.get_block(c0 + Vector3i(1, 2, 0)) != 0, " door ", land.get_block(c0 + Vector3i(1, 0, 0)) == 0)
	# 3) 너무 멀어요 알림
	h.dig_at(p.cell() + Vector3i(9, -1, 3))
	h.ui._notice_left = 99.0   # 찍는 동안(느린 그리기) 사라지지 않게
	await _shot("x7_03_far_notice")
	print("notice ", h.ui.notice_text())
	h.ui._notice_left = 0.0
	h.ui._process(0.1)
	# 4) 마우스가 가리킨 곳: 기둥 꼭대기 옆면
	var top := c0 + Vector3i(1, 2, 1)
	var sp := h.rig.camera.unproject_position(h.to_global(Vector3(top) + Vector3(0.5, 0.5, 0.99)))
	h._hover(sp)
	await _shot("x7_04_mouse_hover")
	print("ghosts ", h._block_ghost.visible, " ", h._dig_ghost.visible)
	# 5) 구덩이 가장자리에서 멈추고 다리
	var bx := 6
	for x in range(bx + 1, bx + 4):
		for z in range(0, 18):
			for d in range(1, 4):
				land.set_block(Vector3i(x, y - d, z), 0)
	h.view.rebuild_now()
	p.teleport_local(Vector3(bx + 0.5, y, 8.5))
	p.face_to(Vector2i(1, 0))
	await _phys(4)
	var best := "move_right"
	var bd := -2.0
	for a in ["move_up", "move_down", "move_left", "move_right"]:
		var v := {"move_up": Vector2(0, -1), "move_down": Vector2(0, 1), "move_left": Vector2(-1, 0), "move_right": Vector2(1, 0)}[a] as Vector2
		var w := Vector3(v.x, 0, v.y).rotated(Vector3.UP, h.rig.yaw_radians())
		if w.x > bd:
			bd = w.x
			best = a
	Input.action_press(best)
	await _phys(60)
	Input.action_release(best)
	await _phys(20)
	h.choose_block("plank")
	p.face_to(Vector2i(1, 0))
	await _phys(3)
	h.place_front()
	await _phys(3)
	await _shot("x7_05_edge_bridge")
	print("edge y ", snappedf(p.position.y, 0.01), " stops ", p.edge_stops)
	h.exit_block_mode()
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)
	get_tree().quit(0)
