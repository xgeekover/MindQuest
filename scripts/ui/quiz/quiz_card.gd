class_name QuizCard
extends VBoxContainer
## 문제 하나를 보여 주고 답을 받는 카드(문제 글·그림·유형별 답 입력·힌트·정답 확인).
## 학습 세션 화면(QuizPanel)과 모험 모드의 문제 카드(EncounterCard)가 같이 쓴다.
## 채점은 하지 않는다. "정답 확인"을 누르면 submitted 신호로 답·연 힌트 수·걸린 시간을 넘긴다.
## 시간 제한이 없다(ADR-004). 걸린 시간은 기록용이다.
## 쓰는 법: QuizCard.new() → 옵션 설정 → setup(문항, 색) → 부모에 add_child.

signal submitted(answer, hints_shown: int, ms: int)

## 설정(setup 전에)
var suggest_hint := false          # 지난 답 뒤 적응형 규칙이 힌트를 권했는가
var submit_text := "정답 확인"
var hints_open := 0                # 처음부터 열어 둘 힌트 수(모험 다시 도전·문지기 도움)
var removed_choice := -1           # 보기 문항에서 미리 지워 둘 오답 보기 번호(모험 힌트 깃털), -1이면 없음

## 상태
var q: Dictionary = {}
var color := Color("#3B6FE0")
var answer = null
var hints_shown := 0               # 카드에서 연 힌트 수(처음부터 열어 둔 것 포함)
var hints_pressed := 0             # 그중 아이가 직접 누른 수
var extra_hints := 0               # X8: 힌트 목록 밖에서 받은 도움(블록 친구가 보기 지우기). 채점에만 더한다.
var started_ms := 0
var choice_buttons: Array[Button] = []
var submit_btn: Button
var hint_btn: Button
var number_edit: LineEdit
var _hint_box: VBoxContainer
var _answer_view: Label
var _order_pick: Array = []
var _match_left := ""
var _match_pairs := {}
var _done := false
## Y4: 문제 글 크기(본문보다). 고대비는 예전 테두리.
## Q1: 보기 카드 아래 턱은 모두 같은 중립색이다. 초록·주황은 정답·오답 표시에만 쓴다(3.3.0 검토 "색의 뜻이 겹침").
## 고른 카드는 채움색 + 노란 안쪽 테두리 + 글 앞 ✓. 키보드 포커스는 카드 바깥 고리(UiTheme)라 모양이 다르다.
const PROMPT_SIZE := 12
## Q4: 문제 글자 크기(글자 크기 보통·크게·아주 크게). 아주 크게는 크게(기본)의 1.4배 넘게.
const PROMPT_SIZES := [32, 36, 52]
const PICK_MARK := "✓ "


func _init() -> void:
	add_theme_constant_override("separation", 12)
	size_flags_vertical = Control.SIZE_EXPAND_FILL


func setup(question: Dictionary, accent_color: Color) -> QuizCard:
	q = question
	color = accent_color
	_build()
	return self


func _accent() -> Color:
	return color if not Settings.high_contrast else UiTheme.c("accent")


