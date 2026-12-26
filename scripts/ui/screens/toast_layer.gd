class_name ToastLayer
extends Control
## 짧은 알림(레벨 업·업적·저장 복구 등). Q4: 오른쪽 위에 한 번에 하나씩, 겹치면 줄을 세워 차례로 보여 준다.
## 창(퀴즈·시설·상점 등)이 열려 있으면 창 아래 빈 띠(가운데)에 한 줄로 하나씩 차례로 보여 준다.
## 예전에는 창이 열려 있어도 오른쪽 위에 떠서 창 내용(문제·버튼)을 가렸다(품질 점검 2026-12-16).

const MAX := 4
## Q4: 한 번에 보이는 알림 수(마을). 기다리는 알림이 PENDING_MAX보다 많으면 오래된 것부터 버린다(경고는 남김).
const SHOW_AT_ONCE := 1
const PENDING_MAX := 6
const LIFE := 3.2
const MODAL_LIFE := 2.6
const MODAL_WIDTH := 760.0

var _box: VBoxContainer
var _modal := false
var _pending: Array = []   # 창이 열려 있는 동안 차례를 기다리는 알림 [text, kind]
var _held := false         # Q7: 퀴즈를 푸는 동안은 모아 둔다(경고는 바로 보임)
## 3.10.1: 기차·열기구를 타는 동안과 주민과 이야기하는 동안도 모아 두었다가, 내리거나 창을 닫으면 차례로 보여 준다
const TALK_GROUP := "toast_hold_talk"
const RIDE_REGIONS := ["train_ride", "balloon_ride", "submarine_ride", "timemachine_ride", "tunnel_ride"]
var _riding := false
var _was_quiet := false
var _poll := 0.0
## 오른쪽 위에 버튼 판이 있는 화면(3D 섬·보스 마당)에서 알림을 그만큼 왼쪽에 띄운다(W6: 알림이 버튼 판 뒤에 가려지던 것).
var right_inset := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box = VBoxContainer.new()
	add_child(_box)
	_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box.add_theme_constant_override("separation", 8)
	_place()
	EventBus.toast.connect(show_toast)
	EventBus.ui_modal_changed.connect(_on_modal_changed)
	EventBus.toast_hold.connect(_on_hold)
	# 3D 섬·보스 마당(id가 isl_로 시작)과 내 집(X1)은 오른쪽 위에 버튼 판이 있어 그 왼쪽에 띄운다. 다른 곳으로 가면 원래 자리로.
	EventBus.region_changed.connect(func(rid: String): set_right_inset(inset_for_region(rid)))
	EventBus.region_changed.connect(_on_region)


func _on_region(rid: String) -> void:
	_riding = rid in RIDE_REGIONS
	if not _quiet():
		_flush()


## 지금 알림을 모아 둘 때인가(퀴즈·탈것·이야기 창)
func _quiet() -> bool:
	return _held or _riding or (is_inside_tree() and not get_tree().get_nodes_in_group(TALK_GROUP).is_empty())


func _process(delta: float) -> void:
	_poll -= delta
	if _poll > 0.0:
		return
	_poll = 0.25
	var q := _quiet()
	if _was_quiet and not q:
		_flush()
	_was_quiet = q


func _place() -> void:
	if _modal:
		# 창(1040×620)은 화면 가운데에 있고 아래로 약 50px 빈 띠가 남는다. 그 띠에 맞춘다.
		_box.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
		_box.alignment = BoxContainer.ALIGNMENT_END
		_box.grow_horizontal = Control.GROW_DIRECTION_BOTH
		_box.grow_vertical = Control.GROW_DIRECTION_BEGIN
		_box.custom_minimum_size = Vector2(MODAL_WIDTH, 0)
		_box.offset_left = -MODAL_WIDTH / 2.0
		_box.offset_right = MODAL_WIDTH / 2.0
		_box.offset_top = -6
		_box.offset_bottom = -6
	else:
		_box.set_anchors_preset(Control.PRESET_TOP_RIGHT)
		_box.alignment = BoxContainer.ALIGNMENT_BEGIN
		_box.grow_horizontal = Control.GROW_DIRECTION_BEGIN
		_box.grow_vertical = Control.GROW_DIRECTION_END
		_box.custom_minimum_size = Vector2(420, 0)
		_box.offset_right = -16 - right_inset
		_box.offset_left = -436 - right_inset
		_box.offset_top = 120
		_box.offset_bottom = 120


