class_name SlotScreen
extends Control
## 저장 칸 고르기(3칸). 형제자매가 한 컴퓨터를 나눠 쓸 수 있다. 지우기는 두 번 확인한다.

signal slot_chosen(slot: int, exists: bool)
signal back_pressed

var _confirm_slot := 0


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
	var p := UiTheme.panel(24)
	center.add_child(p)
	var v := UiTheme.vbox(14)
	v.custom_minimum_size = Vector2(980, 0)
	p.add_child(v)
	v.add_child(UiTheme.title("저장 칸 고르기", 40))
	var row := UiTheme.hbox(16)
	v.add_child(row)
	var slots := Game.repository.list_slots()
	var first_btn: Button = null
	for s in slots:
		var slot := int(s["slot"])
		var card := UiTheme.card("bg2", 16)
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(card)
		var cv := UiTheme.vbox(8)
		card.add_child(cv)
		cv.add_child(UiTheme.label("%d번 칸" % slot, -2, "ink_soft", "bold"))
		var btn: Button
		if bool(s.get("exists", false)):
			cv.add_child(UiTheme.label(String(s.get("nickname", "")), 6, "ink", "title"))
			cv.add_child(UiTheme.label("레벨 %d · %s" % [int(s.get("level", 1)), _band_name(int(s.get("band", 1)))], -2))
			var upd := String(s.get("updated_at", "")).replace("T", " ")
			if upd != "":
				cv.add_child(UiTheme.label("마지막 저장: %s" % upd.substr(0, 16), -6, "ink_soft"))
			var note := _status_note(s)
			if note != "":
				cv.add_child(UiTheme.label(note, -6, "warn" if bool(s.get("read_only", false)) or bool(s.get("migration_failed", false)) else "primary", "bold"))
			btn = UiTheme.button("이어하기", func(): slot_chosen.emit(slot, true))
			cv.add_child(btn)
			if _confirm_slot == slot:
				cv.add_child(UiTheme.label(_delete_question(s), -4, "warn", "bold"))
				var r2 := UiTheme.hbox(8)
				cv.add_child(r2)
				r2.add_child(UiTheme.color_button("지우기", UiTheme.c("warn"), func(): _delete(slot), -4))
				r2.add_child(UiTheme.ghost_button("그만두기", func(): _ask_delete(0), -4))
			else:
				cv.add_child(UiTheme.ghost_button("지우기", func(): _ask_delete(slot), -4))
		else:
			cv.add_child(UiTheme.label("비어 있어요", 4, "ink_soft", "title"))
			cv.add_child(UiTheme.spacer(0, 40, false))
			btn = UiTheme.button("새로 시작", func(): slot_chosen.emit(slot, false))
			cv.add_child(btn)
		if first_btn == null:
			first_btn = btn
	v.add_child(UiTheme.ghost_button("뒤로", func(): back_pressed.emit()))
	if first_btn:
		UiTheme.focus_later(first_btn)


## 슬롯 카드에 붙이는 한 줄 안내(T-E1-17).
func _status_note(s: Dictionary) -> String:
	if bool(s.get("migration_failed", false)):
		return "새 버전으로 옮기지 못했어요. 예전 기록은 남아 있어요"
	if bool(s.get("read_only", false)):
		return "더 새로운 버전의 기록이라 저장되지 않아요"
	if bool(s.get("pending_migration", false)):
		return "열면 새 버전으로 옮겨요(예전 기록은 남아요)"
	if bool(s.get("legacy_newer", false)):
		return "예전 버전에서 더 플레이한 기록이 있어요"
	return ""


func _delete_question(s: Dictionary) -> String:
	var q := "정말 지울까요? 지우면 되돌릴 수 없어요."
	if bool(s.get("has_v1", false)):
		q += " 예전 버전 기록도 함께 지워져요."
	if int(s.get("creations", 0)) > 0:
		q += " 저장한 작품 %d개도 함께 지워져요." % int(s.get("creations", 0))
	return q


func _band_name(b: int) -> String:
	return ["1~2학년", "3~4학년", "5~6학년"][clampi(b, 1, 3) - 1]


func _ask_delete(slot: int) -> void:
	_confirm_slot = slot
	rebuild()


func _delete(slot: int) -> void:
	Game.repository.delete_slot(slot)
	_confirm_slot = 0
	EventBus.toast.emit("%d번 칸을 비웠어요." % slot, "info")
	rebuild()
