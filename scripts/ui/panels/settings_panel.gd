class_name SettingsPanel
extends ModalPanel
## 설정: 소리, 글자 크기, 고대비, 읽어 주기, 시간 제한 없음, 움직임 줄이기, 쉬는 시간 알림, 전체 화면,
## 게임 안에서는 학년 단계·지금 저장·처음 화면으로.

signal to_title

var in_game := false
var _skip_rebuild := false
var _save_timer: Timer
var _msg := ""


func _ready() -> void:
	title_text = "설정"
	panel_size = Vector2(1000, 640)
	super._ready()
	_save_timer = Timer.new()
	_save_timer.one_shot = true
	_save_timer.wait_time = 0.4
	_save_timer.timeout.connect(_save_quiet)
	add_child(_save_timer)


func _build() -> void:
	var content := UiTheme.vbox(12)
	body.add_child(UiTheme.scroll(content, 500))
	content.add_child(UiTheme.label("소리", 2, "ink", "bold"))
	content.add_child(_slider_row("전체 소리", "master_volume"))
	content.add_child(_slider_row("배경 음악", "music_volume"))
	content.add_child(_slider_row("효과음", "sfx_volume"))
	content.add_child(UiTheme.label("보기와 읽기", 2, "ink", "bold"))
	var fs := UiTheme.hbox(8)
	fs.add_child(_row_label("글자 크기"))
	for i in 3:
		var t := ["보통", "크게", "아주 크게"][i] as String
		fs.add_child(UiTheme.button(t, _set_font.bind(i), -2) if Settings.font_scale_index == i else UiTheme.ghost_button(t, _set_font.bind(i), -2))
	content.add_child(fs)
	content.add_child(_toggle("고대비 화면 (글자와 버튼을 더 또렷하게)", "high_contrast"))
	content.add_child(_toggle("문제 읽어 주기 (컴퓨터 음성)", "tts_enabled"))
	content.add_child(_toggle("1~2학년은 읽어 주기 자동으로 켜기", "tts_auto_for_band1"))
	if not Tts.is_available():
		content.add_child(UiTheme.label("이 컴퓨터에서는 읽어 주기 음성을 찾지 못했어요.", -4, "warn"))
	content.add_child(UiTheme.label("편하게 하기", 2, "ink", "bold"))
	content.add_child(_toggle("시간 제한 없애기 (미니게임을 천천히)", "no_time_limit"))
	content.add_child(_toggle("움직임 줄이기 (화면 효과를 줄여요)", "reduce_motion"))
	content.add_child(_toggle("오래 하면 쉬는 시간 알려 주기", "break_reminder"))
	content.add_child(_toggle("전체 화면", "fullscreen"))
	var gq := UiTheme.hbox(8)
	gq.add_child(_row_label("그래픽 품질"))
	for i in 3:
		var t := String(Settings.QUALITY_NAMES[i])
		gq.add_child(UiTheme.button(t, _set_quality.bind(i), -2) if Settings.graphics_quality == i else UiTheme.ghost_button(t, _set_quality.bind(i), -2))
	content.add_child(gq)
	content.add_child(UiTheme.label("느린 컴퓨터에서는 낮음이 더 부드러워요. 캐릭터 모양은 다음에 만들 때 바뀌어요.", -4, "ink_soft"))
	var cm := UiTheme.hbox(8)
	cm.add_child(_row_label("내 땅 보기"))
	for i in Settings.CAMERA_MODES.size():
		var t := String(Settings.CAMERA_MODE_NAMES[i])
		var mid := String(Settings.CAMERA_MODES[i])
		cm.add_child(UiTheme.button(t, _set_camera_mode.bind(mid), -2) if Settings.camera_mode == mid else UiTheme.ghost_button(t, _set_camera_mode.bind(mid), -2))
	content.add_child(cm)
	content.add_child(UiTheme.label("뒤에서·내 눈으로 보기에서는 마우스 오른쪽 단추를 누른 채 끌면 둘러봐요.", -4, "ink_soft"))
	if in_game and Game.has_profile():
		content.add_child(UiTheme.label("학습", 2, "ink", "bold"))
		var br := UiTheme.hbox(8)
		br.add_child(_row_label("학년 단계"))
		for b in [1, 2, 3]:
			var t := "%d~%d학년" % [b * 2 - 1, b * 2]
			br.add_child(UiTheme.button(t, _set_band.bind(b), -2) if Game.band() == b else UiTheme.ghost_button(t, _set_band.bind(b), -2))
		content.add_child(br)
		var row := UiTheme.hbox(12)
		row.add_child(UiTheme.ghost_button("지금 저장하기", _save_game))
		row.add_child(UiTheme.ghost_button("처음 화면으로", _go_title))
		content.add_child(row)
		if _msg != "":
			content.add_child(UiTheme.label(_msg, -2, "primary", "bold"))
	content.add_child(UiTheme.label("조작: 땅을 클릭하면 그곳으로 걸어가요(WASD·방향키로도 걸을 수 있어요) · 건물이나 친구를 클릭하면 말을 걸어요 · 카메라는 왼쪽의 회전·크게·작게 버튼으로 바꿔요", -4, "ink_soft"))


