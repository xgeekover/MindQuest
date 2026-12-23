class_name CloudDecorPanel
extends ModalPanel
## C3: 구름 마을 꾸미기 창. 꾸미기 자리 하나에 구름 소품을 골라 색과 방향을 정해 놓는다.
## 왼쪽은 3D 무대(SnowStage "cloud")에 마을에 설 모양 그대로(CloudDecorKit) 보여 주고, 끌면 돌려 볼 수 있다.
## 소품은 이 창에서 코인으로 한 번 사면 여러 자리에 놓을 수 있다(Progression.buy_item, 확률형 없음, ADR-005).
## "돌리기"는 한 번에 90°(직각)씩. 저장: towns.cloud_town.decor, 처음 놓으면 퀘스트 깃발 cloud_town_decor.

var town_id := "cloud_town"
var index := 0
var choice := {"item": "", "rot": 0, "color": 0}
var stage: SnowStage
var _msg := ""


func _ready() -> void:
	var saved: Dictionary = Game.state.towns.decor(town_id).get(str(index), {}) if Game.has_profile() else {}
	if not saved.is_empty() and CloudDecorCatalog.is_decor_id(String(saved["item"])):
		choice = saved.duplicate()
	else:
		for it in CloudDecorCatalog.items():
			if Game.has_profile() and Game.has_item(String(it["id"])):
				choice["item"] = String(it["id"])
				break
	title_text = "구름 마을 꾸미기 · %d번 자리" % (index + 1)
	accent = Color("#9575CD")
	panel_size = Vector2(1180, 660)
	super._ready()


func occupied() -> bool:
	return Game.has_profile() and Game.state.towns.decor(town_id).has(str(index))


func _build() -> void:
	var row := UiTheme.hbox(18)
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(row)
	var left := UiTheme.vbox(10)
	left.custom_minimum_size = Vector2(420, 0)
	row.add_child(left)
	if stage == null:
		stage = SnowStage.new(false, true, "cloud")
		stage.name = "Stage"
		stage.custom_minimum_size = Vector2(420, 400)
		stage.size_flags_vertical = Control.SIZE_EXPAND_FILL
		stage.spin_mode = "sway"
		stage.set_yaw(-0.35)
	left.add_child(stage)
	refresh_model()
	left.add_child(UiTheme.label("끌어서 돌려 볼 수 있어요.", -6, "ink_soft"))
	var right := UiTheme.vbox(10)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var right_sc := UiTheme.scroll(right, 200)
	right_sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(right_sc)
	var tip := UiTheme.label(_tip(), -2, "ink_soft")
	tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	right.add_child(tip)
	right.add_child(UiTheme.label("가진 코인: %d" % (Game.coins() if Game.has_profile() else 0), -2, "ink", "bold"))
	if _msg != "":
		right.add_child(UiTheme.label(_msg, -4, "primary", "bold"))
	var items := HFlowContainer.new()
	items.name = "Items"
	items.add_theme_constant_override("h_separation", 6)
	items.add_theme_constant_override("v_separation", 6)
	right.add_child(UiTheme.label("소품", -2, "ink", "bold"))
	right.add_child(items)
	for it in CloudDecorCatalog.items():
		var iid := String(it["id"])
		var nm := String(it.get("name", iid))
		if not (Game.has_profile() and Game.has_item(iid)):
			items.add_child(UiTheme.ghost_button("%s · 코인 %d" % [nm, int(it.get("price", 0))], _buy.bind(iid), -6))
		elif String(choice["item"]) == iid:
			items.add_child(UiTheme.button(nm, _pick.bind(iid), -6))
		else:
			items.add_child(UiTheme.ghost_button(nm, _pick.bind(iid), -6))
	var cols := UiTheme.hbox(6)
	cols.name = "Colors"
	cols.add_child(UiTheme.label("색 ", -2, "ink", "bold"))
	for i in CloudDecorRules.COLORS.size():
		var nm2 := String(CloudDecorRules.COLOR_NAMES[i])
		var b := UiTheme.color_button(nm2, CloudDecorRules.color_of(i), _color.bind(i), -6) if int(choice["color"]) == i \
				else UiTheme.ghost_button(nm2, _color.bind(i), -6)
		cols.add_child(b)
	right.add_child(cols)
	var turn := UiTheme.hbox(10)
	turn.name = "Turn"
	turn.add_child(UiTheme.label("방향: %d°" % (90 * int(choice["rot"])), -2, "ink", "bold"))
	turn.add_child(UiTheme.ghost_button("90° 돌리기", _turn, -4))
	right.add_child(turn)
	# 놓기·치우기·닫기는 굴림 칸 밖, 창 맨 아래에 늘 보이게 둔다(큰 글자에서도 잘리지 않게)
	var act := UiTheme.hbox(12)
	act.name = "Actions"
	body.add_child(act)
	if occupied():
		var rm := UiTheme.ghost_button("치우기", _remove, 2)
		rm.name = "Remove"
		act.add_child(rm)
	act.add_child(UiTheme.spacer())
	var go := UiTheme.color_button("이 자리에 놓기", accent, _place, 2)
	go.name = "Place"
	go.disabled = String(choice["item"]) == "" or not (Game.has_profile() and Game.has_item(String(choice["item"])))
	act.add_child(go)
	act.add_child(UiTheme.ghost_button("닫기", close, 2))


