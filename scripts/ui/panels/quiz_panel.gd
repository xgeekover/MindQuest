class_name QuizPanel
extends ModalPanel
## 학습 세션 화면: 문제 → 답하기(유형별) → 피드백(정답/해설) → … → 결과.
## 채점·보상·난이도 조정은 Learning 서비스가 맡고, 이 화면은 입력과 표시만 한다.
## 시간 제한이 없다(ADR-004: 실패 부담 줄이기). 걸린 시간은 기록만 한다.

var facility_id := ""
var topic_id := ""
var _q: Dictionary = {}
var _hints_shown := 0
var _answer = null
var _q_started := 0
var _phase := "question"   # question | feedback | result | confirm_quit
var _last_result: Dictionary = {}
var _summary: Dictionary = {}
var _suggest_hint := false
var _submit_btn: Button
var _hint_box: VBoxContainer
var _answer_view: Label
var _choice_buttons: Array[Button] = []
var _order_pick: Array = []
var _match_left := ""
var _match_pairs := {}
var _number_edit: LineEdit
var _color: Color


func _ready() -> void:
	var t := Content.topic(topic_id)
	var f := Content.facility(facility_id)
	_color = Color(String(f.get("color", "#3B6FE0")))
	accent = _color
	title_text = "%s · %s" % [f.get("name", ""), t.get("name", "")]
	panel_size = Vector2(1100, 640)
	Learning.start_session(facility_id, topic_id)
	super._ready()


func request_close() -> void:
	if _phase == "result" or not Learning.has_session():
		close()
		return
	_phase = "confirm_quit"
	rebuild()


func close() -> void:
	if Learning.has_session():
		Learning.abort_session()
	Tts.stop()
	super.close()


func on_settings_changed() -> void:
	rebuild()


func _build() -> void:
	match _phase:
		"question":
			_build_question()
		"feedback":
			_build_feedback()
		"result":
			_build_result()
		"confirm_quit":
			_build_confirm()


# ------------------------------------------------------------ question

func _progress_row() -> HBoxContainer:
	var row := UiTheme.hbox(10)
	var s: Dictionary = Learning.session
	var total: int = s.get("questions", []).size()
	var idx := int(s.get("index", 0))
	var dots := ""
	for i in total:
		dots += "●" if i < idx else ("◉" if i == idx else "○")
	var dl := UiTheme.label(dots, 4, "primary", "bold")
	dl.add_theme_color_override("font_color", _color if not Settings.high_contrast else UiTheme.c("accent"))
	row.add_child(dl)
	row.add_child(UiTheme.label("%d / %d번" % [mini(idx + 1, total), total], -2, "ink_soft"))
	row.add_child(UiTheme.spacer())
	var diff := int(_q.get("difficulty", 1)) if not _q.is_empty() else 1
	row.add_child(UiTheme.label("난이도 " + UiTheme.stars_text(diff), -2, "ink_soft", "bold"))
	return row


