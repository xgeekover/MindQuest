extends MinigameBase
## 오르골 만들기(창작 활동, O 3.6.0. 예전 이름 "작곡 패드"). 칸을 눌러 음(핀)을 놓고, 태엽을 감아 오르골을 돌린다.
## - 음: 1~2학년 도~높은 도(8음) / 3~4학년 낮은 솔~높은 도(11음) / 5~6학년 낮은 솔~높은 솔(15음)
## - 길이: 16~64박(학년군별, MusicBox.BAND_LENGTHS), 4박·3박(왈츠), 빠르기 세 가지. 한 화면에 16박씩 넘겨 본다.
## - "처음부터 듣기"는 한 번 들려주고, "오르골 돌리기"는 감은 태엽만큼 되풀이하다 풀려 가면 느려지며 멈춘다.
## - 예제 곡은 저작권이 끝난 곡과 새로 지은 곡만 넣는다(MusicBox.examples).
## 소리는 코드로 만든 빗살 소리(MusicBoxPlayer)라 소리 파일을 더하지 않는다. 완성한 곡은 아이가 고를 때만 보관함에 저장한다(ADR-012).

const MIN_NOTES := 4

var rows: Array = []                 # 위 → 아래(높은 음 → 낮은 음)
var steps := 16
var meter := 4
var tempo := "normal"
var grid_on: Array:
	get:
		return _grid.grid_on if _grid else []
var _grid: RollGrid
var _view: MusicBoxView
var _player: MusicBoxPlayer
var _done_btn: Button
var _count_lbl: Label
var _page_lbl: Label
var _len_opt: OptionButton
var _meter_opt: OptionButton
var _tempo_opt: OptionButton
var _example_opt: OptionButton
var _run_btn: Button
var _playing := false                # true인 동안 칸을 눌러도 미리 듣기 소리를 내지 않는다(불러오기·시험)
var _armed_example := ""             # 지금 곡을 지우고 예제를 불러올지 한 번 더 묻는 중


func _build() -> void:
	rows = MusicBox.rows_for(band)
	steps = int(MusicBox.BAND_DEFAULT_LENGTH.get(band, 32))
	_player = MusicBoxPlayer.new()
	add_child(_player)
	_player.step_played.connect(_on_step)
	_player.finished.connect(_on_finished)

	var m := MarginContainer.new()
	m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + side, 10)
	add_child(m)
	# 큰 글자에서는 다 안 들어갈 수 있어 세로로 굴려 볼 수 있게 한다(보통 글자에서는 다 들어가 굴림막대가 안 보임).
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	m.add_child(scroll)
	var v := UiTheme.vbox(8)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(v)
	v.add_child(UiTheme.label("칸을 눌러 핀(음)을 꽂고, 태엽을 감아 오르골을 돌려 봐요.", 0, "ink", "bold"))
	var tip := UiTheme.label(_tip(), -4, "ink_soft")
	tip.autowrap_mode = TextServer.AUTOWRAP_OFF          # 한 줄만: 넘치면 … 으로 줄이고 전체는 말풍선 도움말로
	tip.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	tip.clip_text = true
	tip.tooltip_text = _tip()
	tip.mouse_filter = Control.MOUSE_FILTER_STOP
	v.add_child(tip)

	var mid := UiTheme.hbox(14)
	v.add_child(mid)
	var left := UiTheme.vbox(6)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mid.add_child(left)
	_grid = RollGrid.new()
	_grid.setup(rows, steps, meter)
	_grid.cell_changed.connect(_on_cell)
	_grid.page_changed.connect(func(_p): _refresh_page())
	left.add_child(_grid)
	var nav := HFlowContainer.new()          # 큰 글자에서 폭이 모자라면 다음 줄로 넘어간다
	nav.add_theme_constant_override("h_separation", 8)
	nav.add_theme_constant_override("v_separation", 6)
	nav.add_child(UiTheme.ghost_button("◀ 앞", func(): _grid.set_page(_grid.page - 1), -4))
	_page_lbl = UiTheme.label("", -4, "ink_soft")
	nav.add_child(_page_lbl)
	nav.add_child(UiTheme.ghost_button("뒤 ▶", func(): _grid.set_page(_grid.page + 1), -4))
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(4, 0)
	nav.add_child(gap)
	_len_opt = _option("길이", [], _on_length)
	for n in MusicBox.lengths_for(band):
		_len_opt.add_item("%d박" % int(n))
	nav.add_child(_len_opt)
	_meter_opt = _option("박자", ["4박", "3박(왈츠)"], _on_meter)
	nav.add_child(_meter_opt)
	_tempo_opt = _option("빠르기", [MusicBox.TEMPO_NAMES["slow"], MusicBox.TEMPO_NAMES["normal"], MusicBox.TEMPO_NAMES["fast"]], _on_tempo)
	nav.add_child(_tempo_opt)
	left.add_child(nav)

	var right := UiTheme.vbox(6)
	mid.add_child(right)
	_view = MusicBoxView.new()
	_view.wind_pressed.connect(wind)
	right.add_child(_view)
	var rb := HFlowContainer.new()
	rb.add_theme_constant_override("h_separation", 6)
	rb.add_theme_constant_override("v_separation", 6)
	rb.custom_minimum_size = Vector2(MusicBoxView.MIN_SIZE.x, 0)
	rb.add_child(UiTheme.button("태엽 감기", wind, -4))
	_run_btn = UiTheme.button("오르골 돌리기", run_box, -4)
	rb.add_child(_run_btn)
	right.add_child(rb)

	var foot := HFlowContainer.new()
	foot.add_theme_constant_override("h_separation", 10)
	foot.add_theme_constant_override("v_separation", 6)
	foot.add_child(UiTheme.button("▶ 처음부터 듣기", play_song, -2))
	foot.add_child(UiTheme.ghost_button("멈추기", stop_song, -2))
	foot.add_child(UiTheme.ghost_button("모두 지우기", _clear, -2))
	_example_opt = OptionButton.new()
	_example_opt.add_item("예제 곡 불러오기")
	for e in MusicBox.examples():
		_example_opt.add_item(String(e["name"]))
	_example_opt.tooltip_text = "저작권이 끝난 곡과 이 게임을 위해 새로 지은 곡이에요."
	_example_opt.item_selected.connect(_on_example)
	foot.add_child(_example_opt)
	_count_lbl = UiTheme.label("", -4, "ink_soft")
	_count_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot.add_child(_count_lbl)
	_done_btn = UiTheme.button("완성!", _complete, 2)
	foot.add_child(_done_btn)
	v.add_child(foot)
	_sync_options()
	_refresh()
	say("칸을 눌러 음을 놓아 보세요.")


