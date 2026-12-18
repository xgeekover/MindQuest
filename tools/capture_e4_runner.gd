extends Node
## E4 화면 캡처: 게시판·프로젝트 창·준비 대화·만들기·발표·자기 평가·마을 결과물·도감·보호자 기록.
## 임시 저장소(user://capture_e4)에 1~2학년 프로필을 만들고 끝나면 지운다.
## 진행은 공개 함수(실제 공부 세션, Projects.accept/present/record_make)로 한다.

var out_dir := "user://screens_e4"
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


func _answer_for(q: Dictionary):
	match String(q["type"]):
		"choice": return int(q["answer"])
		"number": return AnswerChecker.answer_text(q).trim_suffix(String(q.get("unit", "")))
		"match":
			var d := {}
			for p in q["answer"]:
				d[p[0]] = p[1]
			return d
		"text": return q["answer"][0]
		_: return q["answer"]


func _study(fid: String, topic: String) -> void:
	Learning.start_session(fid, topic)
	while not Learning.is_finished():
		Learning.submit(_answer_for(Learning.current_question()), 0, 1000)
	Learning.finish_session()


func _band_topic(fid: String) -> String:
	for t in Content.topics_for(fid, Game.band()):
		return String(t["id"])
	return ""


func _clear() -> void:
	main.close_all_modals()
	await _wait(4)
	while Quests.has_story():
		Quests.take_story()
	main.close_all_modals()
	await _wait(4)


func _look_at(pos: Vector3, zoom := 13.0) -> void:
	main.world.rig.zoom = zoom
	main.world.player.global_position = pos
	await _wait(10)


func run() -> void:
	DirAccess.make_dir_recursive_absolute(out_dir)
	Game.repository = JsonFileRepository.new("user://capture_e4")
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)
	Settings.config_path = "user://capture_e4_settings.cfg"
	Settings.reduce_motion = true
	Settings.master_volume = 0.0
	get_tree().root.size = Vector2i(1280, 720)
	main = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	await _wait(20)
	Game.new_profile(1, "하늘", 1, {})
	Game.complete_tutorial()
	main.enter_town()
	await _wait(10)
	for fid in ["science", "math", "workshop"]:
		var g := 0
		while Progression.facility_stage(fid) < 1 and g < 12:
			_study(fid, _band_topic(fid))
			g += 1
	main.world.refresh_all()
	await _clear()
	await _look_at(TownWorld.PROJECT_BOARD_POS + Vector3(1.5, 0, 3))
	await _shot("town_project_board")
	main.world.project_board.interact()
	await _wait(4)
	await _shot("project_board_startable")
	Projects.accept("p_garden")
	await _wait(6)
	if main.top_modal() is QuestStoryPanel:
		await _shot("project_intro")
	await _clear()
	EventBus.talk_to_npc.emit("npc_science")
	await _wait(6)
	await _shot("dialogue_project_plan")
	await _clear()
	var research: Array = Projects.summary("p_garden")["research"]
	_study(String(research[0]["facility"]), String(research[0]["topic"]))
	main.open_menu("projects")
	await _shot("project_board_research")
	await _clear()
	for i in range(1, research.size()):
		_study(String(research[i]["facility"]), String(research[i]["topic"]))
	main.open_menu("projects")
	await _wait(4)
	await _shot("project_board_make")
	await _clear()
	var h := MinigameHost.new()
	h.project_id = "p_garden"
	main.open_modal(h)
	await _wait(6)
	await _shot("project_make_order")
	if h._game:
		h._game.tap_card_text(String(h._game.current_round()["cards"][0]))
		await _shot("project_make_placed")
		h._game.auto_play_for_test()
	await _wait(20)
	await _shot("project_make_result")
	await _clear()
	var who := Projects.present_target("p_garden")
	EventBus.talk_to_npc.emit(who)
	await _wait(6)
	await _shot("dialogue_project_present")
	var d = main.top_modal()
	if d is DialoguePanel:
		d.present_project("p_garden")
	await _wait(12)
	var pp = main.top_modal()
	if pp is ProjectPresentPanel:
		await _shot("project_present_lines")
		var guard := 0
		while pp.has_method("_next") and guard < 12 and not _has_text(pp, "별 1개"):
			pp._next()
			guard += 1
			await _wait(2)
		await _shot("project_self_rating")
		pp.rate(2)
	await _clear()
	await _look_at(TownWorld.GARDEN_POS + Vector3(-2, 0, -3))
	await _shot("town_garden")
	await _look_at(TownWorld.SPAWN, 20.0)
	await _shot("town_garden_wide")
	# 학년군 2·3 결과물(마을 신문·별빛 축제 등불)은 보상 행동으로 켜서 모습만 본다.
	Quests.apply_action({"type": "unlock_building", "id": "b_newspaper"})
	Quests.apply_action({"type": "unlock_building", "id": "b_festival"})
	main.world.refresh_all()
	await _clear()
	await _look_at(TownWorld.PROJECT_BOARD_POS + Vector3(1.5, 0, 3))
	await _shot("town_newspaper")
	await _look_at(TownWorld.SPAWN, 20.0)
	await _shot("town_festival_lanterns")
	main.open_menu("codex")
	await _wait(4)
	var cx = main.top_modal()
	if cx:
		cx._set_facility(CodexPanel.PROJECT_TAB)
		cx._select("cx_p_garden")
	await _shot("codex_project_records")
	await _clear()
	main.open_menu("progress")
	await _wait(4)
	var prog = main.top_modal()
	if prog:
		for sc in prog.find_children("*", "ScrollContainer", true, false):
			(sc as ScrollContainer).scroll_vertical = 100000
	await _shot("guardian_project_records")
	await _clear()
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://capture_e4_settings.cfg"))
	Audio.shutdown()
	await get_tree().create_timer(0.3).timeout
	get_tree().quit()


func _has_text(root: Node, text: String) -> bool:
	for b in root.find_children("*", "Button", true, false):
		if (b as Button).text.begins_with(text):
			return true
	return false