func _build_question() -> void:
	_q = Learning.current_question()
	if _q.is_empty():
		_finish()
		return
	_hints_shown = 0
	_answer = null
	_order_pick = []
	_match_left = ""
	_match_pairs = {}
	_choice_buttons.clear()
	_q_started = Time.get_ticks_msec()
	body.add_child(_progress_row())
	var prompt_row := UiTheme.hbox(12)
	body.add_child(prompt_row)
	var prompt := UiTheme.label(String(_q.get("prompt", "")), 8, "ink", "bold")
	prompt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	prompt_row.add_child(prompt)
	if Tts.is_available():
		prompt_row.add_child(UiTheme.ghost_button("읽어 주기", func(): Tts.speak(_speak_text(), true), -4))
	var vis: Dictionary = _q.get("visual", {})
	if not vis.is_empty():
		var vc := CenterContainer.new()
		body.add_child(vc)
		vc.add_child(QuizVisual.make(vis))
	var area := UiTheme.vbox(10)
	area.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(area)
	match String(_q.get("type", "")):
		"choice":
			_build_choice(area)
		"ox":
			_build_ox(area)
		"number":
			_build_number(area)
		"text":
			_build_text(area)
		"order":
			_build_order(area)
		"match":
			_build_match(area)
	_hint_box = UiTheme.vbox(4)
	body.add_child(_hint_box)
	if _suggest_hint:
		_hint_box.add_child(UiTheme.label("어렵다면 힌트를 써 봐요. 힌트를 봐도 괜찮아요!", -2, "success", "bold"))
	var bottom := UiTheme.hbox(12)
	body.add_child(bottom)
	var hints: Array = _q.get("hints", [])
	var hint_btn := UiTheme.ghost_button("힌트 보기 (0/%d)" % hints.size(), Callable())
	hint_btn.disabled = hints.is_empty()
	hint_btn.pressed.connect(func():
		_show_hint()
		hint_btn.text = "힌트 보기 (%d/%d)" % [_hints_shown, hints.size()]
		hint_btn.disabled = _hints_shown >= hints.size())
	bottom.add_child(hint_btn)
	bottom.add_child(UiTheme.spacer())
	_submit_btn = UiTheme.color_button("정답 확인", _color, _submit, 2)
	_submit_btn.custom_minimum_size = Vector2(220, 64)
	_submit_btn.disabled = true
	bottom.add_child(_submit_btn)
	if Tts.active():
		Tts.speak(_speak_text())


func _speak_text() -> String:
	var t := String(_q.get("prompt", ""))
	if _q.has("choices"):
		var parts := PackedStringArray()
		for i in _q["choices"].size():
			parts.append("%d번, %s" % [i + 1, _q["choices"][i]])
		t += ". " + ". ".join(parts)
	return t


func _show_hint() -> void:
	var hints: Array = _q.get("hints", [])
	if _hints_shown >= hints.size():
		return
	var l := UiTheme.label("힌트 %d: %s" % [_hints_shown + 1, hints[_hints_shown]], -2, "ink")
	var card := UiTheme.card("bg2", 8)
	card.add_child(l)
	_hint_box.add_child(card)
	_hints_shown += 1
	if Tts.active():
		Tts.speak(String(hints[_hints_shown - 1]))


func _set_answer(v) -> void:
	_answer = v
	if _submit_btn:
		_submit_btn.disabled = v == null


func _build_choice(area: VBoxContainer) -> void:
	var choices: Array = _q.get("choices", [])
	var grid := GridContainer.new()
	grid.columns = 2 if choices.size() > 3 else choices.size()
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	area.add_child(grid)
	for i in choices.size():
		var b := UiTheme.ghost_button("%d. %s" % [i + 1, choices[i]], _pick_choice.bind(i), 4)
		b.custom_minimum_size = Vector2(440 if grid.columns == 2 else 300, 72)
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		grid.add_child(b)
		_choice_buttons.append(b)


func _pick_choice(i: int) -> void:
	for j in _choice_buttons.size():
		var b := _choice_buttons[j]
		if j == i:
			var sb := UiTheme.box(UiTheme.c("bg2"), _color if not Settings.high_contrast else UiTheme.c("accent"), 14, 5)
			b.add_theme_stylebox_override("normal", sb)
			b.add_theme_stylebox_override("hover", sb)
		else:
			b.remove_theme_stylebox_override("normal")
			b.remove_theme_stylebox_override("hover")
			var n := UiTheme.box(UiTheme.c("bg"), UiTheme.c("primary"), 14)
			b.add_theme_stylebox_override("normal", n)
			b.add_theme_stylebox_override("hover", UiTheme.box(UiTheme.c("bg2"), UiTheme.c("accent"), 14, UiTheme.border_width() + 1))
	_set_answer(i)


func _build_ox(area: VBoxContainer) -> void:
	var row := UiTheme.hbox(24)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	area.add_child(row)
	for v in ["O", "X"]:
		var b := UiTheme.ghost_button("O  맞아요" if v == "O" else "X  아니에요", Callable(), 8)
		b.custom_minimum_size = Vector2(300, 110)
		b.pressed.connect(func():
			for c in _choice_buttons:
				c.remove_theme_stylebox_override("normal")
			var sb := UiTheme.box(UiTheme.c("bg2"), _color if not Settings.high_contrast else UiTheme.c("accent"), 14, 5)
			b.add_theme_stylebox_override("normal", sb)
			_set_answer(v))
		row.add_child(b)
		_choice_buttons.append(b)


