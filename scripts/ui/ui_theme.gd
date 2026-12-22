class_name UiTheme
extends RefCounted
## 화면 공통 테마와 위젯 생성 도우미. 색·크기 토큰은 docs/05_UI_UX.md를 따른다.
## 테마는 코드로 만들며, 설정(글자 크기·고대비)이 바뀌면 build()를 다시 호출해 적용한다.

## Y2: 알림 띠 바탕 불투명도, 로고 블록 색(흰 글자와 대비 3:1 이상인 진한 색만)
const NOTICE_ALPHA := 0.93
const LOGO_COLORS := [Color("#3B6FE0"), Color("#2E8B57"), Color("#C9662B"), Color("#C93C3C"), Color("#7B4FD0"), Color("#1F7F8C")]
const BODY_FONT := "res://assets/fonts/NanumGothic-Regular.ttf"
const BOLD_FONT := "res://assets/fonts/NanumGothic-Bold.ttf"
const TITLE_FONT := "res://assets/fonts/Jua-Regular.ttf"

const NORMAL := {
	"bg": Color("#FFF8EC"), "bg2": Color("#F3E7D3"), "ink": Color("#2B2B3A"), "ink_soft": Color("#5E5E70"),
	"primary": Color("#3B6FE0"), "primary_ink": Color("#FFFFFF"), "success": Color("#2E9B57"),
	"warn": Color("#D9822B"), "border": Color("#D8CBB4"), "accent": Color("#FFB400"), "dim": Color(0, 0, 0, 0.45),
	"disabled": Color("#BDB6A8"),
	# Y1 디자인 바탕: 보조 버튼은 테두리 대신 연한 채움, 선은 더 부드럽게, 위험은 빨강.
	"primary_soft": Color("#E4ECFF"), "primary_deep": Color("#244EA8"), "line": Color("#E9DEC9"),
	"surface": Color("#FFFDF8"), "danger": Color("#C93C3C"), "shadow": Color(0.25, 0.17, 0.05, 0.22),
}
const CONTRAST := {
	"bg": Color("#000000"), "bg2": Color("#1A1A1A"), "ink": Color("#FFFFFF"), "ink_soft": Color("#E0E0E0"),
	"primary": Color("#FFD400"), "primary_ink": Color("#000000"), "success": Color("#6CFF9A"),
	"warn": Color("#FFB36B"), "border": Color("#FFFFFF"), "accent": Color("#FFD400"), "dim": Color(0, 0, 0, 0.8),
	"disabled": Color("#666666"),
	"primary_soft": Color("#000000"), "primary_deep": Color("#FFD400"), "line": Color("#FFFFFF"),
	"surface": Color("#000000"), "danger": Color("#FF7A7A"), "shadow": Color(0, 0, 0, 0),
}

static var _fonts := {}
## Q1: 키보드 포커스 고리. 마우스로 쓸 때는 숨기고(첫 보기가 "골라진 것"처럼 보이던 문제), 방향·Tab·Enter 같은
## 키를 누르면 보인다(main._input). 고리는 버튼 바깥에 띄워 그려서 고른 표시(안쪽 테두리·✓)와 모양이 다르다.
static var keyboard_focus := false
static var _focus_boxes: Array = []


static func palette() -> Dictionary:
	return CONTRAST if Settings.high_contrast else NORMAL


static func c(key: String) -> Color:
	return palette().get(key, Color.MAGENTA)


static func font(kind: String = "body") -> Font:
	var path := BODY_FONT
	if kind == "bold":
		path = BOLD_FONT
	elif kind == "title":
		path = TITLE_FONT
	if not _fonts.has(path):
		_fonts[path] = load(path)
	return _fonts[path]


static func body_size() -> int:
	return Settings.body_font_size()


## 1~2학년은 버튼을 더 크게(64px) 한다.
static func min_button_height() -> int:
	if Game.has_profile() and Game.band() == 1:
		return 64
	return 48


static func border_width() -> int:
	return 3 if Settings.high_contrast else 2


static func box(bg: Color, border: Color, radius: int = 14, bw: int = -1, pad: int = 12) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	var w := border_width() if bw < 0 else bw
	sb.set_border_width_all(w)
	sb.set_corner_radius_all(radius)
	sb.set_content_margin_all(pad)
	sb.anti_aliasing = true
	return sb


