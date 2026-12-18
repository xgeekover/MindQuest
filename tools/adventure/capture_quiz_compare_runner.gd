extends Node
## capture_quiz_compare.gd가 부른다. 임시 저장소(user://capture_qc)를 쓰고 끝나면 지운다.

const QS := [
	{"id": "qc_choice", "type": "choice", "prompt": "3 + 4는 얼마일까요?", "choices": ["7", "6", "8", "5"], "answer": 0,
		"difficulty": 1, "hints": ["손가락으로 세어 봐요.", "3에서 4만큼 더 세요."], "explanation": "3 + 4 = 7이에요."},
	{"id": "qc_ox", "type": "ox", "prompt": "물은 0도에서 얼기 시작해요.", "answer": "O",
		"difficulty": 1, "hints": ["겨울 얼음을 생각해 봐요."], "explanation": "물은 0도에서 얼어요."},
	{"id": "qc_number", "type": "number", "prompt": "12 - 5 = ?", "answer": 7, "unit": "개",
		"difficulty": 2, "hints": ["12에서 거꾸로 세어요."], "explanation": "12 - 5 = 7이에요."},
	{"id": "qc_text", "type": "text", "prompt": "우리나라의 수도는?", "answer": ["서울", "서울특별시"],
		"difficulty": 1, "hints": ["대한민국의 수도예요."], "explanation": "서울이에요."},
	{"id": "qc_order", "type": "order", "prompt": "작은 수부터 차례로 눌러요.", "answer": ["1", "3", "5", "9"],
		"difficulty": 2, "hints": ["1이 가장 작아요."], "explanation": "1, 3, 5, 9 순서예요."},
	{"id": "qc_match", "type": "match", "prompt": "동물과 사는 곳을 짝지어요.", "answer": [["물고기", "바다"], ["다람쥐", "숲"], ["낙타", "사막"]],
		"difficulty": 2, "hints": ["낙타는 모래가 많은 곳에 살아요."], "explanation": "물고기-바다, 다람쥐-숲, 낙타-사막이에요."},
]

var out_dir := "user://qc"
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


func _show(qp: QuizPanel, q: Dictionary) -> void:
	Learning.rng.seed = 11
	seed(42)
	Learning.session["questions"] = [Learning.prepare_question(q)]
	Learning.session["index"] = 0
	qp._phase = "question"
	qp.rebuild()


func run() -> void:
	DirAccess.make_dir_recursive_absolute(out_dir)
	Game.repository = JsonFileRepository.new("user://capture_qc")
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)
	Settings.config_path = "user://capture_qc_settings.cfg"
	Settings.reduce_motion = true
	Settings.master_volume = 0.0
	get_tree().root.size = Vector2i(1280, 720)
	main = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	await _wait(20)
	Game.new_profile(1, "하늘", 2, {})
	Game.complete_tutorial()
	main.enter_town()
	await _wait(20)
	var qp := QuizPanel.new()
	qp.facility_id = "math"
	qp.topic_id = "m1_addsub"
	main.open_modal(qp)
	await _wait(6)
	for q in QS:
		_show(qp, q)
		await _shot(String(q["type"]))
	# 고른 상태 + 힌트 1개
	_show(qp, QS[0])
	await _wait(2)
	qp._choice_buttons[1].pressed.emit()
	_press_hint(qp)
	await _shot("choice_picked_hint")
	# 오답 피드백
	qp._submit_btn.pressed.emit()
	await _shot("choice_feedback_wrong")
	# 정답 피드백
	_show(qp, QS[1])
	await _wait(2)
	qp._choice_buttons[0].pressed.emit()
	qp._submit_btn.pressed.emit()
	await _shot("ox_feedback_right")
	Learning.abort_session()
	main.close_all_modals()
	await _wait(4)
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)
	get_tree().quit(0)


func _press_hint(qp: QuizPanel) -> void:
	for b in _all_buttons(qp):
		if b.text.begins_with("힌트 보기"):
			b.pressed.emit()
			return


func _all_buttons(n0: Node) -> Array:
	var out: Array = []
	for c in n0.get_children():
		if c is Button:
			out.append(c)
		out.append_array(_all_buttons(c))
	return out