func _build_number(area: VBoxContainer) -> void:
	var row := UiTheme.hbox(12)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	area.add_child(row)
	_number_edit = LineEdit.new()
	_number_edit.custom_minimum_size = Vector2(240, 64)
	_number_edit.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_number_edit.add_theme_font_size_override("font_size", UiTheme.body_size() + 10)
	_number_edit.placeholder_text = "숫자"
	_number_edit.text_changed.connect(func(t: String): _set_answer(t if AnswerChecker.parse_number(t) != null else null))
	_number_edit.text_submitted.connect(_on_text_submitted)
	row.add_child(_number_edit)
	if String(_q.get("unit", "")) != "":
		row.add_child(UiTheme.label(String(_q["unit"]), 6, "ink", "bold"))
	# 화면 숫자판(1~2학년도 키보드 없이 풀 수 있게)
	var pad := GridContainer.new()
	pad.columns = 7
	var pc := CenterContainer.new()
	pc.add_child(pad)
	area.add_child(pc)
	for k in ["1", "2", "3", "4", "5", "6", "7", "8", "9", "0", ".", "/", "-", "지우기"]:
		var b := UiTheme.ghost_button(k, _pad_key.bind(k), 2)
		b.custom_minimum_size = Vector2(72 if k != "지우기" else 110, 56)
		pad.add_child(b)
	UiTheme.focus_later(_number_edit)


func _pad_key(k: String) -> void:
	if k == "지우기":
		_number_edit.text = _number_edit.text.substr(0, maxi(0, _number_edit.text.length() - 1))
	else:
		_number_edit.text += k
	_number_edit.text_changed.emit(_number_edit.text)


func _build_text(area: VBoxContainer) -> void:
	var e := LineEdit.new()
	e.custom_minimum_size = Vector2(420, 64)
	e.add_theme_font_size_override("font_size", UiTheme.body_size() + 6)
	e.placeholder_text = "답을 써 주세요"
	e.text_changed.connect(func(t: String): _set_answer(t if t.strip_edges() != "" else null))
	e.text_submitted.connect(_on_text_submitted)
	var c := CenterContainer.new()
	c.add_child(e)
	area.add_child(c)
	UiTheme.focus_later(e)


func _build_order(area: VBoxContainer) -> void:
	area.add_child(UiTheme.label("순서대로 눌러요. 잘못 눌렀으면 '다시 고르기'를 눌러요.", -2, "ink_soft"))
	_answer_view = UiTheme.label("", 2, "primary", "bold")
	var av_card := UiTheme.card("bg2", 10)
	av_card.custom_minimum_size = Vector2(0, 56)
	av_card.add_child(_answer_view)
	area.add_child(av_card)
	var row := HFlowContainer.new()
	row.add_theme_constant_override("h_separation", 10)
	row.add_theme_constant_override("v_separation", 10)
	area.add_child(row)
	var items: Array = _q.get("shuffled", _q.get("answer", []))
	for it in items:
		var b := UiTheme.ghost_button(String(it), Callable(), 2)
		b.custom_minimum_size = Vector2(150, 60)
		b.pressed.connect(func():
			_order_pick.append(String(it))
			b.disabled = true
			_refresh_order(items.size()))
		row.add_child(b)
		_choice_buttons.append(b)
	area.add_child(UiTheme.ghost_button("다시 고르기", func():
		_order_pick.clear()
		for c in _choice_buttons:
			c.disabled = false
		_refresh_order(items.size()), -2))
	_refresh_order(items.size())


func _refresh_order(total: int) -> void:
	_answer_view.text = " → ".join(PackedStringArray(_order_pick)) if not _order_pick.is_empty() else "(여기에 순서가 나타나요)"
	_set_answer(_order_pick.duplicate() if _order_pick.size() == total else null)


