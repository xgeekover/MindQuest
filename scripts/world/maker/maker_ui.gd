class_name MakerUi
extends CanvasLayer
## 모험 섬 공방 화면(M1, docs/maker/PLAN_MAKER.md §3.2~§3.4). 지역(MakerRegion)이 가진 화면 층.
## - 목록: 내 섬(제목·크기·완성), 열기·지우기(두 번 확인), 새 섬 만들기, 마을로.
## - 새 섬: 크기·시작 땅·과목·제목 낱말(꾸밈말·장소·끝말). 자유 입력 없음(§6.3).
## - 만드는 판: 위 제목·저장·목록으로·마을로, 아래 도구 띠(놓기·빼기·채우기·비우기·되돌리기)와 보기 단추, 오른쪽 블록 판.
## Y1~Y4 디자인 바탕(UiTheme)을 그대로 쓴다.

var region: MakerRegion
var root: Control
## 새 섬 고르기 값
var new_size := 0
var new_ground := MakerCatalog.GROUND_FLAT
var new_subject := 3
var new_topic := ""   # Q5: 연습할 주제("" = 과목 전체)
var new_title: Array = [0, 0, 0]
var _confirm_delete := ""
var list_tab := "mine"       # 목록 판: mine(내 섬) · friends(친구 섬: 같은 컴퓨터·받은 섬, M5)
var _msg: Label
var _title_label: Label
var _tool_btns := {}
var _block_btns := {}
var _undo_btn: Button
var _list_note: Label
var _new_preview: Label
var _piece_btns := {}
var _stamp_btns := {}
var _sign_pick: OptionButton


func _ready() -> void:
	layer = 6
	name = "MakerUi"


func _reset() -> Control:
	if root:
		remove_child(root)
		root.queue_free()
	root = Control.new()
	root.name = "MakerRoot"
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = UiTheme.build()
	add_child(root)
	_tool_btns.clear()
	_block_btns.clear()
	_piece_btns.clear()
	_stamp_btns.clear()
	_sign_pick = null
	_msg = null
	_title_label = null
	_undo_btn = null
	return root


func _center_panel(w: float) -> VBoxContainer:
	var pc := UiTheme.panel(22)
	pc.anchor_left = 0.5
	pc.anchor_right = 0.5
	pc.anchor_top = 0.5
	pc.anchor_bottom = 0.5
	pc.offset_left = -w * 0.5
	pc.offset_right = w * 0.5
	pc.offset_top = -320
	pc.offset_bottom = 320
	pc.grow_vertical = Control.GROW_DIRECTION_BOTH
	root.add_child(pc)
	var v := UiTheme.vbox(12)
	pc.add_child(v)
	return v


# ================================================================ 목록

func show_list() -> void:
	_reset()
	var v := _center_panel(820)
	v.name = "MakerList"
	var head := UiTheme.hbox(12)
	head.add_child(UiTheme.title("모험 섬 공방", 34))
	head.add_child(UiTheme.spacer())
	for t in [["mine", "내 섬 %d/%d" % [Maker.count(), MakerCatalog.MAX_MAPS]], ["friends", "친구 섬"]]:
		var tab_id := String(t[0])
		var go := func():
			list_tab = tab_id
			_confirm_delete = ""
			show_list()
		var tb: Button = UiTheme.button(String(t[1]), go, -2) if list_tab == tab_id else UiTheme.ghost_button(String(t[1]), go, -2)
		tb.name = "ListTab_" + tab_id
		head.add_child(tb)
	v.add_child(head)
	var rows := UiTheme.vbox(8)
	rows.name = "MakerRows"
	if list_tab == "friends":
		_friend_rows(v, rows)
	else:
		v.add_child(UiTheme.label("탐험에서 얻은 블록으로 나만의 탐험 섬을 만들어요.", 0, "ink_soft"))
		var list: Array = Maker.list()
		if list.is_empty():
			# Q6: 빈 첫 화면에 그림 카드
			var art := EmptyArt.new("island", Vector2(300, 170))
			art.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			rows.add_child(art)
			var el := UiTheme.label("아직 만든 섬이 없어요. 아래 '새 섬 만들기'로 시작하고, 깃발까지 직접 가 보면 섬이 완성돼요!", 2)
			el.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			el.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			rows.add_child(el)
		for e in list:
			rows.add_child(_row(e))
	v.add_child(UiTheme.scroll(rows, 330))
	_list_note = UiTheme.label("", 0, "ink_soft")
	_list_note.name = "MakerListNote"
	_list_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(_list_note)
	var foot := UiTheme.hbox(12)
	if list_tab == "friends":
		var imp := UiTheme.button("섬 파일 가져오기", func(): region.open_import_dialog(), 2)
		imp.name = "ImportIsland"
		foot.add_child(imp)
	else:
		var mk := UiTheme.button("새 섬 만들기", func(): region.show_new(), 2)
		mk.name = "NewIsland"
		mk.disabled = not Maker.can_create()
		foot.add_child(mk)
	foot.add_child(UiTheme.spacer())
	var hp := UiTheme.ghost_button("도움말", func(): show_help())
	hp.name = "MakerHelpButton"
	foot.add_child(hp)
	var back := UiTheme.ghost_button("마을로", func(): region.go_town())
	back.name = "GoTown"
	foot.add_child(back)
	v.add_child(foot)
	if list_tab == "mine" and not Maker.can_create() and Maker.count() >= MakerCatalog.MAX_MAPS:
		_list_note.text = "섬은 %d개까지 만들 수 있어요. 하나를 지우면 새로 만들 수 있어요." % MakerCatalog.MAX_MAPS


