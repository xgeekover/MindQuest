extends MinigameBase
## S4: 눈 결정 만들기(창작 활동, 얼음 수학 공방). 한 곳에 그리면 가운데를 중심으로 여섯 방향에
## 똑같이 그려지고(60°씩 돌리기), 거울처럼 뒤집은 모양도 함께 그려진다(선대칭). 진짜 눈 결정처럼 여섯 갈래가 된다.
## 저장은 보통 그림(CreationCodec "paint")과 같은 형식이다. 열두 방향으로 펼친 획을 저장하므로
## 작품 보관함·내 집 액자·게시판에서 그대로 보인다(새 저장 형식 없음, ADR-012).
## 펼친 뒤에도 그림 한 장의 한도(획 400개·점 5000개) 안에 들도록 그리는 양을 줄여 받는다.

const PaintPad = preload("res://scripts/ui/activities/paint_pad.gd")

const MIN_STROKES := 2
const COPIES := 12                       # 6번 돌리기 × 거울 2
## 펼쳐도 한도 안: 획 30 × 12 = 360 ≤ 400, 점 400 × 12 = 4800 ≤ 5000
const MAX_RAW_STROKES := 30
const MAX_RAW_POINTS := 400
const MIN_STEP := 6.0                    # 이보다 가까운 점은 받지 않는다(점 아끼기)
const COLORS := ["#1e63d6", "#4fc3f7", "#7e57c2", "#26a69a", "#2b3a67", "#90caf9"]


## 대칭 캔버스. strokes에는 아이가 그린 획만 두고, 그릴 때와 내보낼 때 열두 방향으로 펼친다.
class SymCanvas extends PaintPad.Canvas:
	func raw_points() -> int:
		var n := 0
		for s in strokes:
			n += (s["points"] as PackedVector2Array).size()
		return n

	func full() -> bool:
		return strokes.size() >= MAX_RAW_STROKES or raw_points() >= MAX_RAW_POINTS

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed and full():
			accept_event()
			return
		if event is InputEventMouseMotion and _drawing and not strokes.is_empty():
			var pts: PackedVector2Array = strokes[-1]["points"]
			if raw_points() >= MAX_RAW_POINTS or (pts.size() > 0 and pts[pts.size() - 1].distance_to(event.position) < MIN_STEP):
				accept_event()
				return
		super._gui_input(event)

	func center() -> Vector2:
		return coord_size() * 0.5

	## 아이가 그린 획 → 열두 방향으로 펼친 획
	func expanded() -> Array:
		return SnowflakeMath.expand(strokes, center())

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color.WHITE)
		var c := size * 0.5
		var r := minf(size.x, size.y) * 0.46
		var guide := Color("#cfe3f5")
		for k in 6:
			var a := TAU * float(k) / 6.0
			draw_line(c, c + Vector2(cos(a), sin(a)) * r, guide, 2.0)
		var hexp := PackedVector2Array()
		for k in 7:
			var a := TAU * float(k) / 6.0
			hexp.append(c + Vector2(cos(a), sin(a)) * r)
		draw_polyline(hexp, guide, 2.0)
		draw_circle(c, 4.0, Color("#90caf9"))
		for s in SnowflakeMath.expand(strokes, c):
			_draw_stroke(s, 1.0)
		draw_rect(Rect2(Vector2.ZERO, size), Color("#9e9e9e"), false, 2)


var canvas: SymCanvas
var _done_btn: Button
var _count_lbl: Label
## 3.8.1: 그리는 대로 얼음 결정이 자라는 3D 무대(오른쪽). 저장 형식은 그대로 보통 그림이다.
var stage: SnowStage
var _sig := ""
var _since := 0.0


