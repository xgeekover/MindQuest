extends Node
## tools/capture_review.gd가 부른다. 임시 저장소(user://capture_review)를 쓰고 끝나면 지운다.
## 소리는 0으로 찍는다(설정 화면의 전체 소리 0%는 이 때문). 드로우콜을 <출력폴더>/review_stats.json에 남긴다.

const Oracle := preload("res://tests/fixtures/answer_oracle.gd")

var main
var out_dir := "/tmp/reviewshots"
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


func _shot(name: String, settle: int = 24) -> void:
	await _wait(settle)
	var dc := 0
	var tris := 0
	for i in 4:
		await RenderingServer.frame_post_draw
		dc = maxi(dc, int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))
		tris = maxi(tris, int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)))
	stats[name] = {"draw": dc, "tris": tris}   # 3.12.3: 그리는 삼각형 수도 남긴다
	get_tree().root.get_texture().get_image().save_png("%s/%s.png" % [out_dir, name])
	print("saved ", name, " draw ", dc)


## 퀴즈 한 판: 첫 문제는 일부러 틀리고, 나머지는 맞힌다.
func _quiz(fac: String, topic: String, tag: String) -> void:
	main.close_all_modals()
	await _wait(4)
	var qp := QuizPanel.new()
	qp.facility_id = fac
	qp.topic_id = topic
	main.open_modal(qp)
	await _wait(8)
	await _shot("%s_q1_question" % tag)
	if qp._q.is_empty():
		return
	qp._on_card_submitted(Oracle.wrong(qp._q), 0, 4000)
	await _shot("%s_q2_wrong_feedback" % tag)
	var guard := 0
	while qp._phase != "result" and guard < 20:
		guard += 1
		qp._next()
		await _wait(3)
		if qp._phase == "question" and not qp._q.is_empty():
			if guard == 1:
				await _shot("%s_q3_second_question" % tag, 10)
			qp._on_card_submitted(Oracle.right(qp._q), 0, 4000)
			await _wait(3)
			if guard == 1:
				await _shot("%s_q4_right_feedback" % tag, 10)
	await _shot("%s_q5_result" % tag)
	main.close_all_modals()
	await _wait(4)


func _menu(id: String, name: String) -> void:
	main.close_all_modals()
	await _wait(4)
	main.open_menu(id)
	await _shot(name)


func _encounter(tag: String) -> void:
	var r := main.regions.current as IslandRegion
	if r == null or r.enemies.is_empty():
		return
	var id: String = r.enemies.keys()[0]
	var en: Node3D = r.enemies[id]
	r.player.teleport_local(r.to_local(en.global_position) + Vector3(0, 0, 3))
	await _shot("%s_e0_island_enemy" % tag)
	var c: EncounterCard = r.start_encounter(id)
	if c == null:
		return
	await _wait(8)
	await _shot("%s_e1_question" % tag)
	c.answer_with(Oracle.wrong(c._p["q"]))
	await _shot("%s_e2_wrong" % tag)
	# Q5: 다시 풀어 맞히면 카드 안 흐림이가 반짝이로
	c.choose_retry()
	await _wait(6)
	c.answer_with(Oracle.right(c._p["q"]))
	await _shot("%s_e3_right" % tag, 40)
	main.close_all_modals()
	r.encounter = null
	r.set_input_enabled(true)
	await _wait(4)


