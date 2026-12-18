extends MinigameBase
## 그림판(창작 활동): 색과 붓 크기를 골라 자유롭게 그린다. 3번 이상 그으면 "완성!"을 누를 수 있다.
## 1~2학년: 기본 6색, 굵은 붓 / 3~4학년: + 색 추가, 붓 크기 선택 / 5~6학년: + 따뜻한 색·차가운 색 안내
## 점수 대신 창작 보상을 받는다. 완성한 그림은 아이가 고를 때만 보관함에 저장한다(E5, ADR-012).
## export_data()/load_data(): 획을 캔버스 크기에 대한 비율(0~1000)로 바꿔 주고받는다.

const MIN_STROKES := 3
const BASE_COLORS := ["#2b2b3a", "#e53935", "#f6c21c", "#2e9b57", "#1e63d6", "#8e44ad"]
const MORE_COLORS := ["#ff8a65", "#795548", "#90caf9", "#ffffff"]


## 마우스로 그리는 캔버스. 선(stroke) 목록만 기억한다. 플립북에서도 재사용한다.
class Canvas extends Control:
	signal stroke_added
	## 불러온 획을 실제 캔버스 크기에 맞춰 옮겼다(플립북이 다른 장도 함께 옮긴다).
	signal rescaled(from: Vector2, to: Vector2)
	var strokes: Array = []      # [{points: PackedVector2Array, color: Color, width: float}]
	var color := Color("#2b2b3a")
	var width := 8.0
	var ghost: Array = []        # 플립북 앞 장면(흐리게)
	var _drawing := false
	## 불러온 획의 좌표 기준 크기. 화면에 놓이기 전에 불러오면 기준 크기로 두었다가 크기가 정해지면 옮긴다.
	var basis := Vector2.ZERO

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP
		clip_contents = true

	func _notification(what: int) -> void:
		if what == NOTIFICATION_RESIZED and basis != Vector2.ZERO and size.x >= 1.0 and size.y >= 1.0 and size != basis:
			var from := basis
			strokes = CreationCodec.rescale_strokes(strokes, from, size)
			ghost = CreationCodec.rescale_strokes(ghost, from, size)
			basis = size
			rescaled.emit(from, size)
			queue_redraw()

	## 지금 획 좌표의 기준 크기(저장할 때 쓴다).
	func coord_size() -> Vector2:
		if basis != Vector2.ZERO:
			return basis
		return size if size.x >= 1.0 and size.y >= 1.0 else CreationCodec.FALLBACK_SIZE

	## 저장 데이터의 획을 불러온다. 지금 크기(없으면 기준 크기)에 맞춘다.
	func load_strokes(data: Array) -> void:
		basis = coord_size()
		strokes = CreationCodec.decode_strokes(data, basis)
		queue_redraw()

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				_drawing = true
				strokes.append({"points": PackedVector2Array([event.position]), "color": color, "width": width})
				queue_redraw()
			elif _drawing:
				_drawing = false
				stroke_added.emit()
			accept_event()
		elif event is InputEventMouseMotion and _drawing and not strokes.is_empty():
			var pts: PackedVector2Array = strokes[-1]["points"]
			pts.append(event.position)
			strokes[-1]["points"] = pts
			queue_redraw()
			accept_event()

	## 코드로 선 하나 추가(테스트·도장 기능용)
	func add_stroke(points: PackedVector2Array) -> void:
		strokes.append({"points": points, "color": color, "width": width})
		queue_redraw()
		stroke_added.emit()

	func undo() -> void:
		if not strokes.is_empty():
			strokes.pop_back()
			queue_redraw()

	func clear_all() -> void:
		strokes.clear()
		queue_redraw()

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color.WHITE)
		for s in ghost:
			_draw_stroke(s, 0.18)
		for s in strokes:
			_draw_stroke(s, 1.0)
		draw_rect(Rect2(Vector2.ZERO, size), Color("#9e9e9e"), false, 2)

	func _draw_stroke(s: Dictionary, alpha: float) -> void:
		var pts: PackedVector2Array = s["points"]
		var col: Color = s["color"]
		col.a = alpha
		var w: float = s["width"]
		if pts.size() == 1:
			draw_circle(pts[0], w / 2, col)
		elif pts.size() > 1:
			draw_polyline(pts, col, w, true)
			draw_circle(pts[0], w / 2, col)
			draw_circle(pts[pts.size() - 1], w / 2, col)


