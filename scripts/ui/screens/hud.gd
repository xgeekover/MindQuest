class_name Hud
extends Control
## 마을 화면 HUD: 왼쪽 위 별명·레벨·EXP, 오른쪽 위 코인·마을 등급, 가운데 위 현재 목표,
## 아래 가운데 상호작용 안내, 맨 아래 메뉴 버튼 8개, 왼쪽 가운데 카메라 버튼 4개.
## E3: 목표 아래에 퀘스트 추적 칸(버튼) 하나. 누르면 퀘스트 창이 열린다.
## 1.1.0부터 단축키 대신 모든 조작을 눈에 보이는 버튼으로 한다.

signal menu_requested(id: String)
signal camera_requested(action: String)

## Q4(OD-Q06 A): 자주 쓰는 다섯 개는 늘 보이고, 나머지는 "더 보기"를 누르면 위에 펼쳐진다.
const MENUS := [
	["bag", "가방"], ["shop", "상점"], ["missions", "미션"], ["progress", "학습 기록"], ["settings", "설정"],
]
const MORE_MENUS := [
	["quests", "퀘스트"], ["codex", "도감"], ["achievements", "업적"],
]
## Y2: 메뉴 버튼 위 그림(UiIcons 이름)
const MENU_ICONS := {
	"bag": "bag", "shop": "shop", "missions": "mission", "quests": "quest", "codex": "codex",
	"achievements": "trophy", "progress": "chart", "settings": "gear",
}
const CAMERA_BUTTONS := [
	["rotate_left", "왼쪽 회전"], ["rotate_right", "오른쪽 회전"], ["zoom_in", "크게"], ["zoom_out", "작게"],
]

var _name_label: Label
var _level_label: Label
var _exp_bar: ProgressBar
var _exp_label: Label
var _coin_label: Label
var _grade_label: Label
var _goal_label: Label
var _quest_btn: Button
const QUEST_MAX_W := 760.0
const MENU_W := 100.0
var _hint_box: PanelContainer
var _hint_label: Label
var _hint_btn: Button
var _menu_buttons: Array[Button] = []
var _camera_buttons: Array[Button] = []
var _target := {}
## Y2: 카메라 버튼 판을 접었다 펼친다. 이번 실행 동안만 기억한다(세이브·설정 파일은 바꾸지 않음).
## Q4: 처음에는 접힌 채 시작한다(마우스 휠·끌기로도 돌리고 당길 수 있다).
static var camera_open := false
## Q4: "더 보기" 메뉴 줄을 펼쳤는지
static var more_open := false
var _more_row: HBoxContainer
var _more_btn: Button
var _cam_col: VBoxContainer
var _cam_toggle: Button


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build()
	EventBus.exp_gained.connect(func(_a): refresh())
	EventBus.coins_changed.connect(func(_t, _d): refresh())
	EventBus.leveled_up.connect(func(_l): refresh())
	EventBus.town_grade_changed.connect(func(_g): refresh())
	EventBus.region_changed.connect(func(_r): refresh())
	EventBus.facility_stage_changed.connect(func(_f, _s): refresh())
	EventBus.mission_updated.connect(refresh)
	EventBus.profile_loaded.connect(refresh)
	EventBus.interact_target_changed.connect(_on_target)
	EventBus.quests_changed.connect(refresh)


func rebuild() -> void:
	UiTheme.clear(self)
	_menu_buttons.clear()
	_camera_buttons.clear()
	_build()
	refresh()
	_on_target(_target)


