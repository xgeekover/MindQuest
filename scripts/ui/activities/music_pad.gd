extends MinigameBase
## 작곡 패드(창작 활동): 칸을 눌러 음을 놓고 "들어 보기"로 연주한다. 음이 4개 이상이면 "완성!".
## 1~2학년: 도·레·미·솔·라 5음 × 8박 / 3~4학년: 도~시 7음 × 8박 / 5~6학년: 도~높은 도 8음 × 16박
## 소리는 코드로 사인파를 합성한 WAV(AudioStreamWAV)로 만든다(SongSynth). 소리 파일은 만들지 않는다.
## 완성한 노래는 아이가 고를 때만 음 목록(줄·박)으로 보관함에 저장한다(E5, ADR-012).

const MIN_NOTES := 4
const MIX_RATE := SongSynth.MIX_RATE
const STEP_SEC := SongSynth.STEP_SEC
const NOTES := {
	"도": 261.63, "레": 293.66, "미": 329.63, "파": 349.23, "솔": 392.0, "라": 440.0, "시": 493.88, "높은 도": 523.25,
}
const ROW_COLORS := ["#e53935", "#fb8c00", "#f6c21c", "#43a047", "#1e88e5", "#3949ab", "#8e24aa", "#d81b60"]

var rows: Array = []        # 위에서 아래로: 높은 음 → 낮은 음
var steps := 8
var grid_on: Array = []     # grid_on[row][step] = bool
var _cells: Array = []
var _player: AudioStreamPlayer
var _done_btn: Button
var _count_lbl: Label
var _playhead := -1
var _play_t := 0.0
var _playing := false


func _build() -> void:
	match band:
		1:
			rows = ["라", "솔", "미", "레", "도"]
			steps = 8
		2:
			rows = ["시", "라", "솔", "파", "미", "레", "도"]
			steps = 8
		_:
			rows = ["높은 도", "시", "라", "솔", "파", "미", "레", "도"]
			steps = 16
	for r in rows.size():
		var line: Array = []
		line.resize(steps)
		line.fill(false)
		grid_on.append(line)
	_player = AudioStreamPlayer.new()
	_player.bus = "SFX" if AudioServer.get_bus_index("SFX") >= 0 else "Master"
	add_child(_player)

	var m := MarginContainer.new()
	m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + side, 12)
	add_child(m)
	var v := UiTheme.vbox(10)
	m.add_child(v)
	var head := UiTheme.hbox()
	head.add_child(UiTheme.label("칸을 눌러 음을 놓고 '들어 보기'로 나만의 노래를 만들어요.", 0, "ink", "bold"))
	head.get_child(0).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_child(head)
	v.add_child(UiTheme.label(_tip(), -4, "ink_soft"))
	var grid := GridContainer.new()
	grid.columns = steps + 1
	grid.add_theme_constant_override("h_separation", 4)
	grid.add_theme_constant_override("v_separation", 4)
	v.add_child(grid)
	var cell_w := 52 if steps == 8 else 46
	var cell_h := 44 if rows.size() <= 5 else (38 if rows.size() <= 7 else 34)
	for r in rows.size():
		var name_lbl := UiTheme.label(String(rows[r]), -4, "ink", "bold")
		name_lbl.custom_minimum_size = Vector2(66, cell_h)
		name_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		grid.add_child(name_lbl)
		var row_cells: Array = []
		for s in steps:
			var b := Button.new()
			b.toggle_mode = true
			b.focus_mode = Control.FOCUS_ALL
			b.custom_minimum_size = Vector2(cell_w, cell_h)
			b.tooltip_text = "%s, %d박" % [rows[r], s + 1]
			_style_cell(b, r, s, false)
			b.toggled.connect(_on_cell.bind(r, s))
			grid.add_child(b)
			row_cells.append(b)
		_cells.append(row_cells)
	var foot := UiTheme.hbox(12)
	foot.add_child(UiTheme.button("▶ 들어 보기", play_song))
	foot.add_child(UiTheme.ghost_button("모두 지우기", _clear))
	_count_lbl = UiTheme.label("", -2, "ink_soft")
	_count_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot.add_child(_count_lbl)
	_done_btn = UiTheme.button("완성!", _complete, 4)
	foot.add_child(_done_btn)
	v.add_child(foot)
	_refresh()
	say("칸을 눌러 음을 놓아 보세요.")