## Y1: 장난감 버튼처럼 아래쪽만 두꺼운 "턱"이 있는 상자(위·옆 테두리 없음). 눌리면 턱이 얇아지고 글자가 내려간다.
static func lip_box(bg: Color, lip: Color, radius: int = 16, lip_px: int = 4, pad_h: int = 18, pressed: bool = false) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = lip
	sb.set_border_width_all(0)
	var lp := 1 if pressed else lip_px
	sb.border_width_bottom = lp
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = pad_h
	sb.content_margin_right = pad_h
	sb.content_margin_top = 8 + (lip_px - lp)
	sb.content_margin_bottom = 8 + lp   # 눌려도 전체 높이는 같다(위 + 아래 = 16 + 턱)
	sb.anti_aliasing = true
	return sb


## 고대비에서는 예전처럼 테두리가 또렷한 모양을 쓴다(Y1은 보통 화면만 바꿈).
static func _contrast() -> bool:
	return Settings.high_contrast


## 버튼 바깥 고리. 고대비에서는 두 겹(바깥 노랑 + 안쪽 검정 틈)처럼 보이도록 테두리를 두껍게.
static func focus_ring(p: Dictionary) -> StyleBoxFlat:
	var f := StyleBoxFlat.new()
	f.draw_center = false
	f.border_color = p["accent"] if keyboard_focus else Color(0, 0, 0, 0)
	# Q4: 고대비에서는 굵은 고리를 버튼 테두리와 틈을 두고 바깥에 그려 겹 테두리로 보이게 한다
	# (고른 보기 = 안쪽 굵은 테두리 + ✓, 정답 = ✓ 채움, 오답 = ✗ 테두리와 모양이 다르다).
	f.set_border_width_all(6 if _contrast() else 4)
	f.set_corner_radius_all(22 if _contrast() else 20)
	f.set_expand_margin_all(11.0 if _contrast() else 7.0)
	# 테마가 여러 개 살아 있다(마을·지역마다). 약한 참조로 들고, 테마가 사라지면 같이 빠진다.
	_focus_boxes.append(weakref(f))
	return f


## 키보드로 움직이기 시작하면 고리를 보이고, 마우스를 누르면 숨긴다. 바뀌었으면 true.
static func set_keyboard_focus(on: bool) -> bool:
	if on == keyboard_focus:
		return false
	keyboard_focus = on
	var p := palette()
	var alive: Array = []
	for w in _focus_boxes:
		var f = (w as WeakRef).get_ref()
		if f != null:
			(f as StyleBoxFlat).border_color = p["accent"] if on else Color(0, 0, 0, 0)
			alive.append(w)
	_focus_boxes = alive
	return true


