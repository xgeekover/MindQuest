class_name MusicBoxView
extends Control
## O(3.6.0) 오르골 그림: 나무 상자 안 금속 원통(핀 = 내가 놓은 음)과 빗살, 옆의 태엽 손잡이, 태엽 눈금.
## 원통은 박이 지날 때마다 돌아 핀이 빗살 쪽으로 올라가고, 튕긴 빗살이 잠깐 빛난다. 한 장에 그린다.
## 태엽 손잡이를 누르면 wind_pressed를 보낸다(감는 일은 화면 주인이 한다).

signal wind_pressed

var rows: Array = []
var grid_on: Array = []
var steps := 16
var pos := 0.0                       # 원통이 돈 정도(박 단위, 소수 가능)
var energy := 0.0
var key_angle := 0.0
var _flash: Dictionary = {}          # 줄 → 남은 빛남(초)
const VIEW_STEPS := 8                # 원통 앞면에 보이는 박 수


const MIN_SIZE := Vector2(300, 330)


func _ready() -> void:
	custom_minimum_size = MIN_SIZE
	mouse_filter = Control.MOUSE_FILTER_STOP
	tooltip_text = "태엽 손잡이를 누르면 태엽이 감겨요."


func set_song(p_rows: Array, p_grid: Array, p_steps: int) -> void:
	rows = p_rows
	grid_on = p_grid
	steps = maxi(1, p_steps)
	queue_redraw()


func pluck(step: int) -> void:
	pos = float(step)
	for r in rows.size():
		if r < grid_on.size() and step < Array(grid_on[r]).size() and grid_on[r][step]:
			_flash[r] = 0.25
	queue_redraw()


func _process(delta: float) -> void:
	if _flash.is_empty():
		return
	for k in _flash.keys():
		_flash[k] = float(_flash[k]) - delta
		if float(_flash[k]) <= 0.0:
			_flash.erase(k)
	queue_redraw()


func key_rect() -> Rect2:
	return Rect2(size.x - 70, 120, 64, 90)


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and (e as InputEventMouseButton).pressed and (e as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		if key_rect().grow(10).has_point((e as InputEventMouseButton).position):
			wind_pressed.emit()
			accept_event()


func _draw() -> void:
	var w := size.x
	var wood := Color("#a1714f")
	var wood_dark := Color("#7a4f33")
	# 상자
	var box := Rect2(8, 40, w - 88, 230)
	draw_rect(box, wood)
	draw_rect(Rect2(box.position, Vector2(box.size.x, 14)), wood_dark)
	draw_rect(box, wood_dark, false, 3.0)
	# 원통(금빛). 세로로 시간이 흐르고 가로가 음 높이다.
	var drum := Rect2(box.position.x + 18, box.position.y + 44, box.size.x - 36, 160)
	var n := maxi(1, rows.size())
	var bands := 10
	for i in bands:
		var t := float(i) / bands
		var shade := 0.75 + 0.25 * sin(t * PI)
		draw_rect(Rect2(drum.position.x, drum.position.y + drum.size.y * t, drum.size.x, drum.size.y / bands + 1), Color("#d4a937").darkened(1.0 - shade))
	draw_rect(drum, Color("#8d6e1f"), false, 2.0)
	var col_w := drum.size.x / n
	# 핀: 지금 박(pos)부터 VIEW_STEPS 박 앞까지. 낮은 음(아래 줄)이 왼쪽이다.
	var row_h := drum.size.y / VIEW_STEPS
	var base_step := floori(pos)
	for k in VIEW_STEPS + 1:
		var s := base_step + k
		if steps <= 0:
			break
		var sw := s % steps
		var y := drum.position.y + (float(s) - pos) * row_h
		if y > drum.end.y - 2:
			continue
		for r in rows.size():
			if r < grid_on.size() and sw < Array(grid_on[r]).size() and grid_on[r][sw]:
				var x := drum.position.x + col_w * (n - 1 - r + 0.5)
				var depth := 1.0 - (y - drum.position.y) / drum.size.y   # 위쪽(빗살 쪽)일수록 밝게
				draw_circle(Vector2(x, y + 4), 3.6, Color("#5d4037").lerp(Color("#3e2723"), depth))
	# 빗살(원통 위): 낮은 음이 길고 넓다
	var comb_y := drum.position.y - 6
	draw_rect(Rect2(drum.position.x - 6, comb_y - 26, drum.size.x + 12, 10), Color("#9e9e9e"))
	for r in rows.size():
		var x := drum.position.x + col_w * (n - 1 - r + 0.5)
		var len := 12.0 + 10.0 * float(r) / maxf(1.0, n - 1)
		var c := Color("#e0e0e0") if not _flash.has(r) else Color("#fff59d")
		draw_rect(Rect2(x - col_w * 0.32, comb_y - 16, col_w * 0.64, len * 0.6), c)
	# 태엽 손잡이(나비 모양). key_angle만큼 돌아 보인다.
	var kr := key_rect()
	var c0 := kr.get_center()
	draw_rect(Rect2(box.end.x - 2, c0.y - 6, kr.position.x - box.end.x + 14, 12), Color("#8d6e63"))
	var ang := key_angle
	for side in [-1.0, 1.0]:
		var dir: Vector2 = Vector2(cos(ang), sin(ang)) * float(side)
		var tip: Vector2 = c0 + dir * 30.0
		var perp: Vector2 = Vector2(-dir.y, dir.x) * 14.0
		draw_colored_polygon(PackedVector2Array([c0 + perp * 0.4, tip + perp, tip - perp, c0 - perp * 0.4]), Color("#c9a227"))
	draw_circle(c0, 9, Color("#8d6e1f"))
	# 태엽 눈금
	var gy := box.end.y + 18
	draw_rect(Rect2(8, gy, w - 16, 18), UiTheme.c("bg2"))
	draw_rect(Rect2(8, gy, (w - 16) * clampf(energy, 0.0, 1.0), 18), Color("#43a047") if energy >= MusicBox.SLOW_BELOW else Color("#fb8c00"))
	draw_rect(Rect2(8, gy, w - 16, 18), UiTheme.c("border"), false, 2.0)
	var f := UiTheme.font("body")
	draw_string(f, Vector2(8, 26), "오르골", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, UiTheme.c("ink"))
	draw_string(f, Vector2(8, gy + 40), "태엽 %d%%" % roundi(energy * 100.0), HORIZONTAL_ALIGNMENT_LEFT, -1, 16, UiTheme.c("ink_soft"))