func run() -> void:
	for a in OS.get_cmdline_user_args():
		if not String(a).begins_with("--"):
			out_dir = String(a)
	DirAccess.make_dir_recursive_absolute(out_dir)
	Game.repository = JsonFileRepository.new("user://capture_review")
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)
	Settings.config_path = "user://capture_review_settings.cfg"
	Settings.reduce_motion = true
	Settings.master_volume = 0.0
	Settings.camera_mode = "iso"
	main = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	await _wait(30)
	# ---------------------------------------- 처음 10분: 제목 → 칸 → 만들기 → 마을·안내
	await _shot("a01_title", 40)
	main.show_slots()
	await _shot("a02_slots")
	main._on_slot_chosen(1, false)
	await _wait(6)
	var cs: CreateScreen = main.current_screen as CreateScreen
	await _shot("a03_create_name")
	if cs:
		cs._name_edit.text = "별빛"
		cs._next_from_name()
		await _shot("a04_create_band")
		cs._pick_grade(1)   # Q4: 학년 카드를 누르면 바로 모습 단계로
		await _shot("a05_create_look")
		cs._finish()
	await _wait(20)
	await _idle()
	await _shot("a06_town_first", 40)
	var d := DialoguePanel.new()
	d.npc_id = "npc_mimi"
	main.open_modal(d)
	await _shot("a07_tutorial_mimi")
	main.close_all_modals()
	await _wait(6)
	# ---------------------------------------- 저학년(1~2학년 묶음) 퀴즈
	await _quiz("math", "m1_addsub", "b1_math")
	await _quiz("library", "l1_words", "b1_kor")
	await _quiz("science", "s1_living", "b1_sci")
	Game.complete_tutorial()
	await _shot("a08_town_hud", 20)
	await _menu("progress", "a09_progress")
	await _menu("missions", "a10_missions")
	await _menu("codex", "a11_codex")
	await _menu("settings", "a12_settings")
	# ---------------------------------------- 탐험(저학년)
	for w in ["w1", "w2", "w3"]:
		Game.state.adventure.open_world(w)
	await _go(AdventureMapRegion.ID, "from_town")
	await _shot("c01_adventure_map")
	await _go("isl_w1", "from_map")
	await _shot("c02_island_w1")
	await _encounter("b1")
	# Q5: 복습 숲(오늘 복습 + 지난 주제). 섬 다음에 찍는다(복습 숲을 끝내면 모험 지도로 돌아가므로).
	await _go(MakerRegion.ID, ReviewForest.RUN_ID)
	await _shot("c05_review_forest", 40)
	# ---------------------------------------- 고학년(5~6학년 묶음)
	main.close_all_modals()
	main.enter_town()
	await _wait(10)
	Game.set_band(3)
	EventBus.settings_changed.emit()
	await _wait(10)
	await _quiz("math", "m3_fracops", "b3_math")
	await _quiz("library", "l3_factopinion", "b3_kor")
	await _quiz("digital", "d3_ai", "b3_dig")
	await _quiz("museum", "h3_ancient", "b3_soc")
	await _go(AdventureMapRegion.ID, "from_town")
	await _go("isl_w3", "from_map")
	await _shot("c03_island_w3")
	await _encounter("b3")
	await _go("isl_w1_boss", "from_map")
	await _shot("c04_boss_yard")
	# ---------------------------------------- 내 땅·공방
	await _go("home", "from_town")
	await _shot("d01_home_land")
	if main.regions.has_region("maker"):
		await _go("maker", "from_town")
		await _shot("d02_maker")
	main.close_all_modals()
	main.enter_town()
	await _wait(10)
	# Q5: 설계 과제 창(마을에서 연다. 공방 화면 위에서 열면 공방 판이 위에 겹친다)
	main.open_modal(DesignTasksPanel.new())
	await _shot("d03_design_tasks")
	main.close_all_modals()
	# ---------------------------------------- 접근성
	Settings.high_contrast = true
	Settings.font_scale_index = 2
	EventBus.settings_changed.emit()
	await _wait(10)
	await _quiz("math", "m3_ratio", "z_hc_big")
	await _shot("z_town_hc_big")
	Settings.high_contrast = false
	Settings.font_scale_index = 1
	var f := FileAccess.open(out_dir + "/review_stats.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(stats, "  ", true))
	f.close()
	Game.unload()
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Settings.config_path))
	get_tree().quit(0)
