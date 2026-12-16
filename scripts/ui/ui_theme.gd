class_name UiTheme
extends RefCounted
## 화면 공통 테마와 위젯 생성 도우미. 색·크기 토큰은 docs/05_UI_UX.md를 따른다.
## 테마는 코드로 만들며, 설정(글자 크기·고대비)이 바뀌면 build()를 다시 호출해 적용한다.

const BODY_FONT := "res://assets/fonts/NanumGothic-Regular.ttf"
const BOLD_FONT := "res://assets/fonts/NanumGothic-Bold.ttf"
const TITLE_FONT := "res://assets/fonts/Jua-Regular.ttf"

const NORMAL := {
	"bg": Color("#FFF8EC"), "bg2": Color("#F3E7D3"), "ink": Color("#2B2B3A"), "ink_soft": Color("#5E5E70"),
	"primary": Color("#3B6FE0"), "primary_ink": Color("#FFFFFF"), "success": Color("#2E9B57"),
	"warn": Color("#D9822B"), "border": Color("#D8CBB4"), "accent": Color("#FFB400"), "dim": Color(0, 0, 0, 0.45),
	"disabled": Color("#BDB6A8"),
}
const CONTRAST := {
	"bg": Color("#000000"), "bg2": Color("#1A1A1A"), "ink": Color("#FFFFFF"), "ink_soft": Color("#E0E0E0"),
	"primary": Color("#FFD400"), "primary_ink": Color("#000000"), "success": Color("#6CFF9A"),
	"warn": Color("#FFB36B"), "border": Color("#FFFFFF"), "accent": Color("#FFD400"), "dim": Color(0, 0, 0, 0.8),
	"disabled": Color("#666666"),
}

static var _fonts := {}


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
	t.set_stylebox("normal", "Button", btn)
	t.set_stylebox("hover", "Button", btn_h)
	t.set_stylebox("pressed", "Button", btn_p)
	t.set_stylebox("hover_pressed", "Button", btn_p)
	t.set_stylebox("disabled", "Button", btn_d)
	t.set_stylebox("focus", "Button", btn_f)
	t.set_color("font_color", "Button", p["primary_ink"])
	t.set_color("font_hover_color", "Button", p["primary_ink"])
	t.set_color("font_pressed_color", "Button", p["primary_ink"])
	t.set_color("font_focus_color", "Button", p["primary_ink"])
	t.set_color("font_hover_pressed_color", "Button", p["primary_ink"])
	t.set_color("font_disabled_color", "Button", p["ink_soft"])
	t.set_font("font", "Button", font("bold"))

	var panel := box(p["bg"], p["border"], 20, -1, 20)
	panel.shadow_color = Color(0, 0, 0, 0.25)
	panel.shadow_size = 8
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
	t.set_icon("checked", "CheckBox", check_icon(true, icon_px, p))
	t.set_icon("unchecked", "CheckBox", check_icon(false, icon_px, p))
	t.set_icon("checked_disabled", "CheckBox", check_icon(true, icon_px, p))
	t.set_icon("unchecked_disabled", "CheckBox", check_icon(false, icon_px, p))
	t.set_constant("h_separation", "CheckBox", 12)

	var bar_bg := box(p["bg2"], p["border"], 8, -1, 0)
	var bar_fg := box(p["success"], p["success"], 8, 0, 0)
	t.set_stylebox("background", "ProgressBar", bar_bg)
	t.set_stylebox("fill", "ProgressBar", bar_fg)
	t.set_color("font_color", "ProgressBar", p["ink"])

	var grab := box(p["primary"], p["primary"], 12, 0, 0)
	t.set_stylebox("slider", "HSlider", box(p["bg2"], p["border"], 6, -1, 4))
	t.set_stylebox("grabber_area", "HSlider", grab)
	t.set_stylebox("grabber_area_highlight", "HSlider", grab)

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
	var n := box(p["bg"], p["primary"], 14)
	var h := box(p["bg2"], p["accent"], 14, border_width() + 1)
	b.add_theme_stylebox_override("normal", n)
	b.add_theme_stylebox_override("hover", h)
	b.add_theme_stylebox_override("pressed", h)
	for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(k, p["ink"])
	return b


## 색을 지정한 버튼(시설 색 등). 고대비에서는 기본 강조색을 쓴다.
static func color_button(text: String, color: Color, callback: Callable = Callable(), size_delta: int = 0) -> Button:
	var b := button(text, callback, size_delta)
	if Settings.high_contrast:
		return b
	var n := box(color, color.darkened(0.3), 14)
	var h := box(color.lightened(0.15), c("accent"), 14, border_width() + 1)
	var pr := box(color.darkened(0.15), color.darkened(0.35), 14)
	b.add_theme_stylebox_override("normal", n)
	b.add_theme_stylebox_override("hover", h)
	b.add_theme_stylebox_override("pressed", pr)
	var ink := Color.WHITE if color.get_luminance() < 0.6 else Color("#2B2B3A")
	for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(k, ink)
	return b


static func panel(pad: int = 20) -> PanelContainer:
	var pc := PanelContainer.new()
	var sb := box(c("bg"), c("border"), 20, -1, pad)
	sb.shadow_color = Color(0, 0, 0, 0.25)
	sb.shadow_size = 8
	pc.add_theme_stylebox_override("panel", sb)
	return pc


static func card(bg_key: String = "bg2", pad: int = 12) -> PanelContainer:
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", box(c(bg_key), c("border"), 14, -1, pad))
	return pc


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
