extends MinigameBase
## 비밀번호 성 쌓기: 튼튼한 비밀번호와 바른 습관을 고를 때마다 성벽이 한 층씩 올라간다.
## 아이에게 진짜 비밀번호를 입력하게 하지 않는다. 화면의 비밀번호는 모두 지어낸 예시다.
## 1~2학년: 같은 숫자 되풀이·이름 대 섞인 비밀번호 비교, 비밀번호는 보호자 말고 알려 주지 않기
## 3~4학년: + 개인정보(이름·생일) 피하기, 섞어 쓰기, 로그아웃
## 5~6학년: + 짧게 섞은 것보다 긴 문장형이 더 튼튼함, 같은 비밀번호 재사용 위험, 2단계 인증

const ROUNDS := 8

# [약한 것, 튼튼한 것, 이유, 최소 학년군]
const PAIRS := [
	["1111", "Sky7tree!", "같은 숫자만 되풀이하면 금방 알아낼 수 있어요.", 1],
	["abcd", "Blue!Cat82", "abcd처럼 차례대로 쓴 글자는 쉽게 알아내요.", 1],
	["1234", "Jam3Pen?Sun", "1234는 많은 사람이 써서 가장 먼저 시도하는 비밀번호예요.", 1],
	["password", "Cloud&Bus5", "password(비밀번호라는 뜻)는 누구나 떠올리는 단어예요.", 1],
	["jiho0505", "Tiger#Rain9", "이름과 생일처럼 다른 사람이 알 수 있는 정보는 쓰지 않아요.", 2],
	["qwerty", "Snow4Kite!", "키보드에서 나란히 있는 글자는 금방 알아내요.", 2],
	["cat", "cat-Moon-77!", "짧은 단어 하나보다 길게, 여러 종류의 글자를 섞어요.", 2],
	["Ab1!", "pizza-river-moon-27", "기호를 섞어도 4글자는 너무 짧아요. 길이가 길수록 훨씬 튼튼해요.", 3],
	["Seoul2016", "bike!pond!violet!8", "학교·동네 이름과 연도처럼 나와 관련된 정보는 짐작하기 쉬워요.", 3],
	["Password1!", "green_frog_sings_42", "흔한 단어 끝에 숫자·기호만 붙이는 방법은 잘 알려져 있어요.", 3],
]
# [질문, 정답, 오답1, 오답2, 해설, 최소 학년군]
const RULES := [
	["비밀번호를 알려 줘도 되는 사람은?", "보호자(부모님)", "가장 친한 친구", "게임에서 만난 사람",
		"비밀번호는 나와 보호자만 알아요. 친한 친구에게도 알려 주지 않아요.", 1],
	["게임 아이템을 준다며 비밀번호를 물어보면?", "알려 주지 않고 어른께 말한다", "아이템을 받으려고 알려 준다", "반만 알려 준다",
		"비밀번호를 묻는 사람은 계정을 빼앗으려는 경우가 많아요.", 1],
	["비밀번호로 쓰기에 알맞지 않은 것은?", "내 생일", "여러 낱말을 이어 붙여 길게 만든 것", "나만 아는 문장을 바꾼 것",
		"생일은 친구나 다른 사람도 알 수 있어서 비밀번호로 쓰면 위험해요.", 1],
	["친구가 내 비밀번호를 알려 달라고 조르면?", "정중하게 거절한다", "친구니까 알려 준다", "쪽지에 적어 준다",
		"아무리 친해도 비밀번호는 나와 보호자만 알아요.", 1],
	["학교 컴퓨터를 다 쓰고 자리를 뜰 때는?", "로그아웃한다", "그대로 켜 둔다", "비밀번호를 쪽지에 써서 붙여 둔다",
		"로그아웃하지 않으면 다음 사람이 내 계정을 쓸 수 있어요.", 2],
	["튼튼한 비밀번호를 만드는 방법은?", "길게 만들고 글자·숫자·기호를 섞는다", "외우기 쉬운 숫자 4개만 쓴다", "내 이름을 영어로 쓴다",
		"길이를 늘리고 여러 종류를 섞을수록 알아내기 어려워요.", 2],
	["비밀번호가 다른 사람에게 알려진 것 같을 때는?", "어른과 함께 바로 비밀번호를 바꾼다", "그냥 모른 척한다", "친구에게 새 비밀번호를 정해 달라고 한다",
		"알려졌다고 느끼면 바로 바꾸는 것이 가장 안전해요.", 2],
	["여러 사이트에 같은 비밀번호를 쓰면 어떻게 될까요?", "한 곳에서 새어 나가면 다른 곳도 위험해진다", "더 안전해진다", "아무 상관 없다",
		"사이트마다 다른 비밀번호를 쓰면 한 곳이 뚫려도 다른 계정을 지킬 수 있어요.", 3],
	["2단계 인증(두 번 확인하기)은 무엇일까요?", "비밀번호 말고 한 번 더 확인해 계정을 지키는 방법", "비밀번호를 두 번 입력하는 것", "비밀번호를 두 사람이 나눠 갖는 것",
		"비밀번호가 알려져도 휴대폰 확인 같은 두 번째 단계가 있으면 더 안전해요.", 3],
]