func _build() -> void:
	answer = null
	hints_shown = 0
	hints_pressed = 0
	_order_pick = []
	_match_left = ""
	_match_pairs = {}
	_done = false
	choice_buttons.clear()
	started_ms = Time.get_ticks_msec()
	# Y4: 문제는 가운데 큰 글자 카드(흰 바탕 + 아래 턱)
	var prompt_row := PanelContainer.new()
	prompt_row.name = "QuestionCard"
	var psb: StyleBoxFlat
	if Settings.high_contrast:
		psb = UiTheme.box(UiTheme.c("bg"), UiTheme.c("border"), 18, 3, 16)
	else:
		psb = UiTheme.lip_box(UiTheme.c("surface"), UiTheme.c("line"), 18, 4, 24)
		psb.content_margin_top = 16
		psb.content_margin_bottom = 20
	prompt_row.add_theme_stylebox_override("panel", psb)
	add_child(prompt_row)
	var prompt := UiTheme.label(String(q.get("prompt", "")), PROMPT_SIZE, "ink", "bold")
	prompt.add_theme_font_size_override("font_size", prompt_font_size())
	prompt.name = "QuestionText"
	prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prompt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	prompt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	prompt_row.add_child(prompt)
	var vraw = q.get("visual", {})
	var vis: Dictionary = vraw if typeof(vraw) == TYPE_DICTIONARY else {}   # Q7 fuzz: 사전이 아니면 그림 없음
	if not vis.is_empty():
		var vc := CenterContainer.new()
		add_child(vc)
		vc.add_child(QuizVisual.make(vis))
	# Q3: 듣기 문항(소리 높낮이·세기·빠르기·길이). 몇 번이든 다시 들을 수 있다.
	var aud = q.get("audio", {})
	if typeof(aud) == TYPE_DICTIONARY and not Array(aud.get("parts", [])).is_empty():
		var ac := CenterContainer.new()
		add_child(ac)
		var play := UiTheme.button("▶  소리 듣기", _play_audio.bind(aud), 4)
		play.name = "PlayAudio"
		play.custom_minimum_size = Vector2(260, 64)
		ac.add_child(play)
	var area := UiTheme.vbox(10)
	area.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(area)
	match String(q.get("type", "")):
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
	add_child(_hint_box)
	if suggest_hint:
		_hint_box.add_child(UiTheme.label("어렵다면 힌트를 써 봐요. 힌트를 봐도 괜찮아요!", -2, "success", "bold"))
	var bottom := UiTheme.hbox(12)
	add_child(bottom)
	var hints: Array = q.get("hints", [])
	hint_btn = UiTheme.ghost_button("힌트 보기 (0/%d)" % hints.size(), Callable())
	hint_btn.pressed.connect(func():
		hints_pressed += 1
		show_hint())
	bottom.add_child(hint_btn)
	bottom.add_child(UiTheme.spacer())
	submit_btn = UiTheme.color_button(submit_text, color, submit, 2)
	submit_btn.custom_minimum_size = Vector2(220, 64)
	submit_btn.disabled = true
	bottom.add_child(submit_btn)
	for i in mini(hints_open, hints.size()):
		show_hint(false)
	_refresh_hint_btn()
	if Tts.active():
		Tts.speak(speak_text())


func speak_text() -> String:
	var t := String(q.get("prompt", ""))
	if q.has("choices"):
		var parts := PackedStringArray()
		for i in q["choices"].size():
			if i == removed_choice:
				continue
			parts.append("%d번, %s" % [i + 1, q["choices"][i]])
		t += ". " + ". ".join(parts)
	return t


func show_hint(speak := true) -> void:
	var hints: Array = q.get("hints", [])
	if hints_shown >= hints.size():
		return
	var l := UiTheme.label("힌트 %d: %s" % [hints_shown + 1, hints[hints_shown]], -2, "ink")
	var card := UiTheme.card("bg2", 8)
	card.add_child(l)
	_hint_box.add_child(card)
	hints_shown += 1
	_refresh_hint_btn()
	if speak and Tts.active():
		Tts.speak(String(hints[hints_shown - 1]))


func _refresh_hint_btn() -> void:
	if hint_btn == null:
		return
	var hints: Array = q.get("hints", [])
	hint_btn.text = "힌트 보기 (%d/%d)" % [hints_shown, hints.size()]
	hint_btn.disabled = hints.is_empty() or hints_shown >= hints.size()


func set_answer(v) -> void:
	answer = v
	if submit_btn:
		submit_btn.disabled = v == null


func submit() -> void:
	if answer == null or _done:
		return
	_done = true
	submit_btn.disabled = true
	submitted.emit(answer, hints_shown + extra_hints, Time.get_ticks_msec() - started_ms)


func _on_text_submitted(_t: String) -> void:
	if answer != null:
		submit()


# ------------------------------------------------------------ 유형별 입력

func _build_choice(area: VBoxContainer) -> void:
	var choices: Array = q.get("choices", [])
	var grid := GridContainer.new()
	grid.name = "Choices"
	grid.columns = 2 if choices.size() > 3 else choices.size()
	# Q7(재검토 2회차): 보기가 길면(15자 넘음) 세 개짜리는 한 줄에 하나, 넓게 그려 낱말 중간에서 줄이 바뀌지 않게
	var longest := 0
	for c in choices:
		longest = maxi(longest, String(c).length())
	if longest > 14 and choices.size() <= 3:
		grid.columns = 1
	grid.add_theme_constant_override("h_separation", 16)
	grid.add_theme_constant_override("v_separation", 16)
	# Y4: 보기 카드 묶음을 가운데에(2×2 또는 한 줄)
	var gc := CenterContainer.new()
	area.add_child(gc)
	gc.add_child(grid)
	for i in choices.size():
		# Joon 2026-12-22: 보기 번호(1. 2. …)는 붙이지 않는다. 숫자 답(1. 3)과 번호가 섞여 헷갈린다. 보기 칸 색·자리로 구분.
		var b := UiTheme.ghost_button(String(choices[i]), pick_choice.bind(i), 6)
		b.set_meta("base_text", String(choices[i]))
		b.custom_minimum_size = Vector2(760 if grid.columns == 1 else (460 if grid.columns == 2 else 300), 88 if grid.columns != 1 else 72)
		# Q4: 1~2학년 그림 보기(choice_art). 그림은 글자 위에, 글자도 그대로 둔다.
		var tex := ChoiceArt.texture(choice_art_name(i))
		if tex != null:
			b.icon = tex
			b.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
			b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
			b.custom_minimum_size.y = 168
			b.set_meta("art", choice_art_name(i))
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_style_choice(b, i, false)
		if i == removed_choice:
			b.text = "(힌트 깃털이 지웠어요)"
			b.disabled = true
		grid.add_child(b)
		choice_buttons.append(b)


