extends Node
## V2 캡처 실행기: 캐릭터 만들기(꾸미기 단계), 가방 꾸미기 칸 5개·입기, 상점 옷·소품 칸, 블록 펫, 다 꾸민 마을.
## 임시 저장소(user://capture_v2)를 쓰고 끝나면 지운다. 화면마다 드로우콜을 <출력폴더>/v2_stats.json에 남긴다.

var out_dir := "user://screens_v2"
var main
var stats := {}


func _wait(f: int = 6) -> void:
	for i in f:
		await get_tree().process_frame


func _shot(name: String) -> void:
	await _wait(30)   # 그림 버튼(썸네일)이 그려질 시간
	await RenderingServer.frame_post_draw
	var dc := 0
	for i in 8:
		await RenderingServer.frame_post_draw
		dc = maxi(dc, int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))
	stats[name] = dc
	stats["thumb_pages"] = ItemThumbStudio.page_count()
	stats["video_mem_mb"] = int(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0)
	var img := get_tree().root.get_texture().get_image()
	var path := "%s/%s.png" % [out_dir, name]
	img.save_png(path)
	print("saved ", path, " draw ", dc)


func run() -> void:
	DirAccess.make_dir_recursive_absolute(out_dir)
	Game.repository = JsonFileRepository.new("user://capture_v2")
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)
	Settings.config_path = "user://capture_v2_settings.cfg"
	Settings.reduce_motion = true
	Settings.master_volume = 0.0
	get_tree().root.size = Vector2i(1920, 1080)
	main = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	await _wait(20)
	# 1) 캐릭터 만들기 꾸미기 단계
	main._on_slot_chosen(1, false)
	await _wait(5)
	var cs: CreateScreen = null
	for ch in main.find_children("*", "CreateScreen", true, false):
		cs = ch
	cs.nickname = "하늘"
	cs.step = 2
	cs.rebuild()
	await _shot("01_create_presets")
	cs.editor.apply_preset(1)
	cs.look_page = "hair"
	cs.rebuild()
	await _shot("02_create_hair")
	cs._finish()
	await _wait(20)
	main.close_all_modals()
	while Quests.has_story():
		Quests.take_story()
	main.close_all_modals()
	Progression.grant_coins(3000)
	for iid in ["hat_flower", "acc_ribbon", "acc_glasses", "acc_headband", "acc_star_glasses", "acc_bowtie",
			"pattern_stripes", "pattern_dots", "shoes_sneaker_red", "pet_kitty"]:
		Game.add_item(iid)
	Game.set_avatar_value("pet", "pet_kitty")
	await _wait(10)
	# 2) 가방 꾸미기 칸
	main.open_menu("bag")
	await _wait(10)
	var bag: BagPanel = main.top_modal()
	for pg in ["presets", "hair", "face", "clothes", "skin"]:
		bag.look_page = pg
		bag.rebuild()
		await _shot("03_bag_look_" + pg)
	bag._equip("acc_head", "acc_headband")
	bag._equip("acc_face", "acc_star_glasses")
	bag._equip("acc_body", "acc_bowtie")
	bag._equip("pattern", "pattern_stripes")
	bag._set_tab("wear")
	await _shot("04_bag_wear")
	bag.close()
	await _wait(6)
	# 3) 상점
	main.open_menu("shop")
	await _wait(6)
	var shop: ShopPanel = main.top_modal()
	shop._set_kind("outfit")
	await _shot("05_shop_outfit")
	shop._set_kind("gear")
	await _shot("06_shop_gear")
	shop._set_kind("pet")
	await _shot("07_shop_pet")
	shop.close()
	await _wait(6)
	# 4) 다 꾸민 마을
	main.world.rig.zoom = 9.0
	await _wait(40)
	await _shot("08_town_dressed")
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)
	var f := FileAccess.open(out_dir + "/v2_stats.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(stats, "  "))
	f.close()
	print("V2 STATS ", stats)
	print("CAPTURE_V2 DONE")
	get_tree().quit()
