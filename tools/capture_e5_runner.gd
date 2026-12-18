extends Node
## E5 화면 캡처: 마을의 내 집·작품 게시판, 상점 가구 탭, 그림판 결과의 '보관함에 저장', 작품 보관함·보기 창,
## 꾸민 내 집, 꾸미기 모드(놓을 자리 미리 보기), 전시대 고르기 창.
## 임시 저장소(user://capture_e5)에 프로필을 만들고 끝나면 지운다.

var out_dir := "user://screens_e5"
var main
var n := 0


func _wait(f: int = 6) -> void:
	for i in f:
		await get_tree().process_frame


func _shot(name: String) -> void:
	await _wait(8)
	await RenderingServer.frame_post_draw
	var img := get_tree().root.get_texture().get_image()
	n += 1
	var path := "%s/%02d_%s.png" % [out_dir, n, name]
	img.save_png(path)
	print("saved ", path)


func _strokes(seed_v: int) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	var out: Array = []
	# 해·집·나무가 있는 간단한 그림
	out.append({"c": "#fbc02d", "w": 14, "p": [150, 150, 200, 120, 250, 150, 200, 190, 150, 150]})
	out.append({"c": "#8d6e63", "w": 10, "p": [400, 700, 400, 450, 600, 300, 800, 450, 800, 700, 400, 700]})
	out.append({"c": "#e53935", "w": 10, "p": [550, 700, 550, 560, 650, 560, 650, 700]})
	out.append({"c": "#43a047", "w": 12, "p": [120, 900, 300, 860, 500, 900, 700, 870, 900, 900]})
	for k in 4:
		var x := rng.randi_range(80, 920)
		out.append({"c": ["#1e88e5", "#8e24aa", "#43a047"][k % 3], "w": 8, "p": [x, 820, x + 20, 760, x + 40, 820]})
	return out


func _clear() -> void:
	main.close_all_modals()
	await _wait(4)
	while Quests.has_story():
		Quests.take_story()
	main.close_all_modals()
	await _wait(4)


func _wait_region(id: String) -> void:
	for k in 300:
		await _wait(1)
		if not main.regions.busy and main.regions.current_id() == id:
			return


