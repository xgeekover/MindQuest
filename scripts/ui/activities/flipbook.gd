extends MinigameBase
## 플립북 만들기(창작 활동): 여러 장에 조금씩 다른 그림을 그리고 빠르게 넘겨 움직이는 그림을 만든다.
## 앞 장의 그림이 흐리게 비쳐서(어니언 스킨) 조금씩 옮겨 그리기 쉽다.
## 1~2학년: 4장, 초당 4장 / 3~4학년: 6장, 빠르기 선택 / 5~6학년: 8장, 빠르기 선택 + 잔상 원리 안내
## 4장 이상 그리면 "완성!". 완성한 플립북은 아이가 고를 때만 보관함에 저장한다(E5, ADR-012).

const PaintPad = preload("res://scripts/ui/activities/paint_pad.gd")
const MIN_FRAMES := 4

var frame_count := 4
var frames: Array = []        # 장마다 strokes 배열
var current := 0
var canvas: PaintPad.Canvas
var _preview: Control
var _frame_row: HBoxContainer
var _frame_buttons: Array = []
var _done_btn: Button
var _info_lbl: Label
var _fps := 4.0
var _playing := false
var _play_t := 0.0
var _play_frame := 0


func _build() -> void:
	frame_count = {1: 4, 2: 6, 3: 8}[band]
	for i in frame_count:
		frames.append([])
	var m := MarginContainer.new()
	m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + side, 12)
	add_child(m)
	var v := UiTheme.vbox(8)
	m.add_child(v)
	v.add_child(UiTheme.label(_tip(), -2, "ink", "bold"))
	_frame_row = UiTheme.hbox(6)
	v.add_child(_frame_row)
	for i in frame_count:
		var b := UiTheme.ghost_button("%d장" % (i + 1), _select.bind(i), -4)
		b.custom_minimum_size = Vector2(64, 44)
		_frame_row.add_child(b)
		_frame_buttons.append(b)
	var row := UiTheme.hbox(12)
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(row)
	canvas = PaintPad.Canvas.new()
	canvas.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	canvas.size_flags_vertical = Control.SIZE_EXPAND_FILL
	canvas.width = 10.0
	canvas.stroke_added.connect(_on_stroke)
	canvas.rescaled.connect(_on_rescaled)
	row.add_child(canvas)
	var side := UiTheme.vbox(8)
	side.custom_minimum_size = Vector2(250, 0)
	row.add_child(side)
	side.add_child(UiTheme.label("미리 보기", -2, "ink_soft"))
	_preview = Control.new()
	_preview.custom_minimum_size = Vector2(240, 160)
	_preview.draw.connect(_draw_preview)
	side.add_child(_preview)
	side.add_child(UiTheme.button("▶ 넘겨 보기", _toggle_play, -2))
	if band >= 2:
		var speeds := UiTheme.hbox(6)
		for f in [2.0, 4.0, 8.0]:
			speeds.add_child(UiTheme.ghost_button({2.0: "느리게", 4.0: "보통", 8.0: "빠르게"}[f], _set_fps.bind(f), -6))
		side.add_child(speeds)
	var tools := UiTheme.hbox(6)
	tools.add_child(UiTheme.ghost_button("되돌리기", _undo, -4))
	tools.add_child(UiTheme.ghost_button("이 장 지우기", _clear_frame, -4))
	side.add_child(tools)
	_info_lbl = UiTheme.label("", -4, "ink_soft")
	side.add_child(_info_lbl)
	_done_btn = UiTheme.button("완성!", _complete, 4)
	side.add_child(_done_btn)
	_select(0)
	say("한 장씩 조금씩 다르게 그려 보세요.")


func _tip() -> String:
	match band:
		1: return "공이 통통 튀는 모습을 장마다 조금씩 옮겨 그려 봐요."
		2: return "앞 장이 흐리게 보여요. 조금씩만 움직이면 부드러운 애니메이션이 돼요."
	return "그림을 빠르게 넘기면 앞 그림의 잔상이 남아 움직이는 것처럼 보여요(잔상 효과)."


func _save_current() -> void:
	frames[current] = canvas.strokes.duplicate()


