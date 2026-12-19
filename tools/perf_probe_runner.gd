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
		# 잰 순간 화면에 떠 있던 알림 수와 겹친 창 수(알림·창이 드로우콜에 더해진 것인지 가려 보려고)
		"toasts": _visible_toasts(),
		"modals": main.modal_holder.get_child_count() if main else 0,
		"modal_controls": _modal_controls(),
	}
	if OS.get_environment("MQ_PERF_SHOTS") != "":
		var img := get_viewport().get_texture().get_image()
		img.save_png("/tmp/perf_%s.png" % label.replace("+", "_"))
	print("PERF ", JSON.stringify(d))
	return d


func _modal_controls() -> int:
	if main == null:
		return 0
	var n := 0
	for ch in main.modal_holder.find_children("*", "CanvasItem", true, false):
		if ch.is_visible_in_tree():
			n += 1
	return n


func _visible_toasts() -> int:
	if main == null or main.toasts == null:
		return 0
	var n := 0
	for ch in main.toasts.find_children("*", "PanelContainer", true, false):
		if ch.is_visible_in_tree():
			n += 1
	return n


var _zoom := -1.0


func run() -> void:
	Game.repository = JsonFileRepository.new("user://perf")
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)
	Settings.config_path = "user://perf_settings.cfg"
	Settings.master_volume = 0.0
	get_tree().root.size = Vector2i(1280, 720)
	main = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	await _sample("title")
	# V5: 그래픽 품질 단계를 바꿔 잴 수 있다(-- --quality=0|1|2, 기본은 보통 1). 아바타·시설을 짓기 전에 정한다.
	for a in OS.get_cmdline_user_args():
		if String(a).begins_with("--quality="):
			Settings.graphics_quality = int(String(a).substr(10))
			Settings.apply_quality()
	print("QUALITY ", Settings.graphics_quality, " msaa ", get_tree().root.msaa_3d)
	Game.new_profile(1, "측정", 2, {})
	main.enter_town()
	# V1: 카메라 확대를 바꿔 잴 수 있다(-- --zoom=30 은 가장 넓게 본 최악의 경우). 기본은 게임 기본값.
	for a in OS.get_cmdline_user_args():
		if String(a).begins_with("--zoom="):
			_zoom = float(String(a).substr(7))
	if _zoom > 0.0:
		main.world.rig.zoom = _zoom
		main.world.rig.zoom_by(0.0)
	await _sample("town_start")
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
	main.world.refresh_all()
	await _wait(5)
	main.close_all_modals()   # E3: 2장 시작 대사 창이 뜨면 닫는다(퀘스트 추적 칸이 보이는 마을을 잰다)
	await _wait(5)
	print("QUEST tracked=", Quests.tracked_id(), " active=", Quests.active_ids().size())
	await _sample("town_full")
	# E2: 마을 발전도 10단계 + 시설 발전 전부(소품 35개·건물 12채·새 주민)
	TownLife.add_td_points(TownDevRules.LEVEL_POINTS[9] - TownLife.td_points())
	TownLife.check_upgrades()
	main.world.refresh_all()
	print("TD ", TownLife.td_level(), " upgrades ", TownLife.upgrade_steps())
	await _sample("town_td10")
	Quests.accept("q_math_1")
	main.close_all_modals()
	await _wait(5)
	main.close_all_modals()
	await _wait(5)
	print("QUEST tracked=", Quests.tracked_id(), " hud=", main.hud.quest_text())
	await _sample("town_td10+quest_tracker")
	main.open_menu("shop")
	await _sample("town_td10+shop")
	main.close_all_modals()
	await _wait(5)
	main.open_menu("quests")
	await _sample("town_td10+quests_panel")
	main.close_all_modals()
	await _wait(5)
	# E4: 프로젝트 결과물 셋(텃밭·마을 신문·별빛 축제 등불)이 모두 보이는 최대 마을 + 프로젝트 게시판 창
	for b in ["b_garden", "b_newspaper", "b_festival"]:
		Quests.apply_action({"type": "unlock_building", "id": b})
	main.world.refresh_all()
	await _wait(5)
	main.close_all_modals()
	await _wait(5)
	await _sample("town_td10+projects")
	main.open_menu("projects")
	await _sample("town_td10+projects_panel")
	main.close_all_modals()
	await _wait(5)
	# E5: 작품 3개가 걸린 마을 게시판 + 가구 최대(물건 40 + 바닥 144)인 내 집
	var strokes: Array = []
	for k in 40:
		strokes.append({"c": ["#e53935", "#1e88e5", "#43a047"][k % 3], "w": 8, "p": [k * 20, 100, 500, 400 + k * 5, 900, 200]})
	var pdoc := {"v": 1, "kind": "paint", "strokes": strokes}
	for k in 3:
		Studio.save_creation("paint", pdoc, "")
	Studio.save_creation("flipbook", {"v": 1, "kind": "flipbook", "fps": 4.0, "frames": [strokes, strokes.slice(0, 20), strokes.slice(20)]}, "")
	Studio.save_creation("music", {"v": 1, "kind": "music", "rows": ["도", "레", "미"], "steps": 8, "notes": [[0, 0], [1, 2], [2, 4]]}, "")
	Studio.toggle_gallery("paint_001")
	Studio.toggle_gallery("paint_002")
	Studio.toggle_gallery("flipbook_001")
	await _wait(5)
	await _sample("town_td10+gallery3")
	main.world.player.global_position = TownWorld.GALLERY_POS + Vector3(0.5, 0, 3.5)
	await _sample("town_td10+gallery3_view")
	# E6: 모자·액세서리·신발을 모두 입고 어른 펫(가장 큰 모습)을 데리고 다니는 마을 + 가방(미리보기)·지도·상점 새 칸
	for iid in ["hat_wizard", "acc_backpack", "shoes_star", "pet_robot", "tool_map", "tool_jar"]:
		Game.add_item(iid)
	Game.set_avatar_value("hat", "hat_wizard" if not Content.item("hat_wizard").is_empty() else "hat_cap")
	Game.set_avatar_value("accessory", "acc_backpack")
	Game.set_avatar_value("shoes", "shoes_star")
	Game.set_avatar_value("pet", "pet_robot")
	Game.state.pets.set_growth("pet_robot", {"pts": 90, "stage": 2, "affinity": 0, "places": {}})
	EventBus.pet_grew.emit("pet_robot", 2)
	await _wait(5)
	main.world.player.global_position = Vector3(0, 0, 4)
	await _sample("town_td10+e6_outfit_pet2")
	main.open_menu("bag")
	await _sample("town_td10+e6_bag_colors_preview")
	main.top_modal()._set_tab("wear")
	await _sample("town_td10+e6_bag_wear_preview")
	main.top_modal()._set_tab("pet")
	await _sample("town_td10+e6_bag_pet_preview")
	main.top_modal()._set_tab("tools")
	main.top_modal()._open_map()
	await _sample("town_td10+e6_map")
	main.close_all_modals()
	await _wait(5)
	main.open_menu("shop")
	main.top_modal()._set_kind("gear")
	await _sample("town_td10+e6_shop_gear")
	main.close_all_modals()
	await _wait(5)
	main.world.home_gate.interact()
	for k in 200:
		await _wait(1)
		if not main.regions.busy and main.regions.current_id() == "home":
			break
	var ids: Array = []
	for it in Content.items():
		var kd := String(it.get("kind", ""))
		if kd in ["furniture", "decor"] and Studio.placeable_ids().size() >= 0:
			Game.add_item(String(it["id"]), 10)
			if kd == "furniture":
				ids.append(String(it["id"]))
	Game.add_item("floor_wood", 150)
	for z in 12:
		for x in 12:
			Studio.place("floor_wood", x, z, 0)
	var placed := 0
	var idx := 0
	for z in range(0, 12):
		for x in range(0, 12):
			if placed >= HomeRules.MAX_OBJECTS:
				break
			for tries in ids.size():
				var iid: String = ids[(idx + tries) % ids.size()]
				if Studio.place(iid, x, z, 0) == "":
					placed += 1
					idx += tries + 1
					break
	for k in Studio.home_cells().keys():
		var e: Dictionary = Studio.home_cells()[k]
		var sp := HomeRules.spec(Content.item(String(e.get("item", ""))))
		match String(sp.get("display", "")):
			"paint": Studio.set_display(String(k), "paint_003")
			"flipbook": Studio.set_display(String(k), "flipbook_001")
			"music": Studio.set_display(String(k), "music_001")
	await _wait(5)
	print("HOME objects=", placed, " cells=", Studio.home_cells().size())
	await _sample("home_full")
	main.regions.current.enter_build()
	main.regions.current.choose_item(ids[0])
	await _sample("home_full+build")
	main.regions.current.exit_build()
	main._on_request_screen("creations")
	await _sample("home_full+creations_panel")
	main.close_all_modals()
	await _wait(5)
	await _adventure()
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://perf_settings.cfg"))
	Audio.shutdown()
	await get_tree().create_timer(0.3).timeout
	get_tree().quit()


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
	await _wait(6)


