extends "res://tests/test_case.gd"
## Y2 HUD·처음 화면(PLAN_Y): 아래 메뉴 아이콘+글, 카메라 판 접기·펼치기, 위쪽 정보 묶음 그림,
## 알림 띠(반투명·왼쪽 색 막대·그림), 처음 화면 블록 글자 로고. 고대비는 예전 모양.

var tree: SceneTree
var _old_hc := false
var _old_font := 1
var _old_open := true


func before_all() -> void:
	tree = Engine.get_main_loop()
	_old_hc = Settings.high_contrast
	_old_font = Settings.font_scale_index
	_old_open = Hud.camera_open
	Settings.high_contrast = false


func after_all() -> void:
	Settings.high_contrast = _old_hc
	Settings.font_scale_index = _old_font
	Hud.camera_open = _old_open


func _lum(c: Color) -> float:
	var f := func(v: float) -> float: return v / 12.92 if v <= 0.04045 else pow((v + 0.055) / 1.055, 2.4)
	return 0.2126 * f.call(c.r) + 0.7152 * f.call(c.g) + 0.0722 * f.call(c.b)


func _ratio(a: Color, b: Color) -> float:
	var x := _lum(a)
	var y := _lum(b)
	return (maxf(x, y) + 0.05) / (minf(x, y) + 0.05)


func _frames(n: int = 1) -> void:
	for i in n:
		await tree.process_frame


func _make_hud() -> Hud:
	var holder := Control.new()
	holder.size = Vector2(1280, 720)
	tree.root.add_child(holder)
	var h := Hud.new()
	holder.add_child(h)
	return h


func _free(h: Node) -> void:
	h.get_parent().queue_free()


func _menu_row(h: Hud) -> HBoxContainer:
	return (h._menu_buttons[0] as Button).get_parent() as HBoxContainer


func test_01_menu_icons_and_text() -> void:
	Hud.camera_open = true
	var h := _make_hud()
	await _frames(2)
	eq(h._menu_buttons.size(), 9, "아래 메뉴 5개 + 더 보기 + 펼친 줄 3개(Q4)")
	var labels: Array = []
	for b in h._menu_buttons:
		var btn := b as Button
		labels.append(btn.text)
		ok(btn.icon != null, "메뉴 그림 있음: " + btn.text)
		eq(btn.vertical_icon_alignment, VERTICAL_ALIGNMENT_TOP, "그림은 글자 위: " + btn.text)
		eq(btn.focus_mode, Control.FOCUS_NONE, "키보드 초점 없음(X2): " + btn.text)
		ok(btn.size.y >= UiTheme.min_button_height(), "메뉴 버튼 높이 %d 이상: %s" % [UiTheme.min_button_height(), btn.text])
	eq(labels, ["퀘스트", "도감", "업적", "가방", "상점", "미션", "학습 기록", "설정", "더 보기"], "메뉴 글자(Q4: 늘 보이는 다섯 + 더 보기)")
	ok(not h.find_child("MoreMenus", true, false).visible, "더 보기 줄은 처음에 접힘")
	h.toggle_more()
	ok(h.find_child("MoreMenus", true, false).visible, "더 보기를 누르면 펼쳐짐")
	h.toggle_more()
	for id in Hud.MENU_ICONS:
		ok(UiIcons.has(String(Hud.MENU_ICONS[id])), "메뉴 그림 이름 있음: " + String(id))
	_free(h)


func test_02_menu_fits_big_font() -> void:
	for fi in [0, 1, 2]:
		Settings.font_scale_index = fi
		UiTheme.build()
		var h := _make_hud()
		await _frames(2)
		var row := _menu_row(h)
		var r := row.get_global_rect()
		ok(r.position.x >= 0 and r.end.x <= 1280, "글자 크기 %d: 메뉴 줄이 화면 안(%.0f~%.0f)" % [fi, r.position.x, r.end.x])
		ok(r.end.y <= 720 and r.position.y > 360, "글자 크기 %d: 메뉴 줄은 화면 아래쪽" % fi)
		# 카메라 판이 메뉴 줄·목표 칸과 겹치지 않는다
		var cam := h.find_child("CameraPanel", true, false) as Control
		ok(cam != null and not cam.get_global_rect().intersects(r), "글자 크기 %d: 카메라 판이 메뉴와 안 겹침" % fi)
		_free(h)
	Settings.font_scale_index = _old_font
	UiTheme.build()


