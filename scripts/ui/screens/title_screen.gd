class_name TitleScreen
extends Control
## 타이틀 화면. 뒤에서는 마을이 천천히 돈다.

signal start_pressed
signal settings_pressed
signal quit_pressed
signal update_pressed

const LOGO := "MIND QUEST"

## 새 버전이 있으면 그 버전(3.14.0). "나중에"를 눌러도 이 단추로 다시 열 수 있다.
var update_version := ""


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
	# Y2: 로고를 색 블록 글자로(뒤에서는 마을이 천천히 돈다, main.gd _title_spin)
	v.add_child(UiTheme.block_logo(LOGO, 64))
	var sub := UiTheme.label("마인드 타운의 꺼진 불을 배움으로 다시 밝혀요!", 0, "ink_soft")
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(sub)
	v.add_child(UiTheme.spacer(0, 8, false))
	var start := UiTheme.button("시작하기", func(): start_pressed.emit(), 6)
	UiTheme.set_icon(start, "next")
	start.custom_minimum_size = Vector2(0, 72)
	v.add_child(start)
	if update_version != "":
		var up := UiTheme.ghost_button("새 버전 %s 받기" % update_version, func(): update_pressed.emit())
		up.name = "UpdateButton"
		UiTheme.set_icon(up, "star")
		v.add_child(up)
	# Y2: 설정·끝내기는 나란히 두어 시작하기가 가장 눈에 띄게
	var row := UiTheme.hbox(12)
	v.add_child(row)
	var st := UiTheme.ghost_button("설정", func(): settings_pressed.emit())
	UiTheme.set_icon(st, "gear")
	st.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(st)
	var qt := UiTheme.ghost_button("끝내기", func(): quit_pressed.emit())
	UiTheme.set_icon(qt, "door")
	qt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(qt)
	var note := UiTheme.label("광고·채팅·현금 결제가 없는 학습 게임이에요.\n기록은 이 컴퓨터에만 저장돼요.", -6, "ink_soft")
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(note)
	UiTheme.focus_later(start)
