extends MinigameBase
## 연표 맞추기: 카드를 일어난 차례대로 누른다. 한 번도 틀리지 않고 끝내면 그 라운드 점수.
## 1~2학년: 하루 일과·계절·한살이처럼 시간 순서 익히기(4~5장)
## 3~4학년: 우리 역사 사건 3장, 연도를 보여 준다(기원전 개념)
## 5~6학년: 우리 역사 사건 4장, 연도는 놓은 뒤에 보여 준다
## 연도: 고조선 건국은 삼국유사에 전해지는 해(기원전 2333년). 나머지는 교과서에 실린 연도.

const ROUNDS := 6

const SEQ1 := [
	["하루 일과", ["아침에 일어나요", "학교에 가요", "점심을 먹어요", "잠자리에 들어요"]],
	["계절", ["봄", "여름", "가을", "겨울"]],
	["나비의 한살이", ["알", "애벌레", "번데기", "나비"]],
	["개구리의 한살이", ["알", "올챙이", "뒷다리가 나온 올챙이", "개구리"]],
	["식물이 자라는 차례", ["씨앗", "싹", "잎과 줄기", "꽃", "열매"]],
	["사람이 자라는 차례", ["아기", "어린이", "청소년", "어른"]],
]

# [사건, 연도(기원전은 음수), 연도 글자, 최소 학년군]
const EVENTS := [
	["고조선 건국", -2333, "기원전 2333년(전해지는 해)", 2],
	["고구려 건국", -37, "기원전 37년", 2],
	["백제 건국", -18, "기원전 18년", 3],
	["신라의 삼국 통일", 676, "676년", 2],
	["발해 건국", 698, "698년", 3],
	["고려 건국", 918, "918년", 2],
	["조선 건국", 1392, "1392년", 2],
	["훈민정음 반포", 1446, "1446년", 2],
	["임진왜란", 1592, "1592년", 2],
	["3·1 운동", 1919, "1919년", 3],
	["광복", 1945, "1945년", 2],
	["대한민국 정부 수립", 1948, "1948년", 3],
	["6·25 전쟁 시작", 1950, "1950년", 3],
	["서울 올림픽", 1988, "1988년", 3],
]

var _rounds: Array = []
var _idx := 0
var _score := 0
var _placed := 0
var _mistake := false
var _progress_lbl: Label
var _title_lbl: Label
var _placed_row: HBoxContainer
var _cards_row: HFlowContainer
var _next_btn: Button
var _card_buttons: Array = []


func _build() -> void:
	_make_rounds()
	var m := MarginContainer.new()
	m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + side, 16)
	add_child(m)
	var v := UiTheme.vbox(14)
	m.add_child(v)
	var head := UiTheme.hbox()
	head.add_child(UiTheme.label("먼저 일어난 일부터 차례대로 카드를 눌러요.", 0, "ink", "bold"))
	head.add_child(UiTheme.spacer())
	_progress_lbl = UiTheme.label("", 0, "ink_soft")
	head.add_child(_progress_lbl)
	v.add_child(head)
	_title_lbl = UiTheme.label("", 4, "ink", "bold")
	v.add_child(_title_lbl)
	var line := UiTheme.card("bg2", 12)
	line.custom_minimum_size = Vector2(0, 120)
	_placed_row = UiTheme.hbox(8)
	line.add_child(_placed_row)
	v.add_child(UiTheme.label("연표 (먼저 → 나중)", -2, "ink_soft"))
	v.add_child(line)
	_cards_row = HFlowContainer.new()
	_cards_row.add_theme_constant_override("h_separation", 10)
	_cards_row.add_theme_constant_override("v_separation", 10)
	v.add_child(_cards_row)
	var foot := UiTheme.hbox()
	foot.add_child(make_feedback_label())
	_feedback.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_feedback.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_next_btn = UiTheme.button("다음 ▶", _next)
	_next_btn.visible = false
	foot.add_child(_next_btn)
	v.add_child(foot)
	_show_round()


func _make_rounds() -> void:
	if band == 1:
		var seqs: Array = SEQ1.duplicate()
		seqs.shuffle()
		for s in seqs.slice(0, ROUNDS):
			var items: Array = []
			for k in s[1].size():
				items.append({"text": String(s[1][k]), "order": k, "year": ""})
			_rounds.append({"title": String(s[0]), "items": items})
		return
	var pool: Array = []
	for e in EVENTS:
		if int(e[3]) <= band:
			pool.append(e)
	var per := 3 if band == 2 else 4
	for r in ROUNDS:
		var p: Array = pool.duplicate()
		p.shuffle()
		var chosen: Array = p.slice(0, per)
		chosen.sort_custom(func(a, b): return int(a[1]) < int(b[1]))
		var items2: Array = []
		for k in chosen.size():
			items2.append({"text": String(chosen[k][0]), "order": k, "year": String(chosen[k][2])})
		_rounds.append({"title": "우리 역사 연표", "items": items2})


func _card_text(item: Dictionary, placed: bool) -> String:
	var y := String(item["year"])
	if y == "":
		return String(item["text"])
	if band == 2 or placed:
		return "%s\n%s" % [item["text"], y]
	return String(item["text"])


func _show_round() -> void:
	if _idx >= _rounds.size():
		finish(_score, _rounds.size())
		return
	var r: Dictionary = _rounds[_idx]
	_progress_lbl.text = "%d / %d   맞힌 수 %d" % [_idx + 1, _rounds.size(), _score]
	_title_lbl.text = String(r["title"])
	_placed = 0
	_mistake = false
	UiTheme.clear(_placed_row)
	UiTheme.clear(_cards_row)
	_card_buttons.clear()
	var items: Array = r["items"].duplicate()
	items.shuffle()
	for it in items:
		var b := UiTheme.ghost_button(_card_text(it, false), _tap.bind(int(it["order"])), 0)
		b.custom_minimum_size = Vector2(180, 76)
		_cards_row.add_child(b)
		_card_buttons.append({"button": b, "order": int(it["order"])})
	_feedback.text = ""
	_next_btn.visible = false
	say("먼저 일어난 일부터 차례대로 눌러요.")


func _tap(order: int) -> void:
	if done or _idx >= _rounds.size():
		return
	var r: Dictionary = _rounds[_idx]
	var items: Array = r["items"]
	if _placed >= items.size():
		return
	if order != _placed:
		_mistake = true
		show_feedback(false, "그보다 먼저 일어난 일이 있어요. 다시 골라 봐요.")
		return
	var item: Dictionary = items[order]
	for entry in _card_buttons:
		if int(entry["order"]) == order:
			var b: Button = entry["button"]
			b.visible = false
	var placed := UiTheme.card("bg", 8)
	var l := UiTheme.label(_card_text(item, true), -2)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.custom_minimum_size = Vector2(120, 0)
	placed.add_child(l)
	placed.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if _placed > 0:
		_placed_row.add_child(UiTheme.label("→", 2, "ink_soft", "bold"))
	_placed_row.add_child(placed)
	_placed += 1
	if _placed >= items.size():
		if not _mistake:
			_score += 1
			show_feedback(true, "완벽해요! 차례를 모두 맞혔어요.")
		else:
			show_feedback(true, "완성! 다음에는 한 번에 맞혀 봐요.")
		_next_btn.visible = true
	else:
		Audio.play_sfx("pop")


func _next() -> void:
	if done:
		return
	_idx += 1
	_show_round()


func auto_play_for_test() -> void:
	var guard := 0
	while not done and guard < 200:
		guard += 1
		var r: Dictionary = _rounds[_idx]
		for k in r["items"].size():
			_tap(k)
		_next()
