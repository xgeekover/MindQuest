class_name RollGrid
extends Control
## O(3.6.0) 오르골 악보판. 칸 수백 개를 버튼으로 만들지 않고 한 장에 그린다(그리기 횟수를 늘리지 않으려고).
## 마우스: 눌러서 음 놓기·빼기, 누른 채 끌면 같은 동작이 이어진다. 키보드: 화살표로 칸 옮기기, Space·Enter로 놓기·빼기.
## 한 화면에 MusicBox.PAGE(16)박이 보이고, 그보다 긴 곡은 쪽(page)을 넘긴다.

signal cell_changed(row: int, step: int, on: bool)
signal page_changed(page: int)

const ROW_COLORS := ["#e53935", "#fb8c00", "#f6c21c", "#43a047", "#1e88e5", "#3949ab", "#8e24aa", "#d81b60"]
const LABEL_W := 84.0
const GAP := 3.0

var rows: Array = []                 # 위 → 아래(높은 음 → 낮은 음)
var steps := 16
var meter := 4
var page := 0
var grid_on: Array = []              # grid_on[row][step]
var playhead := -1
var cursor := Vector2i(0, 0)         # (step, row)
var _drag_value := -1                # -1: 끌지 않음, 0/1: 끄는 동안 칸에 넣을 값
var _last_drag := Vector2i(-1, -1)


func setup(p_rows: Array, p_steps: int, p_meter: int) -> void:
	rows = p_rows
	meter = p_meter
	focus_mode = Control.FOCUS_ALL
	mouse_filter = Control.MOUSE_FILTER_STOP
	resize(p_steps)
	custom_minimum_size = Vector2(LABEL_W + MusicBox.PAGE * (cell_w() + GAP), rows.size() * (cell_h() + GAP))


## 길이를 바꾼다. 늘리면 빈 박이 붙고, 줄이면 뒤 박의 음이 사라진다.
func resize(p_steps: int) -> void:
	steps = p_steps
	var old := grid_on
	grid_on = []
	for r in rows.size():
		var line: Array = []
		line.resize(steps)
		line.fill(false)
		if r < old.size():
			for s in mini(steps, Array(old[r]).size()):
				line[s] = old[r][s]
		grid_on.append(line)
	page = clampi(page, 0, pages() - 1)
	cursor.x = clampi(cursor.x, 0, steps - 1)
	queue_redraw()


func pages() -> int:
	return maxi(1, ceili(float(steps) / MusicBox.PAGE))


func set_page(p: int) -> void:
	var np := clampi(p, 0, pages() - 1)
	if np == page:
		return
	page = np
	if cursor.x / MusicBox.PAGE != page:
		cursor.x = page * MusicBox.PAGE
	page_changed.emit(page)
	queue_redraw()


func cell_w() -> float:
	return 40.0


func cell_h() -> float:
	return 34.0 if rows.size() <= 8 else (28.0 if rows.size() <= 11 else 20.0)


func set_cell(r: int, s: int, on: bool) -> void:
	if r < 0 or r >= rows.size() or s < 0 or s >= steps or bool(grid_on[r][s]) == on:
		return
	grid_on[r][s] = on
	queue_redraw()
	cell_changed.emit(r, s, on)


func note_count() -> int:
	var n := 0
	for line in grid_on:
		for on in line:
			if on:
				n += 1
	return n


## 화면 좌표 → (박, 줄). 칸 밖이면 (-1, -1).
func cell_at(p: Vector2) -> Vector2i:
	if p.x < LABEL_W:
		return Vector2i(-1, -1)
	var col := int((p.x - LABEL_W) / (cell_w() + GAP))
	var r := int(p.y / (cell_h() + GAP))
	var s := page * MusicBox.PAGE + col
	if col < 0 or col >= MusicBox.PAGE or s >= steps or r < 0 or r >= rows.size():
		return Vector2i(-1, -1)
	return Vector2i(s, r)