func run() -> void:
	DirAccess.make_dir_recursive_absolute(out_dir)
	Game.repository = JsonFileRepository.new("user://capture_e5")
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)
	Settings.config_path = "user://capture_e5_settings.cfg"
	Settings.reduce_motion = true
	Settings.master_volume = 0.0
	get_tree().root.size = Vector2i(1280, 720)
	main = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	await _wait(20)
	Game.new_profile(1, "하늘", 2, {})
	Game.complete_tutorial()
	main.enter_town()
	await _wait(10)
	await _clear()
	Progression.grant_coins(3000)
	# 작품 몇 개
	Studio.save_creation("paint", {"v": 1, "kind": "paint", "strokes": _strokes(1)}, "우리 마을 집")
	Studio.save_creation("paint", {"v": 1, "kind": "paint", "strokes": _strokes(2).slice(0, 4)}, "")
	var fr: Array = []
	for k in 4:
		fr.append([{"c": "#fb8c00", "w": 14, "p": [200 + k * 180, 500, 260 + k * 180, 420, 320 + k * 180, 500]}])
	Studio.save_creation("flipbook", {"v": 1, "kind": "flipbook", "fps": 4.0, "frames": fr}, "뛰는 공")
	Studio.save_creation("music", {"v": 1, "kind": "music", "rows": ["도", "레", "미", "솔"], "steps": 8,
			"notes": [[0, 0], [1, 1], [2, 2], [3, 3], [2, 4], [1, 5], [0, 6]]}, "봄 노래")
	Studio.toggle_gallery("paint_001")
	Studio.toggle_gallery("flipbook_001")
	await _wait(6)
	# 1) 마을: 내 집과 작품 게시판
	main.world.rig.zoom = 15.0
	main.world.player.global_position = TownWorld.GALLERY_POS + Vector3(0.5, 0, 3.5)
	await _wait(12)
	await _shot("town_home_and_gallery")
	# 2) 상점 가구 탭
	main.open_menu("shop")
	await _wait(4)
	var shop = main.top_modal()
	if shop is ShopPanel:
		shop._set_kind("furniture")
	await _wait(120)   # 미리보기 그림은 한 장씩 차례로 그린다
	await _shot("shop_furniture_tab")
	await _clear()
	# 3) 그림판 결과의 저장 줄
	var host := MinigameHost.new()
	host.minigame_id = "act_paint"
	main.open_modal(host)
	await _wait(6)
	if host._game:
		host._game.load_data({"v": 1, "kind": "paint", "strokes": _strokes(3)})
		await _shot("paint_pad_drawing")
		host._game.created.emit()
	await get_tree().create_timer(0.4).timeout
	await _shot("activity_result_save_row")
	await _clear()
	# 4) 작품 보관함과 보기 창
	main._on_request_screen("creations")
	await _shot("creations_panel")
	await _clear()
	main._on_request_screen("creation:paint_001")
	await _shot("creation_view_paint")
	await _clear()
	# 5) 내 집: 가구를 사서 꾸민다
	for id in ["furn_bed", "furn_desk", "furn_chair", "furn_bookshelf", "furn_sofa", "furn_table", "furn_plant",
			"furn_lamp", "furn_rug", "furn_frame", "furn_musicbox", "furn_projector"]:
		Game.add_item(id, 3)
	Game.add_item("floor_wood", 80)
	Game.add_item("floor_carpet", 30)
	main.world.home_gate.interact()
	await _wait_region("home")
	await _wait(10)
	await _shot("home_empty")
	for z in 12:
		for x in 12:
			Studio.place("floor_carpet" if (x >= 3 and x <= 8 and z >= 3 and z <= 7) else "floor_wood", x, z, 0)
	var plan := [["furn_bed", 0, 0, 0], ["furn_lamp", 1, 0, 0], ["furn_bookshelf", 3, 0, 0], ["furn_frame", 6, 0, 0],
		["furn_frame", 7, 0, 0], ["furn_desk", 9, 0, 0], ["furn_chair", 9, 1, 2], ["furn_plant", 11, 0, 0],
		["furn_rug", 5, 4, 0], ["furn_table", 2, 9, 0], ["furn_sofa", 4, 7, 2], ["furn_musicbox", 11, 4, 0],
		["furn_projector", 0, 6, 1], ["furn_plant", 11, 8, 0], ["furn_chair", 7, 5, 3]]
	for p in plan:
		var why := Studio.place(String(p[0]), int(p[1]), int(p[2]), int(p[3]))
		if why != "":
			print("place ", p, " -> ", why)
	for k in Studio.home_cells().keys():
		var e: Dictionary = Studio.home_cells()[k]
		match String(HomeRules.spec(Content.item(String(e.get("item", "")))).get("display", "")):
			"paint": Studio.set_display(String(k), "paint_001" if String(k) == "o:6,0" else "paint_002")
			"flipbook": Studio.set_display(String(k), "flipbook_001")
			"music": Studio.set_display(String(k), "music_001")
	await _wait(10)
	var h: HomeRegion = main.regions.current
	h.get_rig().zoom = 17.0
	h.get_player().global_position = HomeRegion.ORIGIN + Vector3(0, 0, 2.5)
	await _wait(12)
	await _shot("home_decorated")
	h.get_rig().zoom = 11.0
	h.get_player().global_position = HomeRegion.ORIGIN + Vector3(0.5, 0, -3.5)
	await _wait(12)
	await _shot("home_displays_closeup")
	h.get_rig().zoom = 17.0
	h.get_player().global_position = HomeRegion.ORIGIN + Vector3(0, 0, 2.5)
	await _wait(6)
	h.enter_build()
	h.choose_item("furn_chair")
	h.hover_cell = Vector2i(2, 4)
	h._update_ghost()
	await _shot("home_build_mode_ghost_ok")
	h.hover_cell = Vector2i(5, 4)
	h._update_ghost()
	await _shot("home_build_mode_ghost_blocked")
	h.stop_placing()
	h.click_cell(Vector2i(4, 7))
	await _shot("home_build_mode_selected")
	h.exit_build()
	await _wait(4)
	main._on_request_screen("creations_pick:o:7,0")
	await _shot("display_pick_panel")
	await _clear()
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://capture_e5_settings.cfg"))
	Audio.shutdown()
	await get_tree().create_timer(0.3).timeout
	get_tree().quit()
