class_name HomeUi
extends CanvasLayer
## 내 집 오른쪽 패널(T-E5-01). 모든 꾸미기는 이 화면 버튼으로 한다(단축키 없음).
## - 평소: '블록 짓기', '집 꾸미기', '작품 보관함', '블록 가게', '멀리 보기', '처음 자리로', '점프', 날기(W3), '사진 찍기'(W6), '마을로 나가기'(X1).
## - 블록 짓기(W3): 놓기·파기·칠하기, 가방 블록 줄(남은 개수), 되돌리기, 위층 가리기, 점프, 다 했어요.
##   X2: 앞에 놓기·앞 파기(캐릭터 앞 칸, 설정의 키와 같은 일). 버튼 글자 옆 괄호에 지금 키를 보인다.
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
	_fill()
	_no_key_focus()


## X2: 이 패널 버튼은 키보드 초점을 받지 않는다. 마우스로 누른 버튼에 초점이 남으면
## 점프 키(스페이스 바)가 그 버튼까지 눌러 블록을 한 번 더 놓는 일이 생기기 때문(같은 일은 설정의 키로 한다).
func _no_key_focus() -> void:
	if _box == null:
		return
	for b in _box.find_children("*", "BaseButton", true, false):
		(b as BaseButton).focus_mode = Control.FOCUS_NONE


func _fill() -> void:
	if region.block_mode:
		_block_panel()
		return
	if not region.build_mode:
		_box.add_child(UiTheme.label("내 집과 내 땅", 2, "ink", "bold"))
		if region.message != "":
			_box.add_child(_msg_label())   # 알림이 있으면 설명 대신(패널 높이를 줄인다)
		else:
			var hint := UiTheme.label("집 밖은 넓은 내 땅이에요. 블록으로 짓고, 가구는 집 안에 놓아요.", -4, "ink_soft")
			hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			hint.custom_minimum_size = Vector2(278, 0)   # 너비가 없으면 줄바꿈 높이를 크게 잡는다
			_box.add_child(hint)
		_box.add_child(UiTheme.button("블록 짓기" + _k("key_block_mode"), region.enter_block_mode))
		var r0 := UiTheme.hbox(6)
		r0.add_child(_small("집 꾸미기", region.enter_build, true))
		r0.add_child(_small("작품 보관함", func(): EventBus.request_screen.emit("creations"), true))
		_box.add_child(r0)
		var r1 := UiTheme.hbox(6)
		r1.add_child(_small("블록 가게", func(): EventBus.request_screen.emit("build_shop"), true))
		r1.add_child(_small("그만 보기" if region.teleport_pick else "멀리 보기", region.toggle_far_view, true))
		_box.add_child(r1)
		var r2 := UiTheme.hbox(6)
		r2.add_child(_small("점프", region.jump_pressed, true))
		r2.add_child(_small("처음 자리로", region.go_home_spot, true))
		_box.add_child(r2)
		var r3 := UiTheme.hbox(6)
		r3.add_child(_small("사진 찍기", region.take_photo, not region.photo_busy))   # W6
		r3.add_child(_small("마을로 나가기", region.go_town, true))   # X1
		_box.add_child(r3)
		_fly_rows()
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


func _msg_label() -> Label:
	var m := UiTheme.label(region.message, -4, "primary", "bold")
	m.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	m.custom_minimum_size = Vector2(280, 0)
	return m


## 날기: 날기 시간이 있으면 켜고 끄기, 날 때는 위로·아래로(W3, OD-W03)
func _fly_rows() -> void:
	var left: float = region.session.build.fly_left()
	if left <= 0.0 and not region.player.is_flying():
		return
	var r := UiTheme.hbox(6)
	if region.player.is_flying():
		# 날 때는 한 줄에: 위로 · 아래로 · 날기 그만
		r.add_child(_small("위로", region.player.fly_up, true))
		r.add_child(_small("아래로", region.player.fly_down, true))
		r.add_child(_small("날기 그만", region.toggle_fly, true))
	else:
		r.add_child(_small("날기 (%s)" % BuildShopPanel.time_text(left), region.toggle_fly, true))
	_box.add_child(r)