func _tip() -> String:
	match band:
		1: return "같은 음을 여러 번 놓거나, 계단처럼 올라가게 놓아 봐요."
		2: return "한 박에 음을 하나씩 놓으면 가락(멜로디)이 돼요. 같은 박에 여러 음을 놓으면 화음이 돼요."
	return "16박 = 4박씩 네 마디예요. 앞 두 마디를 뒤에서 조금 바꿔 되풀이하면 노래가 자연스러워요."


func _style_cell(b: Button, r: int, s: int, on: bool) -> void:
	var base := UiTheme.c("bg2")
	if steps == 16 and (s / 4) % 2 == 1:
		base = base.darkened(0.06)
	var col := Color(ROW_COLORS[r % ROW_COLORS.size()]) if on else base
	if s == _playhead:
		col = col.lightened(0.35)
	var sb := UiTheme.box(col, UiTheme.c("border"), 8, 2, 0)
	for st in ["normal", "hover", "pressed", "hover_pressed"]:
		b.add_theme_stylebox_override(st, sb)
	b.add_theme_stylebox_override("focus", UiTheme.box(Color(0, 0, 0, 0), UiTheme.c("accent"), 8, 3, 0))


func _on_cell(pressed: bool, r: int, s: int) -> void:
	grid_on[r][s] = pressed
	_style_cell(_cells[r][s], r, s, pressed)
	if pressed and not _playing:
		_play_tone(float(NOTES[rows[r]]))
	_refresh()


func set_cell(r: int, s: int, on: bool) -> void:
	var b: Button = _cells[r][s]
	b.button_pressed = on   # toggled 신호로 _on_cell이 불린다


func note_count() -> int:
	var n := 0
	for line in grid_on:
		for on in line:
			if on:
				n += 1
	return n


func _refresh() -> void:
	var n := note_count()
	_done_btn.disabled = n < MIN_NOTES
	_count_lbl.text = "음 %d개" % n if n >= MIN_NOTES else "음을 %d개 더 놓으면 완성할 수 있어요." % (MIN_NOTES - n)


func _clear() -> void:
	for r in rows.size():
		for s in steps:
			if grid_on[r][s]:
				set_cell(r, s, false)


## 사인파 합성. freqs가 비면 쉼표(무음).
func _synth(step_freqs: Array, step_sec: float) -> AudioStreamWAV:
	return SongSynth.synth(step_freqs, step_sec)


func _play_tone(freq: float) -> void:
	_player.stream = _synth([[freq]], 0.25)
	_player.play()


func build_song() -> AudioStreamWAV:
	return SongSynth.song(rows, grid_on, steps)


func play_song() -> void:
	_player.stream = build_song()
	_player.play()
	_playing = true
	_play_t = 0.0


func _process(delta: float) -> void:
	if not _playing:
		return
	_play_t += delta
	var head := int(_play_t / STEP_SEC)
	if head >= steps:
		_playing = false
		head = -1
	if head != _playhead:
		_playhead = head
		for r in rows.size():
			for s in steps:
				_style_cell(_cells[r][s], r, s, grid_on[r][s])


func _complete() -> void:
	if note_count() < MIN_NOTES:
		return
	show_feedback(true, "멋진 노래가 완성됐어요!")
	finish_creation()


## 저장용 데이터(ADR-012).
func export_data() -> Dictionary:
	return CreationCodec.encode_music(rows, steps, grid_on)


## 저장한 노래를 불러온다. 지금 패드에 없는 음·박은 건너뛰고, 모두 들어가면 true.
func load_data(doc: Dictionary) -> bool:
	if not CreationCodec.validate(doc).is_empty() or String(doc.get("kind", "")) != "music":
		return false
	var src_rows: Array = doc.get("rows", [])
	var all_fit := true
	_playing = true   # 불러오는 동안 미리 듣기 소리를 내지 않는다
	for r in rows.size():
		for s in steps:
			if grid_on[r][s]:
				set_cell(r, s, false)
	for n in doc.get("notes", []):
		var name := String(src_rows[int(n[0])])
		var r := rows.find(name)
		var s := int(n[1])
		if r < 0 or s >= steps:
			all_fit = false
			continue
		set_cell(r, s, true)
	_playing = false
	_refresh()
	return all_fit


func auto_play_for_test() -> void:
	_playing = true   # 미리 듣기 소리 생략
	for k in MIN_NOTES:
		set_cell(rows.size() - 1 - k, k, true)
	var song := build_song()
	assert(song.data.size() > 0)
	_playing = false
	_complete()