func set_list_note(text: String) -> void:
	if _list_note:
		_list_note.text = text


## 친구 섬 판: 같은 컴퓨터의 다른 저장 칸 완성 섬(읽기만) + 받은 섬(파일로 가져온 섬)
func _friend_rows(v: VBoxContainer, rows: VBoxContainer) -> void:
	v.add_child(UiTheme.label("친구가 만든 섬을 놀아요. 처음 끝까지 가면 코인 %d개(하루 %d번까지). 섬 파일을 창에 끌어 놓아도 돼요." % [MakerCatalog.FRIEND_COINS, MakerCatalog.FRIEND_DAILY], -2, "ink_soft"))
	var same: Array = Maker.friend_islands()
	rows.add_child(UiTheme.label("같은 컴퓨터 친구 섬", 0, "ink", "bold"))
	if same.is_empty():
		rows.add_child(UiTheme.label("다른 저장 칸에 완성한 섬이 아직 없어요.", -2, "ink_soft"))
	for e in same:
		rows.add_child(_friend_row(e, "%d번 칸 친구의 섬" % int(e["slot"]), false))
	var recv: Array = Maker.received_islands()
	rows.add_child(UiTheme.label("받은 섬 %d/%d" % [Maker.received_count(), MakerCatalog.MAX_RECEIVED], 0, "ink", "bold"))
	if recv.is_empty():
		rows.add_child(UiTheme.label("친구가 준 섬 파일을 '섬 파일 가져오기'로 가져와요.", -2, "ink_soft"))
	for e in recv:
		rows.add_child(_friend_row(e, "친구가 만든 섬", true))


func _friend_row(e: Dictionary, who: String, can_delete: bool) -> Control:
	var key := String(e["key"])
	var card := UiTheme.card("bg2", 10)
	card.name = "Friend_" + key.replace(":", "_")
	var h := UiTheme.hbox(10)
	card.add_child(h)
	var info := UiTheme.vbox(2)
	info.add_child(UiTheme.label(String(e["title"]), 2, "ink", "bold"))
	var m: MakerMap = e["map"]
	var size_i := MakerCatalog.size_index(m.size)
	var sub := "%s · %s · %s" % [who, MakerCatalog.SIZE_NAMES[maxi(size_i, 0)], MakerCatalog.SUBJECT_NAMES[clampi(m.subject, 0, 3)]]
	if Game.state.maker.played(String(e["hash"])):
		sub += " · 깼어요"
	info.add_child(UiTheme.label(sub, -2, "ink_soft"))
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(info)
	if _confirm_delete == key:
		h.add_child(UiTheme.label("정말 지울까요?", 0, "danger"))
		var yes := UiTheme.color_button("지우기", UiTheme.c("danger"), func():
			_confirm_delete = ""
			Maker.delete_received(String(e["hash"]))
			show_list())
		yes.name = "ConfirmDelete"
		h.add_child(yes)
		h.add_child(UiTheme.ghost_button("그만두기", func():
			_confirm_delete = ""
			show_list()))
		return card
	var pl := UiTheme.color_button("놀기", UiTheme.c("success"), func():
		var why := region.play_friend(key)
		if why != "" and _list_note:
			_list_note.text = why)
	pl.name = "PlayFriend"
	h.add_child(pl)
	if can_delete:
		var del := UiTheme.ghost_button("지우기", func():
			_confirm_delete = key
			show_list())
		del.name = "DeleteFriend"
		h.add_child(del)
	return card