static func build() -> Theme:
	var t := Theme.new()
	var p := palette()
	t.default_font = font("body")
	t.default_font_size = body_size()

	t.set_color("font_color", "Label", p["ink"])
	t.set_color("font_color", "RichTextLabel", p["ink"])
	t.set_color("default_color", "RichTextLabel", p["ink"])
	t.set_font("normal_font", "RichTextLabel", font("body"))
	t.set_font("bold_font", "RichTextLabel", font("bold"))

	var btn := box(p["primary"], p["primary"].darkened(0.25), 14)
	btn.set_content_margin(SIDE_LEFT, 18)
	btn.set_content_margin(SIDE_RIGHT, 18)
	var btn_h := box(p["primary"].lightened(0.12), p["accent"], 14, border_width() + 1)
	btn_h.set_content_margin(SIDE_LEFT, 18)
	btn_h.set_content_margin(SIDE_RIGHT, 18)
	var btn_p := box(p["primary"].darkened(0.18), p["primary"].darkened(0.35), 14)
	var btn_d := box(p["disabled"], p["disabled"].darkened(0.2), 14)
	var btn_f := box(Color(0, 0, 0, 0), p["accent"], 16, 4, 12)
	if not _contrast():
		# Y1: 주 버튼은 채운 색 + 아래 턱. 마우스를 올리면 조금 밝게, 누르면 턱이 줄며 눌린 느낌.
		var lip: Color = p["primary"].darkened(0.32)
		btn = lip_box(p["primary"], lip)
		btn_h = lip_box(p["primary"].lightened(0.08), lip)
		btn_p = lip_box(p["primary"].darkened(0.08), lip, 16, 4, 18, true)
		btn_d = lip_box(p["disabled"], p["disabled"].darkened(0.18))
		btn_f = box(Color(0, 0, 0, 0), p["accent"], 18, 4, 12)
	t.set_stylebox("normal", "Button", btn)
	t.set_stylebox("hover", "Button", btn_h)
	t.set_stylebox("pressed", "Button", btn_p)
	t.set_stylebox("hover_pressed", "Button", btn_p)
	t.set_stylebox("disabled", "Button", btn_d)
	btn_f = focus_ring(p)
	t.set_stylebox("focus", "Button", btn_f)
	t.set_color("font_color", "Button", p["primary_ink"])
	t.set_color("font_hover_color", "Button", p["primary_ink"])
	t.set_color("font_pressed_color", "Button", p["primary_ink"])
	t.set_color("font_focus_color", "Button", p["primary_ink"])
	t.set_color("font_hover_pressed_color", "Button", p["primary_ink"])
	t.set_color("font_disabled_color", "Button", p["ink_soft"])
	t.set_font("font", "Button", font("bold"))

	var panel := _panel_box(20)
	t.set_stylebox("panel", "PanelContainer", panel)
	t.set_stylebox("panel", "Panel", panel)

	var field := box(Color.WHITE if not Settings.high_contrast else Color.BLACK, p["border"], 10)
	var field_f := box(Color.WHITE if not Settings.high_contrast else Color.BLACK, p["primary"], 10, border_width() + 1)
	t.set_stylebox("normal", "LineEdit", field)
	t.set_stylebox("focus", "LineEdit", field_f)
	t.set_color("font_color", "LineEdit", p["ink"])
	t.set_color("font_placeholder_color", "LineEdit", p["ink_soft"])
	t.set_color("caret_color", "LineEdit", p["ink"])

	t.set_stylebox("normal", "OptionButton", btn)
	t.set_stylebox("hover", "OptionButton", btn_h)
	t.set_stylebox("pressed", "OptionButton", btn_p)
	t.set_stylebox("focus", "OptionButton", btn_f)
	t.set_color("font_color", "OptionButton", p["primary_ink"])
	t.set_color("font_hover_color", "OptionButton", p["primary_ink"])

	t.set_color("font_color", "CheckBox", p["ink"])
	t.set_color("font_hover_color", "CheckBox", p["ink"])
	t.set_color("font_pressed_color", "CheckBox", p["ink"])
	t.set_color("font_hover_pressed_color", "CheckBox", p["ink"])
	t.set_color("font_focus_color", "CheckBox", p["ink"])
	for s in ["normal", "hover", "pressed", "hover_pressed"]:
		t.set_stylebox(s, "CheckBox", StyleBoxEmpty.new())
	t.set_stylebox("focus", "CheckBox", btn_f)
	# 기본 체크 아이콘은 12px 정도라 아이가 알아보기 어렵다. 글꼴 글리프(✓)는 기본 글꼴에
	# 없으므로 쓰지 않고, 글자 크기에 맞춘 큰 체크 상자를 코드로 그린다.
	var icon_px := int(round(body_size() * 1.35))
	if _contrast():
		t.set_icon("checked", "CheckBox", check_icon(true, icon_px, p))
		t.set_icon("unchecked", "CheckBox", check_icon(false, icon_px, p))
		t.set_icon("checked_disabled", "CheckBox", check_icon(true, icon_px, p))
		t.set_icon("unchecked_disabled", "CheckBox", check_icon(false, icon_px, p))
	else:
		# Y1: 켜고 끄는 상자는 휴대폰처럼 밀어 켜는 스위치 모양(켜짐 = 파란 막대 + 오른쪽 동그라미).
		t.set_icon("checked", "CheckBox", switch_icon(true, icon_px, p))
		t.set_icon("unchecked", "CheckBox", switch_icon(false, icon_px, p))
		t.set_icon("checked_disabled", "CheckBox", switch_icon(true, icon_px, p, true))
		t.set_icon("unchecked_disabled", "CheckBox", switch_icon(false, icon_px, p, true))
	t.set_constant("h_separation", "CheckBox", 12)

	var bar_bg := box(p["bg2"], p["border"], 8, -1, 0)
	var bar_fg := box(p["success"], p["success"], 8, 0, 0)
	if not _contrast():
		bar_bg = box(Color.WHITE, Color("#C9B797"), 10, 2, 0)   # Q6: 빈 막대도 카드 위에서 보이게(흰 칸 + 테두리)
		bar_fg = box(p["success"], p["success"], 10, 0, 0)
	t.set_stylebox("background", "ProgressBar", bar_bg)
	t.set_stylebox("fill", "ProgressBar", bar_fg)
	t.set_color("font_color", "ProgressBar", p["ink"])

	var grab := box(p["primary"], p["primary"], 12, 0, 0)
	t.set_stylebox("slider", "HSlider", box(p["bg2"], p["border"], 6, -1, 4))
	t.set_stylebox("grabber_area", "HSlider", grab)
	t.set_stylebox("grabber_area_highlight", "HSlider", grab)
	if not _contrast():
		# Y1: 굵은 막대와 큰 동그라미 손잡이(아이 손가락·마우스로 잡기 쉽게).
		t.set_stylebox("slider", "HSlider", box(p["line"], p["line"], 8, 0, 6))
		t.set_stylebox("grabber_area", "HSlider", box(p["primary"], p["primary"], 8, 0, 6))
		t.set_stylebox("grabber_area_highlight", "HSlider", box(p["primary"].lightened(0.08), p["primary"], 8, 0, 6))
		var gpx := int(round(body_size() * 1.3))
		t.set_icon("grabber", "HSlider", knob_icon(gpx, p, false))
		t.set_icon("grabber_highlight", "HSlider", knob_icon(gpx, p, true))

	var tab_sel := box(p["primary"], p["primary"], 12, 0, 10)
	var tab_un := box(p["bg2"], p["border"], 12, -1, 10)
	t.set_stylebox("tab_selected", "TabContainer", tab_sel)
	t.set_stylebox("tab_unselected", "TabContainer", tab_un)
	t.set_stylebox("tab_hovered", "TabContainer", tab_un)
	t.set_stylebox("panel", "TabContainer", box(p["bg"], p["border"], 12, -1, 12))
	t.set_color("font_selected_color", "TabContainer", p["primary_ink"])
	t.set_color("font_unselected_color", "TabContainer", p["ink"])
	t.set_color("font_hovered_color", "TabContainer", p["ink"])
	t.set_font("font", "TabContainer", font("bold"))

	t.set_stylebox("panel", "TooltipPanel", box(p["bg"], p["border"], 8))
	t.set_color("font_color", "TooltipLabel", p["ink"])
	t.set_stylebox("panel", "PopupMenu", box(p["bg"], p["border"], 8))
	t.set_color("font_color", "PopupMenu", p["ink"])
	t.set_color("font_hover_color", "PopupMenu", p["primary_ink"])
	t.set_stylebox("hover", "PopupMenu", box(p["primary"], p["primary"], 6, 0, 4))
	t.set_constant("separation", "VBoxContainer", 10)
	t.set_constant("separation", "HBoxContainer", 10)
	t.set_constant("h_separation", "GridContainer", 10)
	t.set_constant("v_separation", "GridContainer", 10)
	t.set_stylebox("scroll", "VScrollBar", box(p["bg2"], p["bg2"], 6, 0, 2))
	t.set_stylebox("grabber", "VScrollBar", box(p["ink_soft"], p["ink_soft"], 6, 0, 4))
	return t