static func inset_for_region(rid: String) -> float:
	if rid.begins_with("isl_"):
		return 250.0
	if rid == "home":
		return 384.0   # HomeUi 패널 너비(블록 짓기 중 372) + 여백(X7)
	return 0.0


func set_right_inset(px: float) -> void:
	if is_equal_approx(px, right_inset):
		return
	right_inset = px
	_place()


func is_modal_mode() -> bool:
	return _modal


func _on_modal_changed(open: bool) -> void:
	if open == _modal:
		return
	_modal = open
	# 자리를 옮길 때는 떠 있던 알림을 정리하고, 남은 차례는 새 자리에서 이어 보여 준다
	for ch in _box.get_children():
		if ch.has_meta("text"):
			_pending.push_front([String(ch.get_meta("text")), String(ch.get_meta("kind"))])
		_box.remove_child(ch)
		ch.queue_free()
	_place()
	_flush()


func _on_hold(on: bool) -> void:
	if on == _held:
		return
	_held = on
	if not on:
		_flush()


func is_held() -> bool:
	return _quiet()


func show_toast(text: String, kind: String = "info") -> void:
	# 바로 앞 알림과 같은 글이면 또 세우지 않는다
	if not _pending.is_empty() and String(_pending.back()[0]) == text:
		return
	if _box.get_child_count() >= SHOW_AT_ONCE or (_quiet() and kind != "warn"):
		if kind == "warn":
			_pending.push_front([text, kind])   # 경고는 줄 맨 앞
		else:
			_pending.append([text, kind])
		_trim_pending()
		return
	_spawn(text, kind)


func _trim_pending() -> void:
	while _pending.size() > PENDING_MAX:
		var drop := 0
		for i in _pending.size():
			if String(_pending[i][1]) != "warn":
				drop = i
				break
		_pending.remove_at(drop)


## 기다리는 알림 수(시험용)
func pending_count() -> int:
	return _pending.size()


func _flush() -> void:
	if _quiet():
		return
	var limit := SHOW_AT_ONCE
	while not _pending.is_empty() and _box.get_child_count() < limit:
		var p: Array = _pending.pop_front()
		_spawn(String(p[0]), String(p[1]), false)


func _spawn(text: String, kind: String, sound: bool = true) -> void:
	while _box.get_child_count() >= MAX:
		var old := _box.get_child(0)
		_box.remove_child(old)
		old.queue_free()
	var color_key := "primary"
	match kind:
		"achievement", "level":
			color_key = "accent"
		"codex", "mission", "pet":
			color_key = "success"
		"warn":
			color_key = "warn"
	var pc := PanelContainer.new()
	pc.set_meta("text", text)
	pc.set_meta("kind", kind)
	# Y2: 반투명 흰 띠 + 왼쪽 색 막대 + 종류 그림(고대비는 예전 테두리 상자)
	var sb := UiTheme.notice_box(color_key, 6 if _modal else 10)
	pc.add_theme_stylebox_override("panel", sb)
	pc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var row := UiTheme.hbox(10)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pc.add_child(row)
	var ic := UiTheme.icon_rect(icon_for_kind(kind), 22, color_key if not Settings.high_contrast else "ink")
	ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(ic)
	var l := UiTheme.label(text, -2, "ink", "bold")
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if _modal:
		l.autowrap_mode = TextServer.AUTOWRAP_OFF
		l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.custom_minimum_size = Vector2(MODAL_WIDTH - 72, 0)
	else:
		l.custom_minimum_size = Vector2(350, 0)
	row.add_child(l)
	_box.add_child(pc)
	if sound:
		if kind == "achievement":
			Audio.play_sfx("achievement")
		elif kind in ["codex", "mission", "pet"]:
			Audio.play_sfx("pop")
	var tw := pc.create_tween()
	if not Settings.reduce_motion:
		pc.modulate.a = 0.0
		tw.tween_property(pc, "modulate:a", 1.0, 0.2)
	tw.tween_interval((MODAL_LIFE if _modal else LIFE) + text.length() * 0.03)
	tw.tween_property(pc, "modulate:a", 0.0, 0.4)
	tw.tween_callback(_expire.bind(pc))


## Y2: 알림 종류마다 붙이는 그림
static func icon_for_kind(kind: String) -> String:
	match kind:
		"achievement":
			return "trophy"
		"level":
			return "star"
		"codex":
			return "codex"
		"mission":
			return "mission"
		"pet":
			return "heart"
		"warn":
			return "hint"
	return "sparkle"


func _expire(pc: Control) -> void:
	if is_instance_valid(pc):
		if pc.get_parent() == _box:
			_box.remove_child(pc)
		pc.queue_free()
	_flush()
