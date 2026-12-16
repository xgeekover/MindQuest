extends MinigameBase
## 규칙 기차: 기차 칸에 놓인 규칙을 찾아 빈칸(?)에 올 것을 고른다.
## 1~2학년: 색깔 되풀이(AB, AAB, ABC), 1·2·5씩 커지는 수
## 3~4학년: 몇씩 커지거나 작아지는 수, 2배씩 커지는 수
## 5~6학년: 3배씩, 커지는 양이 1씩 늘어나는 수, 두 규칙이 번갈아 나오는 수

const ROUNDS := 8
const COLORS := {"빨강": "#e53935", "파랑": "#1e63d6", "노랑": "#f6c21c", "초록": "#2e9b57", "보라": "#8e44ad"}

var _rounds: Array = []
var _idx := 0
var _score := 0
var _locked := false
var _progress_lbl: Label
var _train: HBoxContainer
var _rule_lbl: Label
var _box: HBoxContainer
var _buttons: Array = []
var _next_btn: Button


func _build() -> void:
	for i in ROUNDS:
		_rounds.append(_make_round(i))
	var m := MarginContainer.new()
	m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + side, 16)
	add_child(m)
	var v := UiTheme.vbox(14)
	m.add_child(v)
	var head := UiTheme.hbox()
	head.add_child(UiTheme.label("규칙을 찾아 ? 칸에 올 것을 골라요.", 0, "ink", "bold"))
	head.add_child(UiTheme.spacer())
	_progress_lbl = UiTheme.label("", 0, "ink_soft")
	head.add_child(_progress_lbl)
	v.add_child(head)
	var track := UiTheme.card("bg2", 14)
	_train = UiTheme.hbox(8)
	_train.alignment = BoxContainer.ALIGNMENT_CENTER
	track.add_child(_train)
	v.add_child(track)
	_rule_lbl = UiTheme.label("", 0, "ink_soft")
	_rule_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_rule_lbl)
	_box = UiTheme.hbox(12)
	v.add_child(_box)
	var foot := UiTheme.hbox()
	foot.add_child(make_feedback_label())
	_feedback.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_next_btn = UiTheme.button("다음 ▶", _next)
	_next_btn.visible = false
	foot.add_child(_next_btn)
	v.add_child(foot)
	_show_round()


func _make_round(i: int) -> Dictionary:
	var seq: Array = []
	var ans = null
	var rule := ""
	var is_color := false
	match band:
		1:
			if i % 2 == 0:
				is_color = true
				var names: Array = COLORS.keys()
				names.shuffle()
				var unit: Array
				match rng.randi_range(0, 2):
					0:
						unit = [names[0], names[1]]
					1:
						unit = [names[0], names[0], names[1]]
					_:
						unit = [names[0], names[1], names[2]]
				var total := 7 if unit.size() == 2 else 8
				for k in total:
					seq.append(unit[k % unit.size()])
				ans = unit[total % unit.size()]
				rule = "%s 순서가 되풀이돼요." % ", ".join(PackedStringArray(unit))
			else:
				var step: int = [1, 2, 5][rng.randi_range(0, 2)]
				var start := rng.randi_range(0, 10) if step < 5 else 5 * rng.randi_range(0, 4)
				for k in 5:
					seq.append(start + step * k)
				ans = start + step * 5
				rule = "%d씩 커져요." % step
		2:
			match rng.randi_range(0, 2):
				0:
					var step2 := rng.randi_range(3, 9)
					var start2 := rng.randi_range(1, 30)
					for k in 5:
						seq.append(start2 + step2 * k)
					ans = start2 + step2 * 5
					rule = "%d씩 커져요." % step2
				1:
					var step3 := rng.randi_range(2, 9)
					var start3 := rng.randi_range(60, 99)
					for k in 5:
						seq.append(start3 - step3 * k)
					ans = start3 - step3 * 5
					rule = "%d씩 작아져요." % step3
				_:
					var s4 := rng.randi_range(1, 5)
					for k in 5:
						seq.append(s4 * int(pow(2, k)))
					ans = s4 * 32
					rule = "앞의 수에 2를 곱해요."
		_:
			match rng.randi_range(0, 2):
				0:
					var s5 := rng.randi_range(1, 3)
					for k in 5:
						seq.append(s5 * int(pow(3, k)))
					ans = s5 * 243
					rule = "앞의 수에 3을 곱해요."
				1:
					var s6 := rng.randi_range(1, 10)
					var cur := s6
					for k in 5:
						seq.append(cur)
						cur += k + 1
					ans = cur
					rule = "커지는 양이 1, 2, 3, 4…로 1씩 늘어나요."
				_:
					var up := rng.randi_range(4, 9)
					var down := rng.randi_range(1, up - 1)
					var c2 := rng.randi_range(5, 20)
					for k in 6:
						seq.append(c2)
						c2 += up if k % 2 == 0 else -down
					ans = c2
					rule = "%d 더하기, %d 빼기가 번갈아 나와요." % [up, down]
	var choices: Array = [ans]
	if is_color:
		var others: Array = COLORS.keys()
		others.shuffle()
		for nme in others:
			if choices.size() >= 3:
				break
			if not nme in choices:
				choices.append(nme)
	else:
		var guard := 0
		var count := 3 if band == 1 else 4
		while choices.size() < count and guard < 100:
			guard += 1
			var off := rng.randi_range(-6, 6)
			var cand: int = int(ans) + off
			if off == 0 or cand < 0 or cand in choices:
				continue
			choices.append(cand)
	choices.shuffle()
	return {"seq": seq, "choices": choices, "answer": choices.find(ans), "value": ans, "rule": rule, "color": is_color}