# ------------------------------------------------------------ widget helpers

static func label(text: String, size_delta: int = 0, color_key: String = "ink", kind: String = "body") -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", body_size() + size_delta)
	l.add_theme_color_override("font_color", c(color_key))
	if kind != "body":
		l.add_theme_font_override("font", font(kind))
	# 짧은 글(이름·숫자·버튼 옆 표시)은 줄바꿈하지 않는다. 줄바꿈을 켜 두면 가로 상자 안에서 폭이 0으로
	# 줄어 글자가 세로로 쌓인다. 긴 문장만 줄바꿈한다(세로 상자·카드 안에서 폭을 받는다).
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if text.length() > 22 else TextServer.AUTOWRAP_OFF
	return l


static func title(text: String, size: int = 36) -> Label:
	var l := label(text, 0, "ink", "title")
	l.add_theme_font_size_override("font_size", size + (body_size() - 20))
	return l


static func button(text: String, callback: Callable = Callable(), size_delta: int = 0) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, min_button_height())
	b.add_theme_font_size_override("font_size", body_size() + size_delta)
	b.focus_mode = Control.FOCUS_ALL
	if callback.is_valid():
		b.pressed.connect(callback)
	b.pressed.connect(func(): Audio.play_sfx("click"))
	return b


## 보조 버튼(흰 바탕 + 테두리)
static func ghost_button(text: String, callback: Callable = Callable(), size_delta: int = 0) -> Button:
	var b := button(text, callback, size_delta)
	var p := palette()
	if _contrast():
		var n := box(p["bg"], p["primary"], 14)
		var h := box(p["bg2"], p["accent"], 14, border_width() + 1)
		b.add_theme_stylebox_override("normal", n)
		b.add_theme_stylebox_override("hover", h)
		b.add_theme_stylebox_override("pressed", h)
		for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
			b.add_theme_color_override(k, p["ink"])
		return b
	# Y1: 파란 테두리 대신 연한 파랑 채움 + 얇은 턱. 눌러 둔(고른) 버튼은 노란 테두리로 표시한다.
	var soft: Color = p["primary_soft"]
	var lip := soft.darkened(0.14)
	b.add_theme_stylebox_override("normal", lip_box(soft, lip, 16, 3))
	b.add_theme_stylebox_override("hover", lip_box(soft.darkened(0.05), lip, 16, 3))
	var sel := lip_box(soft.darkened(0.08), lip, 16, 3, 18, true)
	sel.border_color = p["accent"]
	sel.set_border_width_all(3)
	b.add_theme_stylebox_override("pressed", sel)
	b.add_theme_stylebox_override("hover_pressed", sel)
	b.add_theme_stylebox_override("disabled", lip_box(p["bg2"], p["line"], 16, 3))
	for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(k, p["primary_deep"])
	return b


