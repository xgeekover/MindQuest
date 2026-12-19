extends Node
## tools/capture_v4.gd가 부른다. 임시 저장소(user://capture_v4)를 쓰고 끝나면 지운다.

var main
var out_dir := "/tmp/v4shots"
var stats := {}


func _wait(f: int = 6) -> void:
	for i in f:
		await get_tree().process_frame


func _idle() -> void:
	for i in 300:
		if not main.regions.busy:
			return
		await get_tree().process_frame


func _go(region: String, gate: String = "") -> void:
	await _idle()
	main.close_all_modals()
	await _wait(1)
	main.regions.switch_to(region, gate, true)
	await _wait(3)
	await _idle()
	await _wait(10)
	main.close_all_modals()


func _shot(name: String) -> void:
	await _wait(20)
	var dc := 0
	var prim := 0
	for i in 6:
		await RenderingServer.frame_post_draw
		dc = maxi(dc, int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))
		prim = maxi(prim, int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)))
	stats[name] = {"draw": dc, "tris": prim, "nodes": int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))}
	get_tree().root.get_texture().get_image().save_png("%s/%s.png" % [out_dir, name])
	print("saved ", name, " draw ", dc, " tris ", prim)


func run() -> void:
	for a in OS.get_cmdline_user_args():
		if not String(a).begins_with("--"):
			out_dir = String(a)
	DirAccess.make_dir_recursive_absolute(out_dir)
	Game.repository = JsonFileRepository.new("user://capture_v4")
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)
	Settings.config_path = "user://capture_v4_settings.cfg"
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
	# 내 집: 가구 몇 개
	Progression.grant_coins(5000)
	var n := 0
	for it in Content.items():
		if String(it.get("kind", "")) == "furniture":
			Game.add_item(String(it["id"]), 2)
	await _go("home", "from_town")
	var reg = main.regions.current
	var placed := 0
	var spots := [[2, 2], [6, 2], [9, 2], [2, 6], [6, 6], [9, 6], [3, 9], [8, 9]]
	for it in Content.items():
		if String(it.get("kind", "")) != "furniture" or placed >= spots.size():
			continue
		var model := String(it.get("params", {}).get("model", ""))
		if model in ["wall", "fence", "floor"]:
			continue
		var sp: Array = spots[placed]
		if Studio.place(String(it["id"]), int(sp[0]), int(sp[1]), 0) == "":
			placed += 1
	print("home placed ", placed)
	if reg.has_method("refresh"):
		reg.refresh()
	await _wait(10)
	await _shot("01_home")
	# 숲·바닷가(길 열기)
	TownLife.add_td_points(TownDevRules.LEVEL_POINTS[4] - TownLife.td_points())
	await _go("forest", "from_town")
	await _shot("02_forest")
	await _go("seashore", "from_town")
	await _shot("03_seashore")
	# 모험
	if main.regions.has_region(AdventureMapRegion.ID):
		for w in ["w1", "w2", "w3"]:
			Game.state.adventure.open_world(w)
		for t in [Adventure.BOOTS, Adventure.LANTERN, Adventure.GLOVES]:
			Game.add_item(t)
		await _go(AdventureMapRegion.ID)
		for w in ["w1", "w2", "w3"]:
			(main.regions.current as AdventureMapRegion).show_world(w)
			await _wait(8)
			await _shot("04_map_" + w)
		for sid in ["w1_s1", "w2_s2", "w3_s1", "w1_boss"]:
			await _go(sid, "from_map")
			var st = main.regions.current
			if st is BossRegion:
				st.player.set_input_enabled(false)
				for k in 200:
					st.player.step_once(0)
			await _shot("05_stage_" + sid)
	var f := FileAccess.open(out_dir + "/v4_stats.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(stats, "  ", true))
	f.close()
	Game.unload()
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)
	get_tree().quit()
