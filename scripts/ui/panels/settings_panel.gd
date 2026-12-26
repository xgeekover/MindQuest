class_name SettingsPanel
extends ModalPanel
## 설정: 소리, 글자 크기, 고대비, 시간 제한 없음, 움직임 줄이기, 쉬는 시간 알림, 전체 화면,
## 게임 안에서는 학년 단계·지금 저장·처음 화면으로.
## Y3: 왼쪽 탭(소리·화면·조작·탐험·짓기·학습)으로 나누고, 저장·처음 화면은 아래 줄에 따로 둔다.

signal to_title

var in_game := false
var _skip_rebuild := false
var _save_timer: Timer
var _msg := ""
## X2: 키 바꾸기 — 누를 키를 기다리는 동작 id("" = 기다리지 않음)와 키 줄 안내 글
var waiting_action := ""
var _key_msg := ""


func _ready() -> void:
	title_text = "설정"
	panel_size = Vector2(1000, 640)
	super._ready()
	_save_timer = Timer.new()
	_save_timer.one_shot = true
	_save_timer.wait_time = 0.4
	_save_timer.timeout.connect(_save_quiet)
	add_child(_save_timer)


var _scroll: ScrollContainer


## 다시 그려도 보던 자리(스크롤)를 지킨다(X2: 아래쪽 키 설정을 바꿀 때 맨 위로 튀지 않게).
func rebuild() -> void:
	var keep := _scroll.scroll_vertical if is_instance_valid(_scroll) else 0
	super.rebuild()
	if keep > 0:
		_restore_scroll.call_deferred(keep)


func _restore_scroll(v: int) -> void:
	if not is_instance_valid(_scroll):
		return
	await get_tree().process_frame   # 내용 높이가 잡힌 뒤
	if is_instance_valid(_scroll):
		_scroll.scroll_vertical = v


## Y3: 왼쪽 탭 6개. 탭마다 묶음 제목(그림+선) 아래에 줄을 둔다. 저장·처음 화면은 탭 밖 아래 줄에 따로.
const TABS := [
	["sound", "소리", "sound"], ["screen", "화면", "eye"], ["control", "조작", "keyboard"],
	["explore", "탐험", "map"], ["build", "짓기", "hammer"], ["learn", "학습", "learn"],
]
## 이번 실행 동안 마지막으로 본 탭(창을 다시 열면 그 탭부터). 설정 파일에는 남기지 않는다.
static var last_tab := "sound"
var tab := ""


func set_tab(id: String) -> void:
	var known := false
	for t in TABS:
		if String(t[0]) == id:
			known = true
	if not known:
		return
	if id != "control":
		waiting_action = ""
	tab = id
	last_tab = id
	rebuild()


func current_tab() -> String:
	return tab if tab != "" else last_tab


func _build() -> void:
	if tab == "" or not _tab_known(tab):
		tab = last_tab if _tab_known(last_tab) else "sound"
	var split := UiTheme.hbox(16)
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(split)
	# 왼쪽: 탭(글자가 아주 커도 넘치지 않게 스크롤 안에)
	var tabs_col := UiTheme.vbox(6)
	tabs_col.name = "Tabs"
	for t in TABS:
		var tb := UiTheme.tab_button(String(t[1]), String(t[2]), String(t[0]) == tab, set_tab.bind(String(t[0])))
		tb.name = "Tab_" + String(t[0])
		tb.custom_minimum_size = Vector2(176, UiTheme.min_button_height())
		tabs_col.add_child(tb)
	var tabs_scroll := UiTheme.scroll(tabs_col, 0)
	tabs_scroll.custom_minimum_size = Vector2(196, 0)
	tabs_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	split.add_child(tabs_scroll)
	var sep := ColorRect.new()
	sep.color = UiTheme.c("line")
	sep.custom_minimum_size = Vector2(2, 0)
	split.add_child(sep)
	# 오른쪽: 고른 탭의 내용
	var right := UiTheme.vbox(10)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	split.add_child(right)
	var content := UiTheme.vbox(12)
	content.name = "TabContent"
	_scroll = UiTheme.scroll(content, 200)
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	right.add_child(_scroll)
	match tab:
		"sound":
			_build_sound(content)
		"screen":
			_build_screen(content)
		"control":
			_build_control(content)
		"explore":
			_build_explore(content)
		"build":
			_build_land(content)
		"learn":
			_build_learn(content)
	# 아래 줄: 게임 안에서만 저장·처음 화면(탭과 상관없이 늘 같은 자리)
	if in_game and Game.has_profile():
		var foot := UiTheme.hbox(12)
		foot.name = "Footer"
		right.add_child(foot)
		var msg := UiTheme.label(_msg, -2, "primary", "bold")
		msg.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		msg.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		foot.add_child(msg)
		var sv := UiTheme.ghost_button("지금 저장하기", _save_game)
		UiTheme.set_icon(sv, "save")
		foot.add_child(sv)
		var tt := UiTheme.ghost_button("처음 화면으로", _go_title)
		UiTheme.set_icon(tt, "home")
		foot.add_child(tt)


