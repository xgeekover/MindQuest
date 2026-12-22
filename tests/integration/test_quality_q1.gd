extends "res://tests/test_case.gd"
## Q1(PLAN_Q): 내 답·정답 비교, 다음 별 조건, 고른 보기 ✓, 키보드 포커스 고리, 피드백에서 교육과정 줄 빼기.

const Oracle := preload("res://tests/fixtures/answer_oracle.gd")

var tree: SceneTree
var main
var _old_repo
var _old_cfg := ""
var _old_motion := false

const QC := {"id": "q1_choice", "type": "choice", "prompt": "3 + 4 = ?", "choices": ["6", "7", "8"], "answer": 1,
	"hints": ["하나씩 세어 봐요."], "difficulty": 1, "explanation": "3에서 4만큼 세면 7이에요."}


func before_all() -> void:
	tree = Engine.get_main_loop()
	_old_repo = Game.repository
	Game.repository = JsonFileRepository.new("user://test_quality_q1")
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)
	_old_cfg = Settings.config_path
	Settings.config_path = "user://test_quality_q1_settings.cfg"
	_old_motion = Settings.reduce_motion
	Settings.reduce_motion = true
	main = load("res://scenes/main.tscn").instantiate()
	tree.root.add_child(main)
	await _frames(3)
	Game.new_profile(1, "큐원", 1, {})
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
	UiTheme.set_keyboard_focus(false)
	Settings.reduce_motion = _old_motion


func _frames(n: int = 1) -> void:
	for i in n:
		await tree.process_frame


func test_given_text() -> void:
	eq(AnswerChecker.given_text(QC, 0), "6")
	eq(AnswerChecker.given_text({"type": "ox", "answer": "O"}, "X"), "X")
	eq(AnswerChecker.given_text({"type": "number", "answer": 3, "unit": "개"}, 4), "4개")
	eq(AnswerChecker.given_text({"type": "order", "answer": ["가", "나"]}, ["나", "가"]), "나 → 가")
	eq(AnswerChecker.given_text(QC, null), "")


func test_next_star_needs() -> void:
	var n0 := StarRules.next_star_needs({"correct": 3})
	eq(n0.size(), 1)
	eq(int(n0[0]["need"]), 5)
	var n1 := StarRules.next_star_needs({"correct": 7, "correct_d2": 1, "correct_d3": 0})
	eq(n1.size(), 2, "별 2는 조건 두 개")
	eq(String(n1[1]["kind"]), "d2")
	var n2 := StarRules.next_star_needs({"correct": 15, "correct_d2": 4, "correct_d3": 1})
	eq(StarRules.stars_for({"correct": 15, "correct_d2": 4, "correct_d3": 1}), 2)
	eq(String(n2[1]["kind"]), "d3")
	eq(StarRules.next_star_needs({"correct": 30, "correct_d2": 10, "correct_d3": 6}).size(), 0, "별 3개면 없음")


func test_answer_compare_marks() -> void:
	var a := AnswerCompare.make(QC, 0, false, "7")
	tree.root.add_child(a)
	await _frames(1)
	var chips := a.find_child("Options", true, false).get_children()
	eq(chips.size(), 3)
	ok(bool(chips[1].get_meta("is_right")), "정답 보기 표시")
	ok(bool(chips[0].get_meta("is_given")), "내 답 표시")
	ok(not bool(chips[2].get_meta("is_right")) and not bool(chips[2].get_meta("is_given")))
	var texts := []
	for l in a.find_children("*", "Label", true, false):
		texts.append((l as Label).text)
	var joined := " ".join(PackedStringArray(texts))
	ok(joined.contains("✓ 7") and joined.contains("✗ 6"), "모양 글자(✓·✗)로도 구분: " + joined)
	a.queue_free()
	var b := AnswerCompare.make({"type": "number", "answer": 12}, 11, false, "12")
	tree.root.add_child(b)
	await _frames(1)
	ok((b.find_child("MyAnswer", true, false) as Label).text.contains("11"), "숫자 문제 내 답")
	b.queue_free()


func test_choice_pick_mark_and_neutral_lip() -> void:
	var c := QuizCard.new()
	c.setup(QC, Color("#3B6FE0"))
	tree.root.add_child(c)
	await _frames(2)
	c.pick_choice(1)
	ok(c.choice_buttons[1].text == "✓ 7", "고른 보기 ✓")
	ok(c.choice_buttons[0].text == "6", "안 고른 보기는 그대로")
	c.pick_choice(0)
	ok(c.choice_buttons[1].text == "7" and c.choice_buttons[0].text == "✓ 6", "고르기 바꾸면 ✓도 옮김")
	var col0 := (c.choice_buttons[0].get_theme_stylebox("normal") as StyleBoxFlat).border_color
	var lip2 := (c.choice_buttons[2].get_theme_stylebox("normal") as StyleBoxFlat).border_color
	ok(lip2 != UiTheme.c("success") and lip2 != UiTheme.c("warn"), "보기 턱에 정답·오답 색 없음")
	ok(col0 != lip2, "고른 카드 테두리는 다름")
	c.queue_free()