## 블록 짓기 패널(W3)
func _block_panel() -> void:
	_box.add_child(UiTheme.label("블록 짓기", 2, "ink", "bold"))
	if region.message != "":
		_box.add_child(_msg_label())
	var tools := UiTheme.hbox(6)
	for t in [["place", "놓기"], ["dig", "파기"], ["paint", "칠하기"]]:
		var b: Button
		if region.tool == t[0]:
			b = UiTheme.button(String(t[1]), region.set_tool.bind(String(t[0])), -4)
		else:
			b = UiTheme.ghost_button(String(t[1]), region.set_tool.bind(String(t[0])), -4)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tools.add_child(b)
	_box.add_child(tools)
	var list := UiTheme.vbox(4)
	var ids: Array = region.bag_ids()
	if ids.is_empty():
		var e := UiTheme.label("가방에 블록이 없어요. 땅을 파거나 블록 가게에서 구해 보세요.", -4, "ink_soft")
		e.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		e.custom_minimum_size = Vector2(270, 0)
		list.add_child(e)
	for id in ids:
		var text := "%s  (%d개)" % [HomeRegion._block_name(String(id)), region.session.build.count(String(id))]
		var b: Button
		if String(id) == region.block_id and region.tool != "dig":
			b = UiTheme.button(text, region.choose_block.bind(String(id)), -4)
		else:
			b = UiTheme.ghost_button(text, region.choose_block.bind(String(id)), -4)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		# X3: 블록 모양 그림을 이름 앞에
		var line := UiTheme.hbox(6)
		var ic := ItemIcon.for_block(String(id), 40)
		ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		line.add_child(ic)
		ic.clicked.connect(region.choose_block.bind(String(id)))   # 그림을 눌러도 고른다
		line.add_child(b)
		list.add_child(line)
	_box.add_child(UiTheme.scroll(list, 150))
	var row0 := UiTheme.hbox(6)
	row0.add_child(_small("앞에 놓기" + _k("key_place"), region.place_front, not ids.is_empty()))
	row0.add_child(_small("앞 파기" + _k("key_dig"), region.dig_front, true))
	_box.add_child(row0)
	var row1 := UiTheme.hbox(6)
	row1.add_child(_small("되돌리기", region.undo_block, region.session.can_undo()))
	row1.add_child(_small("점프", region.jump_pressed, true))
	_box.add_child(row1)
	var row2 := UiTheme.hbox(6)
	row2.add_child(_small("위층 가리기 ▼", region.cut_down, true))
	row2.add_child(_small("위층 보기 ▲", region.cut_up, region.cut_level >= 0))
	_box.add_child(row2)
	if region.cut_level >= 0:
		var c := UiTheme.label("%d층부터 위는 숨겼어요." % (region.cut_level + 1), -4, "ink_soft")
		_box.add_child(c)
	_fly_rows()
	_box.add_child(UiTheme.button("다 했어요", region.exit_block_mode))


## 오른쪽 끝에 너비 306으로 붙인다. 평소에는 오른쪽 위 알림(토스트) 두 줄 아래에,
## 꾸미기 중에는 버튼이 많아 아래 메뉴 줄에 닿지 않도록 조금 위에서 시작한다.
func _place_panel() -> void:
	_panel.custom_minimum_size = Vector2(306, 0)
	_panel.size = Vector2.ZERO
	_panel.anchor_left = 1.0
	_panel.anchor_right = 1.0
	_panel.offset_left = -318
	_panel.offset_right = -12
	# W3: 내 땅 패널은 버튼이 많아져(날기 줄 포함) 늘 위에서 시작한다. 아래 메뉴 줄과 겹치지 않게.
	_panel.offset_top = 112
	_panel.offset_bottom = _panel.offset_top


## 버튼 옆에 붙일 지금 키 이름(X2): " (F)"
static func _k(action: String) -> String:
	return " (%s)" % Settings.key_text(Settings.key_of(action))


func _small(text: String, cb: Callable, enabled: bool) -> Button:
	var b := UiTheme.ghost_button(text, cb, -4)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.disabled = not enabled
	return b