func _row(e: Dictionary) -> Control:
	var id := String(e.get("id", ""))
	var card := UiTheme.card("bg2", 10)
	card.name = "Row_" + id
	var h := UiTheme.hbox(10)
	card.add_child(h)
	var broken: bool = Maker.is_broken(id)
	var info := UiTheme.vbox(2)
	info.add_child(UiTheme.label("열 수 없는 섬" if broken else Maker.title_of(e), 2, "ink", "bold"))
	var size_i := MakerCatalog.size_index(int(e.get("size", 32)))
	var sub := "%s · %s" % [MakerCatalog.SIZE_NAMES[maxi(size_i, 0)], MakerCatalog.SUBJECT_NAMES[clampi(int(e.get("subject", 3)), 0, 3)]]
	var tp: String = Maker.topic_of(id)
	if tp != "":
		sub += " · " + String(Content.topic(tp).get("name", tp))
	if bool(e.get("cleared", false)):
		sub += " · 완성"
	info.add_child(UiTheme.label(sub, -2, "ink_soft"))
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(info)
	if _confirm_delete == id:
		h.add_child(UiTheme.label("정말 지울까요?", 0, "danger"))
		var yes := UiTheme.color_button("지우기", UiTheme.c("danger"), func():
			_confirm_delete = ""
			Maker.delete_map(id)
			show_list())
		yes.name = "ConfirmDelete"
		h.add_child(yes)
		h.add_child(UiTheme.ghost_button("그만두기", func():
			_confirm_delete = ""
			show_list()))
		return card
	if not broken and bool(e.get("cleared", false)):
		var pl := UiTheme.color_button("놀기", UiTheme.c("success"), func():
			var why := region.play_map(id)
			if why != "" and _list_note:
				_list_note.text = why)
		pl.name = "Play_" + id
		h.add_child(pl)
		var ex := UiTheme.ghost_button("파일로", func(): region.open_export_dialog(id))
		ex.name = "Export_" + id
		h.add_child(ex)
	if not broken:
		var open := UiTheme.button("열기", func():
			var why := region.open_map(id)
			if why != "" and _list_note:
				_list_note.text = why)
		open.name = "Open_" + id
		h.add_child(open)
	var del := UiTheme.ghost_button("지우기", func():
		_confirm_delete = id
		show_list())
	del.name = "Delete_" + id
	h.add_child(del)
	return card


# ================================================================ 새 섬

