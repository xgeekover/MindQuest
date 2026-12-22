class_name GameCard
extends RefCounted
## X4(Joon 2026-12-19 "미션/퀘스트 등의 팝업 창도 최신 캐주얼 게임의 UIUX를 따라서 읽기 쉽고 감성적으로"):
## 미션·퀘스트·업적·대화·결과 창이 함께 쓰는 카드 모양. 다른 게임 화면을 베끼지 않고 분위기만 따른다(07 독창성).
## - 카드: 흰 바탕, 둥근 모서리, 옅은 그림자, 왼쪽 색 띠(종류마다 색), 왼쪽 위 동그란 아이콘.
## - 보상 칩: 경험치(보라 별)·코인(금화) 그림 + 숫자를 둥근 알약 모양에.
## - 진행 막대: 굵고 둥근 막대 + "3 / 5".
## - 상태 칩: "받았어요"(초록)·"할 수 있어요"(파랑) 등.
## - 등장: 카드가 차례로 살짝 나타남(움직임 줄이기면 없음).
## 고대비에서는 색 띠·칩 바탕을 고대비 색(검정 바탕·노랑 강조)으로 바꾼다.

const BAND_W := 10
## 종류별 색(고대비가 아니면)
const COLORS := {
	"main": Color("#3B6FE0"), "daily": Color("#2E9B57"), "request": Color("#E8708F"),
	"story": Color("#7E57C2"), "facility": Color("#3B6FE0"), "npc": Color("#E8708F"), "explore": Color("#2E9B57"),
	"achievement": Color("#F2B21B"), "achievement_off": Color("#9E9E9E"), "result": Color("#F2B21B"),
}
const ICONS := {
	"main": "mission", "daily": "daily", "request": "request", "story": "quest_story", "facility": "quest_facility",
	"npc": "quest_npc", "explore": "target", "achievement": "trophy", "achievement_off": "trophy", "result": "trophy",
}


static func color_of(kind: String) -> Color:
	if Settings.high_contrast:
		return UiTheme.c("primary")
	return COLORS.get(kind, UiTheme.c("primary"))


## 카드 하나. 돌려줌: {"root": PanelContainer, "body": VBoxContainer, "side": VBoxContainer(오른쪽 버튼 자리)}
static func make(kind: String, title: String, subtitle: String = "", icon_px: float = 56.0) -> Dictionary:
	var col := color_of(kind)
	var root := PanelContainer.new()
	var sb := UiTheme.box(UiTheme.c("bg"), UiTheme.c("border") if not Settings.high_contrast else col, 18, -1, 0)
	sb.shadow_color = Color(0, 0, 0, 0.12)
	sb.shadow_size = 4
	sb.shadow_offset = Vector2(0, 2)
	root.add_theme_stylebox_override("panel", sb)
	var row := UiTheme.hbox(0)
	root.add_child(row)
	var band := ColorRect.new()
	band.color = col
	band.custom_minimum_size = Vector2(BAND_W, 0)
	band.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(band)
	var pad := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		pad.add_theme_constant_override("margin_" + side, 14)
	pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(pad)
	var inner := UiTheme.hbox(14)
	pad.add_child(inner)
	if icon_px > 0:
		var ic := ItemIcon.for_art(String(ICONS.get(kind, "mission")), icon_px, col)
		ic.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		inner.add_child(ic)
	var body := UiTheme.vbox(6)
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inner.add_child(body)
	if title != "":
		var t := UiTheme.label(title, 2, "ink", "bold")
		t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		t.name = "CardTitle"
		body.add_child(t)
	if subtitle != "":
		var s := UiTheme.label(subtitle, -4, "ink_soft")
		s.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		body.add_child(s)
	var side_box := UiTheme.vbox(6)
	side_box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	inner.add_child(side_box)
	return {"root": root, "body": body, "side": side_box}


