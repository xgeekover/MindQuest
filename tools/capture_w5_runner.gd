extends Node
## tools/capture_w5.gd가 부른다. 임시 저장소(user://capture_w5)를 쓰고 끝나면 지운다.

const DodgeBot := preload("res://tests/fixtures/dodge_bot_3d.gd")
const Oracle := preload("res://tests/fixtures/answer_oracle.gd")

var main
var out_dir := "/tmp/w5shots"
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


func _calm(r: IslandRegion) -> void:
	main.close_all_modals()
	r.encounter = null
	r.result_panel = null
	r.set_input_enabled(true)
	await _wait(2)


func _island(id: String) -> IslandRegion:
	await _go(id, "from_map")
	return main.regions.current as IslandRegion


func run() -> void:
	for a in OS.get_cmdline_user_args():
		if not String(a).begins_with("--"):
			out_dir = String(a)
	DirAccess.make_dir_recursive_absolute(out_dir)
	Game.repository = JsonFileRepository.new("user://capture_w5")
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)
	Settings.config_path = "user://capture_w5_settings.cfg"
	Settings.reduce_motion = true
	Settings.master_volume = 0.0
	Settings.camera_mode = "iso"
	main = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	await _wait(20)
	Game.new_profile(1, "하늘", 3, {"hair_style": "ponytail", "hair": "#6d4c41", "outfit": "#4caf50"})
	Game.complete_tutorial()
	for w in ["w1", "w2", "w3"]:
		Game.state.adventure.open_world(w)
	Adventure.set_assist(false)
	main.enter_town()
	await _wait(20)
	await _go(AdventureMapRegion.ID, "from_town")
	(main.regions.current as AdventureMapRegion).show_world("w2")
	await _shot("01_map_w2")
	# ---------------------------------------------------------------- 섬 2 반짝 회로 동굴
	var r := await _island("isl_w2")
	r.player.teleport_local(Vector3(6.5, 2, 15.5))
	await _shot("02_isl2_cloud_pit")
	Game.state.adventure.record_clear("w2_s1", {"goal": true})
	r.land.set_block(Vector3i(29, 1, 15), Content.block_types().num_of("plank"))
	r.player.teleport_local(Vector3(36.5, 2, 15.5))
	await _shot("03_isl2_belts")
	await _calm(r)
	r.player.teleport_local(Vector3(66.5, 2, 15.5))
	await _shot("04_isl2_circuit")
	await _calm(r)
	Game.add_item(Adventure.LANTERN)
	IslandMap.set_tool_cells(r.land, r.def, r.tools_owned())
	r.player.teleport_local(Vector3(7.5, 2, 3.5))
	r.rig.zoom_by(-6.0)
	await _shot("05_isl2_lantern_steps")
	await _calm(r)
	r.rig.zoom_by(46.0)
	r.player.teleport_local(Vector3(46.5, 2, 15.5))
	await _shot("06_isl2_wide")
	await _calm(r)
	r.rig.zoom_by(-40.0)
	# ---------------------------------------------------------------- 섬 3 새싹 탐구 숲
	r = await _island("isl_w3")
	r.player.teleport_local(Vector3(6.5, 2, 15.5))
	await _shot("07_isl3_forest")
	await _calm(r)
	Game.state.adventure.record_clear("w3_s1", {"goal": true})
	r.land.set_block(Vector3i(29, 1, 15), Content.block_types().num_of("log"))
	r.player.teleport_local(Vector3(36.5, 2, 15.5))
	await _shot("08_isl3_mushroom")
	await _calm(r)
	Game.add_item(Adventure.GLOVES)
	IslandMap.set_tool_cells(r.land, r.def, r.tools_owned())
	r.player.teleport_local(Vector3(71.5, 2, 3.5))
	await _shot("09_isl3_pond_vine_steps")
	await _calm(r)
	r.rig.zoom_by(40.0)
	r.player.teleport_local(Vector3(46.5, 2, 15.5))
	await _shot("10_isl3_wide")
	await _calm(r)
	r.rig.zoom_by(-40.0)
	# ---------------------------------------------------------------- 보스 마당
	for w in ["w1", "w2", "w3"]:
		await _go("isl_%s_boss" % w, "from_map")
		var y := main.regions.current as IslandBossRegion
		y.manual(true)
		y.start_fight()
		for i in 150:
			var inp := DodgeBot.input(y.arena, y.player.motor)
			y.step_once(inp["wish"], inp["jump"])
		await _shot("1%d_yard_%s_dodge" % [["w1", "w2", "w3"].find(w) + 1, w])
		if w == "w1":
			for i in 2000:
				if y.card != null:
					break
				var inp2 := DodgeBot.input(y.arena, y.player.motor)
				y.step_once(inp2["wish"], inp2["jump"])
			await _shot("14_yard_card")
			var guard := 0
			while guard < 20000 and y.win_panel == null:
				guard += 1
				if y.card != null:
					if y.card.phase == "question":
						y.card.answer_with(Oracle.right(y.card._p["q"]))
					elif y.card.phase == "result":
						y.card.confirm()
					continue
				if BossRules.is_won(Adventure.boss):
					await _wait(1)
					continue
				var inp3 := DodgeBot.input(y.arena, y.player.motor)
				y.step_once(inp3["wish"], inp3["jump"])
			await _wait(4)
			await _shot("15_yard_win")
		y.manual(false)
	# ---------------------------------------------------------------- 내 땅에 새 블록
	await _go("home", "from_town")
	var h := main.regions.current as HomeRegion
	if h and h.session:
		var land := h.session.land
		var t := Content.block_types()
		var p := h.player.position
		var base := Vector3i(floori(p.x) - 4, floori(p.y), floori(p.z) + 2)
		var row1 := ["lamp_warm", "lamp_pink", "lamp_mint", "lamp_sky", "lamp_violet", "star_lamp", "moon_lamp", "lamp_white"]
		var row2 := ["moss", "snow", "ice", "cobble", "clay", "flower_pink", "flower_yellow", "mushroom"]
		var row3 := ["pillar_white", "fence_wood", "window_wood", "pillar_stone", "fence_white", "lattice_white", "pillar_wood", "window_white", "lattice_wood"]
		for i in row1.size():
			land.set_block(base + Vector3i(i, 0, 0), t.num_of(row1[i]))
		for i in row2.size():
			if t.shape[t.num_of(row2[i])] == BlockTypes.SHAPE_CROSS:
				land.set_block(base + Vector3i(i, 0, 2), t.num_of("grass"))
				land.set_block(base + Vector3i(i, 1, 2), t.num_of(row2[i]))
			else:
				land.set_block(base + Vector3i(i, 0, 2), t.num_of(row2[i]))
		for i in row3.size():
			land.set_block(base + Vector3i(i, 0, 4), t.num_of(row3[i]))
			land.set_block(base + Vector3i(i, 1, 4), t.num_of(row3[i]))
		h.player.teleport_local(Vector3(base.x + 4.5, base.y, base.z - 3.5))
		await _shot("16_land_new_blocks")
	var f := FileAccess.open(out_dir + "/w5_stats.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(stats, "  ", true))
	f.close()
	Game.unload()
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)
	get_tree().quit()