func _set_camera_mode(m: String) -> void:
	Settings.camera_mode = m
	Audio.play_sfx("click")
	Settings.save_settings()


func _row_label(t: String) -> Label:
	var l := UiTheme.label(t, 0, "ink")
	l.custom_minimum_size = Vector2(200, 0)
	return l


func _slider_row(text: String, prop: String) -> Control:
	var row := UiTheme.hbox(12)
	row.add_child(_row_label(text))
	var s := HSlider.new()
	s.min_value = 0.0
	s.max_value = 1.0
	s.step = 0.05
	s.value = float(Settings.get(prop))
	s.custom_minimum_size = Vector2(360, 32)
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var pct := UiTheme.label("%d%%" % roundi(s.value * 100), 0, "ink_soft")
	pct.custom_minimum_size = Vector2(70, 0)
	s.value_changed.connect(func(v: float):
		Settings.set(prop, v)
		pct.text = "%d%%" % roundi(v * 100)
		Audio.apply_volumes()
		_save_timer.start())
	row.add_child(s)
	row.add_child(pct)
	return row


func _toggle(text: String, prop: String) -> CheckBox:
	var cb := CheckBox.new()
	cb.text = text
	cb.button_pressed = bool(Settings.get(prop))
	cb.custom_minimum_size = Vector2(0, UiTheme.min_button_height())
	cb.toggled.connect(_on_toggle.bind(prop))
	return cb


func _on_toggle(on: bool, prop: String) -> void:
	Settings.set(prop, on)
	if prop == "fullscreen":
		Settings.apply_display()
	Audio.play_sfx("click")
	# 글자·대비가 바뀌는 항목만 창을 다시 그린다(다른 항목은 포커스를 유지).
	_skip_rebuild = not (prop in ["high_contrast"])
	Settings.save_settings()
	_skip_rebuild = false


func _set_quality(i: int) -> void:
	Settings.graphics_quality = i
	Settings.apply_quality()
	Audio.play_sfx("click")
	Settings.save_settings()


func _set_font(i: int) -> void:
	Settings.font_scale_index = i
	Settings.save_settings()


func _save_quiet() -> void:
	_skip_rebuild = true
	Settings.save_settings()
	_skip_rebuild = false


func _set_band(b: int) -> void:
	Game.set_band(b)
	Game.save_now()
	_msg = "%d~%d학년 과정으로 바꿨어요." % [b * 2 - 1, b * 2]
	rebuild()


func _save_game() -> void:
	_msg = "저장했어요." if Game.save_now() else "저장하지 못했어요. 잠시 뒤에 다시 해 보세요."
	rebuild()


func _go_title() -> void:
	Game.save_now()
	to_title.emit()


func on_settings_changed() -> void:
	if not _skip_rebuild:
		rebuild()
