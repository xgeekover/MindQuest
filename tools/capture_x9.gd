## X9 마우스로 둘러보기 화면 캡처(FHD). 찍은 그림은 /tmp/x9shots/. 저장소는 /tmp/x9shots/saves(끝나도 남음, /tmp라 괜찮음).
## xvfb-run -a -s "-screen 0 1920x1080x24" godot --rendering-driver opengl3 --resolution 1920x1080 --path . -s res://tools/capture_x9.gd
extends SceneTree
func _initialize() -> void:
	call_deferred("_go")
func _w(n: int) -> void:
	for i in n:
		await process_frame
func _shot(name: String) -> void:
	await _w(24)
	for i in 3:
		await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("/tmp/x9shots/%s.png" % name)
	print("saved ", name)
func _go() -> void:
	var Game = root.get_node("Game")
	var Settings = root.get_node("Settings")
	var Content = root.get_node("Content")
	DirAccess.make_dir_recursive_absolute("/tmp/x9shots")
	Game.repository = load("res://scripts/infra/json_file_repository.gd").new("/tmp/x9shots/saves")
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)
	Settings.config_path = "/tmp/x9shots/s.cfg"
	Settings.reduce_motion = true
	Settings.master_volume = 0.0
	Settings.camera_mode = "third"
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await _w(20)
	Game.new_profile(1, "하늘", 2, {"hair": "#1f1f1f", "outfit": "#fb8c00"})
	Game.complete_tutorial()
	main.enter_town()
	await _w(20)
	main.close_all_modals()
	main.regions.switch_to("home", "from_town", true)
	await _w(60)
	main.close_all_modals()
	var h = main.regions.current
	var bag: Dictionary = h.session.build.bag_for_write()
	bag["brick"] = 64
	var land = h.session.land
	var y: int = land.top_y(-6, 8)
	h.player.teleport_local(Vector3(-5.5, y, 8.5))
	await _w(5)
	# 대각선 벽 몇 칸
	var t: int = Content.block_types().num_of("brick")
	for i in 4:
		land.set_block(Vector3i(-7 - i, y, 5 - i), t)
		land.set_block(Vector3i(-7 - i, y + 1, 5 - i), t)
	h.view.rebuild_now()
	await _w(5)
	await _shot("x9_01_third_before_click")
	h.rig.capture()
	h.rig.yaw_deg = 35.0
	h.rig._yaw_current = 35.0
	h.enter_block_mode()
	h.choose_block("brick")
	await _w(10)
	await _shot("x9_02_third_captured_block")
	Settings.camera_mode = "first"
	root.get_node("EventBus").settings_changed.emit()
	h.rig.capture()
	h.rig.look_pitch = -30.0
	await _w(10)
	await _shot("x9_03_first_captured_block")
	h.rig.release()
	h.exit_block_mode()
	Settings.camera_mode = "iso"
	root.get_node("EventBus").settings_changed.emit()
	await _w(10)
	await _shot("x9_04_iso_view_button")
	var sp = load("res://scripts/ui/panels/settings_panel.gd").new()
	main.open_modal(sp)
	await _w(6)
	await _shot("x9_05_settings")
	quit(0)
