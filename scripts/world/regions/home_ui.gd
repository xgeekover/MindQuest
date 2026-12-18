class_name HomeUi
extends CanvasLayer
## 내 집 오른쪽 패널(T-E5-01). 모든 꾸미기는 이 화면 버튼으로 한다(단축키 없음).
## - 평소: '집 꾸미기', '작품 보관함' 버튼.
## - 꾸미기: 놓을 물건 목록(남은 개수), 돌리기·되돌리기·옮기기·치우기·작품 걸기·다 했어요.
## 창(모달)이 열리면 지역이 입력을 끄면서 이 패널도 숨긴다. 층은 HUD(5)보다 아래.

var region: HomeRegion
var _panel: PanelContainer
var _box: VBoxContainer


func _ready() -> void:
	layer = 4
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = UiTheme.build()
	add_child(root)
	_panel = UiTheme.panel(14)
	_panel.anchor_left = 1.0
	_panel.anchor_right = 1.0
	root.add_child(_panel)
	_place_panel()
	_box = UiTheme.vbox(8)
	_panel.add_child(_box)
	region.build_state_changed.connect(refresh)
	EventBus.settings_changed.connect(func(): root.theme = UiTheme.build(); refresh())
	refresh()


func refresh() -> void:
	if _box == null:
		return
	UiTheme.clear(_box)
	_place_panel()
	_panel.call_deferred("reset_size")   # 숨겨져 있다 보일 때도 내용 높이에 맞춘다
	if not region.build_mode:
		_box.add_child(UiTheme.label("내 집", 2, "ink", "bold"))
		var hint := UiTheme.label("가구는 상점에서 사고, 여기서 놓아요.", -4, "ink_soft")
		hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		hint.custom_minimum_size = Vector2(278, 0)   # 너비가 없으면 줄바꿈 높이를 크게 잡는다
		_box.add_child(hint)
		_box.add_child(UiTheme.button("집 꾸미기", region.enter_build))
		_box.add_child(UiTheme.ghost_button("작품 보관함", func(): EventBus.request_screen.emit("creations")))
		return
	_box.add_child(UiTheme.label("집 꾸미기", 2, "ink", "bold"))
	if region.message != "":
		var m := UiTheme.label(region.message, -4, "primary", "bold")
		m.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		m.custom_minimum_size = Vector2(280, 0)
		_box.add_child(m)
	var ids := Studio.placeable_ids()
	var list := UiTheme.vbox(4)
	if ids.is_empty():
		var e := UiTheme.label("놓을 물건이 없어요. 상점의 '가구'·'바닥' 탭에서 사 보세요.", -4, "ink_soft")
		e.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		e.custom_minimum_size = Vector2(270, 0)
		list.add_child(e)
	for iid in ids:
		var left := Studio.left_count(String(iid))
		var text := "%s  (%d개)" % [String(Content.item(String(iid)).get("name", iid)), left]
		var b: Button
		if String(iid) == region.place_item and region.moving_key == "":
			b = UiTheme.button(text, region.stop_placing, -4)
		else:
			b = UiTheme.ghost_button(text, region.choose_item.bind(String(iid)), -4)
		b.disabled = left <= 0 and String(iid) != region.place_item
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		list.add_child(b)
	_box.add_child(UiTheme.scroll(list, 170))
	var row1 := UiTheme.hbox(6)
	_box.add_child(row1)
	row1.add_child(_small("돌리기", region.rotate_pressed, region.place_item != "" or region.selected_key != ""))
	row1.add_child(_small("되돌리기", region.undo_pressed, Studio.can_undo()))
	var row2 := UiTheme.hbox(6)
	_box.add_child(row2)
	var sel := region.selected_key != ""
	row2.add_child(_small("옮기기", region.move_pressed, sel))
	row2.add_child(_small("치우기", region.remove_pressed, sel))
	if region.selected_display_kind() != "":
		_box.add_child(UiTheme.ghost_button("작품 걸기", func(): EventBus.request_screen.emit("creations_pick:" + region.selected_key), -2))
	_box.add_child(UiTheme.button("다 했어요", region.exit_build))


## 오른쪽 끝에 너비 306으로 붙인다. 평소에는 오른쪽 위 알림(토스트) 두 줄 아래에,
## 꾸미기 중에는 버튼이 많아 아래 메뉴 줄에 닿지 않도록 조금 위에서 시작한다.
func _place_panel() -> void:
	_panel.custom_minimum_size = Vector2(306, 0)
	_panel.size = Vector2.ZERO
	_panel.anchor_left = 1.0
	_panel.anchor_right = 1.0
	_panel.offset_left = -318
	_panel.offset_right = -12
	_panel.offset_top = 112 if region.build_mode else 236
	_panel.offset_bottom = _panel.offset_top


func _small(text: String, cb: Callable, enabled: bool) -> Button:
	var b := UiTheme.ghost_button(text, cb, -4)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.disabled = not enabled
	return b
