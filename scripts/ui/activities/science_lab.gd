extends MinigameBase
## 실험실: 결과를 먼저 예상해 고르면 가상 실험이 결과를 보여 준다. 예상이 맞으면 점수.
## 1~2학년: 자석에 붙는 물체, 물에 뜨는 물체
## 3~4학년: 물에 녹는 물질, 물의 상태 변화(얼음·물·수증기, 응결)
## 5~6학년: 리트머스 종이(산성·염기성), 전기 회로(직렬·병렬), 기체(산소·이산화 탄소)
## 과학 사실은 초등 과학 교육과정 내용과 맞춘다(예: 알루미늄 캔·10원 동전은 자석에 붙지 않는다).

const ROUNDS := 8

# [종류, 질문, 정답, 오답..., 결과 설명, 결과 상태(그림용)]
const EXP := {
	1: [
		["magnet", "철 클립을 자석에 가까이 하면?", "붙어요", "안 붙어요", "철로 된 물체는 자석에 붙어요.", true],
		["magnet", "쇠못을 자석에 가까이 하면?", "붙어요", "안 붙어요", "쇠못은 철로 만들어서 자석에 붙어요.", true],
		["magnet", "나무젓가락을 자석에 가까이 하면?", "안 붙어요", "붙어요", "나무는 자석에 붙지 않아요.", false],
		["magnet", "고무지우개를 자석에 가까이 하면?", "안 붙어요", "붙어요", "고무는 자석에 붙지 않아요.", false],
		["magnet", "유리구슬을 자석에 가까이 하면?", "안 붙어요", "붙어요", "유리는 자석에 붙지 않아요.", false],
		["magnet", "알루미늄 캔을 자석에 가까이 하면?", "안 붙어요", "붙어요", "알루미늄은 금속이지만 자석에 붙지 않아요. 모든 금속이 붙는 것은 아니에요.", false],
		["float", "나무 블록을 물에 넣으면?", "떠요", "가라앉아요", "나무 블록은 물에 떠요.", true],
		["float", "스티로폼을 물에 넣으면?", "떠요", "가라앉아요", "스티로폼은 아주 가벼워서 물에 떠요.", true],
		["float", "탁구공을 물에 넣으면?", "떠요", "가라앉아요", "속이 빈 탁구공은 물에 떠요.", true],
		["float", "돌멩이를 물에 넣으면?", "가라앉아요", "떠요", "돌멩이는 물에 가라앉아요.", false],
		["float", "유리구슬을 물에 넣으면?", "가라앉아요", "떠요", "유리구슬은 물에 가라앉아요.", false],
		["float", "쇠못을 물에 넣으면?", "가라앉아요", "떠요", "쇠못은 물에 가라앉아요.", false],
	],
	2: [
		["dissolve", "소금을 물에 넣고 저으면?", "녹아요", "녹지 않아요", "소금은 물에 녹아 보이지 않게 골고루 섞여요.", true],
		["dissolve", "설탕을 물에 넣고 저으면?", "녹아요", "녹지 않아요", "설탕은 물에 녹아요. 녹아도 무게는 그대로 있어요.", true],
		["dissolve", "백반을 물에 넣고 저으면?", "녹아요", "녹지 않아요", "백반은 물에 녹아요. 따뜻한 물에서 더 많이 녹아요.", true],
		["dissolve", "모래를 물에 넣고 저으면?", "녹지 않아요", "녹아요", "모래는 녹지 않고 바닥에 가라앉아요.", false],
		["dissolve", "밀가루를 물에 넣고 저으면?", "녹지 않아요", "녹아요", "밀가루는 녹지 않아요. 뿌옇게 떠 있다가 시간이 지나면 가라앉아요.", false],
		["state", "얼음을 따뜻한 곳에 두면 무엇이 될까요?", "물(액체)", "수증기(기체)", "돌(고체)", "얼음(고체)이 녹아 물(액체)이 돼요.", "water"],
		["state", "물을 냉동실에 넣어 두면?", "얼음(고체)", "수증기(기체)", "그대로 물", "물이 얼어 얼음이 돼요. 얼면 부피가 늘어나요.", "ice"],
		["state", "물을 끓이면 물은 무엇이 되어 날아갈까요?", "수증기(기체)", "얼음(고체)", "모래", "물이 끓으면 눈에 보이지 않는 수증기가 되어 공기 중으로 날아가요.", "gas"],
		["state", "차가운 컵 바깥쪽에 물방울이 맺혔어요. 어디서 왔을까요?", "공기 중의 수증기가 차가워져서", "컵 안의 물이 스며 나와서", "컵이 땀을 흘려서", "공기 속 수증기가 차가운 컵에 닿아 물방울이 돼요(응결).", "drops"],
	],
	3: [
		["litmus", "푸른 리트머스 종이에 식초를 묻히면?", "붉게 변해요", "그대로 푸른색이에요", "노랗게 변해요", "식초는 산성이라 푸른 리트머스 종이를 붉게 바꿔요.", "red"],
		["litmus", "푸른 리트머스 종이에 레몬즙을 묻히면?", "붉게 변해요", "그대로 푸른색이에요", "검게 변해요", "레몬즙은 산성이에요.", "red"],
		["litmus", "붉은 리트머스 종이에 비눗물을 묻히면?", "푸르게 변해요", "그대로 붉은색이에요", "하얗게 변해요", "비눗물은 염기성이라 붉은 리트머스 종이를 푸르게 바꿔요.", "blue"],
		["litmus", "붉은 리트머스 종이에 석회수를 묻히면?", "푸르게 변해요", "그대로 붉은색이에요", "노랗게 변해요", "석회수는 염기성이에요.", "blue"],
		["circuit", "전지·전구·전선을 끊긴 곳 없이 잇고 스위치를 닫으면?", "전구에 불이 켜져요", "불이 켜지지 않아요", "전구가 깨져요", "전기가 흐르는 길(회로)이 이어지면 불이 켜져요.", "on"],
		["circuit", "전선 하나가 전지에서 빠졌어요. 스위치를 닫으면?", "불이 켜지지 않아요", "전구에 불이 켜져요", "더 밝아져요", "끊긴 곳이 있으면 전기가 흐르지 못해요.", "off"],
		["circuit", "전지 2개를 직렬로 연결하면, 전지 1개일 때보다 전구는?", "더 밝아요", "더 어두워요", "켜지지 않아요", "전지를 직렬로 연결하면 전구가 더 밝아요.", "bright"],
		["circuit", "전지 2개를 병렬로 연결하면, 전지 1개일 때와 비교해 전구 밝기는?", "비슷해요", "훨씬 밝아요", "켜지지 않아요", "병렬 연결은 밝기가 전지 1개일 때와 비슷하지만 더 오래 쓸 수 있어요.", "on"],
		["gas", "석회수에 이산화 탄소를 넣고 흔들면?", "뿌옇게 흐려져요", "아무 변화가 없어요", "빨갛게 변해요", "이산화 탄소는 석회수를 뿌옇게 만들어요.", "cloudy"],
		["gas", "산소를 모은 병에 불씨를 넣으면?", "불꽃이 커져요", "불씨가 바로 꺼져요", "아무 변화가 없어요", "산소는 다른 물질이 타는 것을 도와요.", "flame"],
	],
}