func show_new() -> void:
	_reset()
	var v := _center_panel(820)
	v.name = "MakerNew"
	v.add_child(UiTheme.title("새 섬 만들기", 32))
	v.add_child(_choice("크기", MakerCatalog.SIZE_NAMES, new_size, func(i):
		new_size = i
		show_new()))
	if new_ground == MakerCatalog.GROUND_LAND and not Maker.land_available():
		new_ground = MakerCatalog.GROUND_FLAT
	v.add_child(_choice("시작 땅", MakerCatalog.GROUND_NAMES, new_ground, func(i):
		new_ground = i
		show_new(), [] if Maker.land_available() else [MakerCatalog.GROUND_LAND]))
	# Q5: 과목과 "연습할 주제"를 한 줄에(새 섬 창이 720 화면 안에 들어가게). 주제는 지금 학년군에서 고를 수 있는 것만.
	var srow := UiTheme.hbox(16)
	var sub_choice := _choice("과목", MakerCatalog.SUBJECT_NAMES, new_subject, func(i):
		new_subject = i
		new_topic = ""
		show_new())
	sub_choice.size_flags_horizontal = Control.SIZE_EXPAND_FILL   # 과목 단추가 한 줄로 펼쳐지게
	srow.add_child(sub_choice)
	var tps: Array = Maker.topic_choices(new_subject)
	if not tps.has(new_topic):
		new_topic = ""
	var tcol := UiTheme.vbox(4)
	tcol.add_child(UiTheme.label("연습할 주제", 0, "ink", "bold"))
	var tob := OptionButton.new()
	tob.name = "TopicPick"
	tob.custom_minimum_size = Vector2(250, UiTheme.min_button_height())
	tob.clip_text = true
	tob.add_item("과목 전체 (섞어서)")
	var grade := Game.grade() if Game.has_profile() else 0
	for t in tps:
		var tname := String(Content.topic(String(t)).get("name", t))
		if not Content.grade_ok(String(t), grade):
			tname += " (%d학년 내용)" % int(Content.topic(String(t)).get("grade_min", 2))
		tob.add_item(tname)
	tob.select(tps.find(new_topic) + 1)
	tob.item_selected.connect(func(i):
		new_topic = "" if i <= 0 else String(tps[i - 1]))
	tcol.add_child(tob)
	srow.add_child(tcol)
	v.add_child(srow)
	v.add_child(UiTheme.label("섬 이름: 낱말 세 개를 골라요", 0, "ink", "bold"))
	var names := HFlowContainer.new()
	names.add_theme_constant_override("h_separation", 10)
	var lists := [MakerCatalog.WORDS_A, MakerCatalog.WORDS_B, MakerCatalog.WORDS_C]
	for k in 3:
		var ob := OptionButton.new()
		ob.name = "Word%d" % k
		ob.custom_minimum_size = Vector2(200, UiTheme.min_button_height())
		for w in lists[k]:
			ob.add_item(String(w))
		ob.select(int(new_title[k]))
		ob.item_selected.connect(func(i):
			new_title[k] = i
			_refresh_preview())
		names.add_child(ob)
	var rnd := UiTheme.ghost_button("아무거나", func():
		new_title = [randi() % MakerCatalog.WORDS_A.size(), randi() % MakerCatalog.WORDS_B.size(), randi() % MakerCatalog.WORDS_C.size()]
		show_new())
	names.add_child(rnd)
	v.add_child(names)
	_new_preview = UiTheme.label("", 4, "primary_deep", "title")
	_new_preview.name = "TitlePreview"
	v.add_child(_new_preview)
	_refresh_preview()
	_list_note = UiTheme.label("", 0, "danger")
	v.add_child(_list_note)
	var foot := UiTheme.hbox(12)
	var mk := UiTheme.button("만들기", func():
		var why := region.create_and_open(new_size, new_ground, new_subject, new_title, new_topic)
		if why != "" and _list_note:
			_list_note.text = why, 2)
	mk.name = "CreateIsland"
	foot.add_child(mk)
	foot.add_child(UiTheme.spacer())
	foot.add_child(UiTheme.ghost_button("목록으로", func(): region.show_list()))
	v.add_child(foot)


func _refresh_preview() -> void:
	if _new_preview:
		_new_preview.text = MakerCatalog.title_text(new_title)


func _choice(caption: String, names: Array, selected: int, pick: Callable, off: Array = []) -> Control:
	var v := UiTheme.vbox(4)
	v.add_child(UiTheme.label(caption, 0, "ink", "bold"))
	var row := HFlowContainer.new()
	row.add_theme_constant_override("h_separation", 8)
	row.add_theme_constant_override("v_separation", 8)
	for i in names.size():
		var b := UiTheme.ghost_button(String(names[i]), pick.bind(i))
		b.toggle_mode = true
		b.button_pressed = i == selected
		b.disabled = off.has(i)
		b.name = "%s_%d" % [caption, i]
		row.add_child(b)
	v.add_child(row)
	return v


# ================================================================ 만드는 판

