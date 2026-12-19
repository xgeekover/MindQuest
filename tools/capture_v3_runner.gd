extends Node
## tools/capture_v3.gd가 부른다. 임시 저장소(user://capture_v3)를 쓰고 끝나면 지운다.

var main
var out_dir := "/tmp/v3shots"
var stats := {}


func _wait(f: int = 6) -> void:
	for i in f:
		await get_tree().process_frame


func _shot(name: String) -> void:
	await _wait(20)
	main.world.update_near_labels()
	await _wait(4)
	var dc := 0
	var prim := 0
	for i in 6:
		await RenderingServer.frame_post_draw
		dc = maxi(dc, int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))
		prim = maxi(prim, int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)))
	stats[name] = {"draw": dc, "tris": prim, "nodes": int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))}
	var img := get_tree().root.get_texture().get_image()
	img.save_png("%s/%s.png" % [out_dir, name])
	print("saved ", name, " draw ", dc, " tris ", prim)


func _zoom(z: float) -> void:
	main.world.rig.zoom = z
	main.world.rig.zoom_by(0.0)
	await _wait(40)


func run() -> void:
	for a in OS.get_cmdline_user_args():
		if not String(a).begins_with("--"):
			out_dir = String(a)
	DirAccess.make_dir_recursive_absolute(out_dir)
	Game.repository = JsonFileRepository.new("user://capture_v3")
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)
	Settings.config_path = "user://capture_v3_settings.cfg"
	Settings.master_volume = 0.0
	main = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	await _wait(20)
	Game.new_profile(1, "하늘", 2, {"hair_style": "long", "hair": "#2b2b3a", "bottom_style": "skirt", "outfit": "#ff8fb1"})
	main.enter_town()
	await _wait(30)
	main.close_all_modals()
	await _wait(10)
	await _zoom(14)
	await _shot("01_town_start_z14")
	await _zoom(30)
	await _shot("02_town_start_z30")
	# 다 자란 마을(시설 완전 복구·발전 5단계·소품·프로젝트 결과물·장식 8)
	Progression.grant_coins(5000)
	for f in Content.town_facilities():
		for t in Content.topics_for(String(f["id"]), 1) + Content.topics_for(String(f["id"]), 2) + Content.topics_for(String(f["id"]), 3):
			Game.topic_progress(String(t["id"]))["stars"] = 3
		Progression.refresh_facility(String(f["id"]))
	var i := 0
	for it in Content.items():
		if String(it.get("kind", "")) == "decor" and i < 8:
			Game.add_item(String(it["id"]))
			Game.place_decor(i, String(it["id"]))
			i += 1
	TownLife.add_td_points(TownDevRules.LEVEL_POINTS[9] - TownLife.td_points())
	TownLife.check_upgrades()
	for b in ["b_garden", "b_newspaper", "b_festival"]:
		Quests.apply_action({"type": "unlock_building", "id": b})
	main.world.refresh_all()
	await _wait(10)
	main.close_all_modals()
	await _wait(5)
	main.close_all_modals()
	main.world.player.global_position = Vector3(0, 0, 4)
	await _zoom(14)
	await _shot("03_town_full_z14")
	await _zoom(30)
	await _shot("04_town_full_z30")
	await _zoom(8)
	await _shot("05_town_full_z8_plaza")
	main.world.player.global_position = Vector3(0, 0, -15)
	await _zoom(10)
	await _shot("06_facility_math_z10")
	main.world.player.global_position = Vector3(13, 0, 7.5)
	await _zoom(12)
	await _shot("07_facility_science_z12")
	main.world.player.global_position = Vector3(-13, 0, 6)
	await _shot("08_facility_museum_z12")
	main.world.player.global_position = Vector3(-13, 0, -6)
	await _shot("09_facility_workshop_z12")
	main.world.player.global_position = Vector3(13, 0, -6)
	await _shot("10_facility_digital_z12")
	main.world.player.global_position = Vector3(0, 0, 15)
	await _shot("11_facility_library_z12")
	main.world.player.global_position = Vector3(-30, 0, 20)
	await _zoom(14)
	await _shot("12_edge_hills_z14")
	var f := FileAccess.open(out_dir + "/v3_stats.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(stats, "  ", true))
	f.close()
	Game.unload()
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)
	get_tree().quit()