func _option(tip: String, items: Array, cb: Callable) -> OptionButton:
	var o := OptionButton.new()
	o.tooltip_text = tip
	o.add_theme_font_size_override("font_size", UiTheme.body_size() - 4)
	for it in items:
		o.add_item(String(it))
	o.item_selected.connect(cb)
	return o


func _tip() -> String:
	match band:
		1: return "같은 음을 이어 놓거나 계단처럼 놓아 봐요. 길이를 늘리면 화면을 넘겨 가며 길게 만들 수 있어요."
		2: return "한 박에 음 하나면 가락, 여러 개면 화음이에요. 마디 첫 박에 낮은 음을 놓으면 반주가 돼요."
	return "3박(왈츠)으로 바꾸고 마디마다 낮은 음 반주를 넣어 봐요. 앞 마디를 뒤에서 조금 바꿔 되풀이하면 노래가 자연스러워요."


func _sync_options() -> void:
	_len_opt.select(maxi(0, MusicBox.lengths_for(band).find(steps)))
	_meter_opt.select(0 if meter == 4 else 1)
	_tempo_opt.select(maxi(0, ["slow", "normal", "fast"].find(tempo)))


func _on_cell(r: int, _s: int, on: bool) -> void:
	_armed_example = ""
	if on and not _playing:
		_player.strike(String(rows[r]))
	_refresh()


func set_cell(r: int, s: int, on: bool) -> void:
	_grid.set_cell(r, s, on)


func note_count() -> int:
	return _grid.note_count()


func _refresh() -> void:
	var n := note_count()
	_done_btn.disabled = n < MIN_NOTES
	_count_lbl.text = "음 %d개" % n if n >= MIN_NOTES else "음을 %d개 더 놓으면 완성할 수 있어요." % (MIN_NOTES - n)
	_view.set_song(rows, _grid.grid_on, steps)
	_refresh_page()


func _refresh_page() -> void:
	var from := _grid.page * MusicBox.PAGE
	var to := mini(steps, from + MusicBox.PAGE)
	_page_lbl.text = "%d~%d마디 / 모두 %d마디" % [from / meter + 1, ceili(float(to) / meter), ceili(float(steps) / meter)]


func _on_length(i: int) -> void:
	set_length(int(MusicBox.lengths_for(band)[i]))


## 길이를 바꾼다. 줄이면 뒤쪽 음이 사라지므로 그 수를 알려 준다.
func set_length(n: int) -> void:
	if n == steps or not n in MusicBox.lengths_for(band):
		return
	var lost := 0
	for line in _grid.grid_on:
		for s in range(n, Array(line).size()):
			if line[s]:
				lost += 1
	stop_song()
	steps = n
	_grid.resize(n)
	_sync_options()
	_refresh()
	if lost > 0:
		show_feedback(false, "길이를 줄여 뒤쪽 음 %d개가 빠졌어요." % lost)


func _on_meter(i: int) -> void:
	meter = 4 if i == 0 else 3
	_grid.meter = meter
	_grid.queue_redraw()
	_refresh_page()


func _on_tempo(i: int) -> void:
	tempo = ["slow", "normal", "fast"][clampi(i, 0, 2)]
	_player.step_sec = float(MusicBox.TEMPO[tempo])