func _build() -> void:
	# 왼쪽 위: 프로필
	var tl := UiTheme.panel(12)
	tl.position = Vector2(16, 16)
	tl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(tl)
	var tlv := UiTheme.vbox(4)
	tl.add_child(tlv)
	var row := UiTheme.hbox(10)
	tlv.add_child(row)
	# Y2: 이름 옆 레벨은 파란 알약, 아래에 EXP 막대와 숫자
	_name_label = UiTheme.label("", 2, "ink", "bold")
	row.add_child(_name_label)
	var lv_pill := UiTheme.pill("", "primary", -2)
	lv_pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(lv_pill)
	_level_label = lv_pill.get_child(0) as Label
	var exp_row := UiTheme.hbox(8)
	tlv.add_child(exp_row)
	exp_row.add_child(UiTheme.icon_rect("star", 18, "accent" if not Settings.high_contrast else "ink"))
	_exp_bar = UiTheme.progress(0, 100)
	_exp_bar.custom_minimum_size = Vector2(220, 14)
	_exp_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	exp_row.add_child(_exp_bar)
	_exp_label = UiTheme.label("", -4, "ink_soft")
	tlv.add_child(_exp_label)

	# 오른쪽 위: 코인·등급
	var tr := UiTheme.panel(12)
	add_child(tr)
	tr.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE, 16)
	tr.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var trv := UiTheme.vbox(4)
	tr.add_child(trv)
	# Y2: 그림 + 글자 두 줄(코인, 마을 등급), 오른쪽 맞춤
	var coin_row := UiTheme.hbox(8)
	coin_row.alignment = BoxContainer.ALIGNMENT_END
	trv.add_child(coin_row)
	coin_row.add_child(UiTheme.icon_rect("coin", 24, "accent" if not Settings.high_contrast else "ink"))
	_coin_label = UiTheme.label("", 2, "ink", "bold")
	_coin_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	coin_row.add_child(_coin_label)
	var grade_row := UiTheme.hbox(6)
	grade_row.alignment = BoxContainer.ALIGNMENT_END
	trv.add_child(grade_row)
	grade_row.add_child(UiTheme.icon_rect("home", 18, "ink_soft"))
	_grade_label = UiTheme.label("", -2, "ink_soft")
	_grade_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	grade_row.add_child(_grade_label)

	# 가운데 위: 목표(1장 미션) + 퀘스트 추적 칸(E3)
	var tc := VBoxContainer.new()
	add_child(tc)
	tc.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP, Control.PRESET_MODE_MINSIZE, 16)
	tc.grow_horizontal = Control.GROW_DIRECTION_BOTH
	tc.alignment = BoxContainer.ALIGNMENT_BEGIN
	tc.add_theme_constant_override("separation", 6)
	tc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var goal_panel := UiTheme.card("bg", 10)
	goal_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	goal_panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	tc.add_child(goal_panel)
	var goal_row := UiTheme.hbox(8)
	goal_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	goal_panel.add_child(goal_row)
	goal_row.add_child(UiTheme.icon_rect("flag", 20, "primary"))
	_goal_label = UiTheme.label("", -2, "ink")
	_goal_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	goal_row.add_child(_goal_label)
	_quest_btn = UiTheme.ghost_button("", func(): menu_requested.emit("quests"), -4)
	UiTheme.set_icon(_quest_btn, "quest")
	_quest_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_quest_btn.custom_minimum_size = Vector2(0, 48)
	_quest_btn.visible = false
	tc.add_child(_quest_btn)

	# 아래: 메뉴 + 상호작용 안내
	var bottom := VBoxContainer.new()
	add_child(bottom)
	bottom.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	bottom.grow_vertical = Control.GROW_DIRECTION_BEGIN
	bottom.offset_top = -12
	bottom.offset_bottom = -12
	bottom.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bottom.add_theme_constant_override("separation", 10)
	var hint_center := CenterContainer.new()
	hint_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bottom.add_child(hint_center)
	_hint_box = UiTheme.panel(10)
	_hint_box.visible = false
	hint_center.add_child(_hint_box)
	var hint_row := UiTheme.hbox(12)
	_hint_box.add_child(hint_row)
	_hint_label = UiTheme.label("", 0, "ink", "bold")
	_hint_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	hint_row.add_child(_hint_label)
	_hint_btn = UiTheme.button("들어가기", _on_hint_pressed)
	UiTheme.set_icon(_hint_btn, "door")
	hint_row.add_child(_hint_btn)
	# Q4: "더 보기"로 펼치는 둘째 줄(메뉴 줄 바로 위)
	var more_center := CenterContainer.new()
	more_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bottom.add_child(more_center)
	_more_row = UiTheme.hbox(8)
	_more_row.name = "MoreMenus"
	_more_row.visible = more_open
	more_center.add_child(_more_row)
	for m in MORE_MENUS:
		_more_row.add_child(_menu_button(String(m[0]), String(m[1])))
	var menu_center := CenterContainer.new()
	menu_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bottom.add_child(menu_center)
	var menu_row := UiTheme.hbox(8)
	menu_center.add_child(menu_row)
	for m in MENUS:
		menu_row.add_child(_menu_button(String(m[0]), String(m[1])))
	_more_btn = UiTheme.ghost_button("더 보기", toggle_more, -2)
	_more_btn.name = "MoreButton"
	UiTheme.set_icon(_more_btn, "up" if more_open else "down")
	_more_btn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_more_btn.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
	_more_btn.custom_minimum_size = Vector2(MENU_W, 0)
	_more_btn.tooltip_text = "퀘스트·도감·업적"
	_more_btn.focus_mode = Control.FOCUS_NONE
	menu_row.add_child(_more_btn)
	_menu_buttons.append(_more_btn)

	# 왼쪽 가운데: 카메라 버튼(회전·확대). 오른쪽은 알림(토스트)이 쌓이는 자리라 가려지지 않게 왼쪽에 둔다.
	# Y2: 머리줄의 작은 버튼으로 접었다 펼친다. 접으면 머리줄만 남는다.
	var cam_panel := UiTheme.panel(10)
	cam_panel.name = "CameraPanel"
	add_child(cam_panel)
	cam_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT, Control.PRESET_MODE_MINSIZE, 16)
	cam_panel.grow_horizontal = Control.GROW_DIRECTION_END
	cam_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	var cam_v := UiTheme.vbox(8)
	cam_panel.add_child(cam_v)
	var head := UiTheme.hbox(6)
	cam_v.add_child(head)
	head.add_child(UiTheme.icon_rect("camera", 20, "ink_soft"))
	var cam_title := UiTheme.label("카메라", -4, "ink_soft", "bold")
	cam_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(cam_title)
	_cam_toggle = UiTheme.quiet_button("", toggle_camera_panel, -6)
	_cam_toggle.focus_mode = Control.FOCUS_NONE
	_cam_toggle.custom_minimum_size = Vector2(0, 36)
	head.add_child(_cam_toggle)
	_cam_col = UiTheme.vbox(8)
	cam_v.add_child(_cam_col)
	for c in CAMERA_BUTTONS:
		var cb := UiTheme.ghost_button(String(c[1]), func(): camera_requested.emit(String(c[0])), -4)
		UiTheme.set_icon(cb, String(c[0]))
		cb.alignment = HORIZONTAL_ALIGNMENT_LEFT
		cb.custom_minimum_size = Vector2(150, 44)
		cb.tooltip_text = String(c[1])
		cb.focus_mode = Control.FOCUS_NONE   # X2: 위와 같은 까닭
		_cam_col.add_child(cb)
		_camera_buttons.append(cb)
	_apply_camera_open()


