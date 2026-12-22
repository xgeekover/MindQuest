class_name AnswerCompare
extends VBoxContainer
## Q1(PLAN_Q, 3.3.0 검토 "아이가 고른 답이 안 보임"): 피드백에서 내 답과 정답을 나란히 보여 준다.
## 고르기·OX: 보기 카드를 작게 다시 그리고, 정답은 ✓ + 초록 채움, 내가 고른 틀린 답은 ✗ + 주황 테두리.
## 그 밖의 유형: "내 답: …" / "정답: …" 두 줄. 색만으로 뜻을 전하지 않도록 ✓·✗ 글자를 함께 쓴다.

const MARK_RIGHT := "✓"
const MARK_WRONG := "✗"


static func make(q: Dictionary, given, correct: bool, answer_text: String) -> AnswerCompare:
	var a := AnswerCompare.new()
	a.name = "AnswerCompare"
	a.add_theme_constant_override("separation", 8)
	a._build(q, given, correct, answer_text)
	return a


func _build(q: Dictionary, given, correct: bool, answer_text: String) -> void:
	var type := String(q.get("type", ""))
	if type == "choice" or type == "ox":
		var opts: Array = q.get("choices", []) if type == "choice" else ["O", "X"]
		var right_i := int(q.get("answer", -1)) if type == "choice" else (0 if String(q.get("answer", "")) == "O" else 1)
		var given_i := -1
		if given != null:
			given_i = int(given) if type == "choice" else (0 if String(given) == "O" else 1)
		var flow := HFlowContainer.new()
		flow.name = "Options"
		flow.alignment = FlowContainer.ALIGNMENT_CENTER
		flow.add_theme_constant_override("h_separation", 10)
		flow.add_theme_constant_override("v_separation", 8)
		add_child(flow)
		for i in opts.size():
			var txt := String(opts[i])
			if type == "ox":
				txt = "O  맞아요" if i == 0 else "X  아니에요"
			flow.add_child(_chip(txt, i == right_i, i == given_i))
		if not correct:
			var note := UiTheme.label("%s 내 답   %s 정답" % [MARK_WRONG, MARK_RIGHT], -4, "ink_soft")
			note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			add_child(note)
		return
	var mine := UiTheme.label("%s 내 답: %s" % [MARK_RIGHT if correct else MARK_WRONG, AnswerChecker.given_text(q, given)], 2, "ink", "bold")
	mine.name = "MyAnswer"
	mine.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(mine)
	if not correct:
		var right := UiTheme.label("%s 정답: %s" % [MARK_RIGHT, answer_text], 2, "ink", "bold")
		right.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		add_child(right)


func _chip(text: String, is_right: bool, is_given: bool) -> PanelContainer:
	var pc := PanelContainer.new()
	var bg := UiTheme.c("surface")
	var border := UiTheme.c("line")
	var bw := 2
	var mark := ""
	if is_right:
		bg = UiTheme.c("success").lightened(0.78) if not Settings.high_contrast else UiTheme.c("bg2")
		border = UiTheme.c("success")
		bw = 4
		mark = MARK_RIGHT + " "
	elif is_given:
		border = UiTheme.c("warn")
		bw = 4
		mark = MARK_WRONG + " "
	pc.add_theme_stylebox_override("panel", UiTheme.box(bg, border, 14, bw, 10))
	var l := UiTheme.label(mark + text, 4, "ink", "bold" if (is_right or is_given) else "body")
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(180, 0)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pc.add_child(l)
	pc.set_meta("is_right", is_right)
	pc.set_meta("is_given", is_given)
	return pc
