class_name ModalPanel
extends Control
## 모달 창 공통 베이스: 어두운 배경 + 가운데 패널 + 제목 + 닫기 버튼.
## 하위 클래스는 _build()에서 body(VBoxContainer)를 채운다. rebuild()로 다시 그린다.

signal closed

var title_text := ""
var panel_size := Vector2(1040, 620)
var closable := true
var accent := Color(0, 0, 0, 0)     # 제목 줄 색(시설 색 등). 투명이면 기본
## 큰 창(가방·상점)은 열려 있는 동안 뒤의 3D 화면을 한 장으로 멈춰 둔다(드로우콜 R-15).
## 창 안에서 바꾼 것이 마을에 바로 보여야 하는 창(장식·설정 등)은 false로 둔다.
var freeze_world := false
## Y4: 화면 아래 띠로 띄우는 창(대화·이야기). 뒤 마을이 더 보이게 어둡게 하는 정도도 줄인다.
## 아래 DOCK_GAP만큼은 비워 둔다(창이 열렸을 때 알림이 뜨는 띠, ToastLayer).
var dock_bottom := false
const DOCK_GAP := 58
const DOCK_SIDE := 40
var body: VBoxContainer
var frame: PanelContainer
var _title_label: Label
var _close_btn: Button
var _closing := false
var _dim: ColorRect
var _header: HBoxContainer


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = _dim_color()
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(dim)
	_dim = dim
	frame = UiTheme.panel(18)
	frame.custom_minimum_size = panel_size
	if dock_bottom:
		var dock := VBoxContainer.new()
		dock.name = "Dock"
		dock.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		dock.offset_left = DOCK_SIDE
		dock.offset_right = -DOCK_SIDE
		dock.offset_top = 16
		dock.offset_bottom = -DOCK_GAP
		dock.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(dock)
		var top_space := Control.new()
		top_space.size_flags_vertical = Control.SIZE_EXPAND_FILL
		top_space.mouse_filter = Control.MOUSE_FILTER_IGNORE
		dock.add_child(top_space)
		frame.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		dock.add_child(frame)
	else:
		var center := CenterContainer.new()
		center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		center.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(center)
		center.add_child(frame)
	var outer := UiTheme.vbox(12)
	frame.add_child(outer)
	var header := UiTheme.hbox(12)
	outer.add_child(header)
	_header = header
	if accent.a > 0.0 and not Settings.high_contrast:
		var bar := ColorRect.new()
		bar.color = accent
		bar.custom_minimum_size = Vector2(10, 40)
		header.add_child(bar)
	_title_label = UiTheme.title(title_text, 32)
	_title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(_title_label)
	_header_extra(header)
	if closable:
		_close_btn = UiTheme.quiet_button("닫기", request_close, 0, "close")
		header.add_child(_close_btn)
	body = UiTheme.vbox(12)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	outer.add_child(body)
	_build()
	if not Settings.reduce_motion:
		frame.pivot_offset = Vector2(panel_size.x / 2.0, panel_size.y) if dock_bottom else panel_size / 2.0
		frame.scale = Vector2(0.94, 0.94)
		modulate.a = 0.0
		var tw := create_tween().set_parallel(true)
		tw.tween_property(frame, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(self, "modulate:a", 1.0, 0.15)
	Audio.play_sfx("open")
	_focus_first.call_deferred()


func _dim_color() -> Color:
	var d := UiTheme.c("dim")
	if dock_bottom and not Settings.high_contrast:
		d.a *= 0.4
	return d


func _header_extra(_header: HBoxContainer) -> void:
	pass


func _build() -> void:
	pass


func set_title(t: String) -> void:
	title_text = t
	if _title_label:
		_title_label.text = t


## 고대비·글자 크기가 바뀌면 창 틀(바탕·테두리)·제목·닫기 버튼도 새 색으로(X1: 고대비를 켜면 틀은 밝은 바탕 그대로인데
## 글자만 흰색이 되어 설정 창 글자가 안 보이던 것). Main이 설정이 바뀔 때 부른다.
func restyle_frame() -> void:
	if frame == null:
		return
	var fresh := UiTheme.panel(18)
	frame.add_theme_stylebox_override("panel", fresh.get_theme_stylebox("panel"))
	fresh.free()
	if _dim:
		_dim.color = _dim_color()
	if _title_label:
		_title_label.add_theme_color_override("font_color", UiTheme.c("ink"))
		_title_label.add_theme_font_size_override("font_size", 32 + (UiTheme.body_size() - 20))
	if _close_btn and _header:
		var idx := _close_btn.get_index()
		var nb := UiTheme.quiet_button("닫기", request_close, 0, "close")
		_header.add_child(nb)
		_header.move_child(nb, idx)
		_close_btn.queue_free()
		_close_btn = nb


func rebuild() -> void:
	UiTheme.clear(body)
	_build()
	_focus_first.call_deferred()


func _focus_first() -> void:
	if not is_inside_tree():
		return
	var b := _find_focusable(body)
	if b:
		b.grab_focus()
	elif _close_btn:
		_close_btn.grab_focus()


func _find_focusable(n: Node) -> Control:
	for ch in n.get_children():
		# 포커스를 받지 않는 단추(색 고르기처럼 FOCUS_NONE)는 건너뛴다(예전에는 grab_focus 경고가 남았다).
		if ch is BaseButton and (ch as Control).visible and not (ch as BaseButton).disabled \
				and (ch as Control).focus_mode != Control.FOCUS_NONE:
			return ch
		var deeper := _find_focusable(ch)
		if deeper:
			return deeper
	return null


## 닫기 버튼. 하위 클래스가 확인 절차를 넣을 수 있다.
func request_close() -> void:
	close()


func close() -> void:
	if _closing:
		return
	_closing = true
	Audio.play_sfx("close")
	closed.emit()
	queue_free()