static func prompt_font_size() -> int:
	return int(PROMPT_SIZES[clampi(Settings.font_scale_index, 0, 2)])


## Q4: i번 보기 그림 이름(없으면 "")
func choice_art_name(i: int) -> String:
	var art = q.get("choice_art")
	if typeof(art) != TYPE_ARRAY or art.size() != Array(q.get("choices", [])).size() or i < 0 or i >= art.size():
		return ""
	return String(art[i]) if typeof(art[i]) == TYPE_STRING else ""


## X8: 보기 하나를 지운다(블록 친구 힌트). 고른 보기였으면 고르기를 푼다. 지웠으면 true.
func remove_choice(i: int, why: String = "친구가 지웠어요") -> bool:
	if i < 0 or i >= choice_buttons.size() or choice_buttons[i].disabled:
		return false
	var b := choice_buttons[i]
	b.text = "(%s)" % why
	b.disabled = true
	b.release_focus()
	b.focus_mode = Control.FOCUS_NONE
	for k in ["normal", "hover", "pressed", "focus"]:
		b.remove_theme_stylebox_override(k)
	if answer is int and int(answer) == i:
		set_answer(null)
	return true


## 아직 남아 있는(지우지 않은) 틀린 보기 번호들
func wrong_choices_left() -> Array:
	var out: Array = []
	if String(q.get("type", "")) != "choice":
		return out
	for i in choice_buttons.size():
		if i != int(q.get("answer", -1)) and not choice_buttons[i].disabled:
			out.append(i)
	return out


func hints_left() -> int:
	return Array(q.get("hints", [])).size() - hints_shown


func pick_choice(i: int) -> void:
	for j in choice_buttons.size():
		var b := choice_buttons[j]
		if b.disabled:
			continue
		_style_choice(b, j, j == i)
	set_answer(i)


## Y4: 보기 카드 모양. 보통은 흰 카드 + 번호 색 아래 턱, 고른 카드는 연한 파랑 + 노란 테두리.
## 고대비는 예전처럼 검은 바탕 + 노란 테두리(고르면 굵게).
func _style_choice(b: Button, i: int, selected: bool) -> void:
	if Settings.high_contrast:
		if selected:
			var sb := UiTheme.box(UiTheme.c("bg2"), _accent(), 14, 5)
			b.add_theme_stylebox_override("normal", sb)
			b.add_theme_stylebox_override("hover", sb)
		else:
			b.add_theme_stylebox_override("normal", UiTheme.box(UiTheme.c("bg"), UiTheme.c("primary"), 14))
			b.add_theme_stylebox_override("hover", UiTheme.box(UiTheme.c("bg2"), UiTheme.c("accent"), 14, UiTheme.border_width() + 1))
		b.set_meta("choice_selected", selected)
		_mark(b, selected)
		return
	var col: Color = UiTheme.c("line").darkened(0.12)
	var n := UiTheme.lip_box(UiTheme.c("surface"), col, 18, 6)
	var h := UiTheme.lip_box(col.lightened(0.88), col, 18, 6)
	if selected:
		n = UiTheme.lip_box(UiTheme.c("primary_soft"), col, 18, 6)
		n.border_color = UiTheme.c("accent")
		n.border_width_left = 4
		n.border_width_right = 4
		n.border_width_top = 4
		h = n
	b.add_theme_stylebox_override("normal", n)
	b.add_theme_stylebox_override("hover", h)
	b.add_theme_stylebox_override("pressed", n)
	b.add_theme_stylebox_override("hover_pressed", n)
	for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(k, UiTheme.c("ink"))
	b.set_meta("choice_selected", selected)
	_mark(b, selected)


## Q1: 고른 보기 글 앞에 ✓(색만으로 뜻을 전하지 않게)
static func _mark(b: Button, selected: bool) -> void:
	if not b.has_meta("base_text"):
		return
	b.text = (PICK_MARK if selected else "") + String(b.get_meta("base_text"))