func test_03_camera_fold() -> void:
	Hud.camera_open = true
	var h := _make_hud()
	await _frames(2)
	ok(h.is_camera_open(), "처음에는 카메라 버튼이 펼쳐져 있음")
	eq(h._camera_buttons.size(), 4, "카메라 버튼 4개")
	for b in h._camera_buttons:
		ok((b as Button).icon != null and (b as Button).is_visible_in_tree(), "카메라 버튼 그림·보임: " + (b as Button).text)
	var cam := h.find_child("CameraPanel", true, false) as Control
	var open_h := cam.size.y
	eq(h._cam_toggle.text, "접기", "펼친 동안 버튼 글자는 접기")
	h._cam_toggle.pressed.emit()
	await _frames(2)
	ok(not h.is_camera_open(), "접기를 누르면 접힘")
	for b in h._camera_buttons:
		ok(not (b as Button).is_visible_in_tree(), "접으면 카메라 버튼 숨김: " + (b as Button).text)
	eq(h._cam_toggle.text, "펼치기", "접힌 동안 버튼 글자는 펼치기")
	ok(cam.size.y < open_h - 100, "접으면 판이 작아짐(%.0f → %.0f)" % [open_h, cam.size.y])
	# 다시 만들어도(설정 바꿈 등) 접힌 채로
	h.rebuild()
	await _frames(2)
	ok(not h.is_camera_open(), "다시 그려도 접힌 상태 유지")
	h.set_menu_enabled(false)
	ok(h._cam_toggle.disabled, "창이 열리면 접기 버튼도 꺼짐")
	h.set_menu_enabled(true)
	h.toggle_camera_panel()
	await _frames(1)
	ok(h.is_camera_open(), "펼치기를 누르면 다시 펼쳐짐")
	_free(h)
	Hud.camera_open = true


func test_04_top_info_icons() -> void:
	var h := _make_hud()
	await _frames(1)
	var names: Array = []
	for tr in h.find_children("*", "TextureRect", true, false):
		names.append(String(tr.get_meta("icon_name", "")))
	for n in ["star", "coin", "home", "flag", "camera"]:
		ok(names.has(n), "위쪽·카메라 묶음 그림: " + n)
	var pill := h._level_label.get_parent() as PanelContainer
	ok(pill != null, "레벨은 알약 안에")
	var sb := pill.get_theme_stylebox("panel") as StyleBoxFlat
	ok(_ratio(h._level_label.get_theme_color("font_color"), sb.bg_color) >= 4.5, "레벨 알약 글자 대비 4.5 이상")
	ok(h._hint_btn.icon != null and h._quest_btn.icon != null, "들어가기·퀘스트 버튼에 그림")
	_free(h)


func test_05_notice_band() -> void:
	var sb := UiTheme.notice_box("warn", 10)
	ok(sb.bg_color.a < 1.0 and sb.bg_color.a >= 0.9, "알림 띠 반투명(%.2f)" % sb.bg_color.a)
	ok(sb.border_width_left >= 6 and sb.border_width_top == 0 and sb.border_width_bottom == 0, "왼쪽 색 막대만")
	eq(sb.border_color, UiTheme.c("warn"), "막대 색은 종류 색")
	ok(_ratio(UiTheme.c("ink"), sb.bg_color) >= 7.0, "알림 글자 대비 7 이상(%.1f)" % _ratio(UiTheme.c("ink"), sb.bg_color))
	for k in ["achievement", "level", "codex", "mission", "pet", "warn", "info", "이상한값"]:
		ok(UiIcons.has(ToastLayer.icon_for_kind(k)), "알림 그림 있음: " + k)
	Settings.high_contrast = true
	UiTheme.build()
	var hc := UiTheme.notice_box("warn", 10)
	eq(hc.bg_color.a, 1.0, "고대비 알림은 불투명")
	ok(hc.border_width_top >= 3 and hc.border_width_left == hc.border_width_top, "고대비 알림은 굵은 테두리 둘레")
	Settings.high_contrast = false
	UiTheme.build()


