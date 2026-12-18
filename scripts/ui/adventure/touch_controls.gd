class_name TouchControls
extends Control
## 모험 모드 화면 버튼 (T-A1-03, OD-A01 A). 왼쪽 아래 ◀ ▶, 오른쪽 아래 점프. 늘 보인다.
## 마우스와 터치 모두 받는다. 터치는 손가락마다 따로 세어서, 한 손가락으로 달리며 다른 손가락으로 뛸 수 있다
## (학교 터치 노트북). 터치에서 흉내 낸 마우스 사건은 두 번 세지 않도록 버린다.
## 이 버튼은 키보드 입력을 바꾸지 않는다. AdvPlayer가 키보드와 이 버튼을 "또는"으로 합친다.

signal exit_pressed

const ACTIONS := ["adv_left", "adv_right", "adv_jump"]
const MOUSE_POINTER := -100

## 동작 -> {포인터 id: true}
var _held := {"adv_left": {}, "adv_right": {}, "adv_jump": {}}
## 포인터 id -> 동작
var _pointer_action := {}
var buttons := {}
var exit_button: Button
var enabled := true


func _ready() -> void:
	name = "TouchControls"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	buttons["adv_left"] = _pad_button("◀", "왼쪽으로")
	buttons["adv_right"] = _pad_button("▶", "오른쪽으로")
	buttons["adv_jump"] = _pad_button("점프", "점프")
	exit_button = Button.new()
	exit_button.text = "마을로"
	exit_button.tooltip_text = "시험 스테이지에서 나가기"
	exit_button.focus_mode = Control.FOCUS_NONE
	exit_button.add_theme_font_size_override("font_size", 26)
	exit_button.custom_minimum_size = Vector2(132, 60)
	exit_button.size = exit_button.custom_minimum_size
	exit_button.pressed.connect(func(): exit_pressed.emit())
	add_child(exit_button)
	_layout()


func _pad_button(text: String, tip: String) -> Button:
	var b := Button.new()
	b.text = text
	b.tooltip_text = tip
	b.toggle_mode = true          # 눌린 모양은 코드가 정한다
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE   # 사건은 _input에서 직접 받는다(여러 손가락)
	b.custom_minimum_size = Vector2(132, 132)
	b.size = b.custom_minimum_size
	b.add_theme_font_size_override("font_size", 40 if text.length() == 1 else 34)
	add_child(b)
	return b


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		_layout()


func _layout() -> void:
	if buttons.is_empty():
		return
	var vs := size
	var s: Vector2 = buttons["adv_left"].size
	buttons["adv_left"].position = Vector2(28, vs.y - s.y - 28)
	buttons["adv_right"].position = Vector2(28 + s.x + 18, vs.y - s.y - 28)
	buttons["adv_jump"].position = Vector2(vs.x - s.x - 28, vs.y - s.y - 28)
	exit_button.position = Vector2(vs.x - exit_button.size.x - 20, 20)


func is_held(action: String) -> bool:
	return enabled and not _held.get(action, {}).is_empty()


func set_enabled(on: bool) -> void:
	enabled = on
	if not on:
		release_all()


func release_all() -> void:
	for a in ACTIONS:
		_held[a].clear()
	_pointer_action.clear()
	_refresh()


func _action_at(p: Vector2) -> String:
	for a in ACTIONS:
		var b: Button = buttons[a]
		if b.get_global_rect().grow(8).has_point(p):
			return a
	return ""


func _press(pointer: int, p: Vector2) -> bool:
	var a := _action_at(p)
	if a == "":
		return false
	_release(pointer)
	_pointer_action[pointer] = a
	_held[a][pointer] = true
	_refresh()
	return true


func _release(pointer: int) -> void:
	if not _pointer_action.has(pointer):
		return
	var a: String = _pointer_action[pointer]
	_held[a].erase(pointer)
	_pointer_action.erase(pointer)
	_refresh()


## 손가락을 미끄러뜨려 옆 버튼으로 옮기면 그 버튼이 눌린다(◀에서 ▶로).
func _drag(pointer: int, p: Vector2) -> void:
	var a := _action_at(p)
	var cur: String = _pointer_action.get(pointer, "")
	if a == cur:
		return
	_release(pointer)
	if a != "":
		_press(pointer, p)


func _refresh() -> void:
	for a in ACTIONS:
		buttons[a].set_pressed_no_signal(not _held[a].is_empty())


func _input(event: InputEvent) -> void:
	if not enabled or not is_visible_in_tree():
		return
	if event is InputEventScreenTouch:
		if event.pressed:
			if _press(event.index, event.position):
				get_viewport().set_input_as_handled()
		else:
			_release(event.index)
	elif event is InputEventScreenDrag:
		if _pointer_action.has(event.index):
			_drag(event.index, event.position)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.device == InputEvent.DEVICE_ID_EMULATION:
			return   # 터치가 흉내 낸 마우스: 위에서 이미 셌다
		if event.pressed:
			if _press(MOUSE_POINTER, event.position):
				get_viewport().set_input_as_handled()
		else:
			_release(MOUSE_POINTER)
	elif event is InputEventMouseMotion and _pointer_action.has(MOUSE_POINTER):
		if event.device != InputEvent.DEVICE_ID_EMULATION:
			_drag(MOUSE_POINTER, event.position)
