extends MinigameBase
## 낱말 조각 맞추기: 뜻 풀이를 읽고 글자 조각을 차례로 눌러 낱말을 만든다.
## 1~2학년: 두 글자 낱말(조각 4개) / 3~4학년: 세 글자 낱말(조각 6개)
## 5~6학년: 네 글자 사자성어·낱말(조각 8개)
## 조각을 잘못 눌렀으면 "한 글자 지우기"로 고칠 수 있다. 다 채우면 채점한다.

const ROUNDS := 6

const WORDS := {
	1: [
		["사과", "빨갛고 둥근 과일이에요."], ["나비", "꽃을 찾아 날아다니는 곤충이에요."],
		["기차", "철길 위를 달리는 탈것이에요."], ["우유", "소에게서 얻는 하얀 마실 것이에요."],
		["바다", "짠물이 넓게 펼쳐진 곳이에요."], ["연필", "글씨를 쓰는 도구예요."],
		["시계", "시각을 알려 주는 물건이에요."], ["오리", "꽥꽥 우는 물새예요."],
	],
	2: [
		["무지개", "비가 그친 뒤 하늘에 뜨는 여러 빛깔의 띠예요."], ["도서관", "책을 빌려 읽을 수 있는 곳이에요."],
		["자전거", "두 바퀴를 발로 굴려서 타는 탈것이에요."], ["고구마", "땅속에서 자라는 달콤한 뿌리채소예요."],
		["소방관", "불을 끄고 사람을 구하는 일을 해요."], ["지우개", "연필로 쓴 글씨를 지우는 물건이에요."],
		["운동장", "학교에서 뛰어노는 넓은 곳이에요."], ["냉장고", "음식을 차갑게 보관하는 기계예요."],
	],
	3: [
		["일석이조", "한 가지 일로 두 가지 이득을 보는 것을 뜻해요."], ["작심삼일", "굳게 먹은 마음이 사흘을 가지 못한다는 뜻이에요."],
		["동문서답", "묻는 말에 엉뚱한 대답을 하는 것이에요."], ["십중팔구", "열 가운데 여덟이나 아홉, 거의 대부분이라는 뜻이에요."],
		["이구동성", "여러 사람이 한목소리로 같은 말을 하는 것이에요."], ["우왕좌왕", "이리저리 왔다 갔다 하며 갈피를 잡지 못하는 모습이에요."],
		["해바라기", "해를 닮은 커다란 노란 꽃이에요."], ["대한민국", "우리나라의 이름이에요."],
	],
}

var _rounds: Array = []
var _idx := 0
var _score := 0
var _built: Array = []      # 누른 조각 번호
var _checked := false
var _progress_lbl: Label
var _hint_lbl: Label
var _slots_row: HBoxContainer
var _pieces_row: HFlowContainer
var _piece_buttons: Array = []
var _undo_btn: Button
var _next_btn: Button


func _build() -> void:
	var words: Array = WORDS[band].duplicate()
	words.shuffle()
	var all_syll: Array = []
	for w in WORDS[band]:
		for ch in String(w[0]):
			all_syll.append(ch)
	var extra: int = {1: 2, 2: 3, 3: 4}[band]
	for w in words.slice(0, ROUNDS):
		var word := String(w[0])
		var pieces: Array = []
		for ch in word:
			pieces.append(ch)
		var cands: Array = all_syll.duplicate()
		cands.shuffle()
		for s in cands:
			if pieces.size() >= word.length() + extra:
				break
			if not s in pieces:
				pieces.append(s)
		pieces.shuffle()
		_rounds.append({"word": word, "hint": String(w[1]), "pieces": pieces})

	var m := MarginContainer.new()
	m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + side, 16)
	add_child(m)
	var v := UiTheme.vbox(14)
	m.add_child(v)
	var head := UiTheme.hbox()
	head.add_child(UiTheme.label("뜻을 읽고 글자 조각을 차례대로 눌러 낱말을 만들어요.", 0, "ink", "bold"))
	head.add_child(UiTheme.spacer())
	_progress_lbl = UiTheme.label("", 0, "ink_soft")
	head.add_child(_progress_lbl)
	v.add_child(head)
	var hint_card := UiTheme.card("bg2", 16)
	_hint_lbl = UiTheme.label("", 4, "ink", "bold")
	hint_card.add_child(_hint_lbl)
	v.add_child(hint_card)
	_slots_row = UiTheme.hbox(10)
	_slots_row.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(_slots_row)
	_pieces_row = HFlowContainer.new()
	_pieces_row.alignment = FlowContainer.ALIGNMENT_CENTER
	_pieces_row.add_theme_constant_override("h_separation", 10)
	_pieces_row.add_theme_constant_override("v_separation", 10)
	v.add_child(_pieces_row)
	var foot := UiTheme.hbox()
	_undo_btn = UiTheme.ghost_button("한 글자 지우기", _undo)
	foot.add_child(_undo_btn)
	foot.add_child(make_feedback_label())
	_feedback.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_next_btn = UiTheme.button("다음 ▶", _next)
	_next_btn.visible = false
	foot.add_child(_next_btn)
	v.add_child(foot)
	_show_round()