func _menu_button(id: String, text: String) -> Button:
	var b := UiTheme.ghost_button(text, func(): menu_requested.emit(id), -2)
	# Y2: 그림을 글자 위에 둔다(글만 있던 버튼보다 1~2학년이 찾기 쉽게)
	UiTheme.set_icon(b, String(MENU_ICONS.get(id, "")))
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
	b.add_theme_constant_override("h_separation", 4)
	b.custom_minimum_size = Vector2(MENU_W, 0)
	b.tooltip_text = text
	b.focus_mode = Control.FOCUS_NONE   # X2: 눌렀던 버튼에 초점이 남으면 점프 키(스페이스 바)가 그 버튼도 누른다
	_menu_buttons.append(b)
	return b


## Q4: "더 보기" 펼치기·접기
func toggle_more() -> void:
	more_open = not more_open
	if _more_row:
		_more_row.visible = more_open
	if _more_btn:
		UiTheme.set_icon(_more_btn, "up" if more_open else "down")


## Y2: 카메라 판 접기·펼치기
func toggle_camera_panel() -> void:
	camera_open = not camera_open
	_apply_camera_open()


func is_camera_open() -> bool:
	return _cam_col != null and _cam_col.visible


func _apply_camera_open() -> void:
	if _cam_col == null:
		return
	_cam_col.visible = camera_open
	_cam_toggle.text = "접기" if camera_open else "펼치기"
	_cam_toggle.tooltip_text = "카메라 버튼 접기" if camera_open else "카메라 버튼 펼치기"
	UiTheme.set_icon(_cam_toggle, "up" if camera_open else "down")
	var panel := _cam_col.get_parent().get_parent() as Control
	if panel:
		panel.reset_size()
		panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT, Control.PRESET_MODE_MINSIZE, 16)


