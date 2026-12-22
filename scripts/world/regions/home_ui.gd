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
## X7: 잠깐 떴다 사라지는 알림(화면 아래 가운데). 같은 글이 다시 오면 시간만 늘린다.
const NOTICE_SECS := 1.8
const NOTICE_MAX_W := 470.0   # 화면 가운데에서 오른쪽 블록 짓기 패널(372)에 닿지 않는 폭
var _notice: PanelContainer
var _notice_label: Label
var _notice_left := 0.0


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
	_build_notice(root)
	region.build_state_changed.connect(refresh)
	region.build_notice.connect(show_notice)
	EventBus.settings_changed.connect(func(): root.theme = UiTheme.build(); refresh())
	refresh()


func _build_notice(root: Control) -> void:
	_notice = PanelContainer.new()
	_notice.name = "BuildNotice"
	_notice.anchor_left = 0.5
	_notice.anchor_right = 0.5
	_notice.anchor_top = 1.0
	_notice.anchor_bottom = 1.0
	_notice.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_notice.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_notice.offset_top = -170
	_notice.offset_bottom = -130
	_notice.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_notice.visible = false
	root.add_child(_notice)
	_notice_label = UiTheme.label("", -2, "ink", "bold")
	_notice_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_notice_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_notice.add_child(_notice_label)


## 알림 띄우기(kind: warn 주황 테두리 · info 파랑 테두리)
func show_notice(text: String, kind: String = "info") -> void:
	if _notice == null or text == "":
		return
	_notice.add_theme_stylebox_override("panel", UiTheme.notice_box("warn" if kind == "warn" else "primary", 12))   # Y2: 알림 띠
	_notice_label.text = text
	# 긴 글은 줄을 바꿔 화면 가운데 폭(NOTICE_MAX_W) 안에 둔다(오른쪽 패널과 겹치지 않게)
	var fs := _notice_label.get_theme_font_size("font_size")
	var w := _notice_label.get_theme_font("font").get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	_notice_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if w > NOTICE_MAX_W else TextServer.AUTOWRAP_OFF
	_notice_label.custom_minimum_size = Vector2(minf(w + 4.0, NOTICE_MAX_W), 0)
	_notice.set_meta("kind", kind)
	_notice.reset_size()
	_notice.offset_left = 0
	_notice.offset_right = 0
	_notice.visible = true
	_notice.modulate.a = 1.0
	_notice_left = NOTICE_SECS


func notice_text() -> String:
	return _notice_label.text if _notice != null and _notice.visible else ""


func _process(delta: float) -> void:
	if _notice == null or not _notice.visible:
		return
	_notice_left -= delta
	if _notice_left <= 0.0:
		_notice.visible = false
	elif _notice_left < 0.3 and not Settings.reduce_motion:
		_notice.modulate.a = _notice_left / 0.3


## Q4: 내 땅 메뉴 2차 줄을 펼쳤는지(이번 실행 동안만 기억)
static var more_open := false


func toggle_more() -> void:
	more_open = not more_open
	refresh()


func refresh() -> void:
	if _box == null:
		return
	UiTheme.clear(_box)
	_box.add_theme_constant_override("separation", 5 if region.block_mode else 6)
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
		# Q4: 1차 메뉴(짓기·꾸미기·마을로)만 늘 보이고, 나머지는 "더 보기"를 펼쳐야 보인다.
		var r0 := UiTheme.hbox(6)
		r0.add_child(_small("집 꾸미기", region.enter_build, true))
		r0.add_child(_small("마을로 나가기", region.go_town, true))   # X1
		_box.add_child(r0)
		var mb := _small("더 보기  ▲" if more_open else "더 보기  ▼", toggle_more, true)
		mb.name = "HomeMore"
		_box.add_child(mb)
		var more := UiTheme.vbox(5 if region.block_mode else 6)
		more.name = "HomeMoreRows"
		more.visible = more_open
		_box.add_child(more)
		var r1b := UiTheme.hbox(6)
		r1b.add_child(_small("작품 보관함", func(): EventBus.request_screen.emit("creations"), true))
		more.add_child(r1b)
		var r1 := UiTheme.hbox(6)
		r1.add_child(_small("블록 가게", func(): EventBus.request_screen.emit("build_shop"), true))
		r1.add_child(_small("그만 보기" if region.teleport_pick else "멀리 보기", region.toggle_far_view, true))
		more.add_child(r1)
		# X9: 보기 바꾸기(위에서 → 뒤에서 → 내 눈으로). 뒤에서·내 눈으로는 마우스로 바로 둘러본다.
		var mi := maxi(0, Settings.CAMERA_MODES.find(Settings.camera_mode))
		var r2 := UiTheme.hbox(6)
		var vb := _small("보기: %s%s" % [String(Settings.CAMERA_MODE_NAMES[mi]), _k("key_view")], func(): region.rig.cycle_mode(), true)
		vb.name = "ViewButton"
		vb.size_flags_stretch_ratio = 1.6
		r2.add_child(vb)
		r2.add_child(_small("점프", region.jump_pressed, true))
		more.add_child(r2)
		var r3 := UiTheme.hbox(6)
		r3.add_child(_small("처음 자리로", region.go_home_spot, true))
		r3.add_child(_small("사진 찍기", region.take_photo, not region.photo_busy))   # W6
		more.add_child(r3)
		var dz := _small("설계 과제", func(): EventBus.request_screen.emit("design_tasks"), true)   # Q5
		dz.name = "DesignTasksButton"
		more.add_child(dz)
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