func show_edit() -> void:
	_reset()
	var top := UiTheme.panel(10)
	top.name = "MakerTop"
	top.position = Vector2(16, 12)
	root.add_child(top)
	# 제목 한 줄 + 단추 한 줄(작은 창에서도 오른쪽 블록 판에 가리지 않게, M6)
	var tv := UiTheme.vbox(6)
	top.add_child(tv)
	_title_label = UiTheme.label("", 2, "ink", "bold")
	_title_label.name = "MakerTitle"
	tv.add_child(_title_label)
	var th := UiTheme.hbox(8)
	tv.add_child(th)
	var sv := UiTheme.button("저장", func(): region.save())
	sv.name = "SaveIsland"
	th.add_child(sv)
	var tr := UiTheme.ghost_button("해 보기", func():
		if MakerRules.start_cell(region.map) == null:
			region.test_here()
		else:
			region.start_play("test"))
	tr.name = "TryIsland"
	th.add_child(tr)
	var cl := UiTheme.color_button("완성하기", UiTheme.c("success"), func(): region.complete())
	cl.name = "CompleteIsland"
	th.add_child(cl)
	th.add_child(UiTheme.ghost_button("목록으로", func(): region.show_list()))
	var tw := UiTheme.ghost_button("마을로", func(): region.go_town())
	tw.name = "GoTown"
	th.add_child(tw)
	var hp := UiTheme.ghost_button("도움말", func(): show_help())
	hp.name = "MakerHelpButton"
	th.add_child(hp)
	# 오른쪽 블록 판
	var side := UiTheme.panel(10)
	side.name = "MakerBlocks"
	side.anchor_left = 1.0
	side.anchor_right = 1.0
	side.offset_left = -318
	side.offset_right = -12
	side.offset_top = 12
	side.offset_bottom = 430
	root.add_child(side)
	var sv2 := UiTheme.vbox(6)
	side.add_child(sv2)
	var tabs := UiTheme.hbox(4)
	for t in [["blocks", "블록"], ["pieces", "거리"], ["stamps", "땅 틀"]]:
		var tb := UiTheme.tab_button(String(t[1]), "", region.side_tab == String(t[0]), region.set_side_tab.bind(String(t[0])), -4)
		tb.name = "Tab_" + String(t[0])
		tabs.add_child(tb)
	sv2.add_child(tabs)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	match region.side_tab:
		"pieces":
			_build_piece_tab(grid, sv2)
		"stamps":
			for i in MakerCatalog.STAMPS.size():
				var st := String(MakerCatalog.STAMPS[i])
				var b := UiTheme.ghost_button(String(MakerCatalog.STAMP_NAMES[i]), region.choose_stamp.bind(st), -4)
				b.custom_minimum_size = Vector2(124, 44)
				b.toggle_mode = true
				b.name = "Stamp_" + st
				_stamp_btns[st] = b
				grid.add_child(b)
		_:
			for id in Maker.palette():
				var d: Dictionary = region.types.def(String(id))
				var b := UiTheme.color_button(String(d.get("name", id)), Color(String(d.get("color", "#cccccc"))),
					region.choose_block.bind(String(id)), -6)
				b.custom_minimum_size = Vector2(124, 44)
				b.clip_text = true
				b.toggle_mode = true
				b.name = "Block_" + String(id)
				_block_btns[String(id)] = b
				grid.add_child(b)
	sv2.add_child(UiTheme.scroll(grid, 300))
	# 아래 도구 띠
	var bar := UiTheme.panel(10)
	bar.name = "MakerTools"
	bar.anchor_top = 1.0
	bar.anchor_bottom = 1.0
	bar.anchor_left = 0.5
	bar.anchor_right = 0.5
	bar.offset_left = -620
	bar.offset_right = 620
	bar.offset_top = -96
	bar.offset_bottom = -10
	root.add_child(bar)
	var bh := UiTheme.hbox(8)
	bh.alignment = BoxContainer.ALIGNMENT_CENTER
	bar.add_child(bh)
	for t in [["place", "놓기"], ["dig", "빼기"], ["fill", "채우기"], ["clear", "비우기"]]:
		var b := UiTheme.ghost_button(String(t[1]), region.set_tool.bind(String(t[0])))
		b.toggle_mode = true
		b.name = "Tool_" + String(t[0])
		_tool_btns[String(t[0])] = b
		bh.add_child(b)
	_undo_btn = UiTheme.ghost_button("되돌리기", func(): region.undo())
	_undo_btn.name = "Undo"
	bh.add_child(_undo_btn)
	bh.add_child(VSeparator.new())
	for c in [["◀", func(): region.pan(-1, 0)], ["▲", func(): region.pan(0, -1)], ["▼", func(): region.pan(0, 1)], ["▶", func(): region.pan(1, 0)],
			["↺", func(): region.rig.rotate_by(-90)], ["↻", func(): region.rig.rotate_by(90)],
			["+", func(): region.rig.zoom_by(-3)], ["−", func(): region.rig.zoom_by(3)]]:
		var b := UiTheme.ghost_button(String(c[0]), c[1])
		b.custom_minimum_size.x = 52
		bh.add_child(b)
	var whole := UiTheme.ghost_button("전체 보기", func(): region.toggle_whole())
	whole.name = "WholeView"
	bh.add_child(whole)
	# 알림 글
	_msg = Label.new()
	_msg.name = "MakerMessage"
	_msg.add_theme_font_size_override("font_size", 24)
	_msg.add_theme_color_override("font_color", Color("#2b2b3a"))
	_msg.add_theme_color_override("font_outline_color", Color.WHITE)
	_msg.add_theme_constant_override("outline_size", 8)
	_msg.anchor_left = 0.5
	_msg.anchor_right = 0.5
	_msg.anchor_top = 1.0
	_msg.anchor_bottom = 1.0
	_msg.offset_left = -480
	_msg.offset_right = 480
	_msg.offset_top = -150
	_msg.offset_bottom = -104
	_msg.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_msg.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_msg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_msg)
	refresh()