## Y1: 조용한 버튼(글자만, 마우스를 올리면 연한 바탕). 닫기·더 보기처럼 자주 있지만 덜 중요한 것.
static func quiet_button(text: String, callback: Callable = Callable(), size_delta: int = 0, icon_name: String = "") -> Button:
	if _contrast():
		var gb := ghost_button(text, callback, size_delta)
		set_icon(gb, icon_name)
		return gb
	var b := button(text, callback, size_delta)
	var p := palette()
	var empty := StyleBoxFlat.new()
	empty.bg_color = Color(0, 0, 0, 0)
	empty.set_corner_radius_all(14)
	empty.content_margin_left = 14
	empty.content_margin_right = 14
	var hv := empty.duplicate() as StyleBoxFlat
	hv.bg_color = p["primary_soft"]
	b.add_theme_stylebox_override("normal", empty)
	b.add_theme_stylebox_override("hover", hv)
	b.add_theme_stylebox_override("pressed", hv)
	b.add_theme_stylebox_override("hover_pressed", hv)
	for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(k, p["primary_deep"])
	set_icon(b, icon_name)
	return b


## 버튼 글자 앞에 아이콘을 붙인다(글자 크기에 맞춘 크기·글자색). 이름이 없으면 그대로.
static func set_icon(b: Button, icon_name: String) -> void:
	if icon_name == "" or not UiIcons.has(icon_name):
		return
	var fs := b.get_theme_font_size("font_size") if b.has_theme_font_size_override("font_size") else body_size()
	var col := b.get_theme_color("font_color") if b.has_theme_color_override("font_color") else c("primary_ink")
	b.icon = UiIcons.texture(icon_name, int(round(fs * 1.15)), col)
	b.add_theme_constant_override("h_separation", 8)
	b.set_meta("icon_name", icon_name)


## Y2: 아이콘 그림 하나(글자 옆에 붙이는 작은 그림). 누르기를 막지 않는다.
static func icon_rect(icon_name: String, px: int, color_key: String = "ink_soft") -> TextureRect:
	var tr := TextureRect.new()
	tr.texture = UiIcons.texture(icon_name, px, c(color_key))
	tr.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	tr.custom_minimum_size = Vector2(px, px)
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tr.set_meta("icon_name", icon_name)
	return tr


## Y2: 둥근 알약 모양 글자(레벨 표시 등). 바탕색 위 글자는 버튼 글자색(primary_ink).
static func pill(text: String, bg_key: String = "primary", size_delta: int = -2) -> PanelContainer:
	var pc := PanelContainer.new()
	var p := palette()
	var bg: Color = p[bg_key]
	var sb := box(bg, bg if not _contrast() else p["border"], 999, 0 if not _contrast() else 2, 0)
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 2
	sb.content_margin_bottom = 2
	pc.add_theme_stylebox_override("panel", sb)
	pc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var l := label(text, size_delta, "primary_ink", "bold")
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pc.add_child(l)
	return pc