var _rounds: Array = []
var _idx := 0
var _score := 0
var _locked := false
var _revealed := false
var _progress_lbl: Label
var _question_lbl: Label
var _canvas: Control
var _box: HBoxContainer
var _buttons: Array = []
var _next_btn: Button


func _build() -> void:
	var pool: Array = EXP[band].duplicate()
	pool.shuffle()
	for i in min(ROUNDS, pool.size()):
		var e: Array = pool[i]
		var right := String(e[2])
		# 항목 형식: [종류, 질문, 정답, 오답(1~2개), 설명, 결과 상태]
		var choices: Array = []
		if e.size() == 6:
			choices = [String(e[2]), String(e[3])]
		else:
			choices = [String(e[2]), String(e[3]), String(e[4])]
		choices.shuffle()
		_rounds.append({"kind": String(e[0]), "q": String(e[1]), "choices": choices, "answer": choices.find(right),
			"why": String(e[e.size() - 2]), "state": e[e.size() - 1]})

	var m := MarginContainer.new()
	m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + side, 16)
	add_child(m)
	var v := UiTheme.vbox(12)
	m.add_child(v)
	var head := UiTheme.hbox()
	head.add_child(UiTheme.label("결과를 먼저 예상해서 골라 보세요. 그다음 실험 결과를 확인해요!", 0, "ink", "bold"))
	head.get_child(0).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_progress_lbl = UiTheme.label("", 0, "ink_soft")
	head.add_child(_progress_lbl)
	v.add_child(head)
	_question_lbl = UiTheme.label("", 4, "ink", "bold")
	v.add_child(_question_lbl)
	var card := UiTheme.card("bg2", 8)
	_canvas = Control.new()
	_canvas.custom_minimum_size = Vector2(0, 200)
	_canvas.draw.connect(_draw_lab)
	card.add_child(_canvas)
	v.add_child(card)
	_box = UiTheme.hbox(12)
	v.add_child(_box)
	var foot := UiTheme.hbox()
	foot.add_child(make_feedback_label())
	_feedback.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_feedback.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_next_btn = UiTheme.button("다음 실험 ▶", _next)
	_next_btn.visible = false
	foot.add_child(_next_btn)
	v.add_child(foot)
	_show_round()