var _rounds: Array = []
var _idx := 0
var _score := 0
var _locked := false
var _progress_lbl: Label
var _question_lbl: Label
var _castle: Control
var _box: VBoxContainer
var _buttons: Array = []
var _next_btn: Button


func _build() -> void:
	_make_rounds()
	var m := MarginContainer.new()
	m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + side, 16)
	add_child(m)
	var row := UiTheme.hbox(18)
	m.add_child(row)
	var left := UiTheme.vbox(12)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(left)
	var head := UiTheme.hbox()
	head.add_child(UiTheme.label("여기 나오는 비밀번호는 모두 지어낸 예시예요. 내 진짜 비밀번호는 아무 데도 쓰지 않아요.", -2, "ink_soft"))
	head.get_child(0).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_progress_lbl = UiTheme.label("", 0, "ink_soft")
	head.add_child(_progress_lbl)
	left.add_child(head)
	_question_lbl = UiTheme.label("", 4, "ink", "bold")
	left.add_child(_question_lbl)
	_box = UiTheme.vbox(10)
	left.add_child(_box)
	left.add_child(make_feedback_label())
	_feedback.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_next_btn = UiTheme.button("다음 ▶", _next)
	_next_btn.visible = false
	_next_btn.size_flags_horizontal = Control.SIZE_SHRINK_END
	left.add_child(_next_btn)
	var castle_card := UiTheme.card("bg2", 8)
	_castle = Control.new()
	_castle.custom_minimum_size = Vector2(260, 360)
	_castle.draw.connect(_draw_castle)
	castle_card.add_child(_castle)
	row.add_child(castle_card)
	_show_round()


func _make_rounds() -> void:
	# 높은 학년군은 그 학년군에 새로 나온 문항을 먼저 넣는다(같은 학년군 안에서는 섞는다).
	var pairs := _by_band(PAIRS, 3)
	var rules := _by_band(RULES, 5)
	var list: Array = []
	for i in 4:
		var p: Array = pairs[i % pairs.size()]
		var choices: Array = [String(p[1]), String(p[0])]
		choices.shuffle()
		list.append({"q": "어느 비밀번호가 더 튼튼할까요?", "choices": choices, "answer": choices.find(String(p[1])),
			"why": String(p[2]), "mono": true})
	for i in 4:
		var r: Array = rules[i % rules.size()]
		var choices2: Array = [String(r[1]), String(r[2]), String(r[3])]
		choices2.shuffle()
		list.append({"q": String(r[0]), "choices": choices2, "answer": choices2.find(String(r[1])), "why": String(r[4]), "mono": false})
	# 비교 문항과 습관 문항을 번갈아 낸다.
	for i in 4:
		_rounds.append(list[i])
		_rounds.append(list[i + 4])