## 거리 판: 종류 단추(닫힌 것은 흐리게, 누르면 여는 방법), 흐림이 모습 셋, 큰 흐림이 방향, 표지판 문장, 거리 빼기
func _build_piece_tab(grid: GridContainer, box: VBoxContainer) -> void:
	for k in [MakerCatalog.P_START, MakerCatalog.P_GOAL, MakerCatalog.P_LAMP, MakerCatalog.P_ENEMY, MakerCatalog.P_GATE,
			MakerCatalog.P_CHEST, MakerCatalog.P_SIGN, MakerCatalog.P_THORN, MakerCatalog.P_FOG_BALL, MakerCatalog.P_CLOUD,
			MakerCatalog.P_BOSS_DOOR, MakerCatalog.P_PORTAL]:
		var b := UiTheme.ghost_button(String(MakerCatalog.PIECE_SHORT.get(k, MakerCatalog.PIECE_NAMES[k])), region.choose_piece.bind(k, -1), -6)
		b.custom_minimum_size = Vector2(124, 44)
		b.clip_text = true
		b.toggle_mode = true
		b.name = "Piece_%d" % k
		if not Maker.piece_open(k, 0):
			b.modulate = Color(1, 1, 1, 0.45)
		_piece_btns[k] = b
		grid.add_child(b)
	var un := UiTheme.ghost_button("거리 빼기", func(): region.set_tool("unpiece"), -6)
	un.custom_minimum_size = Vector2(124, 44)
	un.toggle_mode = true
	un.name = "Tool_unpiece"
	_tool_btns["unpiece"] = un
	grid.add_child(un)
	if region.piece_kind in [MakerCatalog.P_ENEMY, MakerCatalog.P_GATE]:
		var looks := UiTheme.hbox(4)
		for i in MakerCatalog.ENEMY_LOOK_NAMES.size():
			var lb := UiTheme.ghost_button(String(MakerCatalog.ENEMY_LOOK_NAMES[i]).replace(" 흐림이", ""),
				region.choose_piece.bind(region.piece_kind, (region.piece_n & 4) | i), -8)
			lb.toggle_mode = true
			lb.button_pressed = MakerCatalog.enemy_look(region.piece_n) == i
			lb.name = "Look_%d" % i
			if not Maker.piece_open(region.piece_kind, i):
				lb.modulate = Color(1, 1, 1, 0.45)
			looks.add_child(lb)
		box.add_child(looks)
		if region.piece_kind == MakerCatalog.P_GATE:
			var turn := UiTheme.ghost_button("방향: %s" % ("동서" if MakerCatalog.gate_axis(region.piece_n) == 1 else "남북"), func():
				region.turn_gate()
				show_edit(), -6)
			turn.name = "GateTurn"
			box.add_child(turn)
	if region.piece_kind == MakerCatalog.P_BOSS_DOOR:
		var bl := UiTheme.hbox(4)
		for i in MakerCatalog.BOSS_LOOKS.size():
			var lb := UiTheme.ghost_button(["뭉게셈", "얽힘이", "부엉이"][i], region.choose_piece.bind(MakerCatalog.P_BOSS_DOOR, i), -8)
			lb.toggle_mode = true
			lb.button_pressed = (region.piece_n & 3) == i
			lb.name = "Boss_%d" % i
			if not Maker.piece_open(MakerCatalog.P_BOSS_DOOR, i):
				lb.modulate = Color(1, 1, 1, 0.45)
			bl.add_child(lb)
		box.add_child(bl)
	if region.piece_kind == MakerCatalog.P_SIGN:
		_sign_pick = OptionButton.new()
		_sign_pick.name = "SignPick"
		for t in MakerCatalog.SIGNS:
			_sign_pick.add_item(String(t))
		_sign_pick.select(clampi(region.piece_n, 0, MakerCatalog.SIGNS.size() - 1))
		_sign_pick.item_selected.connect(func(i): region.choose_piece(MakerCatalog.P_SIGN, i))
		box.add_child(_sign_pick)