## Y2: 알림 띠. 반투명 흰 바탕 + 왼쪽 색 막대 + 그림자. 고대비는 예전처럼 검은 바탕 + 굵은 테두리.
static func notice_box(color_key: String = "primary", pad: int = 12) -> StyleBoxFlat:
	var p := palette()
	if _contrast():
		return box(p["bg"], p.get(color_key, p["primary"]), 12, 4, pad)
	var sb := StyleBoxFlat.new()
	var bg: Color = p["surface"]
	bg.a = NOTICE_ALPHA
	sb.bg_color = bg
	sb.set_corner_radius_all(14)
	sb.border_width_left = 8
	sb.border_color = p.get(color_key, p["primary"])
	sb.shadow_color = p["shadow"]
	sb.shadow_size = 12
	sb.shadow_offset = Vector2(0, 4)
	sb.content_margin_left = pad + 10
	sb.content_margin_right = pad + 4
	sb.content_margin_top = maxi(pad - 2, 4)
	sb.content_margin_bottom = maxi(pad - 2, 4)
	return sb


## Y2: 처음 화면 로고. 글자 하나하나를 색 블록 위에 올리고 위아래로 조금씩 엇갈리게 둔다.
## 고대비에서는 검은 블록 + 노란 글자·테두리.
static func block_logo(text: String, px: int = 72) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.name = "BlockLogo"
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", maxi(px / 12, 4))
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.set_meta("logo_text", text)
	var p := palette()
	var i := 0
	for ch in text:
		if ch == " ":
			row.add_child(spacer(px * 0.35, 0, false))
			continue
		var col: Color = LOGO_COLORS[i % LOGO_COLORS.size()]
		var tile := PanelContainer.new()
		tile.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var sb: StyleBoxFlat
		if _contrast():
			sb = box(p["bg"], p["primary"], 12, 3, 0)
		else:
			sb = lip_box(col, col.darkened(0.32), 14, maxi(px / 12, 4), 0)
			sb.shadow_color = p["shadow"]
			sb.shadow_size = 6
			sb.shadow_offset = Vector2(0, 3)
		sb.content_margin_top = 0
		sb.content_margin_bottom = sb.border_width_bottom
		tile.add_theme_stylebox_override("panel", sb)
		tile.custom_minimum_size = Vector2(px * 0.86, px)
		var l := Label.new()
		l.text = ch
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		l.add_theme_font_override("font", font("title"))
		l.add_theme_font_size_override("font_size", int(px * 0.62))
		l.add_theme_color_override("font_color", p["primary"] if _contrast() else Color.WHITE)
		tile.add_child(l)
		# 엇갈림: 짝수 글자는 위로, 홀수 글자는 아래로 조금
		var m := MarginContainer.new()
		m.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var off := int(px * 0.08)
		m.add_theme_constant_override("margin_top", 0 if i % 2 == 0 else off)
		m.add_theme_constant_override("margin_bottom", off if i % 2 == 0 else 0)
		m.add_child(tile)
		row.add_child(m)
		i += 1
	return row


## 색을 지정한 버튼(시설 색 등). 고대비에서는 기본 강조색을 쓴다.
static func color_button(text: String, color: Color, callback: Callable = Callable(), size_delta: int = 0) -> Button:
	var b := button(text, callback, size_delta)
	if Settings.high_contrast:
		return b
	var n := lip_box(color, color.darkened(0.32))
	var h := lip_box(color.lightened(0.1), color.darkened(0.32))
	var pr := lip_box(color.darkened(0.08), color.darkened(0.32), 16, 4, 18, true)
	b.add_theme_stylebox_override("normal", n)
	b.add_theme_stylebox_override("hover", h)
	b.add_theme_stylebox_override("pressed", pr)
	var ink := Color.WHITE if color.get_luminance() < 0.6 else Color("#2B2B3A")
	for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(k, ink)
	return b


static func panel(pad: int = 20) -> PanelContainer:
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", _panel_box(pad))
	return pc


## 창 틀: 크림 바탕, 부드러운 선, 아래로 진 그림자(Y1). 고대비는 예전 테두리.
static func _panel_box(pad: int) -> StyleBoxFlat:
	if _contrast():
		var old := box(c("bg"), c("border"), 20, -1, pad)
		old.shadow_color = Color(0, 0, 0, 0.25)
		old.shadow_size = 8
		return old
	var sb := box(c("bg"), c("line"), 22, 2, pad)
	sb.shadow_color = c("shadow")
	sb.shadow_size = 16
	sb.shadow_offset = Vector2(0, 5)
	return sb