## 둥근 알약 칩(그림 + 글). tone: "soft"(옅은 바탕) · "good"(초록) · "info"(파랑) · "warn"(주황)
static func chip(text: String, art: String = "", tone: String = "soft", art_color: Color = Color.WHITE) -> PanelContainer:
	var bg := UiTheme.c("bg2")
	var fg := "ink"
	match tone:
		"good":
			# 보통 화면: 진한 초록 바탕에 밝은 글(대비 4.5:1 이상이 되게 어둡게)
			bg = UiTheme.c("success") if Settings.high_contrast else UiTheme.c("success").darkened(0.28)
			fg = "primary_ink" if Settings.high_contrast else "bg"
		"info":
			bg = UiTheme.c("primary")
			fg = "primary_ink"
		"warn":
			bg = UiTheme.c("warn") if Settings.high_contrast else UiTheme.c("warn").darkened(0.38)
			fg = "primary_ink" if Settings.high_contrast else "bg"
	var pc := PanelContainer.new()
	var sb := UiTheme.box(bg, bg.darkened(0.12) if not Settings.high_contrast else UiTheme.c("border"), 20, 1, 0)
	sb.set_content_margin(SIDE_LEFT, 10)
	sb.set_content_margin(SIDE_RIGHT, 12)
	sb.set_content_margin(SIDE_TOP, 3)
	sb.set_content_margin(SIDE_BOTTOM, 3)
	pc.add_theme_stylebox_override("panel", sb)
	pc.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	var h := UiTheme.hbox(6)
	pc.add_child(h)
	if art != "":
		var ic := ItemIcon.for_art(art, 26, art_color)
		ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(ic)
	var l := UiTheme.label(text, -4, fg, "bold")
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_OFF   # 긴 글이어도 칩 안에서 세로로 쌓이지 않게
	h.add_child(l)
	return pc


## 보상 칩 줄: 경험치·코인(0이면 뺌)과 덧붙일 칩들
static func rewards(exp: int, coins: int, extra: Array = []) -> HFlowContainer:
	var f := HFlowContainer.new()
	f.name = "Rewards"
	f.add_theme_constant_override("h_separation", 8)
	f.add_theme_constant_override("v_separation", 6)
	if exp > 0:
		f.add_child(chip("경험치 %d" % exp, "exp"))
	if coins > 0:
		f.add_child(chip("코인 %d" % coins, "coin"))
	for e in extra:
		f.add_child(e)
	return f


## 굵고 둥근 진행 막대와 "3 / 5"
static func progress(value: int, goal: int, kind: String = "main") -> HBoxContainer:
	var row := UiTheme.hbox(10)
	var pb := ProgressBar.new()
	pb.max_value = maxi(goal, 1)
	pb.value = clampi(value, 0, maxi(goal, 1))
	pb.show_percentage = false
	pb.custom_minimum_size = Vector2(220, 16)
	pb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var bg := UiTheme.box(UiTheme.c("bg2"), UiTheme.c("border"), 8, 1, 0)
	var fill := UiTheme.box(color_of(kind), color_of(kind).darkened(0.15), 8, 1, 0)
	pb.add_theme_stylebox_override("background", bg)
	pb.add_theme_stylebox_override("fill", fill)
	row.add_child(pb)
	var l := UiTheme.label("%d / %d" % [mini(value, goal), goal], -4, "ink_soft", "bold")
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_OFF
	row.add_child(l)
	return row


## 단원 제목(작은 아이콘 + 굵은 글 + 옅은 개수)
static func section(text: String, kind: String, count_text: String = "") -> HBoxContainer:
	var h := UiTheme.hbox(8)
	var ic := ItemIcon.for_art(String(ICONS.get(kind, "mission")), 34, color_of(kind))
	ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(ic)
	var l := UiTheme.label(text, 4, "ink", "title")
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_OFF
	h.add_child(l)
	if count_text != "":
		var c := UiTheme.label(count_text, -2, "ink_soft")
		c.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		c.autowrap_mode = TextServer.AUTOWRAP_OFF
		h.add_child(c)
	return h


