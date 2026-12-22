extends "res://tests/test_case.gd"
## Q7(재검토): 학년군 3 × 글자 크기 3에서 퀴즈 피드백·결과 화면이 1280×720 안에 들어가고,
## 글이 한 글자 폭으로 무너지지 않는지 본다(5~6학년 결과 화면의 다음 별 줄이 세로로 무너져 버튼이 밀려났던 결함).

const Oracle := preload("res://tests/fixtures/answer_oracle.gd")
const TOPIC := {1: ["math", "m1_addsub"], 2: ["science", "s2_states"], 3: ["math", "m3_fracops"]}

var tree: SceneTree
var main
var _old_repo
var _old_cfg := ""
var _old_motion := false
var _old_font := 1
var _old_size := Vector2i.ZERO


func before_all() -> void:
	tree = Engine.get_main_loop()
	_old_size = tree.root.size
	tree.root.size = Vector2i(1280, 720)
	_old_repo = Game.repository
	Game.repository = JsonFileRepository.new("user://test_layout_q7")
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)
	_old_cfg = Settings.config_path
	Settings.config_path = "user://test_layout_q7_settings.cfg"
	_old_motion = Settings.reduce_motion
	_old_font = Settings.font_scale_index
	Settings.reduce_motion = true
	main = load("res://scenes/main.tscn").instantiate()
	tree.root.add_child(main)
	await _frames(3)
	Game.new_profile(1, "배치", 1, {})
	Game.complete_tutorial()
	main.enter_town()
	await _frames(4)


func after_all() -> void:
	main.close_all_modals()
	main.queue_free()
	await _frames(2)
	Game.unload()
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)
	Game.repository = _old_repo
	Settings.config_path = _old_cfg
	Settings.reduce_motion = _old_motion
	Settings.font_scale_index = _old_font
	EventBus.settings_changed.emit()
	tree.root.size = _old_size


func _frames(n: int = 1) -> void:
	for i in n:
		await tree.process_frame


## 화면 안·글 무너짐 검사. where = 화면 이름
func _check(root: Control, where: String) -> void:
	var view := Rect2(Vector2.ZERO, Vector2(1280, 720))
	for b in root.find_children("*", "Button", true, false):
		var bt := b as Button
		if not bt.is_visible_in_tree():
			continue
		var r := bt.get_global_rect()
		ok(view.grow(1.0).encloses(r), "%s: 버튼 '%s'이 화면 안 %s" % [where, bt.text, r])
	for l in root.find_children("*", "Label", true, false):
		var lb := l as Label
		if not lb.is_visible_in_tree() or lb.text.length() < 4:
			continue
		var fs := lb.get_theme_font_size("font_size")
		ok(lb.size.x >= fs * 2.5, "%s: 글 '%s'이 무너지지 않음(폭 %.0f, 글자 %d)" % [where, lb.text.left(20), lb.size.x, fs])


func test_feedback_and_result_all_bands_and_sizes() -> void:
	for band in [1, 2, 3]:
		Game.set_band(band)
		for fi in [0, 1, 2]:
			Settings.font_scale_index = fi
			EventBus.settings_changed.emit()
			var qp := QuizPanel.new()
			qp.facility_id = String(TOPIC[band][0])
			qp.topic_id = String(TOPIC[band][1])
			main.open_modal(qp)
			await _frames(4)
			var tag := "학년군 %d·글자 %d" % [band, fi]
			_check(qp, tag + " 문제")
			qp._on_card_submitted(Oracle.wrong(qp._q), 0, 1000)
			await _frames(3)
			_check(qp, tag + " 틀림")
			var guard := 0
			while qp._phase != "result" and guard < 20:
				guard += 1
				qp._next()
				await _frames(2)
				if qp._phase == "question" and not qp._q.is_empty():
					qp._on_card_submitted(Oracle.right(qp._q), 0, 1000)
					await _frames(2)
			await _frames(3)
			eq(qp._phase, "result", tag + " 결과까지")
			_check(qp, tag + " 결과")
			ok(qp.find_child("TopicStars", true, false) != null, tag + ": 이번 판 별과 주제 별을 따로")
			main.close_all_modals()
			await _frames(2)
	Settings.font_scale_index = 1
	Game.set_band(1)


func test_round_stars() -> void:
	eq(QuizPanel.round_stars(4, 4), 3)
	eq(QuizPanel.round_stars(3, 4), 2, "3/4는 별 2개")
	eq(QuizPanel.round_stars(4, 6), 1)
	eq(QuizPanel.round_stars(1, 4), 0)
	eq(QuizPanel.round_stars(0, 0), 0)