## 창을 다시 그릴 때 3D 무대는 지우지 않고 떼어 두었다가 다시 붙인다(돌린 각도 유지).
func rebuild() -> void:
	if stage and stage.get_parent():
		stage.get_parent().remove_child(stage)
	super.rebuild()


func _exit_tree() -> void:
	if stage and not stage.is_inside_tree() and is_instance_valid(stage):
		stage.queue_free()


func refresh_model() -> void:
	if stage == null:
		return
	var holder := Node3D.new()
	holder.name = "Holder"
	var iid := String(choice["item"])
	if iid != "" and CloudDecorCatalog.is_decor_id(iid):
		var m := CloudDecorKit.build(CloudDecorCatalog.model_of(iid), CloudDecorRules.color_of(int(choice["color"])))
		m.rotation.y = PI / 2.0 * float(int(choice["rot"]))
		holder.add_child(m)
	stage.set_model(holder)
	stage.set_view(Vector3(0, 1.25, 0), 8.2, 2.2, 34.0)


func _tip() -> String:
	match Game.band() if Game.has_profile() else 1:
		1: return "마음에 드는 구름 소품을 골라 마을을 꾸며요. 색과 방향도 바꿀 수 있어요."
		2: return "돌리기를 한 번 누르면 직각(90°)만큼 돌아가요. 몇 번 누르면 한 바퀴일까요?"
	return "90°씩 네 번 돌리면 360°, 한 바퀴예요. 소품이 광장을 보게 방향을 맞춰 보세요."


func _pick(iid: String) -> void:
	choice["item"] = iid
	_msg = ""
	Audio.play_sfx("click")
	rebuild()


func _color(i: int) -> void:
	choice["color"] = i
	Audio.play_sfx("click")
	rebuild()


func _turn() -> void:
	choice["rot"] = (int(choice["rot"]) + 1) % 4
	Audio.play_sfx("click")
	rebuild()


func _buy(iid: String) -> void:
	var why := Progression.buy_item(iid)
	if why == "":
		choice["item"] = iid
		_msg = "%s 샀어요!" % Josa.eul(String(Content.item(iid).get("name", "")))
		Audio.play_sfx("coin")
	else:
		_msg = why
	rebuild()


func _place() -> void:
	var iid := String(choice["item"])
	if not Game.has_profile() or iid == "" or not Game.has_item(iid):
		return
	var was_empty := not occupied()
	Game.state.towns.set_decor_slot(town_id, index, choice)
	if was_empty:
		Game.add_stat("cloud_decor")
	Game.mark_dirty()
	TownTravel.mark(town_id, "decor")
	Game.save_now()
	EventBus.toast.emit("%s 놓았어요!" % Josa.eul(String(Content.item(iid).get("name", ""))), "info")
	EventBus.town_play_changed.emit(town_id, "decor")
	Audio.play_sfx("arrive")
	close()


func _remove() -> void:
	if not Game.has_profile():
		return
	Game.state.towns.set_decor_slot(town_id, index, {})
	Game.mark_dirty()
	Game.save_now()
	EventBus.toast.emit("소품을 치웠어요.", "info")
	EventBus.town_play_changed.emit(town_id, "decor")
	close()