static func card(bg_key: String = "bg2", pad: int = 12) -> PanelContainer:
	var pc := PanelContainer.new()
	if _contrast():
		pc.add_theme_stylebox_override("panel", box(c(bg_key), c("border"), 14, -1, pad))
	else:
		# Y1: 카드는 테두리를 옅게, 아래 턱을 살짝(같은 줄의 카드가 하나씩 떠 보이게).
		var sb := box(c(bg_key), c("line"), 16, 0, pad)
		sb.border_width_bottom = 3
		sb.border_color = c(bg_key).darkened(0.08)
		pc.add_theme_stylebox_override("panel", sb)
	return pc


## Y1: 묶음 제목(아이콘 + 굵은 글 + 옅은 줄). 설정·가방처럼 긴 창에서 어디가 어느 묶음인지 보이게.
static func section(text: String, icon_name: String = "", size_delta: int = 2) -> HBoxContainer:
	var row := hbox(8)
	row.name = "Section"
	if icon_name != "" and UiIcons.has(icon_name):
		var tr := TextureRect.new()
		var px := int(round((body_size() + size_delta) * 1.15))
		tr.texture = UiIcons.texture(icon_name, px, c("primary_deep"))
		tr.custom_minimum_size = Vector2(px, px)
		tr.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		tr.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(tr)
	var l := label(text, size_delta, "ink", "bold")
	row.add_child(l)
	var line := ColorRect.new()
	line.color = c("line")
	line.custom_minimum_size = Vector2(0, 2)
	line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(line)
	return row


## Y1: 탭 단추(고른 탭은 채운 파랑, 나머지는 글자만). 고른 상태는 toggle로 둔다.
static func tab_button(text: String, icon_name: String, selected: bool, callback: Callable = Callable(), size_delta: int = 0) -> Button:
	var b := button(text, callback, size_delta) if selected else quiet_button(text, callback, size_delta)
	b.toggle_mode = true
	b.set_pressed_no_signal(selected)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	if selected and not _contrast():
		var p := palette()
		var lip: Color = p["primary"].darkened(0.32)
		b.add_theme_stylebox_override("pressed", lip_box(p["primary"], lip))
		b.add_theme_stylebox_override("hover_pressed", lip_box(p["primary"].lightened(0.08), lip))
	set_icon(b, icon_name)
	return b


static func vbox(sep: int = 10) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", sep)
	return v


static func hbox(sep: int = 10) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", sep)
	return h


static func spacer(min_w: float = 0, min_h: float = 0, expand: bool = true) -> Control:
	var s := Control.new()
	s.custom_minimum_size = Vector2(min_w, min_h)
	if expand:
		s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return s


static func progress(value: float, max_value: float, show_pct: bool = false) -> ProgressBar:
	var pb := ProgressBar.new()
	pb.max_value = max(max_value, 1.0)
	pb.value = value
	pb.show_percentage = show_pct
	pb.custom_minimum_size = Vector2(120, 18)
	return pb


static func stars_text(n: int, total: int = 3) -> String:
	var s := ""
	for i in total:
		s += "★" if i < n else "☆"
	return s


## 그림 대신 쓰는 둥근 색 배지(이모지 대신, 폰트에 없는 글리프를 피한다).
static func badge(text: String, color: Color, size: int = 44) -> PanelContainer:
	var pc := PanelContainer.new()
	var sb := box(color, color.darkened(0.3), size / 2, 2, 0)
	pc.add_theme_stylebox_override("panel", sb)
	pc.custom_minimum_size = Vector2(size, size)
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_override("font", font("title"))
	l.add_theme_font_size_override("font_size", int(size * 0.5))
	l.add_theme_color_override("font_color", Color.WHITE if color.get_luminance() < 0.6 else Color("#2B2B3A"))
	pc.add_child(l)
	return pc


static func scroll(child: Control, min_h: float = 300) -> ScrollContainer:
	var sc := ScrollContainer.new()
	sc.custom_minimum_size = Vector2(0, min_h)
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	child.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(child)
	return sc


