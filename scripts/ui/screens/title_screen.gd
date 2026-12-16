class_name TitleScreen
extends Control
## 타이틀 화면. 뒤에서는 마을이 천천히 돈다.

signal start_pressed
signal settings_pressed
signal quit_pressed


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	rebuild()


func rebuild() -> void:
	UiTheme.clear(self)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	var p := UiTheme.panel(32)
	center.add_child(p)
	var v := UiTheme.vbox(14)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.custom_minimum_size = Vector2(520, 0)
	p.add_child(v)
	var t := UiTheme.title("MIND QUEST", 64)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.add_theme_color_override("font_color", UiTheme.c("primary"))
	v.add_child(t)
	var sub := UiTheme.label("마인드 타운의 꺼진 불을 배움으로 다시 밝혀요!", 0, "ink_soft")
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(sub)
	v.add_child(UiTheme.spacer(0, 8, false))
	var start := UiTheme.button("시작하기", func(): start_pressed.emit(), 6)
	start.custom_minimum_size = Vector2(0, 72)
	v.add_child(start)
	v.add_child(UiTheme.ghost_button("설정", func(): settings_pressed.emit()))
	v.add_child(UiTheme.ghost_button("끝내기", func(): quit_pressed.emit()))
	var note := UiTheme.label("광고·채팅·현금 결제가 없는 학습 게임이에요. 기록은 이 컴퓨터에만 저장돼요.", -6, "ink_soft")
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(note)
	UiTheme.focus_later(start)
