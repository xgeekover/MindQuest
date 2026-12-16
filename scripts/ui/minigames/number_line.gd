extends MinigameBase
## 수직선 점프: 개구리가 앉은 눈금이 나타내는 수를 고른다.
## 1~2학년: 0~10(1칸 = 1), 0~20(1칸 = 2)
## 3~4학년: 0~100(1칸 = 10), 0~1000(1칸 = 100), 0~1을 똑같이 나눈 분수
## 5~6학년: 0~1(1칸 = 0.1) 소수, 1~2를 똑같이 나눈 분수, 0~10(1칸 = 0.5)

const ROUNDS := 8

var _rounds: Array = []
var _idx := 0
var _score := 0
var _locked := false
var _progress_lbl: Label
var _canvas: Control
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
	head.add_child(UiTheme.label("개구리가 앉은 곳은 어떤 수일까요? 작은 눈금 한 칸의 크기를 먼저 알아봐요.", 0, "ink", "bold"))
	head.get_child(0).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_progress_lbl = UiTheme.label("", 0, "ink_soft")
	head.add_child(_progress_lbl)
	v.add_child(head)
	var card := UiTheme.card("bg2", 8)
	_canvas = Control.new()
	_canvas.custom_minimum_size = Vector2(0, 200)
	_canvas.draw.connect(_draw_line)
	card.add_child(_canvas)
	v.add_child(card)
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


## 눈금 정보: start, parts(칸 수), labels(눈금 번호 -> 글자), pos(정답 눈금), text(정답 글자), wrong(오답 후보)
func _make_round(i: int) -> Dictionary:
	var kind := rng.randi_range(0, 2) if band > 1 else rng.randi_range(0, 1)
	var parts := 10
	var pos := 0
	var labels := {}
	var answer := ""
	var wrong: Array = []
	var step_text := ""
	match band:
		1:
			if kind == 0:
				parts = 10
				labels = {0: "0", 5: "5", 10: "10"}
				pos = _pick_pos(parts, [0, 5, 10])
				answer = str(pos)
				wrong = [str(pos - 1), str(pos + 1), str(10 - pos), str(pos + 2)]
				step_text = "작은 눈금 한 칸은 1이에요."
			else:
				parts = 10
				labels = {0: "0", 5: "10", 10: "20"}
				pos = _pick_pos(parts, [0, 5, 10])
				answer = str(pos * 2)
				wrong = [str(pos), str(pos * 2 - 2), str(pos * 2 + 2), str(pos + 10)]
				step_text = "작은 눈금 한 칸은 2예요."
		2:
			if kind == 0:
				parts = 10
				labels = {0: "0", 5: "50", 10: "100"}
				pos = _pick_pos(parts, [0, 5, 10])
				answer = str(pos * 10)
				wrong = [str(pos), str(pos * 10 - 10), str(pos * 10 + 10), str(pos * 5)]
				step_text = "작은 눈금 한 칸은 10이에요."
			elif kind == 1:
				parts = 10
				labels = {0: "0", 10: "1000"}
				pos = _pick_pos(parts, [0, 10])
				answer = str(pos * 100)
				wrong = [str(pos * 10), str(pos * 100 - 100), str(pos * 100 + 100), str(pos * 1000)]
				step_text = "0부터 1000까지 10칸이니 한 칸은 100이에요."
			else:
				parts = [3, 4, 5][rng.randi_range(0, 2)]
				labels = {0: "0", parts: "1"}
				pos = _pick_pos(parts, [0, parts])
				answer = "%d/%d" % [pos, parts]
				wrong = ["%d/%d" % [parts - pos, parts] if parts - pos != pos else "%d/%d" % [pos, parts + 1],
					"%d/%d" % [pos + 1, parts] if pos + 1 < parts else "%d/%d" % [pos - 1, parts],
					"%d/%d" % [parts, pos] if pos > 1 else "%d/%d" % [pos, parts + 2],
					"%d/%d" % [pos, parts + 1]]
				step_text = "0과 1 사이를 똑같이 %d칸으로 나눴어요. 한 칸은 1/%d이에요." % [parts, parts]
		_:
			if kind == 0:
				parts = 10
				labels = {0: "0", 10: "1"}
				pos = _pick_pos(parts, [0, 10])
				answer = "0.%d" % pos
				wrong = ["0.%d" % (pos - 1 if pos > 1 else pos + 2), "0.%d" % (pos + 1 if pos < 9 else pos - 2), str(pos), "0.0%d" % pos]
				step_text = "0과 1 사이를 10칸으로 나눴으니 한 칸은 0.1이에요."
			elif kind == 1:
				parts = [4, 5, 8][rng.randi_range(0, 2)]
				labels = {0: "1", parts: "2"}
				pos = _pick_pos(parts, [0, parts])
				answer = "1과 %d/%d" % [pos, parts]
				wrong = ["%d/%d" % [pos, parts], "1과 %d/%d" % [parts - pos, parts] if parts - pos != pos else "1과 %d/%d" % [pos, parts * 2],
					"2와 %d/%d" % [pos, parts], "1과 1/%d" % (parts + 1)]
				step_text = "1과 2 사이를 똑같이 %d칸으로 나눴어요." % parts
			else:
				parts = 20
				labels = {0: "0", 10: "5", 20: "10"}
				pos = _pick_pos(parts, [0, 10, 20])
				answer = _fmt_half(pos)
				wrong = [_fmt_half(pos + 1), _fmt_half(pos - 1), str(pos), _fmt_half(pos + 2)]
				step_text = "0부터 5까지 10칸이니 한 칸은 0.5예요."
	var choices: Array = [answer]
	for w in wrong:
		if choices.size() >= 4:
			break
		if not w in choices and not String(w).begins_with("-"):
			choices.append(w)
	var extra := 3
	while choices.size() < 4:
		var filler := str(pos + extra)
		if not filler in choices:
			choices.append(filler)
		extra += 1
	choices.shuffle()
	return {"parts": parts, "labels": labels, "pos": pos, "choices": choices, "answer": choices.find(answer),
		"value": answer, "step": step_text}