func _build_match(area: VBoxContainer) -> void:
	area.add_child(UiTheme.label("왼쪽에서 하나, 오른쪽에서 하나를 차례로 눌러 짝을 지어요.", -2, "ink_soft"))
	var pairs: Array = _q.get("answer", [])
	var lefts: Array = []
	var rights: Array = []
	for p in pairs:
		lefts.append(String(p[0]))
		rights.append(String(p[1]))
	rights.shuffle()
	var row := UiTheme.hbox(30)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	area.add_child(row)
	var lcol := UiTheme.vbox(8)
	var rcol := UiTheme.vbox(8)
	row.add_child(lcol)
	row.add_child(rcol)
	var lbtns := {}
	var rbtns := {}
	for l in lefts:
		var b := UiTheme.ghost_button(l, Callable(), 2)
		b.custom_minimum_size = Vector2(260, 56)
		lcol.add_child(b)
		lbtns[l] = b
	for r in rights:
		var b := UiTheme.ghost_button(r, Callable(), 2)
		b.custom_minimum_size = Vector2(260, 56)
		rcol.add_child(b)
		rbtns[r] = b
	_answer_view = UiTheme.label("", 0, "primary", "bold")
	area.add_child(_answer_view)
	var refresh := func():
		var parts := PackedStringArray()
		for k in _match_pairs.keys():
			parts.append("%s - %s" % [k, _match_pairs[k]])
		_answer_view.text = ", ".join(parts) if not parts.is_empty() else "(짝이 여기에 나타나요)"
		for l in lbtns.keys():
			var sel: bool = l == _match_left
			lbtns[l].disabled = _match_pairs.has(l)
			lbtns[l].add_theme_stylebox_override("normal", UiTheme.box(UiTheme.c("bg2") if sel else UiTheme.c("bg"), UiTheme.c("accent") if sel else UiTheme.c("primary"), 14, 5 if sel else -1))
		for r in rbtns.keys():
			rbtns[r].disabled = _match_pairs.values().has(r)
		_set_answer(_match_pairs.duplicate() if _match_pairs.size() == pairs.size() else null)
	for l in lbtns.keys():
		lbtns[l].pressed.connect(func():
			_match_left = l
			refresh.call())
	for r in rbtns.keys():
		rbtns[r].pressed.connect(func():
			if _match_left == "":
				return
			_match_pairs[_match_left] = r
			_match_left = ""
			refresh.call())
	area.add_child(UiTheme.ghost_button("다시 짝짓기", func():
		_match_pairs.clear()
		_match_left = ""
		refresh.call(), -2))
	refresh.call()


func _on_text_submitted(_t: String) -> void:
	if _answer != null:
		_submit()


func _submit() -> void:
	if _answer == null or _phase != "question":
		return
	var ms := Time.get_ticks_msec() - _q_started
	_last_result = Learning.submit(_answer, _hints_shown, ms)
	_suggest_hint = bool(_last_result.get("suggest_hint", false))
	_phase = "feedback"
	Audio.play_sfx("correct" if _last_result.get("correct", false) else "wrong")
	rebuild()


# ------------------------------------------------------------ feedback

