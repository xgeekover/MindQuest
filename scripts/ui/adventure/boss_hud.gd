class_name BossHud
extends VBoxContainer
## 보스 방 위쪽 안개 게이지 막대 (T-A3-03, docs/adventure/01 §7.4). 큰 칸들로 보인다.
## 아직 남은 칸은 보랏빛 안개, 걷힌 칸은 밝은 노랑. 칸 수는 학년군별(5·6·7).
## 아래 줄에 지금 할 일(피하기·문제)과 하트를 보인다. 시간은 보이지 않는다(시간 제한 없음).
## Q6: 마을 카드처럼 크림색 판 위에 놓고, 남은 안개 칸은 진한 보라로 채워 대비를 높인다. 걷힌 칸에는 ✓.

const FOG := Color("#6c5fc7")
const CLEARED := Color("#ffe27a")
const EDGE := Color("#2b2b3a")
const CARD_PAD := 14.0

var cells: Array = []           # PanelContainer
var gauge_row: HBoxContainer
var caption: Label
var hearts_label: Label
var phase_label: Label
var _cleared := -1
var _total := 0


func _ready() -> void:
	name = "BossHud"
	add_theme_constant_override("separation", 6)
	alignment = BoxContainer.ALIGNMENT_CENTER
	caption = _label(Color("#2b2b3a"), 26)
	caption.name = "Caption"
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(caption)
	gauge_row = HBoxContainer.new()
	gauge_row.name = "Gauge"
	gauge_row.alignment = BoxContainer.ALIGNMENT_CENTER
	gauge_row.add_theme_constant_override("separation", 8)
	add_child(gauge_row)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 22)
	add_child(row)
	hearts_label = _label(Color("#e0446a"), 32)
	hearts_label.name = "Hearts"
	row.add_child(hearts_label)
	phase_label = _label(Color("#2b2b3a"), 24)
	phase_label.name = "Phase"
	row.add_child(phase_label)


func _draw() -> void:
	var sb := UiTheme.box(UiTheme.c("bg"), UiTheme.c("border"), 18, -1, 0)
	sb.shadow_color = Color(0, 0, 0, 0.18)
	sb.shadow_size = 6
	draw_style_box(sb, Rect2(Vector2(-CARD_PAD, -CARD_PAD * 0.6), size + Vector2(CARD_PAD * 2.0, CARD_PAD * 1.2)))


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		queue_redraw()


func _label(col: Color, size: int) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", Color.WHITE)
	l.add_theme_constant_override("outline_size", 8)
	return l


func set_gauge(cleared: int, total: int) -> void:
	if total != _total:
		_total = total
		for c in cells:
			c.queue_free()
		cells.clear()
		for i in total:
			var p := PanelContainer.new()
			p.custom_minimum_size = Vector2(64, 34)
			gauge_row.add_child(p)
			cells.append(p)
		_cleared = -1
	if cleared == _cleared:
		return
	_cleared = cleared
	for i in cells.size():
		var sb := StyleBoxFlat.new()
		sb.bg_color = CLEARED if i < cleared else FOG
		sb.border_color = EDGE
		sb.set_border_width_all(3)
		sb.set_corner_radius_all(10)
		var cell := cells[i] as PanelContainer
		cell.add_theme_stylebox_override("panel", sb)
		for ch in cell.get_children():
			ch.queue_free()
		if i < cleared:
			var mark := Label.new()
			mark.name = "Cleared"
			mark.text = "✓"
			mark.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			mark.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			mark.add_theme_font_size_override("font_size", 22)
			mark.add_theme_color_override("font_color", EDGE)
			cell.add_child(mark)
	var left := total - cleared
	caption.text = "%s의 안개 %d칸 남았어요" % [Adventure.boss_name(), left] if left > 0 else "안개가 모두 걷혔어요!"


func cleared_cells() -> int:
	return maxi(0, _cleared)


func total_cells() -> int:
	return cells.size()


func set_hearts(n: int, max_n: int) -> void:
	var t := ""
	for i in max_n:
		t += "♥" if i < n else "♡"
	hearts_label.text = t


func set_phase(text: String) -> void:
	phase_label.text = text
