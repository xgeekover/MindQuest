extends Node
## E6 화면 캡처: 마을의 꾸민 아이와 어른 펫, 가방 꾸미기(미리보기·액세서리·신발), 미리보기 돌리기,
## 옷장 세트, 펫 칸(성장 막대·돌보기), 펫 세 단계 나란히, 도구 칸·채집통, 마을 지도, 상점 소품·신발 칸.
## 임시 저장소(user://capture_e6)에 프로필을 만들고 끝나면 지운다.

var out_dir := "user://screens_e6"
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


func _clear() -> void:
	main.close_all_modals()
	await _wait(4)
	while Quests.has_story():
		Quests.take_story()
	main.close_all_modals()
	await _wait(4)


func run() -> void:
	DirAccess.make_dir_recursive_absolute(out_dir)
	Game.repository = JsonFileRepository.new("user://capture_e6")
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)
	Settings.config_path = "user://capture_e6_settings.cfg"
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
	for iid in ["hat_flower", "acc_scarf", "acc_backpack", "acc_glasses", "shoes_rain", "shoes_sneaker_red", "pet_puppy", "pet_bird", "tool_map", "tool_jar"]:
		Game.add_item(iid)
	Game.set_avatar_value("hat", "hat_flower")
	Game.set_avatar_value("accessory", "acc_scarf")
	Game.set_avatar_value("shoes", "shoes_rain")
	Game.set_avatar_value("pet", "pet_puppy")
	Game.state.pets.set_growth("pet_puppy", {"pts": 95, "stage": 2, "affinity": 6, "places": {"library": 1, "science": 1, "region:home": 1}})
	Game.state.pets.set_growth("pet_bird", {"pts": 40, "stage": 1, "affinity": 2, "places": {"math": 1}})
	EventBus.pet_grew.emit("pet_puppy", 2)
	for k in 4:
		Game.unlock_codex(String(Content.codex_entries()[k * 3]["id"]))
	await _wait(6)
	# 1) 마을: 꾸민 아이와 어른 펫(가까이)
	main.world.rig.zoom = 9.0
	main.world.player.global_position = Vector3(2, 0, 6)
	await _wait(30)
	await _shot("town_outfit_adult_pet")
	main.world.rig.zoom = 15.0
	await _wait(10)
	# 2) 가방 꾸미기 칸(미리보기)
	main.open_menu("bag")
	await _wait(6)
	var bag: BagPanel = main.top_modal()
	await _shot("bag_colors_preview")
	bag._set_tab("wear")
	await _shot("bag_wear_preview")
	bag.preview.turn(-90)
	await _shot("bag_wear_preview_turned")
	# 3) 옷장 세트
	Character.save_set(0)
	Game.set_avatar_value("accessory", "acc_glasses")
	Game.set_avatar_value("shoes", "shoes_sneaker_red")
	Game.set_avatar_value("hat", "none")
	Character.save_set(1)
	bag._set_tab("sets")
	await _shot("bag_wardrobe_sets")
	# 4) 펫 칸
	bag._set_tab("pet")
	bag._care("pat")
	await _shot("bag_pet_growth_care")
	# 5) 도구 칸(채집통 열기)
	bag._set_tab("tools")
	bag._toggle_jar()
	await _shot("bag_tools_jar")
	# 6) 지도
	bag._open_map()
	await _shot("town_map")
	await _clear()
	# 7) 상점 소품·신발 칸(미리보기 그림은 차례로 그린다)
	main.open_menu("shop")
	await _wait(4)
	var shop = main.top_modal()
	if shop is ShopPanel:
		shop._set_kind("gear")
	await _wait(120)
	await _shot("shop_accessory_shoes_tab")
	await _clear()
	# 8) 펫 세 단계를 나란히(마을 광장에 임시로 세워 찍고 치운다)
	var row := Node3D.new()
	main.world.add_child(row)
	var base: Vector3 = main.world.player.global_position + Vector3(-2.0, 0, 1.5)
	for st in 3:
		var p := AvatarBuilder.pet_model("pet_puppy", st)
		row.add_child(p)
		p.global_position = base + Vector3(st * 1.6, 0, 0)
	main.world.rig.zoom = 8.0
	await _wait(20)
	await _shot("pet_three_stages")
	row.queue_free()
	await _wait(4)
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://capture_e6_settings.cfg"))
	Audio.shutdown()
	await get_tree().create_timer(0.3).timeout
	get_tree().quit()
