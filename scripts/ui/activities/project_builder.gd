extends MinigameBase
## 프로젝트 만들기 활동 (확장 E4). 라운드는 프로젝트 콘텐츠(activity.rounds)에서 온다.
## - order: 카드를 차례대로 누른다. 틀린 카드를 누르면 놓이지 않고 힌트만 보여 준다.
## - choose: 보기 중 하나를 고른다. 틀리면 정답과 설명을 보여 준다.
## 점수 = 한 번도 틀리지 않은 라운드 수. 프로젝트는 끝까지 하면 다음 단계로 간다(점수 문턱 없음).
## 보상은 여기서 주지 않는다(프로젝트를 끝낼 때 한 번만, Projects가 준다).

var _rounds: Array = []
var _idx := 0
var _score := 0
var _miss := false
var _locked := false
var _placed: Array = []      # order: 놓인 카드 글자
var _shuffled: Array = []    # order: 화면에 보이는 카드 순서
var _progress_lbl: Label
var _title_lbl: Label
var _prompt_lbl: Label
var _placed_row: HFlowContainer
var _box: HFlowContainer
var _buttons: Array = []
var _next_btn: Button


func _build() -> void:
	_rounds = Array(info.get("rounds", [])).duplicate(true)
	var m := MarginContainer.new()
	m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + side, 16)
	add_child(m)
	var v := UiTheme.vbox(12)
	m.add_child(v)
	var head := UiTheme.hbox()
	_title_lbl = UiTheme.label("", 2, "ink", "bold")
	head.add_child(_title_lbl)
	head.add_child(UiTheme.spacer())
	_progress_lbl = UiTheme.label("", 0, "ink_soft")
	head.add_child(_progress_lbl)
	v.add_child(head)
	_prompt_lbl = UiTheme.label("", 0, "ink")
	_prompt_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(_prompt_lbl)
	var track := UiTheme.card("bg2", 12)
	track.custom_minimum_size = Vector2(0, 92)
	_placed_row = HFlowContainer.new()
	_placed_row.add_theme_constant_override("h_separation", 8)
	_placed_row.add_theme_constant_override("v_separation", 8)
	track.add_child(_placed_row)
	v.add_child(track)
	_box = HFlowContainer.new()
	_box.add_theme_constant_override("h_separation", 12)
	_box.add_theme_constant_override("v_separation", 12)
	_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(_box)
	var foot := UiTheme.hbox()
	foot.add_child(make_feedback_label())
	_feedback.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_feedback.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_next_btn = UiTheme.button("다음 ▶", _next)
	_next_btn.visible = false
	foot.add_child(_next_btn)
	v.add_child(foot)
	_show_round()


func round_count() -> int:
	return _rounds.size()


func current_round() -> Dictionary:
	return _rounds[_idx] if _idx < _rounds.size() else {}


func score() -> int:
	return _score


func _chip(text: String, color: Color, ink: Color) -> PanelContainer:
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", UiTheme.box(color, color.darkened(0.3), 10, 2, 8))
	var l := UiTheme.label(text, 0, "ink", "bold")
	l.add_theme_color_override("font_color", ink)
	pc.add_child(l)
	return pc


func _show_round() -> void:
	if _idx >= _rounds.size():
		finish(_score, _rounds.size())
		return
	var r: Dictionary = _rounds[_idx]
	_miss = false
	_locked = false
	_placed.clear()
	_title_lbl.text = String(r.get("title", ""))
	_prompt_lbl.text = String(r.get("prompt", ""))
	_progress_lbl.text = "%d / %d   한 번에 맞힌 수 %d" % [_idx + 1, _rounds.size(), _score]
	if _feedback:
		_feedback.text = ""
	_next_btn.visible = false
	UiTheme.clear(_placed_row)
	UiTheme.clear(_box)
	_buttons.clear()
	if String(r.get("kind", "")) == "order":
		_placed_row.get_parent().visible = true
		_placed_row.add_child(UiTheme.label("차례:", 0, "ink_soft"))
		_shuffled = Array(r["cards"]).duplicate()
		var guard := 0
		while _shuffled == Array(r["cards"]) and guard < 20:
			guard += 1
			_shuffle(_shuffled)
		for i in _shuffled.size():
			var b := UiTheme.button(String(_shuffled[i]), _tap_card.bind(i), 2)
			b.custom_minimum_size = Vector2(200, 64)
			_box.add_child(b)
			_buttons.append(b)
	else:
		_placed_row.get_parent().visible = false
		var opts: Array = r.get("options", [])
		for i in opts.size():
			var b := UiTheme.button(String(opts[i]), _pick.bind(i), 2)
			b.custom_minimum_size = Vector2(250, 72)
			_box.add_child(b)
			_buttons.append(b)
	say(String(r.get("prompt", "")))


func _shuffle(arr: Array) -> void:
	for i in range(arr.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var t = arr[i]
		arr[i] = arr[j]
		arr[j] = t


## order: 화면의 i번째 카드를 누른다.
func _tap_card(i: int) -> void:
	if _locked or done or _idx >= _rounds.size():
		return
	var r: Dictionary = _rounds[_idx]
	var cards: Array = r["cards"]
	if i < 0 or i >= _shuffled.size() or String(_shuffled[i]) in _placed:
		return
	var want := String(cards[_placed.size()])
	if String(_shuffled[i]) != want:
		_miss = true
		show_feedback(false, "그 카드는 아직이에요. %d번째에 올 것을 생각해 봐요." % (_placed.size() + 1))
		return
	_placed.append(want)
	_buttons[i].disabled = true
	_placed_row.add_child(_chip("%d. %s" % [_placed.size(), want], UiTheme.c("accent"), Color("#2B2B3A")))
	Audio.play_sfx("click")
	if _placed.size() >= cards.size():
		_round_done(true)


## order: 카드 글자로 누른다(테스트·자동 진행용).
func tap_card_text(text: String) -> void:
	_tap_card(_shuffled.find(text))


## choose: i번째 보기를 고른다.
func _pick(i: int) -> void:
	if _locked or done or _idx >= _rounds.size():
		return
	var r: Dictionary = _rounds[_idx]
	var ok := i == int(r.get("answer", -1))
	if not ok:
		_miss = true
	for j in _buttons.size():
		var b: Button = _buttons[j]
		b.disabled = true
		if j == int(r.get("answer", -1)):
			b.add_theme_stylebox_override("disabled", UiTheme.box(UiTheme.c("success"), UiTheme.c("success"), 14))
	_round_done(ok)


func pick(i: int) -> void:
	_pick(i)


func _round_done(ok: bool) -> void:
	_locked = true
	if not _miss:
		_score += 1
	var r: Dictionary = _rounds[_idx]
	var note := String(r.get("note", ""))
	if String(r.get("kind", "")) == "choose" and not ok:
		show_feedback(false, "정답은 '%s'예요. %s" % [String(r["options"][int(r["answer"])]), note])
	else:
		show_feedback(true, ("완성! " if String(r.get("kind", "")) == "order" else "정답! ") + note)
	_next_btn.visible = true


func _next() -> void:
	if done or not _locked:
		return
	_idx += 1
	_show_round()


func next_round() -> void:
	_next()


func auto_play_for_test() -> void:
	var guard := 0
	while not done and guard < 200:
		guard += 1
		var r := current_round()
		if r.is_empty():
			break
		if String(r.get("kind", "")) == "order":
			for c in r["cards"]:
				tap_card_text(String(c))
		else:
			_pick(int(r.get("answer", 0)))
		_next()
