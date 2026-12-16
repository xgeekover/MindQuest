extends MinigameBase
## 도형 탐정: 화면에 그려진 도형의 이름을 맞힌다.
## 1~2학년: 삼각형·사각형·원 / 3~4학년: + 오각형·육각형 / 5~6학년: 정사각형·직사각형·평행사변형·사다리꼴·마름모·직각삼각형
## 5~6학년은 포함 관계(정사각형은 직사각형이기도 하다 등) 때문에 답이 여러 개가 되지 않도록
## 보기에서 "그 도형도 맞는 이름"은 빼고, "가장 알맞은 이름"을 묻는다.

const ROUNDS := 8

# name: 화면 이름, also: 이 도형에 함께 맞는 다른 이름(보기에서 제외)
const SHAPES := {
	"triangle": {"name": "삼각형", "also": []},
	"square4": {"name": "사각형", "also": []},
	"rect4": {"name": "사각형", "also": []},
	"circle": {"name": "원", "also": []},
	"pentagon": {"name": "오각형", "also": []},
	"hexagon": {"name": "육각형", "also": []},
	"square": {"name": "정사각형", "also": ["직사각형", "마름모", "평행사변형", "사다리꼴", "사각형"]},
	"rectangle": {"name": "직사각형", "also": ["평행사변형", "사다리꼴", "사각형"]},
	"parallelogram": {"name": "평행사변형", "also": ["사다리꼴", "사각형"]},
	"trapezoid": {"name": "사다리꼴", "also": ["사각형"]},
	"rhombus": {"name": "마름모", "also": ["평행사변형", "사다리꼴", "사각형"]},
	"right_triangle": {"name": "직각삼각형", "also": ["삼각형"]},
}
const POOL := {
	1: ["triangle", "square4", "rect4", "circle"],
	2: ["triangle", "square4", "circle", "pentagon", "hexagon", "rect4"],
	3: ["square", "rectangle", "parallelogram", "trapezoid", "rhombus", "right_triangle"],
}
const NAMES := {
	1: ["삼각형", "사각형", "원"],
	2: ["삼각형", "사각형", "원", "오각형", "육각형"],
	3: ["정사각형", "직사각형", "평행사변형", "사다리꼴", "마름모", "직각삼각형", "오각형"],
}
const COLORS := ["#e85d5d", "#3b6fe0", "#2e9b57", "#d9822b", "#9c6ade", "#16a3b8"]

var _rounds: Array = []
var _idx := 0
var _score := 0
var _locked := false
var _canvas: Control
var _progress_lbl: Label
var _box: HBoxContainer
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
	var head := UiTheme.hbox()
	head.add_child(UiTheme.label("이 도형의 이름으로 가장 알맞은 것은?", 0, "ink", "bold"))
	head.add_child(UiTheme.spacer())
	_progress_lbl = UiTheme.label("", 0, "ink_soft")
	head.add_child(_progress_lbl)
	v.add_child(head)
	var card := UiTheme.card("bg2", 8)
	_canvas = Control.new()
	_canvas.custom_minimum_size = Vector2(0, 230)
	_canvas.draw.connect(_draw_shape)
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


func _make_rounds() -> void:
	var pool: Array = POOL[band].duplicate()
	var order: Array = []
	while order.size() < ROUNDS:
		pool.shuffle()
		order.append_array(pool)
	order.resize(ROUNDS)
	for key in order:
		var s: Dictionary = SHAPES[key]
		var right: String = s["name"]
		var cands: Array = []
		for n in NAMES[band]:
			if n != right and not (n in s["also"]):
				cands.append(n)
		cands.shuffle()
		var count := 3 if band == 1 else 4
		var choices: Array = [right]
		for n in cands:
			if choices.size() >= count:
				break
			choices.append(n)
		choices.shuffle()
		_rounds.append({"key": key, "choices": choices, "answer": choices.find(right), "name": right,
			"color": Color(COLORS[rng.randi_range(0, COLORS.size() - 1)]), "rot": rng.randf_range(-0.4, 0.4)})


func _show_round() -> void:
	if _idx >= _rounds.size():
		finish(_score, ROUNDS)
		return
	var r: Dictionary = _rounds[_idx]
	_progress_lbl.text = "%d / %d   맞힌 수 %d" % [_idx + 1, ROUNDS, _score]
	UiTheme.clear(_box)
	_buttons.clear()
	for i in r["choices"].size():
		var b := UiTheme.button(String(r["choices"][i]), _pick.bind(i), 4)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_box.add_child(b)
		_buttons.append(b)
	_next_btn.visible = false
	_locked = false
	_canvas.queue_redraw()
	say("이 도형의 이름은 무엇일까요?")