func _fmt_half(half_steps: int) -> String:
	if half_steps % 2 == 0:
		return str(half_steps / 2)
	return "%d.5" % (half_steps / 2)


func _pick_pos(parts: int, exclude: Array) -> int:
	var p := rng.randi_range(1, parts - 1)
	var guard := 0
	while p in exclude and guard < 50:
		guard += 1
		p = rng.randi_range(1, parts - 1)
	return p


func _show_round() -> void:
	if _idx >= _rounds.size():
		finish(_score, ROUNDS)
		return
	var r: Dictionary = _rounds[_idx]
	_progress_lbl.text = "%d / %d   맞힌 수 %d" % [_idx + 1, ROUNDS, _score]
	UiTheme.clear(_box)
	_buttons.clear()
	for i in r["choices"].size():
		var b := UiTheme.button(String(r["choices"][i]), _pick.bind(i), 6)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_box.add_child(b)
		_buttons.append(b)
	_next_btn.visible = false
	_locked = false
	_canvas.queue_redraw()
	say("개구리가 앉은 곳은 어떤 수일까요?")


func _pick(i: int) -> void:
	if _locked or done or _idx >= _rounds.size():
		return
	_locked = true
	var r: Dictionary = _rounds[_idx]
	var ok: bool = i == int(r["answer"])
	if ok:
		_score += 1
	show_feedback(ok, ("정답! " if ok else "아깝다! 정답: %s. " % String(r["value"])) + String(r["step"]))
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


func _draw_line() -> void:
	if _idx >= _rounds.size():
		return
	var r: Dictionary = _rounds[_idx]
	var parts: int = r["parts"]
	var left := 50.0
	var right := _canvas.size.x - 50.0
	var y := _canvas.size.y * 0.62
	var ink := UiTheme.c("ink")
	var f := UiTheme.font("bold")
	var fs := UiTheme.body_size() + 2
	_canvas.draw_line(Vector2(left - 20, y), Vector2(right + 20, y), ink, 4)
	_canvas.draw_colored_polygon(PackedVector2Array([Vector2(right + 30, y), Vector2(right + 16, y - 8), Vector2(right + 16, y + 8)]), ink)
	var labels: Dictionary = r["labels"]
	for k in parts + 1:
		var x := left + (right - left) * float(k) / parts
		var big := labels.has(k)
		_canvas.draw_line(Vector2(x, y - (16 if big else 10)), Vector2(x, y + (16 if big else 10)), ink, 3 if big else 2)
		if big:
			var t := String(labels[k])
			var w := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
			_canvas.draw_string(f, Vector2(x - w / 2, y + 46), t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, ink)
	# 개구리(초록 원 + 눈)
	var fx := left + (right - left) * float(r["pos"]) / parts
	var body := Vector2(fx, y - 44)
	var green := Color("#2e9b57")
	_canvas.draw_circle(body, 22, green)
	_canvas.draw_circle(body + Vector2(-9, -16), 8, green)
	_canvas.draw_circle(body + Vector2(9, -16), 8, green)
	_canvas.draw_circle(body + Vector2(-9, -16), 4, Color.WHITE)
	_canvas.draw_circle(body + Vector2(9, -16), 4, Color.WHITE)
	_canvas.draw_circle(body + Vector2(-9, -16), 2, Color.BLACK)
	_canvas.draw_circle(body + Vector2(9, -16), 2, Color.BLACK)
	_canvas.draw_colored_polygon(PackedVector2Array([Vector2(fx, y - 4), Vector2(fx - 8, y - 20), Vector2(fx + 8, y - 20)]), UiTheme.c("warn"))


func auto_play_for_test() -> void:
	var guard := 0
	while not done and guard < 100:
		guard += 1
		_pick(int(_rounds[_idx]["answer"]))
		_next()
