extends "res://tests/test_case.gd"
## Y1 디자인 바탕(PLAN_Y): 아이콘, 버튼 4종, 스위치·손잡이 그림, 창 틀, 묶음 제목·탭, 고대비는 예전 테두리,
## 창을 열 때 포커스를 받지 않는 단추는 건너뛰기.

var _old_hc := false


func before_all() -> void:
	_old_hc = Settings.high_contrast
	Settings.high_contrast = false


func after_all() -> void:
	Settings.high_contrast = _old_hc


func _lum(c: Color) -> float:
	var f := func(v: float) -> float: return v / 12.92 if v <= 0.04045 else pow((v + 0.055) / 1.055, 2.4)
	return 0.2126 * f.call(c.r) + 0.7152 * f.call(c.g) + 0.0722 * f.call(c.b)


func _ratio(a: Color, b: Color) -> float:
	var x := _lum(a)
	var y := _lum(b)
	return (maxf(x, y) + 0.05) / (minf(x, y) + 0.05)


func test_01_icons_all_draw() -> void:
	ok(UiIcons.names().size() >= 40, "아이콘 40개 넘게(%d)" % UiIcons.names().size())
	for n in UiIcons.names():
		var t := UiIcons.texture(String(n), 32, Color.BLACK)
		ok(t != null and t.get_width() == 32 and t.get_height() == 32, "아이콘 %s 32px" % n)
	eq(UiIcons.texture("없는이름", 24), null, "없는 이름은 null")
	var a := UiIcons.texture("star", 24, Color.RED)
	ok(a == UiIcons.texture("star", 24, Color.RED), "같은 이름·크기·색은 한 번만 굽기")
	# 그림 안에 실제로 선이 있다(완전히 투명하지 않음)
	var img := UiIcons.texture("gear", 48, Color.BLACK).get_image()
	var opaque := 0
	for y in img.get_height():
		for x in img.get_width():
			if img.get_pixel(x, y).a > 0.5:
				opaque += 1
	ok(opaque > 100, "톱니 아이콘에 그린 선이 있음(%d)" % opaque)


func test_02_buttons_lip_and_soft() -> void:
	var t := UiTheme.build()
	var n := t.get_stylebox("normal", "Button") as StyleBoxFlat
	ok(n.border_width_bottom >= 3 and n.border_width_top == 0, "주 버튼: 아래 턱만 있음")
	var pr := t.get_stylebox("pressed", "Button") as StyleBoxFlat
	ok(pr.border_width_bottom < n.border_width_bottom, "누르면 턱이 얇아짐")
	eq(n.content_margin_top + n.content_margin_bottom, pr.content_margin_top + pr.content_margin_bottom, "눌러도 높이 같음")
	var g := UiTheme.ghost_button("보조")
	var gn := g.get_theme_stylebox("normal") as StyleBoxFlat
	eq(gn.border_width_left, 0, "보조 버튼은 파란 테두리 없음")
	ok(_ratio(g.get_theme_color("font_color"), gn.bg_color) >= 4.5, "보조 버튼 글자 대비 4.5 이상(%.1f)" % _ratio(g.get_theme_color("font_color"), gn.bg_color))
	var sel := g.get_theme_stylebox("pressed") as StyleBoxFlat
	eq(sel.border_color, UiTheme.c("accent"), "고른 보조 버튼은 노란 테두리")
	ok(_ratio(UiTheme.c("primary_ink"), UiTheme.c("primary")) >= 4.5, "주 버튼 글자 대비 4.5 이상")
	var q := UiTheme.quiet_button("닫기", Callable(), 0, "close")
	eq((q.get_theme_stylebox("normal") as StyleBoxFlat).bg_color.a, 0.0, "조용한 버튼은 바탕 없음")
	ok(q.icon != null, "조용한 버튼 아이콘")
	ok(_ratio(q.get_theme_color("font_color"), UiTheme.c("bg")) >= 4.5, "조용한 버튼 글자 대비")
	for b in [g, q]:
		b.free()


func test_03_switch_knob_panel_card() -> void:
	var p := UiTheme.palette()
	var on := UiTheme.switch_icon(true, 28, p)
	var off := UiTheme.switch_icon(false, 28, p)
	ok(on.get_width() > on.get_height(), "스위치는 가로로 김")
	var io := on.get_image()
	var ifo := off.get_image()
	# 켜짐은 오른쪽에 흰 손잡이, 꺼짐은 왼쪽
	ok(io.get_pixel(io.get_width() - 14, 14).r > 0.95 and ifo.get_pixel(14, 14).r > 0.95, "손잡이 자리")
	ok(io.get_pixel(12, 14).b > io.get_pixel(12, 14).r, "켜짐 막대는 파랑")
	var t := UiTheme.build()
	eq(t.get_icon("checked", "CheckBox").get_width(), UiTheme.switch_icon(true, int(round(UiTheme.body_size() * 1.35)), p).get_width(), "체크 상자는 스위치 그림")
	ok(t.has_icon("grabber", "HSlider"), "슬라이더 손잡이 그림")
	var pc := UiTheme.panel()
	var sb := pc.get_theme_stylebox("panel") as StyleBoxFlat
	ok(sb.shadow_size >= 12 and sb.shadow_offset.y > 0, "창 틀 그림자")
	pc.free()
	var cd := UiTheme.card()
	ok((cd.get_theme_stylebox("panel") as StyleBoxFlat).border_width_left == 0, "카드는 옆 테두리 없음")
	cd.free()


func test_04_section_and_tab() -> void:
	var s := UiTheme.section("소리", "sound")
	eq(s.get_child_count(), 3, "묶음 제목: 아이콘·글·줄")
	ok(s.get_child(0) is TextureRect, "묶음 제목 아이콘")
	s.free()
	var a := UiTheme.tab_button("소리", "sound", true)
	var b := UiTheme.tab_button("화면", "eye", false)
	ok(a.button_pressed and not b.button_pressed, "고른 탭만 눌림")
	ok(a.icon != null and b.icon != null, "탭 아이콘")
	a.free()
	b.free()


func test_05_high_contrast_keeps_borders() -> void:
	Settings.high_contrast = true
	var t := UiTheme.build()
	var n := t.get_stylebox("normal", "Button") as StyleBoxFlat
	ok(n.border_width_left >= 2, "고대비 주 버튼은 테두리")
	var g := UiTheme.ghost_button("보조")
	ok((g.get_theme_stylebox("normal") as StyleBoxFlat).border_width_left >= 2, "고대비 보조 버튼은 테두리")
	g.free()
	ok(t.get_icon("checked", "CheckBox").get_width() == t.get_icon("checked", "CheckBox").get_height(), "고대비는 네모 체크 상자")
	Settings.high_contrast = false


func test_06_modal_focus_skips_focus_none() -> void:
	var m := ModalPanel.new()
	var root := Control.new()
	var hb := HBoxContainer.new()
	root.add_child(hb)
	var none := Button.new()
	none.focus_mode = Control.FOCUS_NONE
	hb.add_child(none)
	var good := Button.new()
	hb.add_child(good)
	eq(m._find_focusable(root), good, "포커스 못 받는 단추는 건너뜀")
	root.free()
	m.free()