var canvas: Canvas
var _done_btn: Button
var _count_lbl: Label


func _build() -> void:
	var m := MarginContainer.new()
	m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + side, 12)
	add_child(m)
	var row := UiTheme.hbox(14)
	m.add_child(row)
	var tools := UiTheme.vbox(8)
	tools.custom_minimum_size = Vector2(200, 0)
	row.add_child(tools)
	tools.add_child(UiTheme.label("마음껏 그려 보세요!", 0, "ink", "bold"))
	tools.add_child(UiTheme.label(_tip(), -4, "ink_soft"))
	var grid := GridContainer.new()
	grid.columns = 4
	tools.add_child(grid)
	var colors: Array = BASE_COLORS.duplicate()
	if band >= 2:
		colors.append_array(MORE_COLORS)
	for hex in colors:
		var b := Button.new()
		b.custom_minimum_size = Vector2(44, 44)
		b.tooltip_text = "색 고르기"
		var sb := UiTheme.box(Color(hex), Color("#9e9e9e"), 22, 2, 0)
		b.add_theme_stylebox_override("normal", sb)
		b.add_theme_stylebox_override("hover", UiTheme.box(Color(hex), UiTheme.c("accent"), 22, 4, 0))
		b.add_theme_stylebox_override("pressed", UiTheme.box(Color(hex), UiTheme.c("accent"), 22, 4, 0))
		b.pressed.connect(_set_color.bind(Color(hex)))
		grid.add_child(b)
	if band >= 2:
		var sizes := UiTheme.hbox(6)
		for w in [4, 8, 16]:
			sizes.add_child(UiTheme.ghost_button({4: "가늘게", 8: "보통", 16: "굵게"}[w], _set_width.bind(float(w)), -6))
		tools.add_child(sizes)
	tools.add_child(UiTheme.ghost_button("되돌리기", _undo))
	tools.add_child(UiTheme.ghost_button("모두 지우기", _clear))
	_count_lbl = UiTheme.label("", -2, "ink_soft")
	tools.add_child(_count_lbl)
	tools.add_child(UiTheme.spacer(0, 0, false))
	_done_btn = UiTheme.button("완성!", _complete, 4)
	tools.add_child(_done_btn)
	canvas = Canvas.new()
	canvas.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	canvas.size_flags_vertical = Control.SIZE_EXPAND_FILL
	canvas.width = 12.0 if band == 1 else 8.0
	canvas.stroke_added.connect(_refresh)
	row.add_child(canvas)
	_refresh()
	say("마음껏 그려 보세요.")


func _tip() -> String:
	match band:
		1: return "좋아하는 동물이나 우리 가족을 그려 볼까요?"
		2: return "붓 굵기를 바꿔 가며 가까운 것은 크게, 먼 것은 작게 그려 봐요."
	return "빨강·주황·노랑은 따뜻한 느낌, 파랑·청록은 차가운 느낌을 줘요. 색으로 기분을 표현해 봐요."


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
	_count_lbl.text = "선 %d개" % n if n >= MIN_STROKES else "선을 %d번 더 그으면 완성할 수 있어요." % (MIN_STROKES - n)


func _complete() -> void:
	if canvas.strokes.size() < MIN_STROKES:
		return
	show_feedback(true, "멋진 작품이 완성됐어요!")
	finish_creation()


## 저장용 데이터(ADR-012).
func export_data() -> Dictionary:
	return CreationCodec.encode_paint(canvas.strokes, canvas.coord_size())


## 저장한 그림을 불러와 이어 그린다. 맞지 않는 데이터면 false.
func load_data(doc: Dictionary) -> bool:
	if not CreationCodec.validate(doc).is_empty() or String(doc.get("kind", "")) != "paint":
		return false
	canvas.load_strokes(doc.get("strokes", []))
	_refresh()
	return true


func auto_play_for_test() -> void:
	for k in MIN_STROKES:
		canvas.add_stroke(PackedVector2Array([Vector2(20 + k * 30, 20), Vector2(60 + k * 30, 80)]))
	_complete()