func test_keyboard_focus_ring() -> void:
	UiTheme.set_keyboard_focus(false)
	var c := QuizCard.new()
	c.setup(QC, Color("#3B6FE0"))
	main.ui_root.add_child(c)
	await _frames(2)
	var f := c.choice_buttons[0].get_theme_stylebox("focus") as StyleBoxFlat
	ok(f != null, "포커스 모양 있음")
	ok(f.border_color.a == 0.0, "마우스로 쓸 때는 포커스 고리가 보이지 않음")
	ok(f.expand_margin_left > 0.0, "고리는 카드 바깥에(고른 표시와 다른 모양)")
	var ev := InputEventKey.new()
	ev.keycode = KEY_TAB
	ev.pressed = true
	main._input(ev)
	ok(UiTheme.keyboard_focus, "Tab을 누르면 키보드 모드")
	ok(f.border_color.a > 0.9, "키보드 모드에서는 고리가 보임")
	var mb := InputEventMouseButton.new()
	mb.pressed = true
	mb.button_index = MOUSE_BUTTON_LEFT
	main._input(mb)
	ok(not UiTheme.keyboard_focus and f.border_color.a == 0.0, "마우스를 누르면 다시 숨김")
	c.queue_free()


func test_feedback_and_result_screen() -> void:
	var qp := QuizPanel.new()
	qp.facility_id = "math"
	qp.topic_id = "m1_addsub"
	main.open_modal(qp)
	await _frames(4)
	qp._on_card_submitted(Oracle.wrong(qp._q), 0, 1000)
	await _frames(3)
	ok(qp.find_child("AnswerCompare", true, false) != null, "피드백에 내 답·정답 비교")
	var all := []
	for l in qp.find_children("*", "Label", true, false):
		all.append((l as Label).text)
	var joined := " ".join(PackedStringArray(all))
	ok(not joined.contains("교육과정:"), "아이 화면에 교육과정 줄 없음")
	ok(not joined.contains("코인은 줄지 않아요"), "손해를 짚는 말 없음")
	var guard := 0
	while qp._phase != "result" and guard < 20:
		guard += 1
		qp._next()
		await _frames(2)
		if qp._phase == "question" and not qp._q.is_empty():
			qp._on_card_submitted(Oracle.right(qp._q), 0, 1000)
			await _frames(2)
	await _frames(3)
	eq(qp._phase, "result")
	var ns := qp.find_child("NextStar", true, false)
	ok(ns != null, "결과에 다음 별 조건")
	var rt := []
	for l in qp.find_children("*", "Label", true, false):
		rt.append((l as Label).text)
	var rj := " ".join(PackedStringArray(rt))
	ok(rj.contains("다음 별까지"), "다음 별까지 글")
	ok(not rj.contains("다음 난이도"), "어려운 말(다음 난이도) 없음")
	main.close_all_modals()
	await _frames(2)


## Q3b: 고르기 문항을 틀리면 고른 보기의 "왜 아닐까요?" 줄이 나오고, 그 문장은 고른 보기의 것이다.
func test_feedback_shows_why_wrong() -> void:
	var qp := QuizPanel.new()
	qp.facility_id = "science"
	qp.topic_id = "s1_living"
	main.open_modal(qp)
	await _frames(4)
	var guard := 0
	while String(qp._q.get("type", "")) != "choice" and guard < 12 and qp._phase == "question":
		guard += 1
		qp._on_card_submitted(Oracle.right(qp._q), 0, 1000)
		await _frames(2)
		qp._next()
		await _frames(2)
	ok(String(qp._q.get("type", "")) == "choice", "고르기 문항을 만남")
	var q: Dictionary = qp._q.duplicate(true)
	var pick = Oracle.wrong(q)
	qp._on_card_submitted(pick, 0, 1000)
	await _frames(3)
	var why := qp.find_child("WhyWrong", true, false) as Label
	ok(why != null, "왜 아닐까요 줄")
	if why != null:
		var orig := Learning.original_pick(q, pick)
		ok(why.text.contains(String(q["why_wrong"][str(orig)])), "고른 보기의 문장")
	main.close_all_modals()
	await _frames(2)