## Q5: 고른 설계 과제가 있으면 한 줄로 "과제 확인" 버튼(마지막에 놓은 블록이 있는 모양을 센다)
func _design_row() -> void:
	var id: String = region.session.build.design_now()
	var t := DesignTasks.task(id)
	if t.is_empty():
		return
	var b := _small("과제 확인: %s" % String(t["title"]), region.check_design, true)
	b.name = "DesignCheck"
	b.clip_text = true
	b.tooltip_text = String(t["goal"]) + " 마지막에 놓은 블록이 있는 모양을 세어요."
	_box.add_child(b)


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
## X7(Joon 2026-12-20): 블록은 타일(그림 + 밑에 "이름(개수)")로 고르고, 앞에 놓을 높이를 고른다.
## 알림 글은 패널 안 대신 화면 아래에 잠깐 뜬다(show_notice). 마우스 왼쪽 누르기 놓기·오른쪽 누르기 빼기.
const TILE := Vector2(80, 64)   # 네 칸 + 세로 스크롤 막대가 패널 안에 들어가게
const TILE_COLS := 4
const TILES_H := 132.0         # 타일 두 줄(블록 8개)
const TILES_MIN_H := 66.0      # 화면이 낮으면(글자 크게) 한 줄까지 줄인다
## 블록 짓기 패널 너비(타일 네 칸). 평소 패널은 306.
const BLOCK_PANEL_W := 372.0
## 패널 아래가 화면 아래 메뉴 줄에 닿지 않게 남길 높이
const BOTTOM_KEEP := 76.0   # 화면 좌표(1280×720 기준)에서 아래 메뉴 줄 높이 + 여백
var _tiles_scroll: ScrollContainer


## X8 뒤(Joon 2026-12-20 Windows 사진 "팝업창의 크기가 너무 커서 밑에까지 자리를 차지"): 줄을 낮게(ROW_H),
## 간격을 좁혀 패널 키를 줄인다. 1~2학년(큰 버튼 64)·글자 크게에서도 아래 메뉴 줄 위에서 끝나게(넘치면 타일 칸을 줄임).
func _block_panel() -> void:
	var head := UiTheme.hbox(6)
	head.add_child(UiTheme.label("블록 짓기", 0, "ink", "bold"))
	_box.add_child(head)
	var tools := UiTheme.hbox(6)
	for t in [["place", "놓기"], ["dig", "파기"], ["paint", "칠하기"]]:
		var b: Button
		if region.tool == t[0]:
			b = UiTheme.button(String(t[1]), region.set_tool.bind(String(t[0])), -6)
		else:
			b = UiTheme.ghost_button(String(t[1]), region.set_tool.bind(String(t[0])), -6)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size.y = row_h()
		tools.add_child(b)
	_box.add_child(tools)
	var ids: Array = region.bag_ids()
	if ids.is_empty():
		var e := UiTheme.label("가방에 블록이 없어요. 땅을 파거나 블록 가게에서 구해 보세요.", -4, "ink_soft")
		e.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		e.custom_minimum_size = Vector2(270, 0)
		_box.add_child(e)
	else:
		var grid := GridContainer.new()
		grid.name = "BlockTiles"
		grid.columns = TILE_COLS
		grid.add_theme_constant_override("h_separation", 4)
		grid.add_theme_constant_override("v_separation", 4)
		for id in ids:
			grid.add_child(_block_tile(String(id)))
		_tiles_scroll = UiTheme.scroll(grid, TILES_H)
		_tiles_scroll.name = "BlockTilesScroll"
		_box.add_child(_tiles_scroll)
		call_deferred("_fit_tiles")
	var lv := UiTheme.hbox(4)
	lv.name = "LevelRow"
	var cap := UiTheme.label("높이", -6, "ink_soft")
	cap.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	lv.add_child(cap)
	var down := _small("▼" + _k("key_level_down"), region.level_down, region.place_level == null or int(region.place_level) > int(HomeRegion.LEVELS[0]))
	var mid := _small(region.level_text(), region.level_auto, region.place_level != null)
	mid.name = "LevelAuto"
	mid.tooltip_text = "앞에 놓을 높이. 누르면 자동으로 돌아가요."
	var up := _small("▲" + _k("key_level_up"), region.level_up, region.place_level == null or int(region.place_level) < int(HomeRegion.LEVELS[-1]))
	mid.size_flags_stretch_ratio = 1.3
	for b in [down, mid, up]:
		(b as Button).clip_text = true   # 글자가 길어도 패널 너비(306)를 넘지 않게
		lv.add_child(b)
	_box.add_child(lv)
	var row0 := UiTheme.hbox(6)
	row0.name = "ActRow"
	row0.add_child(_small("앞에 놓기" + _k("key_place"), region.place_front, not ids.is_empty()))
	row0.add_child(_small("앞 파기" + _k("key_dig"), region.dig_front, true))
	_box.add_child(row0)
	var row1 := UiTheme.hbox(6)
	row1.add_child(_small("되돌리기" + _k("key_undo"), region.undo_block, region.session.can_undo()))
	row1.add_child(_small("점프", region.jump_pressed, true))
	_box.add_child(row1)
	var row2 := UiTheme.hbox(6)
	row2.add_child(_small("위층 가리기 ▼", region.cut_down, true))
	row2.add_child(_small("위층 보기 ▲", region.cut_up, region.cut_level >= 0))
	_box.add_child(row2)
	if region.cut_level >= 0:
		var c := UiTheme.label("%d층부터 위는 숨겼어요." % (region.cut_level + 1), -6, "ink_soft")
		_box.add_child(c)
	_fly_rows()
	_design_row()
	var done := UiTheme.button("다 했어요", region.exit_block_mode, -2)
	done.custom_minimum_size.y = row_h() + 4
	_box.add_child(done)