func _build_feedback() -> void:
	var r := _last_result
	var ok := bool(r.get("correct", false))
	body.add_child(_progress_row())
	var card := PanelContainer.new()
	var col := UiTheme.c("success") if ok else UiTheme.c("warn")
	card.add_theme_stylebox_override("panel", UiTheme.box(UiTheme.c("bg"), col, 18, 6, 20))
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(card)
	var v := UiTheme.vbox(10)
	card.add_child(v)
	var head := UiTheme.title("정답!" if ok else "괜찮아요, 같이 알아봐요", 40)
	head.add_theme_color_override("font_color", col)
	v.add_child(head)
	v.add_child(UiTheme.label(String(r.get("message", "")), 2, "ink", "bold"))
	var q: Dictionary = r.get("question", {})
	v.add_child(UiTheme.label("문제: %s" % q.get("prompt", ""), -2, "ink_soft"))
	v.add_child(UiTheme.label("정답: %s" % r.get("answer_text", ""), 4, "ink", "bold"))
	if String(r.get("explanation", "")) != "":
		v.add_child(UiTheme.label("해설: %s" % r["explanation"], 0, "ink"))
	var gain := "EXP +%d · 코인 +%d" % [int(r.get("exp", 0)), int(r.get("coins", 0))] if ok else "틀려도 코인은 줄지 않아요. 해설을 읽으면 다음엔 맞힐 수 있어요!"
	v.add_child(UiTheme.label(gain, -2, "ink_soft"))
	if r.get("promoted", false):
		v.add_child(UiTheme.label("잘하고 있어요! 다음 문제부터 조금 더 어려워져요.", -2, "success", "bold"))
	elif r.get("demoted", false):
		v.add_child(UiTheme.label("조금 쉬운 문제로 연습해 볼게요.", -2, "primary", "bold"))
	if String(q.get("basis", "")) != "":
		v.add_child(UiTheme.label("교육과정: %s" % q["basis"], -8, "ink_soft"))
	var row := UiTheme.hbox(12)
	body.add_child(row)
	row.add_child(UiTheme.spacer())
	var last := Learning.is_finished()
	var nb := UiTheme.color_button("결과 보기" if last else "다음 문제", _color, _next, 2)
	nb.custom_minimum_size = Vector2(220, 64)
	row.add_child(nb)
	if Tts.active():
		Tts.speak("%s 정답은 %s. %s" % [r.get("message", ""), r.get("answer_text", ""), r.get("explanation", "")])


func _next() -> void:
	if Learning.is_finished():
		_finish()
		return
	_phase = "question"
	rebuild()


func _finish() -> void:
	_summary = Learning.finish_session()
	_phase = "result"
	if not body.get_children().is_empty():
		rebuild()
	else:
		_build_result()


# ------------------------------------------------------------ result

func _build_result() -> void:
	var s := _summary
	var total := int(s.get("total", 0))
	var correct := int(s.get("correct", 0))
	var center := CenterContainer.new()
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(center)
	var v := UiTheme.vbox(12)
	v.custom_minimum_size = Vector2(700, 0)
	center.add_child(v)
	var head := UiTheme.title("%d문제 중 %d개 맞혔어요!" % [total, correct], 44)
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(head)
	var stars := UiTheme.label(UiTheme.stars_text(int(s.get("stars", 0))), 30, "accent", "title")
	stars.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(stars)
	var lines := PackedStringArray()
	lines.append("보너스 EXP +%d · 코인 +%d" % [int(s.get("bonus_exp", 0)), int(s.get("bonus_coins", 0))])
	if s.get("perfect", false):
		lines.append("만점이에요! 보너스 코인을 더 받았어요.")
	if s.get("new_star", false):
		lines.append("새 별을 얻었어요! 시설 복구에 한 걸음 더 가까워졌어요.")
	if s.get("new_codex", false):
		lines.append("지식 도감에 새 카드가 생겼어요.")
	lines.append("다음 난이도: %d" % int(s.get("level", 1)))
	for line in lines:
		var l := UiTheme.label(line, 0, "ink")
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(l)
	var row := UiTheme.hbox(16)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(row)
	row.add_child(UiTheme.color_button("한 번 더", _color, _again, 2))
	row.add_child(UiTheme.ghost_button("시설로 돌아가기", close, 2))
	Audio.play_sfx("levelup" if s.get("perfect", false) else "coin")


func _again() -> void:
	_summary = {}
	_suggest_hint = false
	Learning.start_session(facility_id, topic_id)
	_phase = "question"
	rebuild()


func _build_confirm() -> void:
	var center := CenterContainer.new()
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(center)
	var v := UiTheme.vbox(14)
	center.add_child(v)
	var l := UiTheme.title("여기서 그만할까요?", 40)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(l)
	v.add_child(UiTheme.label("지금까지 푼 문제와 받은 EXP·코인은 저장돼요. 보너스는 끝까지 풀어야 받아요.", 0, "ink_soft"))
	var row := UiTheme.hbox(16)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(row)
	row.add_child(UiTheme.button("계속 풀기", func():
		_phase = "question"
		rebuild()))
	row.add_child(UiTheme.ghost_button("그만하기", close))