func _pick(i: int) -> void:
	if _locked or done or _idx >= _rounds.size():
		return
	_locked = true
	var r: Dictionary = _rounds[_idx]
	var ok: bool = i == int(r["answer"])
	if ok:
		_score += 1
		show_feedback(true, "정답! %s. %s" % [_iyeyo(String(r["name"])), _fact(String(r["key"]))])
	else:
		show_feedback(false, "이 도형은 %s. %s" % [_iyeyo(String(r["name"])), _fact(String(r["key"]))])
	for j in _buttons.size():
		var b: Button = _buttons[j]
		b.disabled = true
		if j == int(r["answer"]):
			b.add_theme_stylebox_override("disabled", UiTheme.box(UiTheme.c("success"), UiTheme.c("success"), 14))
	_next_btn.visible = true


## 받침 유무에 따라 "이에요/예요"를 붙인다.
static func _iyeyo(word: String) -> String:
	if word.is_empty():
		return word
	var code := word.unicode_at(word.length() - 1) - 0xAC00
	if code >= 0 and code < 11172 and code % 28 == 0:
		return word + "예요"
	return word + "이에요"


func _fact(key: String) -> String:
	match key:
		"triangle": return "변과 꼭짓점이 3개씩!"
		"square4", "rect4": return "변과 꼭짓점이 4개씩!"
		"circle": return "곧은 선과 꼭짓점이 없어요."
		"pentagon": return "변과 꼭짓점이 5개씩!"
		"hexagon": return "변과 꼭짓점이 6개씩!"
		"square": return "네 변의 길이가 같고 네 각이 모두 직각이에요."
		"rectangle": return "네 각이 모두 직각이에요."
		"parallelogram": return "마주 보는 두 쌍의 변이 서로 평행해요."
		"trapezoid": return "평행한 변이 한 쌍 있어요."
		"rhombus": return "네 변의 길이가 모두 같아요."
		"right_triangle": return "한 각이 직각이에요."
	return ""


func _next() -> void:
	if done:
		return
	_idx += 1
	_show_round()


func _poly(key: String) -> PackedVector2Array:
	match key:
		"triangle": return PackedVector2Array([Vector2(0, -1), Vector2(0.95, 0.75), Vector2(-0.9, 0.7)])
		"square4", "square": return PackedVector2Array([Vector2(-0.8, -0.8), Vector2(0.8, -0.8), Vector2(0.8, 0.8), Vector2(-0.8, 0.8)])
		"rect4", "rectangle": return PackedVector2Array([Vector2(-1.2, -0.65), Vector2(1.2, -0.65), Vector2(1.2, 0.65), Vector2(-1.2, 0.65)])
		"parallelogram": return PackedVector2Array([Vector2(-0.7, -0.6), Vector2(1.3, -0.6), Vector2(0.7, 0.6), Vector2(-1.3, 0.6)])
		"trapezoid": return PackedVector2Array([Vector2(-0.5, -0.6), Vector2(0.6, -0.6), Vector2(1.2, 0.6), Vector2(-1.2, 0.6)])
		"rhombus": return PackedVector2Array([Vector2(0, -1), Vector2(0.65, 0), Vector2(0, 1), Vector2(-0.65, 0)])
		"right_triangle": return PackedVector2Array([Vector2(-0.9, -0.9), Vector2(-0.9, 0.8), Vector2(1.1, 0.8)])
		"pentagon", "hexagon":
			var n := 5 if key == "pentagon" else 6
			var pts := PackedVector2Array()
			for i in n:
				var a := -PI / 2 + TAU * i / n
				pts.append(Vector2(cos(a), sin(a)))
			return pts
	return PackedVector2Array()


func _draw_shape() -> void:
	if _idx >= _rounds.size():
		return
	var r: Dictionary = _rounds[_idx]
	var center := _canvas.size / 2
	var scale: float = min(_canvas.size.y * 0.4, 110.0)
	var col: Color = r["color"]
	var key := String(r["key"])
	if key == "circle":
		_canvas.draw_circle(center, scale, col)
		_canvas.draw_arc(center, scale, 0, TAU, 64, col.darkened(0.4), 4, true)
		return
	# 5~6학년 특수 사각형은 직각 표시가 보이도록 회전하지 않는다.
	var rot: float = 0.0 if band == 3 else float(r["rot"])
	var pts := PackedVector2Array()
	for p in _poly(key):
		pts.append(center + p.rotated(rot) * scale)
	_canvas.draw_colored_polygon(pts, col)
	var closed := pts.duplicate()
	closed.append(pts[0])
	_canvas.draw_polyline(closed, col.darkened(0.4), 4, true)
	for p in pts:
		_canvas.draw_circle(p, 6, UiTheme.c("ink"))
	if key in ["square", "rectangle", "right_triangle"]:
		_draw_right_angle(pts, 0 if key != "right_triangle" else 1)


func _draw_right_angle(pts: PackedVector2Array, at: int) -> void:
	var n := pts.size()
	var p := pts[at]
	var a := (pts[(at + 1) % n] - p).normalized() * 16
	var b := (pts[(at - 1 + n) % n] - p).normalized() * 16
	_canvas.draw_polyline(PackedVector2Array([p + a, p + a + b, p + b]), UiTheme.c("ink"), 2)


func auto_play_for_test() -> void:
	var guard := 0
	while not done and guard < 100:
		guard += 1
		_pick(int(_rounds[_idx]["answer"]))
		_next()