func _select(i: int) -> void:
	_save_current()
	current = i
	canvas.strokes = frames[i].duplicate()
	canvas.ghost = frames[i - 1] if i > 0 else []
	canvas.queue_redraw()
	for k in _frame_buttons.size():
		var b: Button = _frame_buttons[k]
		var filled: bool = not frames[k].is_empty()
		b.text = ("%d장 ●" if filled else "%d장") % (k + 1)
		b.add_theme_stylebox_override("normal", UiTheme.box(UiTheme.c("accent") if k == i else UiTheme.c("bg"), UiTheme.c("primary"), 12))
	_refresh()


func _on_stroke() -> void:
	_save_current()
	var b: Button = _frame_buttons[current]
	b.text = "%d장 ●" % (current + 1)
	_refresh()
	_preview.queue_redraw()


func _undo() -> void:
	canvas.undo()
	_on_stroke()


func _clear_frame() -> void:
	canvas.clear_all()
	_save_current()
	_select(current)


func _set_fps(f: float) -> void:
	_fps = f


func filled_frames() -> int:
	var n := 0
	for f in frames:
		if not f.is_empty():
			n += 1
	return n


func _refresh() -> void:
	var n := filled_frames()
	_done_btn.disabled = n < MIN_FRAMES
	_info_lbl.text = "그린 장 %d / %d" % [n, frame_count] if n >= MIN_FRAMES else "%d장을 더 그리면 완성할 수 있어요." % (MIN_FRAMES - n)


func _toggle_play() -> void:
	_save_current()
	_playing = not _playing
	_play_t = 0.0
	_play_frame = 0
	_preview.queue_redraw()


func _process(delta: float) -> void:
	if not _playing:
		return
	_play_t += delta
	if _play_t >= 1.0 / _fps:
		_play_t = 0.0
		_play_frame = (_play_frame + 1) % frame_count
		_preview.queue_redraw()


## 불러온 장들을 실제 캔버스 크기에 맞춰 함께 옮긴다(지금 장은 캔버스가 이미 옮겼다).
func _on_rescaled(from: Vector2, to: Vector2) -> void:
	for i in frames.size():
		if i != current:
			frames[i] = CreationCodec.rescale_strokes(frames[i], from, to)
	_save_current()
	_preview.queue_redraw()


func _draw_preview() -> void:
	_preview.draw_rect(Rect2(Vector2.ZERO, _preview.size), Color.WHITE)
	var idx := _play_frame if _playing else current
	var src: Vector2 = canvas.coord_size()
	var sc: float = min(_preview.size.x / src.x, _preview.size.y / src.y)
	for s in frames[idx]:
		var pts := PackedVector2Array()
		for p in s["points"]:
			pts.append(p * sc)
		var w: float = max(1.0, float(s["width"]) * sc)
		if pts.size() > 1:
			_preview.draw_polyline(pts, s["color"], w, true)
		elif pts.size() == 1:
			_preview.draw_circle(pts[0], w / 2, s["color"])
	_preview.draw_rect(Rect2(Vector2.ZERO, _preview.size), Color("#9e9e9e"), false, 2)
	var f := UiTheme.font("bold")
	_preview.draw_string(f, Vector2(8, 22), "%d장" % (idx + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color("#5e5e70"))


func _complete() -> void:
	_save_current()
	if filled_frames() < MIN_FRAMES:
		return
	_playing = false
	show_feedback(true, "움직이는 그림이 완성됐어요!")
	finish_creation()


## 저장용 데이터(ADR-012). 빈 장도 순서대로 담는다.
func export_data() -> Dictionary:
	_save_current()
	return CreationCodec.encode_flipbook(frames, canvas.coord_size(), _fps)


## 저장한 플립북을 불러온다. 이 학년군의 장 수보다 많으면 앞에서부터 담고 false.
func load_data(doc: Dictionary) -> bool:
	if not CreationCodec.validate(doc).is_empty() or String(doc.get("kind", "")) != "flipbook":
		return false
	var src: Array = doc.get("frames", [])
	canvas.basis = canvas.coord_size()
	for i in frame_count:
		frames[i] = CreationCodec.decode_strokes(src[i], canvas.basis) if i < src.size() else []
	_fps = float(doc.get("fps", 4.0))
	current = 0
	canvas.strokes = frames[0].duplicate()
	canvas.ghost = []
	_select(0)
	_preview.queue_redraw()
	return src.size() <= frame_count


func auto_play_for_test() -> void:
	for i in MIN_FRAMES:
		_select(i)
		canvas.add_stroke(PackedVector2Array([Vector2(30 + i * 20, 60), Vector2(50 + i * 20, 90)]))
	_complete()