func _by_band(src: Array, band_col: int) -> Array:
	var out: Array = []
	for b in range(band, 0, -1):
		var group: Array = []
		for item in src:
			if int(item[band_col]) == b:
				group.append(item)
		group.shuffle()
		out.append_array(group)
	return out


func _show_round() -> void:
	if _idx >= _rounds.size():
		finish(_score, ROUNDS)
		return
	var r: Dictionary = _rounds[_idx]
	_progress_lbl.text = "%d / %d" % [_idx + 1, ROUNDS]
	_question_lbl.text = String(r["q"])
	UiTheme.clear(_box)
	_buttons.clear()
	for i in r["choices"].size():
		var b := UiTheme.button(String(r["choices"][i]), _pick.bind(i), 4 if r["mono"] else 0)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if r["mono"]:
			b.custom_minimum_size.y = 70
		_box.add_child(b)
		_buttons.append(b)
	_feedback.text = ""
	_next_btn.visible = false
	_locked = false
	say(String(r["q"]))


func _pick(i: int) -> void:
	if _locked or done or _idx >= _rounds.size():
		return
	_locked = true
	var r: Dictionary = _rounds[_idx]
	var ok: bool = i == int(r["answer"])
	if ok:
		_score += 1
	show_feedback(ok, ("성벽이 한 층 올라갔어요! " if ok else "다시 생각해 봐요. ") + String(r["why"]))
	for j in _buttons.size():
		var b: Button = _buttons[j]
		b.disabled = true
		if j == int(r["answer"]):
			b.add_theme_stylebox_override("disabled", UiTheme.box(UiTheme.c("success"), UiTheme.c("success"), 14))
	_castle.queue_redraw()
	_next_btn.visible = true


func _next() -> void:
	if done:
		return
	_idx += 1
	_show_round()


func _draw_castle() -> void:
	var w := _castle.size.x
	var h := _castle.size.y
	var ground := h - 20
	_castle.draw_rect(Rect2(0, ground, w, 20), Color("#7cb342"))
	var layer_h := (h - 90) / ROUNDS
	var stone := Color("#b0a089")
	for i in _score:
		var y := ground - (i + 1) * layer_h
		_castle.draw_rect(Rect2(30, y, w - 60, layer_h - 2), stone)
		var bricks := 5
		for k in bricks:
			var bx: float = 30.0 + (w - 60.0) * k / bricks + (0.0 if i % 2 == 0 else (w - 60.0) / bricks / 2.0)
			_castle.draw_line(Vector2(bx, y), Vector2(bx, y + layer_h - 2), stone.darkened(0.25), 1)
	var top := ground - _score * layer_h
	# 성가퀴(톱니 모양)
	if _score > 0:
		for k in 5:
			_castle.draw_rect(Rect2(30 + k * (w - 60) / 4.5, top - 16, (w - 60) / 9.0, 16), stone)
	if _score >= ROUNDS:
		_castle.draw_line(Vector2(w / 2, top - 16), Vector2(w / 2, top - 70), UiTheme.c("ink"), 3)
		_castle.draw_colored_polygon(PackedVector2Array([Vector2(w / 2, top - 70), Vector2(w / 2 + 40, top - 58), Vector2(w / 2, top - 46)]), UiTheme.c("warn"))
	var f := UiTheme.font("bold")
	_castle.draw_string(f, Vector2(10, 26), "성벽 %d / %d층" % [_score, ROUNDS], HORIZONTAL_ALIGNMENT_LEFT, -1, UiTheme.body_size(), UiTheme.c("ink"))


func auto_play_for_test() -> void:
	var guard := 0
	while not done and guard < 100:
		guard += 1
		_pick(int(_rounds[_idx]["answer"]))
		_next()
