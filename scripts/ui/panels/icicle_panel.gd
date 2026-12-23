class_name IciclePanel
extends ModalPanel
## S4: 고드름 실로폰. 역 옆에 매달린 고드름 여덟 개(도~높은 도)를 눌러 소리를 낸다. 고드름이 길수록 낮은 소리.
## 오르골 곡(예제 곡, 작품 보관함의 내 노래)을 고르면 고드름이 저절로 울리며 연주한다(MusicBoxPlayer 다시 씀).
## 소리 파일을 더하지 않는다. 범위 밖 음(낮은 솔 등)은 소리만 나고 빛나는 고드름은 없다.

const NOTES := ["도", "레", "미", "파", "솔", "라", "시", "높은 도"]
const COLORS := ["#e3f2fd", "#d6ecfb", "#c9e6f9", "#bde0f7", "#b0d9f5", "#a3d3f3", "#97cdf1", "#8ac6ef"]

var player: MusicBoxPlayer
var playing_name := ""
var _row: Row
var _stopping := false


## 고드름 줄(그리기 + 누르기). lit[i] > 0이면 빛난다.
class Row extends Control:
	signal hit(index: int)
	var lit: Array = [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP

	func rect_of(i: int) -> Rect2:
		var n := NOTES.size()
		var w := size.x / float(n)
		var long := size.y - 80.0
		var h := long * (1.0 - 0.07 * float(i))
		return Rect2(w * float(i) + w * 0.2, 40.0, w * 0.6, h)

	func index_at(p: Vector2) -> int:
		for i in NOTES.size():
			var r := rect_of(i)
			if p.x >= r.position.x - 6.0 and p.x <= r.end.x + 6.0 and p.y >= 0.0 and p.y <= r.end.y + 8.0:
				return i
		return -1

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			var i := index_at(event.position)
			if i >= 0:
				hit.emit(i)
			accept_event()

	func _process(delta: float) -> void:
		var changed := false
		for i in lit.size():
			if lit[i] > 0.0:
				lit[i] = maxf(0.0, lit[i] - delta * 2.5)
				changed = true
		if changed:
			queue_redraw()

	func _draw() -> void:
		draw_rect(Rect2(0, 0, size.x, 34.0), Color("#6d4c41"))
		draw_rect(Rect2(0, 26.0, size.x, 14.0), Color("#fbfdff"))
		for i in NOTES.size():
			var r := rect_of(i)
			var col := Color(COLORS[i]).lerp(Color("#ffca28"), float(lit[i]))
			var pts := PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), Vector2(r.get_center().x, r.end.y)])
			draw_colored_polygon(pts, col)
			pts.append(r.position)
			draw_polyline(pts, Color("#5b8db8"), 2.0)
			var f := get_theme_default_font()
			var nm := String(NOTES[i])
			var fs := 22
			var tw := f.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
			draw_string(f, Vector2(r.get_center().x - tw * 0.5, r.end.y + 28.0), nm, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, UiTheme.c("ink"))


func _ready() -> void:
	title_text = "고드름 실로폰"
	accent = Color("#4FC3F7")
	panel_size = Vector2(1180, 660)
	player = MusicBoxPlayer.new()
	add_child(player)
	player.step_played.connect(_on_step)
	player.finished.connect(func():
		playing_name = ""
		if is_inside_tree() and not _stopping:
			rebuild())
	super._ready()


func close() -> void:
	_stopping = true
	if player:
		player.stop()
	super.close()


func _build() -> void:
	body.add_child(UiTheme.label(_tip(), -2, "ink_soft"))
	_row = Row.new()
	_row.name = "Icicles"
	_row.custom_minimum_size = Vector2(1100, 330)
	_row.hit.connect(strike)
	body.add_child(_row)
	var songs := UiTheme.hbox(10)
	songs.name = "Songs"
	body.add_child(songs)
	songs.add_child(UiTheme.label("곡 연주:", 0, "ink", "bold"))
	for e in MusicBox.examples():
		var nm := String(e["name"])
		songs.add_child(UiTheme.button(nm, play_example.bind(String(e["id"])), -4) if playing_name == nm
				else UiTheme.ghost_button(nm, play_example.bind(String(e["id"])), -4))
	var mine := Studio.list("music") if Game.has_profile() else []
	if not mine.is_empty():
		var row2 := HFlowContainer.new()
		body.add_child(row2)
		row2.add_child(UiTheme.label("내 노래:", 0, "ink", "bold"))
		for e in mine:
			var t := Studio.title_of(e)
			row2.add_child(UiTheme.ghost_button(t, play_mine.bind(String(e["id"])), -4))
	var act := UiTheme.hbox(12)
	body.add_child(act)
	if playing_name != "":
		act.add_child(UiTheme.label("지금 연주: %s" % playing_name, -2, "primary", "bold"))
	act.add_child(UiTheme.spacer())
	if playing_name != "":
		act.add_child(UiTheme.ghost_button("멈추기", func(): player.stop(), 0))
	act.add_child(UiTheme.ghost_button("닫기", close, 0))


func _tip() -> String:
	match Game.band() if Game.has_profile() else 1:
		1: return "고드름을 눌러 보세요. 긴 고드름은 낮은 소리, 짧은 고드름은 높은 소리가 나요."
		2: return "길이가 길수록 천천히 떨려서 낮은 소리가 나요. 도부터 높은 도까지 차례로 눌러 볼까요?"
	return "소리의 높낮이는 떨림의 빠르기에 따라 달라져요. 짧은 고드름일수록 빨리 떨려 높은 소리가 나요."


## 고드름 하나를 울린다.
func strike(i: int) -> void:
	if i < 0 or i >= NOTES.size():
		return
	player.strike(String(NOTES[i]))
	if _row:
		_row.lit[i] = 1.0
		_row.queue_redraw()


func play_example(id: String) -> void:
	var e := MusicBox.example(id)
	if e.is_empty():
		return
	var rows: Array = MusicBox.SCALE.duplicate()
	var steps := int(e["steps"])
	var grid: Array = []
	for r in rows.size():
		var line: Array = []
		line.resize(steps)
		line.fill(false)
		grid.append(line)
	for n in e["notes"]:
		var r := rows.find(String(n[1]))
		if r >= 0 and int(n[0]) < steps:
			grid[r][int(n[0])] = true
	_start(String(e["name"]), rows, grid, steps, float(MusicBox.TEMPO.get(String(e.get("tempo", "normal")), 0.32)))


func play_mine(cid: String) -> void:
	var res := Studio.load_creation(cid)
	if not res["ok"]:
		EventBus.toast.emit("이 노래를 열 수 없어요.", "info")
		return
	var doc: Dictionary = res["data"]
	var t := String(doc.get("tempo", "normal"))
	_start(Studio.title_of(Studio.entry(cid)), Array(doc.get("rows", [])), CreationCodec.music_grid(doc), int(doc.get("steps", 8)),
			float(MusicBox.TEMPO.get(t, MusicBox.TEMPO["normal"])))


func _start(nm: String, rows: Array, grid: Array, steps: int, step_sec: float) -> void:
	player.stop()
	playing_name = nm
	rebuild()
	player.play(rows, grid, steps, step_sec)


func _on_step(step: int) -> void:
	if _row == null:
		return
	for r in player.rows.size():
		if r < player.grid.size() and step < Array(player.grid[r]).size() and player.grid[r][step]:
			var i := NOTES.find(String(player.rows[r]))
			if i >= 0:
				_row.lit[i] = 1.0
	_row.queue_redraw()
