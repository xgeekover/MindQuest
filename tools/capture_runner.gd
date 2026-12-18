extends Node
## 화면 캡처(겉모습 확인용). Xvfb 같은 가상 화면에서 실행:
## xvfb-run -s "-screen 0 1280x720x24" godot --rendering-driver opengl3 --path . -s res://tools/capture.gd -- <출력폴더>
## 임시 저장소(user://capture)에 프로필을 만들고 끝나면 지운다.

var out_dir := "user://screens"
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


func run() -> void:
	DirAccess.make_dir_recursive_absolute(out_dir)
	Game.repository = JsonFileRepository.new("user://capture")
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)
	Settings.config_path = "user://capture_settings.cfg"
	Settings.reduce_motion = true
	Settings.master_volume = 0.0
	get_tree().root.size = Vector2i(1280, 720)
	main = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	await _wait(20)
	await _shot("title")
	main.show_slots()
	await _shot("slots")
	main._on_slot_chosen(1, false)
	await _wait(3)
	var cs = main.current_screen
	cs._name_edit.text = "하늘"
	cs._name_edit.text_changed.emit("하늘")
	cs._next_from_name()
	await _wait(3)
	await _shot("create_band")
	cs._to_look()
	await _shot("create_look")
	cs._finish()
	await _wait(10)
	await _shot("town_start")
	# 진행된 마을 모습: 별·장식을 채워 복구 단계를 보여 준다.
	Progression.grant_coins(3000)
	Game.data["profile"]["level"] = 12
	for f in Content.town_facilities():
		var fid := String(f["id"])
		var k := 0
		for t in Content.topics_for(fid, 1) + Content.topics_for(fid, 2):
			var p := Game.topic_progress(String(t["id"]))
			p["stars"] = 3 if fid in ["math", "science", "digital"] else (2 if k < 3 else 0)
			p["attempts"] = 20
			p["correct"] = 16
			k += 1
		Progression.refresh_facility(fid)
	var decos := ["decor_fountain", "decor_bench", "decor_tree", "decor_lamp", "decor_flowerbed", "decor_balloon", "decor_snowman", "decor_telescope"]
	var i := 0
	for d in decos:
		if Content.item(d).is_empty():
			continue
		Game.add_item(d)
		Game.place_decor(i, d)
		i += 1
	Game.add_item("hat_wizard")
	Game.add_item("pet_puppy")
	Game.set_avatar_value("hat", "hat_wizard")
	Game.set_avatar_value("pet", "pet_puppy")
	Game.complete_tutorial()
	main.world.refresh_all()
	await _wait(10)
	# E3: 모든 시설 2단계가 되면 2장 이야기 퀘스트가 시작되고 시작 대사가 뜬다.
	if main.top_modal() is QuestStoryPanel:
		await _shot("quest_story")
	main.close_all_modals()
	await _wait(6)
	while Quests.has_story():
		Quests.take_story()
	await _shot("town_restored")
	main.world.rig.zoom = 13.0
	main.world.player.global_position = Vector3(0, 0, -14)
	await _wait(10)
	await _shot("town_closeup")
	main.world.rig.zoom = 20.0
	main.world.player.global_position = TownWorld.SPAWN
	EventBus.talk_to_npc.emit("npc_mimi")
	await _shot("dialogue")
	main.close_all_modals()
	await _wait(3)
	# E2 살아있는 마을: 10단계 + 시설 발전 전부, 게시판·마을 정보 창·주민 대화
	TownLife.add_td_points(TownDevRules.LEVEL_POINTS[9] - TownLife.td_points())
	TownLife.check_upgrades()
	main.world.refresh_all()
	await _wait(10)
	await _shot("town_td10")
	main.world.rig.zoom = 13.0
	main.world.player.global_position = TownWorld.BOARD_POS + Vector3(0, 0, 3)
	await _wait(10)
	await _shot("town_board")
	main.world.rig.zoom = 20.0
	main.world.player.global_position = TownWorld.SPAWN
	main.open_menu("town")
	await _wait(6)
	await _shot("menu_town")
	main.close_all_modals()
	await _wait(3)
	EventBus.talk_to_npc.emit(String(TownLife.request_list()[0]["npc"]))
	await _wait(6)
	await _shot("dialogue_bond")
	main.close_all_modals()
	await _wait(3)
	for m2 in ["missions", "town"]:
		main.open_menu(m2)
		await _wait(6)
		for sc in main.top_modal().find_children("*", "ScrollContainer", true, false):
			(sc as ScrollContainer).scroll_vertical = 100000
		await _wait(6)
		await _shot("menu_%s_bottom" % m2)
		main.close_all_modals()
		await _wait(3)
	# E3: 선생님 대화창의 퀘스트 받기, 화면 위 추적 칸
	EventBus.talk_to_npc.emit("npc_math")
	await _wait(6)
	await _shot("dialogue_quest")
	main.close_all_modals()
	await _wait(3)
	Quests.accept("q_math_1")
	Quests.accept("q_science_1")
	while Quests.has_story():
		Quests.take_story()
	main.close_all_modals()
	await _wait(6)
	await _shot("town_quest_tracker")
	EventBus.open_facility.emit("math")
	await _shot("facility_math")
	main.close_all_modals()
	await _wait(3)
	var shapes := {"clock": "m1_clock", "area": "m3_area"}
	for key in shapes.keys():
		var tid: String = shapes[key]
		var t := Content.topic(tid)
		if t.is_empty():
			continue
		var qp := QuizPanel.new()
		qp.facility_id = String(t["facility"])
		qp.topic_id = tid
		main.open_modal(qp)
		await _wait(3)
		var rng := RandomNumberGenerator.new()
		rng.seed = 5
		Learning.session["questions"] = [Learning.prepare_question(MathGenerator.generate(tid, 3 if key == "area" else 1, rng))]
		Learning.session["index"] = 0
		qp.rebuild()
		await _shot("quiz_" + key)
		main.close_all_modals()
		await _wait(3)
	for tid in ["h3_ancient", "d2_password", "l2_spelling", "s2_states", "w2_rhythm"]:
		var t2 := Content.topic(tid)
		if t2.is_empty():
			continue
		var qp2 := QuizPanel.new()
		qp2.facility_id = String(t2["facility"])
		qp2.topic_id = tid
		main.open_modal(qp2)
		await _shot("quiz_" + tid)
		if tid == "d2_password":
			qp2._choice_buttons[0].pressed.emit()
			qp2._submit_btn.pressed.emit()
			await _shot("quiz_feedback")
		main.close_all_modals()
		await _wait(3)
	for mg in ["mg_calc_rush", "mg_phishing", "act_paint", "act_lab"]:
		var h := MinigameHost.new()
		h.minigame_id = mg
		main.open_modal(h)
		await _shot("minigame_" + mg)
		main.close_all_modals()
		await _wait(3)
	for m in ["bag", "shop", "missions", "quests", "codex", "achievements", "progress", "settings"]:
		main.open_menu(m)
		if m == "codex":
			var cp = main.top_modal()
			for e in Content.codex_entries():
				if Game.has_codex(String(e["id"])):
					cp.facility_id = String(e["facility"])
					cp._select(String(e["id"]))
					break
		if m == "shop":
			await _wait(40)   # 아이템 미리보기 그림이 다 그려질 때까지
		await _shot("menu_" + m)
		main.close_all_modals()
		await _wait(3)
	Settings.high_contrast = true
	Settings.font_scale_index = 2
	Settings.save_settings()
	EventBus.open_facility.emit("science")
	await _shot("a11y_contrast_large_facility")
	main.close_all_modals()
	await _wait(3)
	await _shot("a11y_contrast_large_town")
	main.open_menu("quests")
	await _shot("a11y_contrast_large_quests")
	main.close_all_modals()
	await _wait(3)
	Settings.high_contrast = false
	Settings.font_scale_index = 1
	Settings.save_settings()
	Game.unload()
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)
	get_tree().quit(0)
