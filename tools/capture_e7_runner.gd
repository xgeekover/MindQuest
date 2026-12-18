extends Node
## E7 지식 세계: 닫힌/열린 마을 입구, 초록 숲(돋보기 없음/있음), 탐험 카드 창, 학습소 창,
## 바닷가, 도감 지역 칸, 가방 돋보기 카드를 찍고, 같은 장면에서 드로우콜·노드·메모리·지역 짓는 시간을 잰다.
## 임시 저장소(user://capture_e7)에 프로필을 만들고 끝나면 지운다.

var out_dir := ""
var main
var n := 0


func _wait(f: int = 6) -> void:
	for i in f:
		await get_tree().process_frame


func _shot(name: String) -> void:
	await _wait(8)
	if out_dir == "":
		return
	await RenderingServer.frame_post_draw
	var img := get_tree().root.get_texture().get_image()
	n += 1
	var path := "%s/%02d_%s.png" % [out_dir, n, name]
	img.save_png(path)
	print("saved ", path)


func _sample(label: String) -> void:
	await _wait(30)
	var d := {
		"label": label,
		"draw_calls": Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
		"draw_calls_3d_visible": get_viewport().get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME),
		"draw_calls_canvas": get_viewport().get_render_info(Viewport.RENDER_INFO_TYPE_CANVAS, Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME),
		"primitives": Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME),
		"nodes": Performance.get_monitor(Performance.OBJECT_NODE_COUNT),
		"objects_total": Performance.get_monitor(Performance.OBJECT_COUNT),
		"static_mem_mb": snappedf(Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0, 0.1),
		"video_mem_mb": snappedf(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0, 0.1),
		"region": main.regions.current_id(),
		"last_build_ms": snappedf(main.regions.last_build_ms, 0.1),
	}
	print("PERF ", JSON.stringify(d))


func _clear() -> void:
	main.close_all_modals()
	await _wait(4)
	while Quests.has_story():
		Quests.take_story()
	main.close_all_modals()
	await _wait(4)


func _go_region(rid: String, gate: String) -> KnowledgeRegion:
	main.regions.switch_to(rid, gate, true)
	await _wait(10)
	await _clear()
	return main.regions.current as KnowledgeRegion


