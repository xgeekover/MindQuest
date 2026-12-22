class_name AnswerCompare
extends VBoxContainer
## Q1(PLAN_Q, 3.3.0 검토 "아이가 고른 답이 안 보임"): 피드백에서 내 답과 정답을 나란히 보여 준다.
## 고르기·OX: 보기 카드를 작게 다시 그리고, 정답은 ✓ + 초록 채움, 내가 고른 틀린 답은 ✗ + 주황 테두리.
## 그 밖의 유형: "내 답: …" / "정답: …" 두 줄. 색만으로 뜻을 전하지 않도록 ✓·✗ 글자를 함께 쓴다.

const MARK_RIGHT := "✓"
const MARK_WRONG := "✗"


## Q3: 고른 오답 보기의 "왜 아닌지" 한 문장. why_wrong 열쇠는 섞기 전 원래 번호(0부터)라서 perm으로 되돌린다.
## 맞았거나, 고르기 문항이 아니거나, 문장이 없으면 "".
static func why_wrong_text(q: Dictionary, given, correct: bool) -> String:
	if correct or given == null or String(q.get("type", "")) != "choice":
		return ""
	var ww = q.get("why_wrong")
	if typeof(ww) != TYPE_DICTIONARY:
		return ""
	var pick := Learning.original_pick(q, given)
	if pick < 0:
		return ""
	var t = ww.get(str(pick), "")
	return String(t) if typeof(t) == TYPE_STRING else ""


## 피드백 카드에 붙이는 "왜 아닐까요?" 줄. 없으면 null.
static func why_wrong_label(q: Dictionary, given, correct: bool, size_step: int = 0) -> Label:
	var t := why_wrong_text(q, given, correct)
	if t == "":
		return null
	var l := UiTheme.label("%s 왜 아닐까요? %s" % [MARK_WRONG, t], size_step, "ink", "bold")
	l.name = "WhyWrong"
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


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
		return
	var mine := UiTheme.label("%s 내 답: %s" % [MARK_RIGHT if correct else MARK_WRONG, AnswerChecker.given_text(q, given)], 2, "ink", "bold")
	mine.name = "MyAnswer"
	mine.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(mine)
	if not correct:
		var right := UiTheme.label("%s 정답: %s" % [MARK_RIGHT, answer_text], 2, "ink", "bold")
		right.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		add_child(right)


## 보기 칸 최소 너비: 짧으면 180, 9~16자면 360, 그보다 길면 560(1280 창 카드 안에서 한 줄에 하나)
static func chip_width(text: String) -> int:
	var n := text.length()
	return 180 if n <= 8 else (360 if n <= 16 else 560)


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
	# Q7(재검토 2회차): 긴 보기는 넓게(한 줄에 하나) 그려 낱말 중간에서 줄이 바뀌지 않게
	l.custom_minimum_size = Vector2(chip_width(text), 0)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	# Q7(재검토 3회차): "내 답·정답" 범례가 가운데 한 줄에 따로 있어 다른 보기 밑에 놓이던 것 → 그 보기 안에 작은 글로
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	v.add_child(l)
	if is_right or is_given:
		var cap := UiTheme.label("정답" if is_right else "내 답", -4, "ink_soft")
		cap.name = "ChipCaption"
		cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(cap)
	pc.add_child(v)
	pc.set_meta("is_right", is_right)
	pc.set_meta("is_given", is_given)
	return pc
