extends ModalPanel
## Y1 디자인 바탕 "스타일 견본": 색 토큰, 버튼 4종, 스위치, 슬라이더, 진행 막대, 카드, 탭, 묶음 제목, 아이콘 전부.
## 게임에서는 열리지 않는다(시험·캡처 도구 전용).


func _init() -> void:
	title_text = "스타일 견본 (Y1)"
	panel_size = Vector2(1180, 660)


func _build() -> void:
	var row := UiTheme.hbox(18)
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(row)
	var left := UiTheme.vbox(10)
	left.custom_minimum_size = Vector2(250, 0)
	row.add_child(left)
	left.add_child(UiTheme.section("탭", "view", 0))
	for i in 3:
		left.add_child(UiTheme.tab_button(["소리", "화면", "조작"][i], ["sound", "eye", "keyboard"][i], i == 0))
	left.add_child(UiTheme.section("색", "brush", 0))
	var sw := GridContainer.new()
	sw.columns = 4
	left.add_child(sw)
	for k in ["primary", "primary_soft", "primary_deep", "accent", "success", "warn", "danger", "line"]:
		var cr := ColorRect.new()
		cr.color = UiTheme.c(k)
		cr.custom_minimum_size = Vector2(48, 28)
		cr.tooltip_text = k
		sw.add_child(cr)
	var mid := UiTheme.vbox(10)
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(mid)
	mid.add_child(UiTheme.section("버튼", "hand", 0))
	var br := UiTheme.hbox(10)
	mid.add_child(br)
	var b1 := UiTheme.button("주 버튼")
	UiTheme.set_icon(b1, "check")
	br.add_child(b1)
	br.add_child(UiTheme.ghost_button("보조 버튼"))
	br.add_child(UiTheme.quiet_button("조용한 버튼", Callable(), 0, "next"))
	br.add_child(UiTheme.color_button("색 버튼", Color("#2E9B57")))
	var br2 := UiTheme.hbox(10)
	mid.add_child(br2)
	var dis := UiTheme.button("못 누름")
	dis.disabled = true
	br2.add_child(dis)
	var tg := UiTheme.ghost_button("고른 보조")
	tg.toggle_mode = true
	tg.set_pressed_no_signal(true)
	br2.add_child(tg)
	mid.add_child(UiTheme.section("켜고 끄기 · 슬라이더 · 진행", "gear", 0))
	var cb1 := CheckBox.new()
	cb1.text = "켜짐"
	cb1.button_pressed = true
	var cb2 := CheckBox.new()
	cb2.text = "꺼짐"
	var cr2 := UiTheme.hbox(24)
	cr2.add_child(cb1)
	cr2.add_child(cb2)
	mid.add_child(cr2)
	var sl := HSlider.new()
	sl.max_value = 1.0
	sl.step = 0.01
	sl.value = 0.6
	sl.custom_minimum_size = Vector2(360, 32)
	mid.add_child(sl)
	mid.add_child(UiTheme.progress(7, 10))
	var card := UiTheme.card("bg2", 14)
	var cv := UiTheme.vbox(6)
	card.add_child(cv)
	cv.add_child(UiTheme.label("카드 제목", 0, "ink", "bold"))
	cv.add_child(UiTheme.label("카드 안의 설명 글은 조금 작게, 옅은 색으로 씁니다.", -4, "ink_soft"))
	mid.add_child(card)
	mid.add_child(UiTheme.section("아이콘", "sparkle", 0))
	var ig := GridContainer.new()
	ig.columns = 16
	ig.add_theme_constant_override("h_separation", 12)
	ig.add_theme_constant_override("v_separation", 8)
	mid.add_child(ig)
	for n in UiIcons.names():
		var tr := TextureRect.new()
		tr.texture = UiIcons.texture(String(n), 30, UiTheme.c("ink"))
		tr.tooltip_text = String(n)
		tr.custom_minimum_size = Vector2(30, 30)
		ig.add_child(tr)