func test_06_modal_toast_fits_band() -> void:
	var tl := ToastLayer.new()
	var holder := Control.new()
	holder.size = Vector2(1280, 720)
	tree.root.add_child(holder)
	holder.add_child(tl)
	EventBus.ui_modal_changed.emit(true)
	EventBus.toast.emit("창 아래 띠에 맞는 알림이에요", "achievement")
	await _frames(2)
	var box: Control = tl.get_child(0)
	eq(box.get_child_count(), 1, "알림 하나")
	var pc := box.get_child(0) as Control
	var r := pc.get_global_rect()
	ok(r.size.y <= 50.0, "창 아래 빈 띠(50px) 안에 들어감(%.0f)" % r.size.y)
	ok(r.end.y <= 720.0 and r.position.y >= 720.0 - 56.0, "화면 맨 아래 띠에 있음(%.0f~%.0f)" % [r.position.y, r.end.y])
	ok(pc.find_children("*", "TextureRect", true, false).size() == 1, "알림 그림 하나")
	EventBus.ui_modal_changed.emit(false)
	holder.queue_free()
	await _frames(1)


func test_07_title_block_logo() -> void:
	for col in UiTheme.LOGO_COLORS:
		ok(_ratio(Color.WHITE, col) >= 3.0, "로고 블록 흰 글자 대비 3 이상(%s %.1f)" % [col.to_html(false), _ratio(Color.WHITE, col)])
	var logo := UiTheme.block_logo("MIND QUEST", 64)
	var letters: Array = []
	for l in logo.find_children("*", "Label", true, false):
		letters.append((l as Label).text)
	eq("".join(letters), "MINDQUEST", "블록 글자 9개")
	eq(String(logo.get_meta("logo_text")), "MIND QUEST", "로고 글자 기록")
	logo.free()
	var ts := TitleScreen.new()
	var holder := Control.new()
	holder.size = Vector2(1280, 720)
	tree.root.add_child(holder)
	holder.add_child(ts)
	await _frames(2)
	var bl := ts.find_child("BlockLogo", true, false) as Control
	ok(bl != null, "처음 화면에 블록 로고")
	var panel := ts.get_child(0).get_child(0) as Control
	var pr := panel.get_global_rect()
	ok(pr.position.x >= 0 and pr.end.x <= 1280 and pr.position.y >= 0 and pr.end.y <= 720, "처음 화면 판이 화면 안(%s)" % [pr])
	var texts: Array = []
	for b in ts.find_children("*", "Button", true, false):
		texts.append((b as Button).text)
		ok((b as Button).icon != null, "처음 화면 버튼 그림: " + (b as Button).text)
	eq(texts, ["시작하기", "설정", "끝내기"], "처음 화면 버튼 셋")
	holder.queue_free()
	# 고대비: 검은 블록 + 노란 글자
	Settings.high_contrast = true
	UiTheme.build()
	var hl := UiTheme.block_logo("MQ", 64)
	var tile := hl.get_child(0).get_child(0) as PanelContainer
	var tsb := tile.get_theme_stylebox("panel") as StyleBoxFlat
	eq(tsb.bg_color, UiTheme.c("bg"), "고대비 로고 블록은 검은 바탕")
	eq((tile.get_child(0) as Label).get_theme_color("font_color"), UiTheme.c("primary"), "고대비 로고 글자는 노랑")
	hl.free()
	Settings.high_contrast = false
	UiTheme.build()
