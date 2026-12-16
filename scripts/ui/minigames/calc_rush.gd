extends MinigameBase
## 연산 레이스: 계산 결과를 골라 자동차를 결승선까지 달리게 한다.
## 1~2학년: 20까지의 덧셈·뺄셈 / 3~4학년: 두 자리 덧셈·뺄셈, 곱셈구구
## 5~6학년: (두 자리)×(한 자리), 나누어떨어지는 나눗셈, 혼합 계산
## 시간 제한은 설정에서 켜져 있을 때만 쓴다(꺼져 있으면 천천히 풀 수 있다).

const ROUNDS := 10
const TIME_LIMIT := {1: 120.0, 2: 100.0, 3: 90.0}

var _rounds: Array = []
var _idx := 0
var _score := 0
var _locked := false
var _time_left := 0.0
var _timed := false

var _progress_lbl: Label
var _timer_bar: ProgressBar
var _track: Control
var _prompt: Label
var _grid: GridContainer
var _buttons: Array = []
var _next_btn: Button


func _build() -> void:
	_make_rounds()
	var m := MarginContainer.new()
	m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + side, 16)
	add_child(m)
	var v := UiTheme.vbox(12)
	m.add_child(v)

	var head := UiTheme.hbox(12)
	head.add_child(UiTheme.label("알맞은 답을 골라 자동차를 달리게 해요!", 0, "ink", "bold"))
	head.add_child(UiTheme.spacer())
	_progress_lbl = UiTheme.label("", 0, "ink_soft")
	head.add_child(_progress_lbl)
	v.add_child(head)

	_timed = has_time_limit()
	if _timed:
		_time_left = TIME_LIMIT[band]
		_timer_bar = UiTheme.progress(_time_left, _time_left)
		_timer_bar.custom_minimum_size = Vector2(0, 14)
		v.add_child(_timer_bar)

	_track = Control.new()
	_track.custom_minimum_size = Vector2(0, 70)
	_track.draw.connect(_draw_track)
	v.add_child(_track)

	var card := UiTheme.card("bg2", 18)
	# 제목 글꼴(Jua)에는 ×·÷ 글리프가 없어서 나눔고딕 굵게를 쓴다.
	_prompt = UiTheme.label("", 24, "ink", "bold")
	_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	card.add_child(_prompt)
	v.add_child(card)

	_grid = GridContainer.new()
	_grid.columns = 4
	_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_child(_grid)
	for i in 4:
		var b := UiTheme.button("", _pick.bind(i), 8)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size.y = max(64, UiTheme.min_button_height())
		_grid.add_child(b)
		_buttons.append(b)

	var foot := UiTheme.hbox(12)
	foot.add_child(make_feedback_label())
	_feedback.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_next_btn = UiTheme.button("다음 ▶", _next)
	_next_btn.visible = false
	foot.add_child(_next_btn)
	v.add_child(foot)
	_show_round()


func _process(delta: float) -> void:
	if not _timed or done:
		return
	_time_left -= delta
	if _timer_bar:
		_timer_bar.value = max(_time_left, 0.0)
	if _time_left <= 0.0:
		show_feedback(true, "시간 끝! %d문제를 맞혔어요." % _score)
		finish(_score, ROUNDS)


func _make_rounds() -> void:
	_rounds.clear()
	var seen := {}
	var guard := 0
	while _rounds.size() < ROUNDS and guard < 500:
		guard += 1
		var r := _make_one()
		if seen.has(r["text"]):
			continue
		seen[r["text"]] = true
		_rounds.append(r)