func set_playhead(s: int) -> void:
	playhead = s
	if s >= 0 and s / MusicBox.PAGE != page:
		set_page(s / MusicBox.PAGE)
	queue_redraw()


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and (e as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		var mb := e as InputEventMouseButton
		if mb.pressed:
			var c := cell_at(mb.position)
			if c.x >= 0:
				grab_focus()
				cursor = c
				_drag_value = 0 if grid_on[c.y][c.x] else 1
				_last_drag = c
				set_cell(c.y, c.x, _drag_value == 1)
				accept_event()
		else:
			_drag_value = -1
	elif e is InputEventMouseMotion and _drag_value >= 0:
		var c := cell_at((e as InputEventMouseMotion).position)
		if c.x >= 0 and c != _last_drag:
			_last_drag = c
			set_cell(c.y, c.x, _drag_value == 1)
		accept_event()
	elif e is InputEventMouseMotion:
		var c := cell_at((e as InputEventMouseMotion).position)
		tooltip_text = "" if c.x < 0 else "%s, %d마디 %d박" % [rows[c.y], c.x / meter + 1, c.x % meter + 1]
	elif e is InputEventKey and (e as InputEventKey).pressed:
		var k := (e as InputEventKey).keycode
		var moved := true
		match k:
			KEY_LEFT: cursor.x = maxi(0, cursor.x - 1)
			KEY_RIGHT: cursor.x = mini(steps - 1, cursor.x + 1)
			KEY_UP: cursor.y = maxi(0, cursor.y - 1)
			KEY_DOWN: cursor.y = mini(rows.size() - 1, cursor.y + 1)
			KEY_SPACE, KEY_ENTER, KEY_KP_ENTER:
				set_cell(cursor.y, cursor.x, not grid_on[cursor.y][cursor.x])
			_:
				moved = false
		if moved:
			if cursor.x / MusicBox.PAGE != page:
				set_page(cursor.x / MusicBox.PAGE)
			queue_redraw()
			accept_event()


func _draw() -> void:
	# 드로우콜을 줄이려고 같은 종류끼리 모아 그린다: 칸(테두리 = 한 겹 큰 사각형) → 마디 줄 → 글자.
	# 채운 사각형만 이어지면 한 번에 묶여 그려지고, 글자나 선이 끼면 묶음이 끊긴다.
	var f := UiTheme.font("body")
	var fs := 16 if rows.size() <= 11 else 14
	var cw := cell_w()
	var ch := cell_h()
	var base := UiTheme.c("bg2")
	var line_c := UiTheme.c("border")
	for r in rows.size():
		var y := r * (ch + GAP)
		for col in MusicBox.PAGE:
			var s := page * MusicBox.PAGE + col
			var x := LABEL_W + col * (cw + GAP)
			var rect := Rect2(x, y, cw, ch)
			if s >= steps:
				draw_rect(rect, base.darkened(0.12).lerp(Color(0, 0, 0, 0), 0.5))
				continue
			var bg := base
			if (s / meter) % 2 == 1:
				bg = bg.darkened(0.07)
			if bool(grid_on[r][s]):
				bg = Color(ROW_COLORS[r % ROW_COLORS.size()])
			if s == playhead:
				bg = bg.lightened(0.4)
			draw_rect(rect, line_c)
			draw_rect(rect.grow(-1.0), bg)
	# 마디 줄(박 묶음 왼쪽 굵은 선): 얇은 사각형으로 그려 칸과 한 묶음이 되게 한다
	var h := rows.size() * (ch + GAP)
	var bar_c := UiTheme.c("ink_soft")
	for col in MusicBox.PAGE + 1:
		var s := page * MusicBox.PAGE + col
		if s % meter == 0 and s <= steps:
			var x := LABEL_W + col * (cw + GAP) - GAP * 0.5
			draw_rect(Rect2(x - 1.0, 0, 2.0, h - GAP), bar_c)
	var ink := UiTheme.c("ink")
	for r in rows.size():
		var y := r * (ch + GAP)
		draw_string(f, Vector2(0, y + ch * 0.5 + fs * 0.35), String(rows[r]), HORIZONTAL_ALIGNMENT_LEFT, LABEL_W - 6, fs, ink)
	if has_focus():
		var cc := cursor.x - page * MusicBox.PAGE
		if cc >= 0 and cc < MusicBox.PAGE:
			draw_rect(Rect2(LABEL_W + cc * (cw + GAP) - 2, cursor.y * (ch + GAP) - 2, cw + 4, ch + 4), UiTheme.c("accent"), false, 3.0)
