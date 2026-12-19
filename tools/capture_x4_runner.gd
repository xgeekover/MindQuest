extends Node
## tools/capture_x4.gd가 부른다(X4). 임시 저장소(user://capture_x4)를 쓰고 끝나면 지운다.

var main
var out_dir := "/tmp/x4shots"
var stats := {}


func _wait(f: int = 6) -> void:
	for i in f:
		await get_tree().process_frame


func _idle() -> void:
	for i in 300:
		if not main.regions.busy:
			return
		await get_tree().process_frame


func _shot(name: String, settle: int = 50) -> void:
	await _wait(settle)
	var dc := 0
	for i in 6:
		await RenderingServer.frame_post_draw
		dc = maxi(dc, int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))
	stats[name] = {"draw": dc}
	get_tree().root.get_texture().get_image().save_png("%s/%s.png" % [out_dir, name])
	print("saved ", name, " draw ", dc)


func _menu(id: String, name: String) -> void:
	for i in 6:
		main.close_all_modals()
		await _wait(4)
		if main.top_modal() == null:
			break
	main.open_menu(id)
	await _shot(name)


func _all(hc: bool) -> void:
	var sfx := "_hc" if hc else ""
	await _menu("missions", "x4_01_missions" + sfx)
	await _menu("quests", "x4_02_quests" + sfx)
	if not hc and Quests.active_ids().is_empty():
		_unlock_math_quest()
		await _menu("quests", "x4_02a_quests_offer")
		var av: Array = Quests.available_ids()
		if not av.is_empty():
			Quests.accept(String(av[0]))
			main.close_all_modals()
			await _wait(4)
		await _menu("quests", "x4_02b_quests_active")
	await _menu("achievements", "x4_03_achievements" + sfx)
	main.close_all_modals()
	await _wait(4)
	var d := DialoguePanel.new()
	d.npc_id = "npc_math"
	main.open_modal(d)
	await _shot("x4_04_dialogue_teacher" + sfx)
	main.close_all_modals()
	await _wait(4)
	var d2 := DialoguePanel.new()
	d2.npc_id = "npc_mimi"
	main.open_modal(d2)
	d2._tutorial = true
	d2._page = 2
	d2.rebuild()
	await _shot("x4_05_dialogue_mimi_tutorial" + sfx)
	main.close_all_modals()
	await _wait(4)
	var qs := QuestStoryPanel.new()
	qs.story = {"title": "연습 문제", "speaker": "npc_library", "lines": ["어서 와! 오늘은 책 속 낱말을 함께 찾아볼까?", "다 찾으면 도서관 불이 더 밝아질 거야."]}
	main.open_modal(qs)
	await _shot("x4_06_quest_story" + sfx)
	main.close_all_modals()
	await _wait(4)
	var qp := QuizPanel.new()
	qp.facility_id = "math"
	qp.topic_id = "m1_addsub"
	main.open_modal(qp)
	await _wait(6)
	qp._summary = {"total": 5, "correct": 5, "stars": 3, "bonus_exp": 40, "bonus_coins": 25, "perfect": true, "new_star": true, "new_codex": true, "level": 3}
	qp._phase = "result"
	qp.rebuild()
	await _shot("x4_07_quiz_result" + sfx)
	main.close_all_modals()
	await _wait(4)
	var sr := StageResultPanel.new({"stars": 2, "goal": true, "shards": true, "friends": false, "shards_got": 40, "shards_total": 44,
		"shards_need": 35, "friends_got": 3, "friends_total": 4, "reward": {"exp": 50, "coins": 10}, "first": true}, "셈셈 들판 1", "모험 지도로")
	main.open_modal(sr)
	await _shot("x4_08_stage_result" + sfx)
	main.close_all_modals()
	await _wait(4)


func run() -> void:
	for a in OS.get_cmdline_user_args():
		if not String(a).begins_with("--"):
			out_dir = String(a)
	DirAccess.make_dir_recursive_absolute(out_dir)
	Game.repository = JsonFileRepository.new("user://capture_x4")
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)
	Settings.config_path = "user://capture_x4_settings.cfg"
	Settings.reduce_motion = true
	Settings.master_volume = 0.0
	Settings.high_contrast = false
	main = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	await _wait(20)
	Game.new_profile(1, "하늘", 3, {"hair_style": "ponytail", "hair": "#6d4c41", "outfit": "#4caf50"})
	Game.complete_tutorial()
	main.enter_town()
	await _wait(20)
	main.close_all_modals()
	await _idle()
	await _all(false)
	Settings.high_contrast = true
	Settings.save_settings()
	await _wait(10)
	await _menu("missions", "x4_01_missions_hc")
	main.close_all_modals()
	await _wait(4)
	var d := DialoguePanel.new()
	d.npc_id = "npc_math"
	main.open_modal(d)
	await _shot("x4_04_dialogue_teacher_hc")
	main.close_all_modals()
	await _menu("quests", "x4_02_quests_hc")
	main.close_all_modals()
	Settings.high_contrast = false
	Settings.save_settings()
	var f := FileAccess.open(out_dir + "/x4_stats.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(stats, "  "))
	f.close()
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)
	get_tree().quit(0)


## 수학 아카데미를 1단계로 복구해 선생님 퀘스트가 생기게 한다(캡처용, test_ui_smoke와 같은 길).
func _unlock_math_quest() -> void:
	var guard := 0
	while Progression.facility_stage("math") < 1 and guard < 10:
		var topic := ""
		for t in Content.facility("math")["topics"]:
			if int(t["band"]) == Game.band():
				topic = String(t["id"])
				break
		Learning.start_session("math", topic)
		while not Learning.is_finished():
			Learning.submit(_answer_for(Learning.current_question()), 0, 1000)
		Learning.finish_session()
		guard += 1


func _answer_for(q: Dictionary):
	match String(q["type"]):
		"choice": return int(q["answer"])
		"number": return AnswerChecker.answer_text(q).trim_suffix(String(q.get("unit", "")))
		"match":
			var dd := {}
			for p in q["answer"]:
				dd[p[0]] = p[1]
			return dd
		"text": return q["answer"][0]
		_: return q["answer"]