func refresh() -> void:
	if region == null or region.screen != "edit":
		return
	if _title_label and region.map:
		_title_label.text = "%s%s%s" % [MakerCatalog.title_text(region.map.title),
			" · 완성" if region.map.cleared else "", " · 저장 안 함" if region.dirty else ""]
	for k in _tool_btns.keys():
		(_tool_btns[k] as Button).set_pressed_no_signal(k == region.tool)
	for k in _block_btns.keys():
		(_block_btns[k] as Button).set_pressed_no_signal(k == region.block_id and region.tool in ["place", "fill"])
	for k in _piece_btns.keys():
		(_piece_btns[k] as Button).set_pressed_no_signal(k == region.piece_kind and region.tool == "piece")
	for k in _stamp_btns.keys():
		(_stamp_btns[k] as Button).set_pressed_no_signal(k == region.stamp and region.tool == "stamp")
	if _undo_btn:
		_undo_btn.disabled = not region.can_undo()
	if _msg:
		_msg.text = region.message


# ================================================================ 도움말(M6)

## 공방 도움말 카드 넷. 글로만 설명하고 단축키는 쓰지 않는다(눈에 보이는 단추로 하는 방법만).
const HELP := [
	["섬 만들기", "블록 판에서 블록을 고르고 '놓기'로 땅을 쌓아요. '채우기'·'비우기'는 상자의 두 끝을 눌러 한꺼번에 바꿔요. 잘못하면 '되돌리기'를 눌러요."],
	["거리 놓기", "거리 판에서 시작 자리와 도착 깃발(또는 보스 문)을 꼭 놓아요. 흐림이·안개 공 길·순간이동 문은 두 곳을 차례로 눌러요. 흐린 단추는 탐험에서 열면 쓸 수 있어요."],
	["해 보기와 완성하기", "'해 보기'로 언제든 걸어 봐요. '완성하기'는 시작 자리에서 끝까지 직접 깨야 해요. 갈 수 없는 곳은 빨갛게 보여요. 섬을 고치면 다시 깨야 해요."],
	["친구와 나누기", "완성한 섬은 같은 컴퓨터의 다른 칸 친구가 '친구 섬'에서 놀 수 있어요. '파일로'를 누르면 섬 파일이 되고, 친구는 '섬 파일 가져오기'로 놀아요. 섬 파일에는 이름이 들어가지 않아요."],
]


func show_help() -> void:
	hide_help()
	var shade := ColorRect.new()
	shade.name = "MakerHelp"
	shade.color = Color(0, 0, 0, 0.35)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(shade)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.add_child(center)
	var panel := UiTheme.panel(16)
	panel.custom_minimum_size = Vector2(760, 0)
	center.add_child(panel)
	var v := UiTheme.vbox(10)
	panel.add_child(v)
	v.add_child(UiTheme.title("공방 도움말", 30))
	for h in HELP:
		var card := UiTheme.card("bg2", 10)
		var cv := UiTheme.vbox(4)
		card.add_child(cv)
		cv.add_child(UiTheme.label(String(h[0]), 2, "ink", "bold"))
		var body := UiTheme.label(String(h[1]), 0, "ink_soft")
		body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		body.custom_minimum_size = Vector2(700, 0)
		cv.add_child(body)
		v.add_child(card)
	var close := UiTheme.button("알겠어요", func(): hide_help(), 2)
	close.name = "MakerHelpClose"
	v.add_child(close)


func hide_help() -> void:
	var h := root.get_node_or_null("MakerHelp") if root else null
	if h:
		root.remove_child(h)
		h.queue_free()


func help_open() -> bool:
	return root != null and root.get_node_or_null("MakerHelp") != null
