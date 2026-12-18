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
var body: VBoxContainer
var frame: PanelContainer
var _title_label: Label
var _close_btn: Button
var _closing := false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = UiTheme.c("dim")
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	frame = UiTheme.panel(18)
	frame.custom_minimum_size = panel_size
	center.add_child(frame)
	var outer := UiTheme.vbox(12)
	frame.add_child(outer)
	var header := UiTheme.hbox(12)
	outer.add_child(header)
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
		_close_btn = UiTheme.ghost_button("닫기", request_close)
		header.add_child(_close_btn)
	body = UiTheme.vbox(12)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	outer.add_child(body)
	_build()
	if not Settings.reduce_motion:
		frame.pivot_offset = panel_size / 2.0
		frame.scale = Vector2(0.94, 0.94)
		modulate.a = 0.0
		var tw := create_tween().set_parallel(true)
		tw.tween_property(frame, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(self, "modulate:a", 1.0, 0.15)
	Audio.play_sfx("open")
	_focus_first.call_deferred()


func _header_extra(_header: HBoxContainer) -> void:
	pass


func _build() -> void:
	pass


func set_title(t: String) -> void:
	title_text = t
	if _title_label:
		_title_label.text = t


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
		if ch is BaseButton and (ch as Control).visible and not (ch as BaseButton).disabled:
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