## A6(2.1.0): 모험 모드. 모험 문이 있는 마을, 지도, 스테이지 12개(시작 자리), 보스 방 셋(안개 공이 날아다니는 피하기 구간).
## 진행은 저장 칸에 바로 만든다(세 세계 열림, 도구 셋). 스테이지·보스 사이를 오가고 마지막에 마을 메모리를 다시 본다.
func _adventure() -> void:
	if not main.regions.has_region(AdventureMapRegion.ID):
		print("PERF_SKIP adventure (모험 지도가 등록되지 않음)")
		return
	await _go("town")
	for w in ["w1", "w2", "w3"]:
		Game.state.adventure.open_world(w)
	for t in [Adventure.BOOTS, Adventure.LANTERN, Adventure.GLOVES]:
		Game.add_item(t)
	main.world.refresh_all()
	main.world.player.global_position = TownWorld.ADV_GATE_POS + Vector3(-1.5, 0, 4.0)
	await _sample("adv_town_gate")
	var mem0 := Performance.get_monitor(Performance.MEMORY_STATIC)
	await _go(AdventureMapRegion.ID)
	for w in ["w1", "w2", "w3"]:
		(main.regions.current as AdventureMapRegion).show_world(w)
		await _wait(5)
		await _sample("adv_map_%s" % w)
	for st in Content.adv_stages():
		var sid := String(st["id"])
		await _go(sid, "from_map")
		var reg = main.regions.current
		print("ADV build_ms ", sid, " ", snappedf(main.regions.last_build_ms, 0.1))
		if reg is BossRegion:
			# 피하기 구간을 4초 진행해 안개 공이 떠 있는 화면을 잰다(입력 없음, 맞아도 상관없음)
			reg.player.set_input_enabled(false)
			for k in 240:
				reg.player.step_once(0)
			await _sample("adv_%s_dodge" % sid)
		else:
			await _sample("adv_%s" % sid)
	await _go("town")
	main.world.player.global_position = TownWorld.ADV_GATE_POS + Vector3(-1.5, 0, 4.0)
	await _sample("adv_town_after")
	print("ADV mem_town_before_mb=%.1f after_mb=%.1f" % [mem0 / 1048576.0, Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0])