func _show_round() -> void:
	if _idx >= _rounds.size():
		finish(_score, _rounds.size())
		return
	var r: Dictionary = _rounds[_idx]
	_progress_lbl.text = "실험 %d / %d   맞힌 수 %d" % [_idx + 1, _rounds.size(), _score]
	_question_lbl.text = String(r["q"])
	UiTheme.clear(_box)
	_buttons.clear()
	for i in r["choices"].size():
		var b := UiTheme.button(String(r["choices"][i]), _pick.bind(i), 2)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_box.add_child(b)
		_buttons.append(b)
	_feedback.text = ""
	_next_btn.visible = false
	_locked = false
	_revealed = false
	_canvas.queue_redraw()
	say(String(r["q"]))


func _pick(i: int) -> void:
	if _locked or done or _idx >= _rounds.size():
		return
	_locked = true
	var r: Dictionary = _rounds[_idx]
	var ok: bool = i == int(r["answer"])
	if ok:
		_score += 1
	_revealed = true
	_canvas.queue_redraw()
	show_feedback(ok, ("예상이 맞았어요! " if ok else "실험 결과는 달랐어요. ") + String(r["why"]))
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


func _draw_lab() -> void:
	if _idx >= _rounds.size():
		return
	var r: Dictionary = _rounds[_idx]
	var c := _canvas.size / 2
	var ink := UiTheme.c("ink")
	var f := UiTheme.font("bold")
	var fs := UiTheme.body_size()
	var st = r["state"]
	match String(r["kind"]):
		"magnet":
			# U자 자석
			_canvas.draw_rect(Rect2(c.x - 150, c.y - 60, 30, 120), Color("#e53935"))
			_canvas.draw_rect(Rect2(c.x - 150, c.y + 30, 90, 30), Color("#e53935"))
			_canvas.draw_rect(Rect2(c.x - 90, c.y - 60, 30, 120), Color("#1e63d6"))
			var obj_x := c.x - 40.0 if (_revealed and bool(st)) else c.x + 90.0
			_canvas.draw_rect(Rect2(obj_x, c.y - 30, 60, 40), Color("#9e9e9e"))
			_canvas.draw_string(f, Vector2(c.x + 60, c.y + 70), "붙을까?" if not _revealed else ("붙었다!" if bool(st) else "안 붙는다"), HORIZONTAL_ALIGNMENT_LEFT, -1, fs, ink)
		"float", "dissolve", "state":
			# 비커
			var bx := Rect2(c.x - 90, c.y - 80, 180, 160)
			var water_top := c.y - 30
			_canvas.draw_rect(Rect2(bx.position.x, water_top, bx.size.x, bx.end.y - water_top), Color(0.4, 0.7, 1.0, 0.5))
			_canvas.draw_polyline(PackedVector2Array([bx.position, Vector2(bx.position.x, bx.end.y), bx.end, Vector2(bx.end.x, bx.position.y)]), ink, 3)
			var kind := String(r["kind"])
			if kind == "float":
				var y := water_top - 14 if (not _revealed or bool(st)) else bx.end.y - 28
				if not _revealed:
					y = bx.position.y - 30
				_canvas.draw_rect(Rect2(c.x - 22, y, 44, 26), Color("#8d6e63"))
			elif kind == "dissolve":
				if not _revealed:
					for k in 8:
						_canvas.draw_circle(Vector2(c.x - 30 + k * 8, bx.position.y - 10), 3, Color.WHITE)
				elif not bool(st):
					for k in 14:
						_canvas.draw_circle(Vector2(c.x - 70 + k * 10, bx.end.y - 8), 4, Color("#c2a36b"))
				else:
					_canvas.draw_string(f, Vector2(bx.position.x + 20, c.y + 30), "투명해졌어요", HORIZONTAL_ALIGNMENT_LEFT, -1, fs, ink)
			else:
				if _revealed:
					var s := String(st)
					var t: String = {"water": "물", "ice": "얼음", "gas": "수증기 ↑", "drops": "물방울"}.get(s, "")
					_canvas.draw_string(f, Vector2(bx.end.x + 20, c.y), t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs + 8, ink)
				else:
					_canvas.draw_string(f, Vector2(bx.end.x + 20, c.y), "?", HORIZONTAL_ALIGNMENT_LEFT, -1, fs + 8, ink)
		"litmus":
			var start_col := Color("#1e63d6") if String(r["q"]).begins_with("푸른") else Color("#e53935")
			var col := start_col
			if _revealed:
				col = Color("#e53935") if String(st) == "red" else Color("#1e63d6")
			_canvas.draw_rect(Rect2(c.x - 20, c.y - 80, 40, 160), start_col)
			_canvas.draw_rect(Rect2(c.x - 20, c.y + 20, 40, 60), col)
			_canvas.draw_string(f, Vector2(c.x + 40, c.y + 60), "묻힌 부분", HORIZONTAL_ALIGNMENT_LEFT, -1, fs, ink)
		"circuit":
			var on := _revealed and String(st) in ["on", "bright"]
			_canvas.draw_rect(Rect2(c.x - 160, c.y - 20, 70, 40), Color("#455a64"))
			_canvas.draw_string(f, Vector2(c.x - 150, c.y + 8), "전지", HORIZONTAL_ALIGNMENT_LEFT, -1, fs - 2, Color.WHITE)
			_canvas.draw_line(Vector2(c.x - 90, c.y), Vector2(c.x + 60, c.y), ink, 3)
			_canvas.draw_line(Vector2(c.x - 160, c.y), Vector2(c.x - 180, c.y), ink, 3)
			_canvas.draw_line(Vector2(c.x - 180, c.y), Vector2(c.x - 180, c.y + 70), ink, 3)
			_canvas.draw_line(Vector2(c.x - 180, c.y + 70), Vector2(c.x + 90, c.y + 70), ink, 3)
			var glow := Color("#ffe082") if on else Color("#eeeeee")
			if on and String(st) == "bright":
				_canvas.draw_circle(Vector2(c.x + 90, c.y - 10), 56, Color(1, 0.9, 0.4, 0.35))
			_canvas.draw_circle(Vector2(c.x + 90, c.y - 10), 30, glow)
			_canvas.draw_arc(Vector2(c.x + 90, c.y - 10), 30, 0, TAU, 32, ink, 2)
			_canvas.draw_line(Vector2(c.x + 90, c.y + 20), Vector2(c.x + 90, c.y + 70), ink, 3)
		"gas":
			var bx2 := Rect2(c.x - 60, c.y - 80, 120, 160)
			var fill := Color(0.9, 0.9, 0.9, 0.9) if (_revealed and String(st) == "cloudy") else Color(0.7, 0.9, 1.0, 0.4)
			_canvas.draw_rect(bx2, fill)
			_canvas.draw_rect(bx2, ink, false, 3)
			if _revealed and String(st) == "flame":
				_canvas.draw_circle(Vector2(c.x, c.y - 10), 22, Color("#ff9800"))
				_canvas.draw_circle(Vector2(c.x, c.y - 4), 12, Color("#ffeb3b"))
			elif String(st) == "flame":
				_canvas.draw_circle(Vector2(c.x, c.y - 4), 5, Color("#ff5722"))


func auto_play_for_test() -> void:
	var guard := 0
	while not done and guard < 100:
		guard += 1
		_pick(int(_rounds[_idx]["answer"]))
		_next()