func _build_ox(area: VBoxContainer) -> void:
	var row := UiTheme.hbox(24)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	area.add_child(row)
	# Q6: O·X 단추도 고르기 보기와 같은 카드 모양(흰 카드 + 아래 턱, 고르면 연한 파랑 + 노란 테두리)
	for v in ["O", "X"]:
		var b := UiTheme.ghost_button("O  맞아요" if v == "O" else "X  아니에요", Callable(), 8)
		b.set_meta("base_text", b.text)
		b.custom_minimum_size = Vector2(300, 110)
		var idx := choice_buttons.size()
		_style_choice(b, idx, false)
		b.pressed.connect(func():
			for k in choice_buttons.size():
				_style_choice(choice_buttons[k], k, choice_buttons[k] == b)
			set_answer(v))
		row.add_child(b)
		choice_buttons.append(b)


func _build_number(area: VBoxContainer) -> void:
	var row := UiTheme.hbox(12)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	area.add_child(row)
	number_edit = LineEdit.new()
	number_edit.custom_minimum_size = Vector2(240, 64)
	number_edit.alignment = HORIZONTAL_ALIGNMENT_CENTER
	number_edit.add_theme_font_size_override("font_size", UiTheme.body_size() + 10)
	number_edit.placeholder_text = "숫자"
	number_edit.text_changed.connect(func(t: String): set_answer(t if AnswerChecker.parse_number(t) != null else null))
	number_edit.text_submitted.connect(_on_text_submitted)
	row.add_child(number_edit)
	if String(q.get("unit", "")) != "":
		row.add_child(UiTheme.label(String(q["unit"]), 6, "ink", "bold"))
	# 화면 숫자판(1~2학년도 키보드 없이 풀 수 있게)
	var pad := GridContainer.new()
	pad.columns = 7
	var pc := CenterContainer.new()
	pc.add_child(pad)
	area.add_child(pc)
	for k in ["1", "2", "3", "4", "5", "6", "7", "8", "9", "0", ".", "/", "-", "지우기"]:
		var b := UiTheme.ghost_button(k, pad_key.bind(k), 2)
		b.custom_minimum_size = Vector2(72 if k != "지우기" else 110, 56)
		pad.add_child(b)
	UiTheme.focus_later(number_edit)


func pad_key(k: String) -> void:
	if k == "지우기":
		number_edit.text = number_edit.text.substr(0, maxi(0, number_edit.text.length() - 1))
	else:
		number_edit.text += k
	number_edit.text_changed.emit(number_edit.text)


func _build_text(area: VBoxContainer) -> void:
	var e := LineEdit.new()
	e.custom_minimum_size = Vector2(420, 64)
	e.add_theme_font_size_override("font_size", UiTheme.body_size() + 6)
	e.placeholder_text = "답을 써 주세요"
	e.text_changed.connect(func(t: String): set_answer(t if t.strip_edges() != "" else null))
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
	var items: Array = q.get("shuffled", q.get("answer", []))
	for it in items:
		var b := UiTheme.ghost_button(String(it), Callable(), 2)
		b.custom_minimum_size = Vector2(150, 60)
		b.pressed.connect(func():
			_order_pick.append(String(it))
			b.disabled = true
			_refresh_order(items.size()))
		row.add_child(b)
		choice_buttons.append(b)
	area.add_child(UiTheme.ghost_button("다시 고르기", func():
		_order_pick.clear()
		for c in choice_buttons:
			c.disabled = false
		_refresh_order(items.size()), -2))
	_refresh_order(items.size())


func _refresh_order(total: int) -> void:
	_answer_view.text = " → ".join(PackedStringArray(_order_pick)) if not _order_pick.is_empty() else "(여기에 순서가 나타나요)"
	set_answer(_order_pick.duplicate() if _order_pick.size() == total else null)


func _build_match(area: VBoxContainer) -> void:
	area.add_child(UiTheme.label("왼쪽에서 하나, 오른쪽에서 하나를 차례로 눌러 짝을 지어요.", -2, "ink_soft"))
	var pairs: Array = q.get("answer", [])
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
		set_answer(_match_pairs.duplicate() if _match_pairs.size() == pairs.size() else null)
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


## Q3 듣기 문항 재생. 누를 때마다 처음부터 다시 들려준다.
func _play_audio(aud: Dictionary) -> void:
	var p := get_node_or_null("AudioPlayer") as AudioStreamPlayer
	if p == null:
		p = AudioStreamPlayer.new()
		p.name = "AudioPlayer"
		p.bus = "SFX" if AudioServer.get_bus_index("SFX") != -1 else "Master"
		add_child(p)
	p.stream = SongSynth.clip(Array(aud.get("parts", [])))
	p.play()