func set_menu_enabled(on: bool) -> void:
	for b in _menu_buttons:
		b.disabled = not on
	for b in _camera_buttons:
		b.disabled = not on
	if _cam_toggle:
		_cam_toggle.disabled = not on
	if _hint_btn:
		_hint_btn.disabled = not on
	if _quest_btn:
		_quest_btn.disabled = not on


func refresh() -> void:
	if not Game.has_profile() or _name_label == null:
		return
	_name_label.text = Game.nickname()
	_level_label.text = "Lv.%d" % Game.level()
	var need := LevelCurve.exp_to_next(Game.level())
	_exp_bar.max_value = max(need, 1)
	_exp_bar.value = Game.exp_points()
	_exp_label.text = "EXP %d / %d" % [Game.exp_points(), need] if Game.level() < LevelCurve.MAX_LEVEL else "최고 레벨!"
	_coin_label.text = "코인 %d" % Game.coins()
	var g := Progression.town_grade()
	_grade_label.text = "마을 등급: %s" % g["name"]
	# S3: 다른 마을에 있으면 그 마을의 온기 등급을 보여 준다(마인드 타운 등급은 그대로 남아 있다)
	var tw := Content.town_for_region(Game.state.world.region())
	if not tw.is_empty() and String(tw.get("region", "")) != "town":
		_grade_label.text = "%s: %s" % [tw.get("name", ""), TownTravel.warmth(String(tw["id"]))["name"]]
	var m := Missions.current_main()
	_goal_label.text = "목표: %s" % m.get("title", "모든 미션 완료! 자유롭게 탐험해요") if not m.is_empty() else "목표: 모든 미션 완료! 자유롭게 탐험해요"
	# Q2: 오늘 복습할 문제가 있으면 목표 띠에 함께(시설에서 퀴즈를 열면 앞에 나온다)
	var due := Learning.due_today_count()
	if due > 0:
		_goal_label.text += "  ·  오늘 복습 %d개" % due
	_refresh_quest()


## 퀘스트 추적 칸: 화면에 보기로 고른 퀘스트의 할 일. 없으면 받을 수 있는 퀘스트 수. 둘 다 없으면 숨긴다.
func quest_text() -> String:
	var id := Quests.tracked_id()
	if id != "":
		var s := Quests.summary(id)
		if not s.is_empty():
			var t := "퀘스트 %s: %s" % [s["title"], s["goal"]]
			if int(s["need"]) > 1:
				t += " (%d/%d)" % [int(s["have"]), int(s["need"])]
			return t
	var n := Quests.available_ids().size()
	return "새 퀘스트 %d개가 기다려요" % n if n > 0 else ""


func _refresh_quest() -> void:
	if _quest_btn == null:
		return
	var t := quest_text()
	_quest_btn.text = t
	_quest_btn.tooltip_text = t
	_quest_btn.visible = t != ""
	# 너무 긴 문장은 줄여 보인다(전체 문장은 퀘스트 창과 말풍선 도움말에).
	# 줄임 설정이 켜져 있으면 버튼이 글자 폭을 재지 않으므로, 끈 채로 재고 넘칠 때만 줄인다.
	_quest_btn.custom_minimum_size.x = 0.0
	_quest_btn.clip_text = false
	_quest_btn.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	var w := _quest_btn.get_combined_minimum_size().x
	if w > QUEST_MAX_W:
		_quest_btn.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		_quest_btn.clip_text = true
		_quest_btn.custom_minimum_size.x = QUEST_MAX_W


func _on_target(info: Dictionary) -> void:
	_target = info
	if _hint_box == null:
		return
	if info.is_empty():
		_hint_box.visible = false
		return
	_hint_box.visible = true
	# 단축키 안내 대신, 할 일을 그대로 적은 버튼 하나만 보여 준다(예: "과학관 들어가기").
	_hint_label.visible = false
	_hint_btn.text = String(info.get("label", ""))


func _on_hint_pressed() -> void:
	var p := get_tree().get_first_node_in_group("player") as PlayerController
	if p and p.current_target():
		p.current_target().interact()