func run() -> void:
	if out_dir != "":
		DirAccess.make_dir_recursive_absolute(out_dir)
	Game.repository = JsonFileRepository.new("user://capture_e7")
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)
	Settings.config_path = "user://capture_e7_settings.cfg"
	Settings.reduce_motion = true
	Settings.master_volume = 0.0
	get_tree().root.size = Vector2i(1280, 720)
	main = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	await _wait(20)
	Game.new_profile(1, "하늘", 3, {})
	Game.complete_tutorial()
	main.enter_town()
	await _wait(10)
	await _clear()
	# 1) 닫힌 숲 입구
	var g := TownWorld.region_gate_pos("forest")
	main.world.player.global_position = g - g.normalized() * 3.0
	main.world.rig.zoom = 11.0
	await _wait(30)
	await _shot("town_forest_gate_locked")
	main.world.rig.zoom = 15.0
	main.world.player.global_position = Vector3(0, 0, 4)
	await _sample("A_town_start_gates_locked")
	# 2) 발전 5단계: 두 길 모두 열림
	TownLife.add_td_points(TownDevRules.LEVEL_POINTS[4] - TownLife.td_points())
	await _wait(10)
	await _clear()
	var gs := TownWorld.region_gate_pos("seashore")
	main.world.player.global_position = gs - gs.normalized() * 3.0
	main.world.rig.zoom = 11.0
	await _wait(30)
	await _shot("town_seashore_gate_open")
	main.world.rig.zoom = 15.0
	await _sample("B_town_gates_open_near_seashore")
	main.world.player.global_position = Vector3(0, 0, 4)
	await _sample("B2_town_gates_open_center")
	var mem_town := Performance.get_monitor(Performance.MEMORY_STATIC)
	var nodes_town := Performance.get_monitor(Performance.OBJECT_NODE_COUNT)
	# 3) 초록 숲(돋보기 없음)
	var reg := await _go_region("forest", "from_town")
	print("MEM ", JSON.stringify({"step": "forest_first_build_ms", "ms": snappedf(main.regions.last_build_ms, 0.1)}))
	await _wait(20)
	await _shot("forest_no_magnifier")
	await _sample("C_forest_no_magnifier")
	# 4) 돋보기를 얻으면 반짝이 표식
	Game.add_item("tool_magnifier")
	await _wait(10)
	await _clear()
	await _shot("forest_magnifier_sparkles")
	await _sample("D_forest_magnifier")
	# 5) 표식 하나 찾기 → 탐험 카드 창
	var mk: Node3D = reg.markers["fm_acorn"] if reg.markers.has("fm_acorn") else reg.markers.values()[0]
	reg.get_player().global_position = mk.global_position + Vector3(0, 0, 1.4)
	await _wait(20)
	mk.interact()
	await _wait(10)
	await _shot("marker_card")
	await _sample("E_marker_card_open")
	await _clear()
	# 6) 오두막 학습소 창
	reg.hut.interact()
	await _wait(10)
	await _shot("forest_lab_panel")
	await _clear()
	# 7) 바닷가(돋보기 있음)
	main.regions.switch_to("town", "forest", true)
	await _wait(10)
	await _clear()
	reg = await _go_region("seashore", "from_town")
	print("MEM ", JSON.stringify({"step": "seashore_build_ms", "ms": snappedf(main.regions.last_build_ms, 0.1)}))
	await _wait(20)
	await _shot("seashore_magnifier")
	await _sample("F_seashore_magnifier")
	for mid in reg.markers.keys():
		Explore.find("seashore", String(mid))
	await _wait(5)
	await _clear()
	reg.refresh_markers()
	await _sample("G_seashore_all_found")
	reg.get_player().global_position = Vector3(-12.5, 0, -9.0) + reg.origin
	await _wait(20)
	await _shot("seashore_lighthouse_cliff")
	# 8) 도감 지역 칸, 가방 돋보기
	main.regions.switch_to("town", "seashore", true)
	await _wait(10)
	await _clear()
	var cp := CodexPanel.new()
	cp.facility_id = "forest_lab"
	cp.selected = "marker:fm_acorn" if Explore.is_found("forest", "fm_acorn") else ""
	main.open_modal(cp)
	await _shot("codex_forest_tab")
	await _clear()
	var bp := BagPanel.new()
	bp.host = main
	bp.tab = "tools"
	main.open_modal(bp)
	await _shot("bag_tools_magnifier")
	await _clear()
	# 9) 메모리: 지역을 다섯 번 드나든 뒤 마을로 돌아와 비교(지역은 나올 때 없앤다)
	for i in 5:
		main.regions.switch_to("forest", "from_town", true)
		await _wait(6)
		await _clear()
		main.regions.switch_to("town", "forest", true)
		await _wait(6)
		main.regions.switch_to("seashore", "from_town", true)
		await _wait(6)
		await _clear()
		main.regions.switch_to("town", "seashore", true)
		await _wait(6)
	await _wait(30)
	main.world.player.global_position = Vector3(0, 0, 4)
	await _sample("H_town_after_5_round_trips")
	print("MEM ", JSON.stringify({
		"step": "round_trips",
		"town_before_mb": snappedf(mem_town / 1048576.0, 0.1),
		"town_after_mb": snappedf(Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0, 0.1),
		"nodes_before": nodes_town,
		"nodes_after": Performance.get_monitor(Performance.OBJECT_NODE_COUNT),
		"orphans": Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT),
	}))
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)
	Audio.shutdown()
	await get_tree().create_timer(0.3).timeout
	get_tree().quit()