## 키보드 초점은 고른 탭에 둔다(첫 탭에 노란 초점 테두리가 남아 고른 것처럼 보이지 않게).
func _focus_first() -> void:
	if not is_inside_tree():
		return
	var tb := find_child("Tab_" + tab, true, false) as Control
	if tb:
		tb.grab_focus()
	else:
		super._focus_first()


func _tab_known(id: String) -> bool:
	for t in TABS:
		if String(t[0]) == id:
			return true
	return false


func _choice_row(text: String, names: Array, current: int, cb: Callable) -> Control:
	var row := HFlowContainer.new()
	row.add_theme_constant_override("h_separation", 8)
	row.add_theme_constant_override("v_separation", 8)
	row.add_child(_row_label(text))
	for i in names.size():
		var t := String(names[i])
		row.add_child(UiTheme.button(t, cb.bind(i), -2) if current == i else UiTheme.ghost_button(t, cb.bind(i), -2))
	return row


func _help(text: String) -> Label:
	var l := UiTheme.label(text, -4, "ink_soft")
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


func _build_sound(content: VBoxContainer) -> void:
	content.add_child(UiTheme.section("소리 크기", "sound"))
	content.add_child(_slider_row("전체 소리", "master_volume"))
	content.add_child(_slider_row("배경 음악", "music_volume"))
	content.add_child(_slider_row("효과음", "sfx_volume"))


func _build_screen(content: VBoxContainer) -> void:
	content.add_child(UiTheme.section("글자와 색", "eye"))
	content.add_child(_choice_row("글자 크기", ["보통", "크게", "아주 크게"], Settings.font_scale_index, _set_font))
	content.add_child(_toggle("고대비 화면", "high_contrast", "글자와 버튼을 더 또렷하게 보여요."))
	content.add_child(_toggle("움직임 줄이기", "reduce_motion", "화면 효과와 흔들림을 줄여요."))
	content.add_child(UiTheme.section("그래픽", "photo"))
	content.add_child(_choice_row("그래픽 품질", Settings.QUALITY_NAMES, Settings.graphics_quality, _set_quality))
	content.add_child(_help("느린 컴퓨터에서는 낮음이 더 부드러워요. 캐릭터 모양은 다음에 만들 때 바뀌어요."))
	content.add_child(_toggle("전체 화면", "fullscreen"))
	content.add_child(UiTheme.section("업데이트", "next"))
	content.add_child(_toggle("새 버전 알려 주기", "update_check", "켤 때 새 버전이 나왔는지 인터넷에서 확인해요. 이름과 기록은 보내지 않아요. 지금 버전은 %s이에요." % Game.app_version()))


func _build_control(content: VBoxContainer) -> void:
	content.add_child(UiTheme.section("둘러보기", "camera"))
	var names: Array = []
	var cur := 0
	for i in Settings.CAMERA_MODES.size():
		names.append(String(Settings.CAMERA_MODE_NAMES[i]))
		if Settings.camera_mode == String(Settings.CAMERA_MODES[i]):
			cur = i
	content.add_child(_choice_row("내 땅 보기", names, cur, func(i: int): _set_camera_mode(String(Settings.CAMERA_MODES[i]))))
	var vk := Settings.key_of("key_view")
	var look_help := "켜면 화면을 누른 뒤 마우스를 움직여 둘러보고, 가운데 + 표시가 가리킨 곳에 블록을 놓아요. Esc를 누르면 마우스가 풀려요. 끄면 오른쪽 단추를 누른 채 끌어 둘러봐요."
	if vk != 0:
		look_help += " 보기는 %s 키로도 바꿔요." % Settings.key_text(vk)
	content.add_child(_toggle("마우스로 바로 둘러보기", "mouse_look", "뒤에서·내 눈으로 보기에서 써요. " + look_help))
	content.add_child(_help("조작: 땅을 클릭하면 그곳으로 걸어가요(걷기 키·방향키로도 걸을 수 있어요) · 건물이나 친구를 클릭하면 말을 걸어요 · 카메라는 왼쪽의 회전·크게·작게 버튼으로 바꿔요"))
	_build_keys(content)


