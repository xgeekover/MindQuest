extends Node

var main


func _wait(f: int) -> void:
	for i in f:
		await get_tree().process_frame


func _sample(label: String) -> Dictionary:
	await _wait(30)
	var t0 := Time.get_ticks_usec()
	await _wait(60)
	var ms := (Time.get_ticks_usec() - t0) / 60000.0
	var d := {
		"label": label,
		"draw_calls": Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
		"draw_calls_3d_visible": get_viewport().get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME),
		"draw_calls_shadow": get_viewport().get_render_info(Viewport.RENDER_INFO_TYPE_SHADOW, Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME),
		"draw_calls_canvas": get_viewport().get_render_info(Viewport.RENDER_INFO_TYPE_CANVAS, Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME),
		"objects": Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME),
		"primitives": Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME),
		"nodes": Performance.get_monitor(Performance.OBJECT_NODE_COUNT),
		"static_mem_mb": snappedf(Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0, 0.1),
		"video_mem_mb": snappedf(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0, 0.1),
		"frame_ms_sw": snappedf(ms, 0.1),
	}
	print("PERF ", JSON.stringify(d))
	return d


func run() -> void:
	Game.repository = JsonFileRepository.new("user://perf_e6")
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)
	Settings.config_path = "user://perf_e6_settings.cfg"
	Settings.master_volume = 0.0
	get_tree().root.size = Vector2i(1280, 720)
	main = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	await _wait(10)
	Game.new_profile(1, "측정", 2, {})
	main.enter_town()
	Progression.grant_coins(5000)
	for f in Content.town_facilities():
		for t in Content.topics_for(String(f["id"]), 1) + Content.topics_for(String(f["id"]), 2) + Content.topics_for(String(f["id"]), 3):
			Game.topic_progress(String(t["id"]))["stars"] = 3
		Progression.refresh_facility(String(f["id"]))
	TownLife.add_td_points(TownDevRules.LEVEL_POINTS[9] - TownLife.td_points())
	TownLife.check_upgrades()
	for b in ["b_garden", "b_newspaper", "b_festival"]:
		Quests.apply_action({"type": "unlock_building", "id": b})
	main.world.refresh_all()
	await _wait(5)
	main.close_all_modals()
	await _wait(5)
	main.close_all_modals()
	main.world.player.global_position = Vector3(0, 0, 4)
	await _sample("A_town_pos_plain")
	for iid in ["hat_wizard", "acc_backpack", "shoes_star", "pet_robot", "tool_map", "tool_jar"]:
		Game.add_item(iid)
	Game.set_avatar_value("hat", "hat_wizard")
	Game.set_avatar_value("accessory", "acc_backpack")
	Game.set_avatar_value("shoes", "shoes_star")
	Game.set_avatar_value("pet", "pet_robot")
	Game.state.pets.set_growth("pet_robot", {"pts": 90, "stage": 2, "affinity": 0, "places": {}})
	EventBus.pet_grew.emit("pet_robot", 2)
	await _sample("B_town_pos_outfit_pet2")
	main.open_menu("bag")
	await _sample("C_bag_look")
	main.top_modal()._set_tab("wear")
	await _sample("D_bag_wear")
	main.top_modal()._set_tab("pet")
	await _sample("E0_bag_pet_right_after_wear")
	main.top_modal()._set_tab("decor")
	await _sample("D2_bag_decor_tab")
	main.top_modal()._set_tab("pet")
	await _sample("E_bag_pet")
	main.top_modal()._set_tab("tools")
	await _sample("E2_bag_tools")
	main.top_modal()._open_map()
	await _sample("F_map")
	main.close_all_modals()
	await _wait(5)
	main.open_menu("shop")
	await _sample("G_shop_hat")
	main.top_modal()._set_kind("gear")
	await _wait(200)
	await _sample("H_shop_accessory_settled")
	# 글씨 캐시 가설 확인: 글씨가 많은 창을 여러 개 연 뒤 같은 펫 칸을 다시 잰다.
	main.close_all_modals()
	for m in ["missions", "quests", "codex", "achievements", "progress", "settings"]:
		main.open_menu(m)
		await _wait(20)
		main.close_all_modals()
		await _wait(5)
	main.open_menu("bag")
	main.top_modal()._set_tab("pet")
	await _sample("I_bag_pet_after_text_panels")
	main.close_all_modals()
	await _wait(5)
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)
	Audio.shutdown()
	await get_tree().create_timer(0.3).timeout
	get_tree().quit()
