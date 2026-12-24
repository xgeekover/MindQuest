class_name TravelPanel
extends ModalPanel
## S1: 기차역 "어디로 갈까요?" 창(ADR-026). 마을 카드마다 이름·설명·진행·갈 수 있는지를 보여 준다.
## - 지금 있는 마을은 "지금 여기 있어요", 닫힌 마을은 여는 조건 한 줄.
## - "기차 타기"를 누르면 창을 닫고 기차 타기 장면(train_ride)으로 간다. "움직임 줄이기"면 장면 없이 바로 간다.
## - 단축키는 없다(눈에 보이는 버튼만, Joon 2026-12-19).
## - O1: 바닷속 마을은 마인드 타운 항구에서 잠수함으로만 오간다(TownTravel.route_reason). 다른 마을 카드에는 그 까닭이 보인다.
##   마인드 타운 항구(SubmarineDock)에서 열면 from_town "town", via "harbor"(제목만 다르다).

var from_town := "town"
## "harbor"면 마인드 타운 항구에서 연 창(제목이 "잠수함 항구"), J1 "timeport"면 타임머신 정류장
var via := ""


func _ready() -> void:
	# D1: 마을이 셋 이상이면 카드가 나란히 들어가게 넓힌다
	var n := Content.towns().size()
	panel_size = Vector2(980, 470) if n <= 2 else (Vector2(1240, 520) if n <= 4 else Vector2(1250, 560))   # 기본 화면 너비가 1280이라 더 넓히지 않는다(J1: 여섯이면 카드를 좁힘)
	var tr := TownTravel.travel_of(from_town)
	if via == "harbor":
		title_text = "잠수함 항구 · 어디로 갈까요?"
	elif via == "timeport" or tr == "timemachine":
		title_text = "타임머신 정류장 · 어디로 갈까요?"
	elif tr == "submarine":
		title_text = "잠수함 정류장 · 어디로 갈까요?"
	elif tr == "balloon":
		title_text = "열기구 정류장 · 어디로 갈까요?"
	else:
		title_text = "기차역 · 어디로 갈까요?"
	accent = Color("#5c7fb8")
	super._ready()


func _build() -> void:
	var many := Content.towns().size() > 4
	var row := UiTheme.hbox((10 if Content.towns().size() <= 5 else 8) if many else 16)
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	if many:
		# O1: 마을이 다섯 이상이면 카드 줄을 옆으로 굴릴 수 있게 둔다(큰 글자에서도 잘리지 않게)
		var sc := ScrollContainer.new()
		sc.name = "TownScroll"
		sc.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
		sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
		sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sc.add_child(row)
		body.add_child(sc)
	else:
		body.add_child(row)
	for t in Content.towns():
		row.add_child(_town_card(t))
	var tip := UiTheme.label("기차·열기구·잠수함·타임머신을 타면 바깥 풍경을 보며 이동해요. 마을마다 배움터와 진행은 따로 저장돼요.", -2, "ink_soft")
	tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_child(tip)


func _town_card(t: Dictionary) -> Control:
	var tid := String(t["id"])
	var card := UiTheme.card("bg2", 14)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.name = "Town_" + tid
	var v := UiTheme.vbox(8)
	card.add_child(v)
	var band := ColorRect.new()
	band.custom_minimum_size = Vector2(0, 54)
	var th := String(t.get("theme", ""))
	band.color = {"snow": Color("#cfe3f5"), "desert": Color("#f2d49b"), "cloud": Color("#e3dcf7"), "sea": Color("#a6e3ee"), "dino": Color("#c5dea0")}.get(th, Color("#b5dd8c"))
	band.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(band)
	var mark := UiTheme.label({"snow": "눈꽃 무늬 마을", "desert": "모래 언덕 마을", "cloud": "하늘 위 마을", "sea": "바다 밑 마을", "dino": "공룡 시대 마을"}.get(th, "풀밭 마을"), -2, "ink", "bold")
	mark.add_theme_color_override("font_color", Color("#1f2a44"))   # 띠는 늘 밝은 색이라 고대비에서도 진한 글자
	mark.position = Vector2(12, 12)
	band.add_child(mark)
	v.add_child(UiTheme.title(String(t.get("name", tid)), 30 if Content.towns().size() <= 5 else 25))
	var desc := UiTheme.label(String(t.get("desc", "")), -1, "ink")
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.custom_minimum_size = Vector2(_card_w(), 0)
	v.add_child(desc)
	v.add_child(UiTheme.spacer(0, 4, true))
	var here := tid == from_town
	var reason := TownTravel.lock_reason(tid)
	if reason == "" and not here:
		reason = TownTravel.route_reason(from_town, tid)   # O1 잠수함 길
	var status := ""
	var key := "ink_soft"
	if here:
		status = "지금 여기 있어요"
		key = "primary"
	elif reason != "":
		status = reason
	else:
		status = "갈 수 있어요"
		key = "success"
	var st := UiTheme.label(status, -1, key, "bold")
	st.name = "Status"
	st.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	st.custom_minimum_size = Vector2(_card_w(), 0)
	v.add_child(st)
	# C1: 열기구 마을을 오갈 때는 열기구를 탄다
	var ride := TownTravel.ride_region(from_town, tid)
	var label := "타임머신 타기" if ride == TownTravel.TIME_REGION else ("잠수함 타기" if ride == TownTravel.SUB_REGION else ("열기구 타기" if ride == TownTravel.BALLOON_REGION else "기차 타기"))
	var b := UiTheme.button(label, _go.bind(tid), 0 if Content.towns().size() <= 5 else -2)
	b.name = "Ride"
	b.disabled = here or reason != ""
	v.add_child(b)
	return card


## 카드 글 최소 너비(마을이 넷이면 좁게)
func _card_w() -> float:
	var n := Content.towns().size()
	return 260.0 if n <= 3 else (220.0 if n <= 4 else (172.0 if n <= 5 else 140.0))


## 이 마을로 떠난다. 창을 닫은 뒤(창이 열려 있으면 이동을 받지 않는다) 기차 장면 또는 바로 도착 마을로.
func _go(to_town: String) -> void:
	if to_town == from_town or not TownTravel.is_open(to_town) or TownTravel.route_reason(from_town, to_town) != "":
		return
	var from := from_town
	close()
	if Settings.reduce_motion:
		EventBus.region_travel_requested.emit(TownTravel.region_of(to_town), TownTravel.arrive_gate(from, to_town))
	else:
		EventBus.region_travel_requested.emit(TownTravel.ride_region(from, to_town), TownTravel.route_gate(from, to_town))