func _build_explore(content: VBoxContainer) -> void:
	content.add_child(UiTheme.section("탐험 섬", "map"))
	content.add_child(_toggle("길 안내 화살표", "guide_arrow", "탐험 섬에서 갈 곳을 가끔 알려 줘요."))
	content.add_child(UiTheme.section("블록 친구 도움", "friend"))
	content.add_child(_help("작품 보관함에서 고른 친구가 같이 다닐 때 도와줘요."))
	content.add_child(_toggle("빛 조각 줍기", "friend_shards", "가까운 빛 조각을 친구가 주워 와요."))
	content.add_child(_toggle("문제 힌트", "friend_hint", "구역마다 한 번, 틀린 보기를 지우거나 힌트를 열어 줘요. 힌트 하나로 세요."))
	content.add_child(_toggle("보스 방패", "friend_shield", "피하기 때마다 안개 공 한 번을 막아 줘요."))


func _build_learn(content: VBoxContainer) -> void:
	content.add_child(UiTheme.section("공부 편하게", "learn"))
	content.add_child(_toggle("시간 제한 없애기", "no_time_limit", "미니게임을 천천히 해요."))
	content.add_child(_toggle("쉬는 시간 알려 주기", "break_reminder", "오래 하면 잠깐 쉬자고 알려 줘요."))
	if in_game and Game.has_profile():
		content.add_child(UiTheme.section("학년", "chart"))
		var names: Array = []
		for g in range(1, 7):
			names.append("%d학년" % g)
		content.add_child(_choice_row("학년", names, Game.grade() - 1, func(i: int): _set_grade(i + 1)))
		content.add_child(UiTheme.label("학년에 맞는 문제가 나와요(%d~%d학년 과정)." % [Game.band() * 2 - 1, Game.band() * 2], -4, "ink_soft"))
		var gb := UiTheme.ghost_button("미미의 안내 다시 보기", func():
			close()
			EventBus.request_screen.emit.call_deferred("guide_replay"), -2)
		gb.name = "GuideReplay"
		content.add_child(gb)


## X2: 내 땅 짓기(멀리 짓기). Y3부터 짓기 탭.
func _build_land(content: VBoxContainer) -> void:
	content.add_child(UiTheme.section("내 땅 짓기", "hammer"))
	content.add_child(_toggle("멀리 짓기", "far_build", "마우스로 먼 곳에도 블록을 놓아요. 끄면 캐릭터가 블록을 들고 가까운 곳(%d칸 안)에만 쌓아요." % int(HomeRegion.REACH)))
	content.add_child(_help("짓기 키(앞에 놓기·앞 파기 등)는 조작 탭의 키 설정에서 바꿔요."))


