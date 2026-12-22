extends "res://tests/test_case.gd"
## Q5(PLAN_Q): 공방 섬을 만들 때 "연습할 주제"를 고른다(지금 학년군에서 고를 수 있는 것만).
## 주제는 세이브의 섬 목록 항목에만 적고 섬 파일 형식은 그대로다(옛 섬·옛 판 호환).

var tree: SceneTree
var main
var _old_repo
var _old_cfg := ""
var _old_reduce := false


func before_all() -> void:
	tree = Engine.get_main_loop()
	_old_repo = Game.repository
	Game.repository = JsonFileRepository.new("user://test_maker_topic_q5")
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)
	_old_cfg = Settings.config_path
	Settings.config_path = "user://test_maker_topic_q5_settings.cfg"
	_old_reduce = Settings.reduce_motion
	Settings.reduce_motion = true
	main = load("res://scenes/main.tscn").instantiate()
	tree.root.add_child(main)
	await _frames(3)
	Game.new_profile(1, "주제", 2, {})
	Game.complete_tutorial()
	Game.state.adventure.open_world("w1")
	main.enter_town()
	await _frames(3)


func after_all() -> void:
	var host: RegionHost = main.regions
	main.close_all_modals()
	if host.current_id() != "town":
		host.switch_to("town", "", true)
	main.queue_free()
	await _frames(2)
	Game.unload()
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)
	Game.repository = _old_repo
	Settings.config_path = _old_cfg
	Settings.reduce_motion = _old_reduce


func _frames(n: int = 1) -> void:
	for i in n:
		await tree.process_frame


func _wait_idle() -> void:
	for i in 240:
		if not main.regions.busy:
			return
		await tree.process_frame


func _mk() -> MakerRegion:
	return main.regions.current as MakerRegion


func test_01_new_island_topic_pick() -> void:
	await _wait_idle()
	main.regions.switch_to(MakerRegion.ID, "from_town", true)
	await _frames(3)
	await _wait_idle()
	var r := _mk()
	r.show_new()
	await _frames(1)
	var pick := r.ui.find_child("TopicPick", true, false) as OptionButton
	ok(pick != null, "새 섬 화면에 연습할 주제 고르기")
	var choices: Array = Maker.topic_choices(0)
	ok(choices.size() >= 2, "수학 섬 주제 여럿: %s" % [choices])
	for t in choices:
		eq(int(Content.topic(String(t)).get("band", 0)), 2, "3~4학년 주제만: " + String(t))
	if pick != null:
		eq(pick.item_count, Maker.topic_choices(r.ui.new_subject).size() + 1, "과목 전체 + 주제")
		eq(pick.selected, 0, "처음은 과목 전체")
	# 새 섬 창이 1280×720 화면 안에 들어감(리뷰: 위아래가 잘리지 않게)
	var panel := r.ui.find_child("MakerNew", true, false).get_parent() as Control
	for sub in 4:
		r.ui.new_subject = sub
		r.show_new()
		await _frames(1)
		panel = r.ui.find_child("MakerNew", true, false).get_parent() as Control
		ok(panel.get_combined_minimum_size().y <= 700.0, "과목 %d 새 섬 창 높이 %.0f" % [sub, panel.get_combined_minimum_size().y])
		ok(panel.get_combined_minimum_size().x <= 1240.0, "새 섬 창 너비 %.0f" % panel.get_combined_minimum_size().x)
	r.ui.new_subject = 3
	# 학년보다 높은 주제는 이름 뒤에 알림(Q4와 같은 방식)
	Game.set_grade(1)
	r.ui.new_subject = 0
	Game.set_band(1)
	r.show_new()
	await _frames(1)
	var tp := r.ui.find_child("TopicPick", true, false) as OptionButton
	var found := false
	for i in tp.item_count:
		if tp.get_item_text(i).contains("곱셈구구") and tp.get_item_text(i).contains("2학년 내용"):
			found = true
	ok(found, "1학년에게 곱셈구구는 '2학년 내용' 표시")
	Game.set_grade(3)
	r.ui.new_subject = 3


func test_02_create_and_play_with_topic() -> void:
	var r := _mk()
	var topic := String(Maker.topic_choices(0)[1])
	ok(not bool(Maker.create(0, MakerCatalog.GROUND_FLAT, 0, [1, 1, 1], "m1_addsub")["ok"]), "다른 학년군 주제는 안 됨")
	ok(not bool(Maker.create(0, MakerCatalog.GROUND_FLAT, 0, [1, 1, 1], "s2_states")["ok"]), "다른 과목 주제는 안 됨")
	eq(r.create_and_open(0, MakerCatalog.GROUND_FLAT, 0, [5, 5, 5], topic), "")
	var id: String = r.map_id
	eq(String(Maker.entry(id).get("topic", "")), topic, "섬 목록 항목에 주제")
	eq(Maker.topic_of(id), topic, "주제 읽기")
	ok(Maker.load_map(id)["ok"], "섬 파일은 옛 형식 그대로 읽힘")
	ok(r.place_piece({"k": MakerCatalog.P_START, "a": [3, 2, 3]})["ok"], "시작 자리")
	eq(r.start_play("test"), "")
	await _frames(2)
	eq(Adventure.run.topics, [topic], "해 보기는 고른 주제만")
	r.stop_play()
	await _frames(2)


func test_03_old_and_broken_entries() -> void:
	var r := _mk()
	var id: String = r.map_id
	# 옛 항목(주제 없음) → 과목 전체
	Game.state.maker.update_map(id, {"topic": ""})
	eq(Maker.topic_of(id), "", "주제 없음")
	eq(r.start_play("test"), "")
	await _frames(2)
	ok(Adventure.run.topics.size() >= 2, "주제가 없으면 과목 전체: %s" % [Adventure.run.topics])
	r.stop_play()
	await _frames(2)
	# 망가진 값
	Game.state.maker.update_map(id, {"topic": 42})
	eq(Maker.topic_of(id), "", "글자가 아니면 과목 전체")
	Game.state.maker.update_map(id, {"topic": "없는주제"})
	eq(Maker.topic_of(id), "", "모르는 주제면 과목 전체")
	# 학년군이 바뀌면 그 학년군에 없는 주제는 쓰지 않음
	var topic := String(Maker.topic_choices(0)[0])
	Game.state.maker.update_map(id, {"topic": topic})
	eq(Maker.topic_of(id), topic)
	Game.set_band(1)
	eq(Maker.topic_of(id), "", "학년군을 바꾸면 과목 전체로")
	Game.set_band(2)
	eq(Maker.topic_of(id), topic, "다시 맞는 학년군이면 그 주제")
	# 저장 뒤에도
	ok(Game.save_now(), "저장")
	var slot := Game.slot
	ok(Game.load_profile(slot), "다시 읽기")
	eq(Maker.topic_of(id), topic, "저장 뒤 주제")