func _car(text: String, color: Color, ink: Color) -> PanelContainer:
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", UiTheme.box(color, color.darkened(0.35), 10, 2, 6))
	pc.custom_minimum_size = Vector2(76, 72)
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_override("font", UiTheme.font("title"))
	l.add_theme_font_size_override("font_size", UiTheme.body_size() + 6)
	l.add_theme_color_override("font_color", ink)
	pc.add_child(l)
	return pc


func _show_round() -> void:
	if _idx >= _rounds.size():
		finish(_score, ROUNDS)
		return
	var r: Dictionary = _rounds[_idx]
	_progress_lbl.text = "%d / %d   맞힌 수 %d" % [_idx + 1, ROUNDS, _score]
	UiTheme.clear(_train)
	_train.add_child(_car("출발", UiTheme.c("ink"), Color.WHITE))
	for item in r["seq"]:
		if r["color"]:
			_train.add_child(_car(String(item), Color(COLORS[item]), Color.WHITE if item != "노랑" else Color("#2B2B3A")))
		else:
			_train.add_child(_car(str(item), UiTheme.c("bg"), UiTheme.c("ink")))
	_train.add_child(_car("?", UiTheme.c("accent"), Color("#2B2B3A")))
	_rule_lbl.text = ""
	UiTheme.clear(_box)
	_buttons.clear()
	for i in r["choices"].size():
		var c = r["choices"][i]
		var b: Button
		if r["color"]:
			b = UiTheme.color_button(String(c), Color(COLORS[c]), _pick.bind(i), 4)
		else:
			b = UiTheme.button(str(c), _pick.bind(i), 6)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_box.add_child(b)
		_buttons.append(b)
	_next_btn.visible = false
	_locked = false
	say("규칙을 찾아 물음표 칸에 올 것을 골라요.")


func _pick(i: int) -> void:
	if _locked or done or _idx >= _rounds.size():
		return
	_locked = true
	var r: Dictionary = _rounds[_idx]
	var ok: bool = i == int(r["answer"])
	if ok:
		_score += 1
	show_feedback(ok, ("정답! " if ok else "아깝다! 정답: %s. " % str(r["value"])) + String(r["rule"]))
	_rule_lbl.text = "규칙: " + String(r["rule"])
	for j in _buttons.size():
		var b: Button = _buttons[j]
		b.disabled = true
		if j == int(r["answer"]):
			b.add_theme_stylebox_override("disabled", UiTheme.box(UiTheme.c("success"), UiTheme.c("success"), 14))
	_next_btn.visible = true


func _next() -> void:
	if done:
		return
	_idx += 1
	_show_round()


func auto_play_for_test() -> void:
	var guard := 0
	while not done and guard < 100:
		guard += 1
		_pick(int(_rounds[_idx]["answer"]))
		_next()