func _show_round() -> void:
	if _idx >= _rounds.size():
		finish(_score, _rounds.size())
		return
	var r: Dictionary = _rounds[_idx]
	_progress_lbl.text = "%d / %d   맞힌 수 %d" % [_idx + 1, _rounds.size(), _score]
	_hint_lbl.text = "뜻: " + String(r["hint"])
	_built.clear()
	_checked = false
	UiTheme.clear(_pieces_row)
	_piece_buttons.clear()
	for i in r["pieces"].size():
		var b := UiTheme.button(String(r["pieces"][i]), _tap.bind(i), 12)
		b.custom_minimum_size = Vector2(76, 76)
		b.add_theme_font_override("font", UiTheme.font("title"))
		_pieces_row.add_child(b)
		_piece_buttons.append(b)
	_feedback.text = ""
	_next_btn.visible = false
	_undo_btn.disabled = false
	_refresh_slots()
	say(String(r["hint"]))


func _refresh_slots() -> void:
	UiTheme.clear(_slots_row)
	var r: Dictionary = _rounds[_idx]
	var word := String(r["word"])
	for k in word.length():
		var slot := PanelContainer.new()
		slot.add_theme_stylebox_override("panel", UiTheme.box(UiTheme.c("bg"), UiTheme.c("primary"), 12, 3, 4))
		slot.custom_minimum_size = Vector2(84, 84)
		var l := Label.new()
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		l.add_theme_font_override("font", UiTheme.font("title"))
		l.add_theme_font_size_override("font_size", UiTheme.body_size() + 18)
		l.add_theme_color_override("font_color", UiTheme.c("ink"))
		l.text = String(r["pieces"][_built[k]]) if k < _built.size() else ""
		slot.add_child(l)
		_slots_row.add_child(slot)
	for i in _piece_buttons.size():
		var b: Button = _piece_buttons[i]
		b.disabled = _checked or i in _built


func _tap(i: int) -> void:
	if done or _checked or _idx >= _rounds.size() or i in _built:
		return
	var r: Dictionary = _rounds[_idx]
	_built.append(i)
	Audio.play_sfx("pop")
	if _built.size() >= String(r["word"]).length():
		_check()
	_refresh_slots()


func _undo() -> void:
	if _checked or _built.is_empty():
		return
	_built.pop_back()
	_refresh_slots()


func _check() -> void:
	var r: Dictionary = _rounds[_idx]
	var made := ""
	for i in _built:
		made += String(r["pieces"][i])
	_checked = true
	_undo_btn.disabled = true
	if made == String(r["word"]):
		_score += 1
		show_feedback(true, "정답! '%s'" % made)
	else:
		show_feedback(false, "아깝다! 정답은 '%s'" % String(r["word"]))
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
		var r: Dictionary = _rounds[_idx]
		var pieces: Array = r["pieces"]
		for ch in String(r["word"]):
			for i in pieces.size():
				if String(pieces[i]) == ch and not i in _built:
					_tap(i)
					break
		_next()