func _build() -> void:
	var m := MarginContainer.new()
	m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + side, 12)
	add_child(m)
	var row := UiTheme.hbox(14)
	m.add_child(row)
	var tools := UiTheme.vbox(8)
	tools.custom_minimum_size = Vector2(220, 0)
	# 큰 글자에서도 "완성!"이 잘리지 않게 도구 칸은 위아래로 굴려 볼 수 있다
	var tools_sc := UiTheme.scroll(tools, 200)
	tools_sc.custom_minimum_size = Vector2(240, 200)
	tools_sc.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	row.add_child(tools_sc)
	tools.add_child(UiTheme.label("눈 결정을 그려요!", 0, "ink", "bold"))
	var tip := UiTheme.label(_tip(), -4, "ink_soft")
	tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tools.add_child(tip)
	var grid := GridContainer.new()
	grid.columns = 3
	tools.add_child(grid)
	for hex in COLORS:
		var b := Button.new()
		b.custom_minimum_size = Vector2(52, 52)
		b.tooltip_text = "색 고르기"
		b.add_theme_stylebox_override("normal", UiTheme.box(Color(hex), Color("#9e9e9e"), 26, 2, 0))
		b.add_theme_stylebox_override("hover", UiTheme.box(Color(hex), UiTheme.c("accent"), 26, 4, 0))
		b.add_theme_stylebox_override("pressed", UiTheme.box(Color(hex), UiTheme.c("accent"), 26, 4, 0))
		b.pressed.connect(_set_color.bind(Color(hex)))
		grid.add_child(b)
	if band >= 2:
		var sizes := UiTheme.hbox(6)
		for w in [4, 8, 14]:
			sizes.add_child(UiTheme.ghost_button({4: "가늘게", 8: "보통", 14: "굵게"}[w], _set_width.bind(float(w)), -6))
		tools.add_child(sizes)
	tools.add_child(UiTheme.ghost_button("되돌리기", _undo))
	tools.add_child(UiTheme.ghost_button("모두 지우기", _clear))
	_count_lbl = UiTheme.label("", -2, "ink_soft")
	_count_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tools.add_child(_count_lbl)
	_done_btn = UiTheme.button("완성!", _complete, 4)
	tools.add_child(_done_btn)
	canvas = SymCanvas.new()
	canvas.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	canvas.size_flags_vertical = Control.SIZE_EXPAND_FILL
	canvas.color = Color(COLORS[0])
	canvas.width = 10.0 if band == 1 else 6.0
	canvas.stroke_added.connect(_refresh)
	canvas.size_flags_stretch_ratio = 1.0
	row.add_child(canvas)
	var right := UiTheme.vbox(6)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.size_flags_stretch_ratio = 1.15
	row.add_child(right)
	stage = SnowStage.new(true)
	stage.name = "Stage"
	stage.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stage.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stage.custom_minimum_size = Vector2(300, 300)
	stage.spin_mode = "sway"
	stage.set_view(Vector3(0, 1.75, 0), 5.2, 0.35, 40.0)
	stage.pivot.position = Vector3(0, 1.75, 0)
	right.add_child(stage)
	right.add_child(UiTheme.label("그리는 대로 얼음 결정이 자라요. 끌어서 돌려 보세요.", -6, "ink_soft"))
	_refresh()
	rebuild_crystal()
	say("한 곳에 그리면 여섯 곳에 똑같이 생겨요.")


## 획이 바뀌었으면 3D 결정을 다시 만든다(그리는 동안은 0.12초마다).
func _process(delta: float) -> void:
	_since += delta
	if canvas == null or stage == null or _since < 0.12:
		return
	if _signature() != _sig:
		rebuild_crystal()


func _signature() -> String:
	var n := 0
	for st in canvas.strokes:
		n += (st["points"] as PackedVector2Array).size()
	return "%d|%d|%s" % [canvas.strokes.size(), n, str(canvas.size)]


func rebuild_crystal() -> void:
	_since = 0.0
	_sig = _signature()
	var c := canvas.center()
	var r := minf(canvas.coord_size().x, canvas.coord_size().y) * 0.46
	stage.set_model(SnowflakeMesh.build(canvas.expanded(), c, r))


func _tip() -> String:
	match band:
		1: return "가운데에서 바깥으로 선을 그어 보세요. 한 번 그리면 여섯 군데에 똑같이 생겨요!"
		2: return "눈 결정은 가지가 여섯 개예요. 가운데 선으로 접으면 양쪽이 똑같이 겹쳐요(선대칭)."
	return "60°씩 돌려도 같은 모양이고, 선을 따라 접어도 겹쳐요. 선대칭이면서 점대칭인 도형이에요."


func _undo() -> void:
	canvas.undo()
	_refresh()


func _clear() -> void:
	canvas.clear_all()
	_refresh()


func _set_color(col: Color) -> void:
	canvas.color = col
	Audio.play_sfx("click")


func _set_width(w: float) -> void:
	canvas.width = w


func _refresh() -> void:
	var n := canvas.strokes.size()
	_done_btn.disabled = n < MIN_STROKES
	if canvas.full():
		_count_lbl.text = "더 그릴 자리가 없어요. 완성하거나 되돌려 보세요."
	elif n >= MIN_STROKES:
		_count_lbl.text = "선 %d개를 그렸어요." % n
	else:
		_count_lbl.text = "선을 %d번 더 그으면 완성할 수 있어요." % (MIN_STROKES - n)


func _complete() -> void:
	if canvas.strokes.size() < MIN_STROKES:
		return
	if stage:
		rebuild_crystal()
		stage.burst(Vector3(0, 1.75, 0.2), Color("#e8f7ff"), 40)
	show_feedback(true, "반짝이는 눈 결정이 완성됐어요!")
	finish_creation()


## 저장용 데이터: 열두 방향으로 펼친 보통 그림(ADR-012).
func export_data() -> Dictionary:
	return CreationCodec.encode_paint(canvas.expanded(), canvas.coord_size())


func auto_play_for_test() -> void:
	var c := canvas.center()
	for k in MIN_STROKES:
		canvas.add_stroke(PackedVector2Array([c + Vector2(20 + 30 * k, 4), c + Vector2(90 + 30 * k, 20)]))
	_complete()