static func clear(node: Node) -> void:
	for ch in node.get_children():
		node.remove_child(ch)
		ch.queue_free()


## 다음 프레임에 포커스를 준다. 그 사이 화면을 다시 그려 노드가 빠졌으면 아무것도 하지 않는다.
static func focus_later(c: Control) -> void:
	var cb := func():
		if is_instance_valid(c) and c.is_inside_tree() and c.is_visible_in_tree():
			c.grab_focus()
	cb.call_deferred()


## 체크 상자 아이콘을 픽셀로 그린다(글꼴 의존 없음). 켜짐: 채운 상자 + 흰 체크, 꺼짐: 테두리만.
static func check_icon(on: bool, px: int, p: Dictionary) -> ImageTexture:
	px = maxi(px, 16)
	var img := Image.create(px, px, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var bw := maxi(2, px / 9)
	var fill: Color = p["primary"] if on else (Color.WHITE if not Settings.high_contrast else Color.BLACK)
	var edge: Color = p["primary"].darkened(0.3) if on else p["ink"]
	var r := px / 5
	for y in px:
		for x in px:
			# 둥근 모서리: 모서리 원 바깥은 투명.
			var cx := clampi(x, r, px - 1 - r)
			var cy := clampi(y, r, px - 1 - r)
			var d := Vector2(x - cx, y - cy).length()
			if d > r:
				continue
			var inner := x >= bw and y >= bw and x < px - bw and y < px - bw and d <= r - bw
			img.set_pixel(x, y, fill if inner else edge)
	if on:
		var ink: Color = p["primary_ink"]
		var pts := [Vector2(0.24, 0.52), Vector2(0.43, 0.71), Vector2(0.77, 0.30)]
		var th := maxf(2.0, px / 8.0)
		for i in 2:
			var a: Vector2 = pts[i] * px
			var b: Vector2 = pts[i + 1] * px
			for y in px:
				for x in px:
					var q := Vector2(x + 0.5, y + 0.5)
					var t := clampf((q - a).dot(b - a) / (b - a).length_squared(), 0.0, 1.0)
					if q.distance_to(a + (b - a) * t) <= th / 2.0:
						img.set_pixel(x, y, ink)
	return ImageTexture.create_from_image(img)


## Y1: 밀어 켜는 스위치 그림(가로 = 세로 × 1.9). 켜짐: 파란 막대 + 오른쪽 흰 동그라미, 꺼짐: 회색 막대 + 왼쪽.
static func switch_icon(on: bool, px: int, p: Dictionary, disabled: bool = false) -> ImageTexture:
	px = maxi(px, 16)
	var w := int(round(px * 1.9))
	var img := Image.create(w, px, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var track: Color = p["primary"] if on else Color("#C9C2B4")
	if disabled:
		track = track.lerp(Color("#E6E0D4"), 0.6)
	var r := px / 2.0
	var pad := maxf(2.0, px * 0.12)
	var kr := r - pad
	var kc := Vector2(w - r if on else r, r)
	for y in px:
		for x in w:
			var q := Vector2(x + 0.5, y + 0.5)
			var cx := clampf(q.x, r, w - r)
			var dt := q.distance_to(Vector2(cx, r))
			var a := clampf(r - dt + 0.5, 0.0, 1.0)
			if a <= 0.0:
				continue
			var col := track
			var dk := q.distance_to(kc)
			var ka := clampf(kr - dk + 0.5, 0.0, 1.0)
			if ka > 0.0:
				col = col.lerp(Color.WHITE, ka)
			col.a = a
			img.set_pixel(x, y, col)
	return ImageTexture.create_from_image(img)


## Y1: 슬라이더 손잡이(흰 동그라미 + 파란 테두리). highlight면 테두리가 노랑.
static func knob_icon(px: int, p: Dictionary, highlight: bool) -> ImageTexture:
	px = maxi(px, 16)
	var img := Image.create(px, px, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var r := px / 2.0
	var ring := maxf(2.5, px * 0.14)
	var edge: Color = p["accent"] if highlight else p["primary"]
	for y in px:
		for x in px:
			var d := Vector2(x + 0.5, y + 0.5).distance_to(Vector2(r, r))
			var a := clampf(r - d + 0.5, 0.0, 1.0)
			if a <= 0.0:
				continue
			var col := edge if d > r - ring else Color.WHITE
			col.a = a
			img.set_pixel(x, y, col)
	return ImageTexture.create_from_image(img)
