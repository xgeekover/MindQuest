extends Node
## tools/capture_w4.gd가 부른다. 임시 저장소(user://capture_w4)를 쓰고 끝나면 지운다.

var main
var out_dir := "/tmp/w4shots"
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


func run() -> void:
	for a in OS.get_cmdline_user_args():
		if not String(a).begins_with("--"):
			out_dir = String(a)
	DirAccess.make_dir_recursive_absolute(out_dir)
	Game.repository = JsonFileRepository.new("user://capture_w4")
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)
	Settings.config_path = "user://capture_w4_settings.cfg"
	Settings.reduce_motion = true
	Settings.master_volume = 0.0
	Settings.camera_mode = "iso"
	main = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	await _wait(20)
	Game.new_profile(1, "하늘", 3, {"hair_style": "ponytail", "hair": "#6d4c41", "outfit": "#4caf50"})
	Game.complete_tutorial()
	Game.state.adventure.open_world("w1")
	main.enter_town()
	await _wait(20)
	await _go(AdventureMapRegion.ID, "from_town")
	await _shot("01_map_island_button")
	(main.regions.current as AdventureMapRegion).enter_island("isl_w1")
	await _wait(3)
	await _idle()
	await _wait(10)
	var r: IslandRegion = main.regions.current
	await _shot("02_zone1_start")
	# 흐림이 가까이
	var en: IslandEnemy = r.enemies["i1z1_e1"]
	r.player.teleport_local(en.position + Vector3(-2.4, 0, 1.0))
	r.rig.zoom_by(-6.0)
	await _shot("03_enemy_close")
	r.player.teleport_local(en.position + Vector3(0.3, 0, 0))
	for i in 3:
		await get_tree().physics_frame
	await _shot("04_encounter_card")
	main.close_all_modals()
	r.encounter = null
	r.set_input_enabled(true)
	r.rig.zoom_by(6.0)
	# 큰 흐림이·울타리
	r.player.teleport_local(Vector3(16.5, 2, 15.5))
	await _shot("05_gate_hedge")
	# 등불 켜기(큰 흐림이를 친구로)
	var run := Adventure.run
	run.enemies["i1z1_g"] = {"role": EncounterRules.GATE, "status": EncounterRules.FRIEND, "wrong": 0}
	r._on_encounter_resolved("i1z1_g", EncounterRules.FRIEND)
	r.player.teleport_local(r._c(r.zones()[0]["lantern"]) + Vector3(-0.6, 0, 0))
	for i in 3:
		await get_tree().physics_frame
	await _shot("06_lantern_result")
	main.close_all_modals()
	r.result_panel = null
	r.set_input_enabled(true)
	r.player.teleport_local(Vector3(26.5, 2, 15.5))
	await _shot("07_bridge")
	# 구역 2 언덕 위
	r.player.teleport_local(Vector3(55.5, 5, 15.5))
	await _shot("08_zone2_hill")
	# 구역 3 연못
	Game.state.adventure.record_clear("w1_s2", {"goal": true})
	r.land.set_block(Vector3i(60, 1, 28), Content.block_types().num_of("plank"))
	r.player.teleport_local(Vector3(68.5, 2, 15.5))
	await _shot("09_zone3_pond")
	# 넓게 보기(확대 최대)
	r.rig.zoom_by(40.0)
	r.player.teleport_local(Vector3(46.5, 2, 15.5))
	await _shot("10_wide")
	r.rig.zoom_by(-40.0)
	# 뒤에서 보기
	Settings.camera_mode = "third"
	r.rig.set_mode("third")
	r.player.teleport_local(Vector3(66.5, 2, 15.5))
	r.rig.rotate_by(-90.0)
	await _shot("11_third_person")
	Settings.camera_mode = "iso"
	r.rig.set_mode("iso")
	var f := FileAccess.open(out_dir + "/w4_stats.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(stats, "  ", true))
	f.close()
	Game.unload()
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)
	get_tree().quit()
