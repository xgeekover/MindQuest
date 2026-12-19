extends Node
## tools/capture_w3.gd가 부른다. 임시 저장소(user://capture_w3)를 쓰고 끝나면 지운다.

var main
var out_dir := "/tmp/w3shots"
var stats := {}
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
	var dc := 0
	var prim := 0
	for i in 6:
		await RenderingServer.frame_post_draw
		dc = maxi(dc, int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))
		prim = maxi(prim, int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)))
	stats[name] = {"draw": dc, "tris": prim, "nodes": int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))}
	get_tree().root.get_texture().get_image().save_png("%s/%s.png" % [out_dir, name])
	print("saved ", name, " draw ", dc, " tris ", prim)


func _box(a: Vector3i, b: Vector3i, id: String, hollow: bool = false) -> void:
	for x in range(mini(a.x, b.x), maxi(a.x, b.x) + 1):
		for y in range(mini(a.y, b.y), maxi(a.y, b.y) + 1):
			for z in range(mini(a.z, b.z), maxi(a.z, b.z) + 1):
				if hollow and x != a.x and x != b.x and z != a.z and z != b.z:
					continue
				h.session.place(Vector3i(x, y, z), id)


func _build_scene() -> void:
	var bag: Dictionary = h.session.build.bag_for_write()
	for id in ["plank", "brick", "white", "gray", "glass", "roof", "water", "sapling", "log", "leaves", "sand", "campfire", "sunset_stone", "charcoal"]:
		bag[id] = 3000
	# 2층 벽돌 집(동쪽)
	_box(Vector3i(10, 0, -5), Vector3i(17, 5, 3), "brick", true)
	_box(Vector3i(11, 2, -4), Vector3i(16, 2, 2), "plank")            # 2층 바닥
	_box(Vector3i(10, 6, -5), Vector3i(17, 6, 3), "roof")
	for z in [-3, 0]:
		for y in [1, 4]:
			for dz in 2:
				h.session.dig(Vector3i(10, y, z + dz))
				h.session.place(Vector3i(10, y, z + dz), "glass")
	h.session.dig(Vector3i(13, 0, 3))
	h.session.dig(Vector3i(13, 1, 3))
	# 연못(앞마당)
	for x in range(-4, 2):
		for z in range(10, 14):
			h.session.dig(Vector3i(x, -1, z))
			h.session.place(Vector3i(x, -1, z), "water")
	_box(Vector3i(-5, 0, 9), Vector3i(2, 0, 9), "sand")
	# 나무 두 그루(줄기·잎)
	for t in [Vector3i(10, 0, 14), Vector3i(-9, 0, 4)]:
		_box(t, t + Vector3i(0, 3, 0), "log")
		_box(t + Vector3i(-2, 3, -2), t + Vector3i(2, 4, 2), "leaves")
		_box(t + Vector3i(-1, 5, -1), t + Vector3i(1, 5, 1), "leaves")
	h.session.place(Vector3i(6, 0, 10), "sapling")
	h.session.place(Vector3i(5, 0, 12), "campfire")
	h.session.place(Vector3i(-3, 0, 15), "sunset_stone")
	# 흰 탑(서쪽)과 순간이동 문 두 개
	_box(Vector3i(-14, 0, -3), Vector3i(-12, 7, -1), "white", true)
	h.session.place(Vector3i(3, 0, 8), "portal")
	h.session.place(Vector3i(40, 0, 40), "portal")
	h.session.save()


func run() -> void:
	for a in OS.get_cmdline_user_args():
		if not String(a).begins_with("--"):
			out_dir = String(a)
	DirAccess.make_dir_recursive_absolute(out_dir)
	Game.repository = JsonFileRepository.new("user://capture_w3")
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)
	Settings.config_path = "user://capture_w3_settings.cfg"
	Settings.reduce_motion = true
	Settings.master_volume = 0.0
	Settings.camera_mode = "iso"
	main = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	await _wait(20)
	Game.new_profile(1, "하늘", 3, {"hair_style": "ponytail", "hair": "#6d4c41", "outfit": "#4caf50"})
	Game.complete_tutorial()
	main.enter_town()
	await _wait(20)
	main.close_all_modals()
	Progression.grant_coins(500)
	for it in Content.items():
		if String(it.get("kind", "")) == "furniture":
			Game.add_item(String(it["id"]), 1)
	await _idle()
	main.regions.switch_to("home", "from_town", true)
	await _wait(3)
	await _idle()
	await _wait(10)
	main.close_all_modals()
	h = main.regions.current as HomeRegion
	# 집 안 가구 몇 개
	var spots := [[2, 2], [8, 2], [2, 8], [9, 8]]
	var placed := 0
	for it in Content.items():
		if String(it.get("kind", "")) != "furniture" or placed >= spots.size():
			continue
		var model := String(it.get("params", {}).get("model", ""))
		if model in ["wall", "fence", "floor"]:
			continue
		var sp: Array = spots[placed]
		if Studio.place(String(it["id"]), int(sp[0]), int(sp[1]), 0) == "":
			placed += 1
	h.rebuild_furniture()
	_build_scene()
	h.player.teleport_local(Vector3(2.5, 0, 8.5))
	await _wait(10)
	h.rig.zoom_by(-8.0)
	await _shot("00_player_close")
	h.rig.zoom_by(14.0)
	await _shot("01_land_iso")
	# 블록 짓기
	h.enter_block_mode()
	h.choose_block("glass")
	h._update_block_ghost(Vector3i(4, 0, 9))
	await _shot("02_block_mode")
	# 위층 가리기(벽돌 집 2층 위를 가림)
	h.player.teleport_local(Vector3(13.5, 0, 0.5))
	await _wait(6)
	h.cut_down()
	h.cut_down()
	await _shot("03_cut_upper")
	h.cut_off()
	h.exit_block_mode()
	h.player.teleport_local(Vector3(2.5, 0, 8.5))
	# 블록 가게
	main._on_request_screen("build_shop")
	await _shot("04_block_shop")
	main.close_all_modals()
	# 순간이동 문 고르기
	main._on_request_screen("portals:3,0,8")
	await _shot("05_portals")
	main.close_all_modals()
	# 멀리 보기
	h.toggle_far_view()
	await _shot("06_far_view")
	h.toggle_far_view()
	# 뒤에서·내 눈으로
	h.player.teleport_local(Vector3(4.5, 0, 6.5))
	for m in ["third", "first"]:
		Settings.camera_mode = m
		Settings.save_settings()
		await _wait(4)
		h.rig.set_mode(m)
		h.rig.rotate_by(150.0)
		await _shot("07_view_" + m)
	Settings.camera_mode = "iso"
	Settings.save_settings()
	h.rig.set_mode("iso")
	# 날기
	h.session.build.set_fly_left(180.0)
	h.toggle_fly()
	h.player.fly_up()
	h.player.fly_up()
	for i in 90:
		await get_tree().physics_frame
	await _shot("08_flying")
	var f := FileAccess.open(out_dir + "/w3_stats.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(stats, "  ", true))
	f.close()
	Game.unload()
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)
	get_tree().quit()