## X2: 키 설정. 키는 버튼을 누른 뒤 쓰고 싶은 키를 누르면 바뀐다(Esc는 그만). Y3부터 조작 탭.
func _build_keys(content: VBoxContainer) -> void:
	content.add_child(UiTheme.section("키 설정", "keyboard"))
	var hint := UiTheme.label("바꿀 줄의 키 버튼을 누른 다음, 쓰고 싶은 키를 누르세요. 이미 쓰는 키를 고르면 두 줄의 키를 서로 바꿔요. 방향키로도 늘 걸을 수 있어요.", -4, "ink_soft")
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.add_child(hint)
	if _key_msg != "":
		content.add_child(UiTheme.label(_key_msg, -2, "primary", "bold"))
	var grid := GridContainer.new()
	grid.name = "KeyGrid"
	# 글자가 아주 크면 한 줄에 하나씩(넘치지 않게)
	grid.columns = 1 if Settings.font_scale_index >= 2 else 2
	grid.add_theme_constant_override("h_separation", 24)
	grid.add_theme_constant_override("v_separation", 6)
	content.add_child(grid)
	for d in Settings.KEY_DEFS:
		var a := String(d[0])
		var row := UiTheme.hbox(8)
		var l := UiTheme.label(String(d[1]), -2, "ink")
		l.custom_minimum_size = Vector2(200, 0)
		row.add_child(l)
		var t := "누를 키를 기다려요…" if waiting_action == a else Settings.key_text(Settings.key_of(a))
		var b: Button
		if waiting_action == a:
			b = UiTheme.button(t, cancel_key_wait, -4)
		else:
			b = UiTheme.ghost_button(t, start_key_wait.bind(a), -4)
		b.custom_minimum_size = Vector2(150, 0)
		b.name = "Key_" + a
		row.add_child(b)
		grid.add_child(row)
	var rk := UiTheme.ghost_button("키를 처음대로", reset_keys)
	rk.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	content.add_child(rk)


func start_key_wait(action: String) -> void:
	tab = "control"
	last_tab = "control"
	waiting_action = action
	_key_msg = "'%s'에 쓸 키를 누르세요. 그만하려면 Esc를 눌러요." % Settings.key_label(action)
	Audio.play_sfx("click")
	rebuild()


func cancel_key_wait() -> void:
	waiting_action = ""
	_key_msg = ""
	rebuild()


func reset_keys() -> void:
	waiting_action = ""
	Settings.reset_keys()
	_key_msg = "키를 처음대로 돌렸어요."
	Audio.play_sfx("click")
	Settings.save_settings()


## 기다리는 중에 누른 키를 받는다(시험도 이 함수를 부른다). 받았으면 true.
func take_key(code: int) -> bool:
	if waiting_action == "":
		return false
	var a := waiting_action
	if code == KEY_ESCAPE:
		cancel_key_wait()
		return true
	var r := Settings.set_key(a, code)
	if not r["ok"]:
		_key_msg = "그 키는 쓸 수 없어요(방향키·Esc·Enter·Tab). 다른 키를 누르세요."
		Audio.play_sfx("wrong")
		rebuild()
		return true
	waiting_action = ""
	if String(r["swapped"]) != "":
		_key_msg = "'%s'는 %s, '%s'는 %s(으)로 서로 바꿨어요." % [Settings.key_label(a), Settings.key_text(code),
			Settings.key_label(String(r["swapped"])), Settings.key_text(Settings.key_of(String(r["swapped"])))]
	else:
		_key_msg = "'%s'를 %s(으)로 바꿨어요." % [Settings.key_label(a), Settings.key_text(code)]
	Audio.play_sfx("click")
	Settings.save_settings()
	return true


func _input(event: InputEvent) -> void:
	if waiting_action == "" or not visible:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var k := event as InputEventKey
		# 물리 키가 없는 드문 입력(화면 키보드 등)은 글자 키 코드를 그대로 쓴다(영문 자판에서는 같다).
		var code := k.physical_keycode if k.physical_keycode != 0 else k.keycode
		if take_key(code):
			get_viewport().set_input_as_handled()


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


## 켜고 끄는 줄. Y3: 이름은 짧게 스위치 옆에, 설명은 그 아래 옅은 글자로.
func _toggle(text: String, prop: String, desc: String = "") -> Control:
	var cb := CheckBox.new()
	cb.text = text
	cb.name = "Toggle_" + prop
	cb.button_pressed = bool(Settings.get(prop))
	cb.custom_minimum_size = Vector2(0, UiTheme.min_button_height())
	cb.toggled.connect(_on_toggle.bind(prop))
	if desc == "":
		return cb
	var v := UiTheme.vbox(0)
	v.add_child(cb)
	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_left", 12)
	m.add_child(_help(desc))
	v.add_child(m)
	return v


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


## Q4(OD-Q02): 학년(1~6). 학년군도 함께 바뀐다.
func _set_grade(g: int) -> void:
	Game.set_grade(g)
	Game.save_now()
	_msg = "%d학년으로 바꿨어요." % g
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