## 카드들이 차례로 살짝 나타나게(움직임 줄이기면 그대로)
static func appear(cards: Array) -> void:
	if Settings.reduce_motion:
		return
	for i in cards.size():
		var c := cards[i] as Control
		if c == null:
			continue
		c.modulate.a = 0.0
		var tw := c.create_tween()
		tw.tween_interval(0.04 * mini(i, 8))
		tw.tween_property(c, "modulate:a", 1.0, 0.18)


## 대화 말풍선: 왼쪽에 주민 얼굴(둥근 틀), 오른쪽에 이름표와 말풍선. 돌려줌: 전체 줄(HBox)
static func speech(npc: Dictionary, text: String, color: Color, face_px: int = 116) -> HBoxContainer:
	var hc := Settings.high_contrast
	var row := UiTheme.hbox(16)
	row.name = "Speech"
	var face := PanelContainer.new()
	var fsb := UiTheme.box(color.lightened(0.75) if not hc else UiTheme.c("bg2"), color if not hc else UiTheme.c("border"), 64, 4, 6)
	face.add_theme_stylebox_override("panel", fsb)
	face.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	if not npc.is_empty():
		face.add_child(ItemIcon.for_npc(npc, face_px))
	else:
		face.add_child(ItemIcon.for_art("chat", face_px, color))
	row.add_child(face)
	var col := UiTheme.vbox(6)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(col)
	if String(npc.get("name", "")) != "":
		var tag := chip(String(npc.get("name", "")), "", "info")
		if not hc:
			var tsb := UiTheme.box(color, color.darkened(0.2), 20, 1, 0)
			tsb.set_content_margin(SIDE_LEFT, 14)
			tsb.set_content_margin(SIDE_RIGHT, 14)
			tsb.set_content_margin(SIDE_TOP, 3)
			tsb.set_content_margin(SIDE_BOTTOM, 3)
			tag.add_theme_stylebox_override("panel", tsb)
			for l in tag.find_children("*", "Label", true, false):
				(l as Label).add_theme_color_override("font_color", Color.WHITE if color.get_luminance() < 0.6 else Color("#2B2B3A"))
		col.add_child(tag)
	var bubble := PanelContainer.new()
	bubble.name = "Bubble"
	var bsb := UiTheme.box(UiTheme.c("bg") if not hc else Color.BLACK, color if not hc else UiTheme.c("border"), 22, 3, 20)
	bsb.shadow_color = Color(0, 0, 0, 0.10)
	bsb.shadow_size = 4
	bsb.shadow_offset = Vector2(0, 2)
	bubble.add_theme_stylebox_override("panel", bsb)
	bubble.size_flags_vertical = Control.SIZE_EXPAND_FILL
	# 쪽을 넘겨도 창 높이가 덜 흔들리게 최소 높이만 두고, 창은 글에 맞춰 줄어든다
	bubble.custom_minimum_size = Vector2(0, 150)
	var l := UiTheme.label(text, 4, "ink")
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.name = "SpeechText"
	# 말풍선은 칸을 채우되 글은 위에서부터 읽게 한다(가운데 두면 위아래가 텅 비어 보임).
	l.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	l.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	bubble.add_child(l)
	col.add_child(bubble)
	return row


## 쪽 점(지금 쪽은 길고 진한 알약, 나머지는 작은 점). 글로 "3 / 8"도 함께 둔다(시험·읽기용).
static func page_dots(i: int, n: int, color: Color) -> HBoxContainer:
	var h := UiTheme.hbox(6)
	h.name = "PageDots"
	for k in n:
		var d := Panel.new()
		var on := k == i
		var c := color if not Settings.high_contrast else UiTheme.c("primary")
		var sb := UiTheme.box(c if on else c.lightened(0.6), c, 6, 0 if not Settings.high_contrast else 1, 0)
		d.add_theme_stylebox_override("panel", sb)
		d.custom_minimum_size = Vector2(26 if on else 12, 12)
		d.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		d.mouse_filter = Control.MOUSE_FILTER_IGNORE
		h.add_child(d)
	var t := UiTheme.label("%d / %d" % [i + 1, n], -4, "ink_soft")
	t.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	t.autowrap_mode = TextServer.AUTOWRAP_OFF
	h.add_child(t)
	return h
