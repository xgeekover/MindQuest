extends Node
## tools/capture_x3.gd가 부른다(X3). 임시 저장소(user://capture_x3)를 쓰고 끝나면 지운다.

var main
var out_dir := "/tmp/x3shots"
var stats := {}


func _wait(f: int = 6) -> void:
	for i in f:
		await get_tree().process_frame


func _idle() -> void:
	for i in 300:
		if not main.regions.busy:
			return
		await get_tree().process_frame


func _shot(name: String, settle: int = 60) -> void:
	await _wait(settle)   # 3D 그림이 차례로 만들어질 시간
	var dc := 0
	for i in 6:
		await RenderingServer.frame_post_draw
		dc = maxi(dc, int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))
	stats[name] = {"draw": dc}
	get_tree().root.get_texture().get_image().save_png("%s/%s.png" % [out_dir, name])
	print("saved ", name, " draw ", dc)


func _bag(tab: String, name: String) -> void:
	main.close_all_modals()
	await _wait(4)
	main.open_menu("bag")
	await _wait(4)
	var bag = main.top_modal()
	bag._set_tab(tab)
	await _shot(name)


func run() -> void:
	for a in OS.get_cmdline_user_args():
		if not String(a).begins_with("--"):
			out_dir = String(a)
	DirAccess.make_dir_recursive_absolute(out_dir)
	Game.repository = JsonFileRepository.new("user://capture_x3")
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)
	Settings.config_path = "user://capture_x3_settings.cfg"
	Settings.reduce_motion = true
	Settings.master_volume = 0.0
	main = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	await _wait(20)
	Game.new_profile(1, "하늘", 3, {"hair_style": "ponytail", "hair": "#6d4c41", "outfit": "#4caf50"})
	Game.complete_tutorial()
	main.enter_town()
	await _wait(20)
	main.close_all_modals()
	await _idle()
	Progression.grant_coins(2000)
	# 많이 가진 경우(드로우콜 최악): 입을 것·펫·장식·가구 모두
	for it in Content.items():
		var k := String(it.get("kind", ""))
		if k in ["hat", "accessory", "shoes", "pattern", "pet", "decor", "furniture", "floor", "tool"]:
			Game.add_item(String(it["id"]), 1)
	Game.set_avatar_value("hat", "hat_wizard")
	Game.set_avatar_value("pet", "pet_puppy")
	await _bag("wear", "x3_01_bag_wear")
	var bag = main.top_modal()
	var sc: ScrollContainer = bag.find_children("*", "ScrollContainer", true, false)[0]
	sc.scroll_vertical = 100000
	await _shot("x3_02_bag_wear_bottom", 20)
	await _bag("pet", "x3_03_bag_pet")
	await _bag("tools", "x3_04_bag_tools")
	await _bag("decor", "x3_05_bag_decor")
	main.close_all_modals()
	await _wait(4)
	main.open_menu("shop")
	await _wait(4)
	var shop = main.top_modal()
	await _shot("x3_06_shop_hat")
	shop._set_kind("gear")
	await _shot("x3_07_shop_gear")
	shop._set_kind("furniture")
	await _shot("x3_08_shop_furniture")
	main.close_all_modals()
	await _wait(4)
	# 블록 가게·블록 짓기 패널
	main.regions.switch_to("home", "from_town", true)
	await _wait(3)
	await _idle()
	await _wait(10)
	main.close_all_modals()
	var h: HomeRegion = main.regions.current
	var bag2: Dictionary = h.session.build.bag_for_write()
	for id in ["plank", "brick", "white", "glass", "sand", "water", "log", "leaves"]:
		bag2[id] = 40
	main._on_request_screen("build_shop")
	await _shot("x3_09_build_shop", 20)
	main.close_all_modals()
	await _wait(4)
	h.enter_block_mode()
	await _shot("x3_10_block_panel", 20)
	h.exit_block_mode()
	# 3D 그림을 못 만드는 컴퓨터 흉내: 그림 캐시를 비우고 "고장" 상태로
	ItemThumbStudio._cache = {}
	ItemThumbStudio._failed = {}
	ItemThumbStudio._ok_count = 0
	ItemThumbStudio._blank_count = ItemThumbStudio.BROKEN_AFTER
	main.regions.switch_to("town", "from_home", true)
	await _wait(3)
	await _idle()
	await _wait(10)
	await _bag("wear", "x3_11_fallback_bag_wear")
	await _bag("tools", "x3_12_fallback_bag_tools")
	main.close_all_modals()
	await _wait(4)
	main.open_menu("shop")
	await _wait(4)
	main.top_modal()._set_kind("furniture")
	await _shot("x3_13_fallback_shop_furniture", 20)
	main.top_modal()._set_kind("decor")
	await _shot("x3_14_fallback_shop_decor", 20)
	main.close_all_modals()
	var f := FileAccess.open(out_dir + "/x3_stats.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(stats, "  "))
	f.close()
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)
	get_tree().quit(0)
