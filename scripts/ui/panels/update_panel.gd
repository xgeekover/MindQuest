class_name UpdatePanel
extends ModalPanel
## 새 버전 창(3.14.0). 처음 화면에서만 연다: 업데이트하기 / 나중에 → 받는 중(그만두기) → 확인 → 저절로 다시 켜짐.

var updates: UpdateService
var _bar: ProgressBar
var _pct: Label
var _shown := ""


func _ready() -> void:
	title_text = "새 버전이 나왔어요!"
	panel_size = Vector2(760, 420)
	super._ready()
	updates.changed.connect(_on_changed)


func _build() -> void:
	_shown = updates.state
	_bar = null
	if _close_btn:   # 파일을 확인하고 바꾸는 동안에는 닫지 않는다
		_close_btn.visible = not updates.state in ["preparing", "done"]
	body.add_child(UiTheme.label("지금 %s  →  새 버전 %s" % [updates.current_version, updates.info.get("version", "")], 4, "primary", "bold"))
	match updates.state:
		"downloading":
			_text("새 버전을 받고 있어요. 그만두어도 지금 게임은 그대로예요.")
			_bar = UiTheme.progress(updates.ratio * 100.0, 100.0)
			body.add_child(_bar)
			_pct = UiTheme.label("", 0, "ink")
			body.add_child(_pct)
			_update_bar()
			_gap()
			_buttons([UiTheme.ghost_button("그만두기", updates.cancel)])
		"preparing", "done":
			_text("다 받았어요! 파일이 올바른지 확인하고 있어요.\n곧 게임이 저절로 꺼졌다가 새 버전으로 다시 켜져요.")
			_gap()
		"failed":
			_text(updates.fail_text())
			_gap()
			_buttons([UiTheme.button("다시 해 보기", updates.start), UiTheme.ghost_button("나중에", close)])
		_:
			var notes := String(updates.info.get("notes", ""))
			if notes != "":
				var l := UiTheme.label(notes, -2, "ink")
				l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				var sc := UiTheme.scroll(l, 150)
				sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
				body.add_child(sc)
			_text("약 %dMB를 받아요. 캐릭터와 기록은 그대로 남아요." % ceili(float(updates.info.get("size", 0)) / 1048576.0))
			_gap()
			_buttons([UiTheme.button("업데이트하기", updates.start), UiTheme.ghost_button("나중에", close)])


func _text(t: String) -> void:
	var l := UiTheme.label(t, 0, "ink_soft")
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(panel_size.x - 60, 0)
	body.add_child(l)


func _gap() -> void:
	var s := Control.new()
	s.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(s)


func _buttons(list: Array) -> void:
	var row := UiTheme.hbox(12)
	row.alignment = BoxContainer.ALIGNMENT_END
	for b in list:
		(b as Button).custom_minimum_size.x = 200
		row.add_child(b)
	body.add_child(row)


func _update_bar() -> void:
	_bar.value = updates.ratio * 100.0
	_pct.text = "%d%%" % int(updates.ratio * 100.0)


func _on_changed() -> void:
	if updates.state != _shown:
		rebuild()
	elif _bar:
		_update_bar()


## 받는 중에 닫으면 받기도 그만둔다.
func request_close() -> void:
	if updates.state in ["preparing", "done"]:
		return
	updates.cancel()
	close()