func _clear() -> void:
	var was := _playing
	_playing = true
	for r in rows.size():
		for s in steps:
			_grid.set_cell(r, s, false)
	_playing = was
	_refresh()


## 태엽을 한 번(+25%) 감는다.
func wind() -> void:
	_player.energy = MusicBox.wind(_player.energy)
	_view.energy = _player.energy
	_view.key_angle += PI * 0.5
	_view.queue_redraw()
	Audio.play_sfx("click")


## 태엽으로 오르골을 돌린다(감은 만큼 되풀이). 안 감았으면 감으라고 알려 준다.
func run_box() -> void:
	if note_count() == 0:
		show_feedback(false, "핀(음)을 먼저 놓아요.")
		return
	if _player.energy <= 0.0:
		show_feedback(false, "먼저 태엽을 감아요.")
		return
	_player.play(rows, _grid.grid_on, steps, float(MusicBox.TEMPO[tempo]), true)


## 처음부터 한 번 듣기(태엽 없이).
func play_song() -> void:
	_player.play(rows, _grid.grid_on, steps, float(MusicBox.TEMPO[tempo]), false)


func stop_song() -> void:
	_player.stop()


func _on_step(s: int) -> void:
	_grid.set_playhead(s)
	_view.pluck(s)
	_view.energy = _player.energy
	if _player.spring:
		_view.key_angle -= 0.35


func _on_finished() -> void:
	_grid.set_playhead(-1)
	_view.energy = _player.energy
	_view.queue_redraw()


func _on_example(i: int) -> void:
	if i <= 0:
		return
	var e: Dictionary = MusicBox.examples()[i - 1]
	_example_opt.select(0)
	if note_count() > 0 and _armed_example != String(e["id"]):
		_armed_example = String(e["id"])
		show_feedback(false, "지금 곡을 지우고 '%s'을(를) 불러오려면 한 번 더 골라요." % e["name"])
		return
	_armed_example = ""
	var all_fit := load_example(String(e["id"]))
	if all_fit:
		show_feedback(true, "'%s'을(를) 불러왔어요. %s" % [e["name"], e["credit"]])
	else:
		show_feedback(true, "'%s'을(를) 불러왔어요. 이 학년 오르골에 없는 음은 빠졌어요." % e["name"])


## 예제 곡을 불러온다. 학년 범위 밖 음이 있으면 false.
func load_example(id: String) -> bool:
	var e := MusicBox.example(id)
	if e.is_empty():
		return false
	var names: Array = []
	var notes: Array = []
	for n in e["notes"]:
		var nm := String(n[1])
		if not nm in names:
			names.append(nm)
		notes.append([names.find(nm), int(n[0])])
	return load_data({"v": CreationCodec.VERSION, "kind": "music", "rows": names, "steps": int(e["steps"]),
		"notes": notes, "meter": int(e["meter"]), "tempo": String(e["tempo"])})


func build_song() -> AudioStreamWAV:
	return MusicBoxPlayer.tine()


func _complete() -> void:
	if note_count() < MIN_NOTES:
		return
	stop_song()
	show_feedback(true, "멋진 오르골 곡이 완성됐어요!")
	finish_creation()


## 저장용 데이터(ADR-012).
func export_data() -> Dictionary:
	return CreationCodec.encode_music(rows, steps, _grid.grid_on, meter, tempo)


## 저장한 노래를 불러온다. 길이·박자·빠르기도 따른다. 지금 오르골에 없는 음·박은 건너뛰고, 모두 들어가면 true.
func load_data(doc: Dictionary) -> bool:
	if not CreationCodec.validate(doc).is_empty() or String(doc.get("kind", "")) != "music":
		return false
	stop_song()
	var src_rows: Array = doc.get("rows", [])
	var want := int(doc.get("steps", 16))
	var lens: Array = MusicBox.lengths_for(band)
	var n := int(lens[lens.size() - 1])
	for l in lens:
		if int(l) >= want:
			n = int(l)
			break
	var all_fit := want <= n
	meter = int(doc.get("meter", 4))
	tempo = String(doc.get("tempo", "normal"))
	_grid.meter = meter
	_playing = true   # 불러오는 동안 미리 듣기 소리를 내지 않는다
	_clear()
	steps = n
	_grid.resize(n)
	_grid.set_page(0)
	for note in doc.get("notes", []):
		var r := rows.find(String(src_rows[int(note[0])]))
		var s := int(note[1])
		if r < 0 or s >= steps:
			all_fit = false
			continue
		_grid.set_cell(r, s, true)
	_playing = false
	_player.step_sec = float(MusicBox.TEMPO.get(tempo, MusicBox.TEMPO["normal"]))
	_sync_options()
	_refresh()
	return all_fit


func auto_play_for_test() -> void:
	_playing = true   # 미리 듣기 소리 생략
	for k in MIN_NOTES:
		set_cell(rows.size() - 1 - k, k, true)
	assert(build_song().data.size() > 0)
	_playing = false
	_complete()