## 블록 타일: 그림, 밑에 작은 글씨로 "이름(개수)". 고른 블록은 채운 버튼.
func _block_tile(id: String) -> Button:
	var selected := id == region.block_id and region.tool != "dig"
	var b := UiTheme.button("", region.choose_block.bind(id), -6) if selected else UiTheme.ghost_button("", region.choose_block.bind(id), -6)
	b.name = "Tile_" + id
	b.custom_minimum_size = TILE
	var text := tile_text(id)
	b.tooltip_text = text
	var col := UiTheme.vbox(0)
	col.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	col.offset_top = 4
	col.offset_bottom = -2
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	b.add_child(col)
	var ic := ItemIcon.for_block(id, 30)   # 눌림은 아래 버튼이 받는다
	ic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	col.add_child(ic)
	var l := UiTheme.label(text, -8, "primary_ink" if selected else "ink", "bold" if selected else "body")
	l.name = "TileText"
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_OFF
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	l.custom_minimum_size = Vector2(TILE.x - 8, 0)
	l.clip_text = true
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(l)
	return b


## 패널이 화면 아래 메뉴 줄에 닿으면 타일 칸을 줄인다(글자 크기·화면 높이에 따라)
func _fit_tiles() -> void:
	if _tiles_scroll == null or not is_instance_valid(_tiles_scroll) or not _tiles_scroll.is_inside_tree():
		return
	var vh := _panel.get_viewport_rect().size.y
	var over := _panel.get_global_rect().position.y + _panel.get_combined_minimum_size().y - (vh - BOTTOM_KEEP)
	if over > 0.0:
		# 반 줄만 보이면 어색하니 한 줄로 줄이고 나머지는 스크롤로 본다
		_tiles_scroll.custom_minimum_size.y = TILES_MIN_H
		_panel.reset_size()


## 타일 밑 글씨: "잔디(64)"
func tile_text(id: String) -> String:
	return "%s(%d)" % [HomeRegion._block_name(id), region.session.build.count(id)]


## 오른쪽 끝에 너비 306으로 붙인다. 평소에는 오른쪽 위 알림(토스트) 두 줄 아래에,
## 꾸미기 중에는 버튼이 많아 아래 메뉴 줄에 닿지 않도록 조금 위에서 시작한다.
func _place_panel() -> void:
	var w := panel_width()
	_panel.custom_minimum_size = Vector2(w, 0)
	_panel.size = Vector2.ZERO
	_panel.anchor_left = 1.0
	_panel.anchor_right = 1.0
	_panel.offset_left = -12 - w
	_panel.offset_right = -12
	# W3: 내 땅 패널은 버튼이 많아져(날기 줄 포함) 늘 위에서 시작한다. 아래 메뉴 줄과 겹치지 않게.
	_panel.offset_top = 112
	_panel.offset_bottom = _panel.offset_top


## 패널 너비: 블록 짓기 중에는 타일 네 칸이 들어가게 넓힌다(X7)
func panel_width() -> float:
	return BLOCK_PANEL_W if region != null and region.block_mode else 306.0


## 버튼 옆에 붙일 지금 키 이름(X2): " (F)"
static func _k(action: String) -> String:
	return " (%s)" % Settings.key_text(Settings.key_of(action))


func _small(text: String, cb: Callable, enabled: bool) -> Button:
	var b := UiTheme.ghost_button(text, cb, -6 if region != null and region.block_mode else -4)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.disabled = not enabled
	b.custom_minimum_size.y = row_h()   # 패널이 아래 메뉴 줄에 닿지 않게 줄을 낮게(1~2학년 44, 그 외 38)
	return b


## 블록 짓기 패널의 버튼 줄 높이(1~2학년은 조금 더 크게). 패널 전체가 아래 메뉴 줄 위에서 끝나게 한다.
static func row_h() -> float:
	return 44.0 if Game.has_profile() and Game.band() == 1 else 38.0