func _make_one() -> Dictionary:
	var a := 0
	var b := 0
	var text := ""
	var ans := 0
	match band:
		1:
			if rng.randf() < 0.5:
				a = rng.randi_range(1, 10)
				b = rng.randi_range(1, 10)
				text = "%d + %d" % [a, b]
				ans = a + b
			else:
				a = rng.randi_range(5, 20)
				b = rng.randi_range(1, a)
				text = "%d - %d" % [a, b]
				ans = a - b
		2:
			var k := rng.randi_range(0, 2)
			if k == 0:
				a = rng.randi_range(12, 69)
				b = rng.randi_range(11, 99 - a)
				text = "%d + %d" % [a, b]
				ans = a + b
			elif k == 1:
				a = rng.randi_range(30, 99)
				b = rng.randi_range(11, a - 5)
				text = "%d - %d" % [a, b]
				ans = a - b
			else:
				a = rng.randi_range(2, 9)
				b = rng.randi_range(2, 9)
				text = "%d × %d" % [a, b]
				ans = a * b
		_:
			var k3 := rng.randi_range(0, 2)
			if k3 == 0:
				a = rng.randi_range(12, 49)
				b = rng.randi_range(2, 9)
				text = "%d × %d" % [a, b]
				ans = a * b
			elif k3 == 1:
				b = rng.randi_range(2, 9)
				ans = rng.randi_range(3, 15)
				a = b * ans
				text = "%d ÷ %d" % [a, b]
			else:
				# 곱셈을 먼저 계산하는 혼합 계산
				a = rng.randi_range(2, 20)
				b = rng.randi_range(2, 9)
				var c := rng.randi_range(2, 9)
				text = "%d + %d × %d" % [a, b, c]
				ans = a + b * c
	var choices := [ans]
	var guard := 0
	while choices.size() < 4 and guard < 100:
		guard += 1
		var off := rng.randi_range(-10, 10) if band > 1 else rng.randi_range(-3, 3)
		var cand: int = ans + off
		if off == 0 or cand < 0 or cand in choices:
			continue
		choices.append(cand)
	var n := 1
	while choices.size() < 4:
		if not (ans + n) in choices:
			choices.append(ans + n)
		n += 1
	choices.shuffle()
	return {"text": text, "choices": choices, "answer": choices.find(ans), "value": ans}


func _show_round() -> void:
	if _idx >= _rounds.size():
		finish(_score, ROUNDS)
		return
	var r: Dictionary = _rounds[_idx]
	_progress_lbl.text = "%d / %d   맞힌 수 %d" % [_idx + 1, ROUNDS, _score]
	_prompt.text = "%s = ?" % r["text"]
	for i in 4:
		var b: Button = _buttons[i]
		b.text = str(r["choices"][i])
		b.disabled = false
		b.remove_theme_stylebox_override("disabled")
	_next_btn.visible = false
	_locked = false
	_track.queue_redraw()
	say(String(r["text"]).replace("×", "곱하기").replace("÷", "나누기").replace("+", "더하기").replace("-", "빼기"))


func _pick(i: int) -> void:
	if _locked or done or _idx >= _rounds.size():
		return
	_locked = true
	var r: Dictionary = _rounds[_idx]
	var ok: bool = i == int(r["answer"])
	if ok:
		_score += 1
		show_feedback(true, "정답! 자동차가 앞으로 달려요.")
	else:
		show_feedback(false, "아깝다! 정답: %d" % int(r["value"]))
	for j in 4:
		var b: Button = _buttons[j]
		b.disabled = true
		if j == int(r["answer"]):
			b.add_theme_stylebox_override("disabled", UiTheme.box(UiTheme.c("success"), UiTheme.c("success"), 14))
	_track.queue_redraw()
	_next_btn.visible = true
	_next_btn.grab_focus()


func _next() -> void:
	if done:
		return
	_idx += 1
	_show_round()


func _draw_track() -> void:
	var w := _track.size.x
	var y := _track.size.y * 0.6
	_track.draw_line(Vector2(10, y + 18), Vector2(w - 10, y + 18), UiTheme.c("ink_soft"), 4)
	for i in ROUNDS + 1:
		var x := 10 + (w - 60) * float(i) / ROUNDS
		_track.draw_line(Vector2(x, y + 12), Vector2(x, y + 24), UiTheme.c("ink_soft"), 2)
	# 결승 깃발
	_track.draw_rect(Rect2(w - 40, y - 28, 6, 46), UiTheme.c("ink"))
	_track.draw_rect(Rect2(w - 34, y - 28, 24, 16), UiTheme.c("warn"))
	# 자동차: 맞힌 수만큼 전진
	var cx := 10 + (w - 60) * float(_score) / ROUNDS
	_track.draw_rect(Rect2(cx, y - 8, 44, 18), UiTheme.c("primary"))
	_track.draw_rect(Rect2(cx + 10, y - 20, 22, 14), UiTheme.c("primary").lightened(0.3))
	_track.draw_circle(Vector2(cx + 10, y + 12), 6, UiTheme.c("ink"))
	_track.draw_circle(Vector2(cx + 34, y + 12), 6, UiTheme.c("ink"))


func auto_play_for_test() -> void:
	_timed = false
	var guard := 0
	while not done and guard < 100:
		guard += 1
		_pick(int(_rounds[_idx]["answer"]))
		_next()
