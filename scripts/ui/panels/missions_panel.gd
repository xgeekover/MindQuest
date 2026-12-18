class_name MissionsPanel
extends ModalPanel
## 미션: 지금 할 메인 미션, 끝낸 메인 미션, 오늘의 미션(보상 받기), 주민 부탁(E2).


func _ready() -> void:
	title_text = "미션"
	super._ready()


func _build() -> void:
	var content := UiTheme.vbox(10)
	body.add_child(UiTheme.scroll(content, 500))
	content.add_child(UiTheme.label("이야기 미션", 2, "ink", "bold"))
	var cur := Missions.current_main()
	if cur.is_empty():
		var done_card := UiTheme.card("bg2", 12)
		done_card.add_child(UiTheme.label("모든 이야기 미션을 마쳤어요! 마인드 타운이 다시 빛나고 있어요.", 0, "success", "bold"))
		content.add_child(done_card)
	else:
		var card := UiTheme.card("bg2", 14)
		var v := UiTheme.vbox(6)
		card.add_child(v)
		v.add_child(UiTheme.label("지금: " + String(cur["title"]), 2, "primary", "bold"))
		v.add_child(UiTheme.label(String(cur.get("desc", "")), 0, "ink"))
		v.add_child(UiTheme.label("보상: 경험치 %d, 코인 %d" % [int(cur.get("exp", 0)), int(cur.get("coins", 0))], -2, "ink_soft"))
		content.add_child(card)
	var mains := Content.main_missions()
	var idx := Missions.main_index()
	if idx > 0:
		var done_names: Array = []
		for i in mini(idx, mains.size()):
			done_names.append(String(mains[i]["title"]))
		content.add_child(UiTheme.label("마친 미션: " + ", ".join(done_names), -2, "ink_soft"))
	content.add_child(UiTheme.label("오늘의 미션", 2, "ink", "bold"))
	var daily := Missions.daily_list()
	if daily.is_empty():
		content.add_child(UiTheme.label("오늘의 미션을 준비하고 있어요.", 0, "ink_soft"))
	for entry in daily:
		content.add_child(_daily_row(entry))
	var head := UiTheme.hbox(10)
	head.add_child(UiTheme.label("주민 부탁", 2, "ink", "bold"))
	head.add_child(UiTheme.spacer())
	head.add_child(UiTheme.ghost_button("마을 정보 보기", _open_town, -2))
	content.add_child(head)
	var reqs := TownLife.request_list()
	if reqs.is_empty():
		content.add_child(UiTheme.label("오늘은 부탁이 없어요. 내일 다시 와 볼까요?", 0, "ink_soft"))
	else:
		content.add_child(UiTheme.label("놓쳐도 괜찮아요. 내일 새 부탁이 와요.", -4, "ink_soft"))
	for e in reqs:
		content.add_child(_request_row(e))


func _request_row(e: Dictionary) -> Control:
	var card := UiTheme.card("bg2", 10)
	var row := UiTheme.hbox(12)
	card.add_child(row)
	var v := UiTheme.vbox(4)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(v)
	var l := UiTheme.label("%s: %s" % [e["npc_name"], e["text"]], 0, "ink", "bold")
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(l)
	v.add_child(UiTheme.label("경험치 %d, 코인 %d · 친밀도와 마을 발전도도 올라요" % [int(e["reward"]["exp"]), int(e["reward"]["coins"])], -4, "ink_soft"))
	if bool(e["claimed"]):
		row.add_child(UiTheme.label("받았어요", 0, "success", "bold"))
	else:
		var b := UiTheme.button("보상 받기", _claim_request.bind(String(e["id"])), -2)
		b.disabled = not bool(e["done"])
		row.add_child(b)
	return card


func _claim_request(req_id: String) -> void:
	if TownLife.claim_request(req_id):
		Audio.play_sfx("coin")
	rebuild()


func _open_town() -> void:
	close()
	EventBus.request_screen.emit.call_deferred("town")


func _daily_row(entry: Dictionary) -> Control:
	var m: Dictionary = entry["mission"]
	var card := UiTheme.card("bg2", 10)
	var row := UiTheme.hbox(12)
	card.add_child(row)
	var v := UiTheme.vbox(4)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(v)
	v.add_child(UiTheme.label(String(m["title"]), 0, "ink", "bold"))
	var bar := UiTheme.progress(int(entry["count"]), int(entry["goal"]))
	bar.custom_minimum_size = Vector2(300, 18)
	v.add_child(bar)
	v.add_child(UiTheme.label("%d / %d · 경험치 %d, 코인 %d" % [entry["count"], entry["goal"], int(m.get("exp", 30)), int(m.get("coins", 20))], -4, "ink_soft"))
	if bool(entry["claimed"]):
		row.add_child(UiTheme.label("받았어요", 0, "success", "bold"))
	else:
		var b := UiTheme.button("보상 받기", _claim.bind(String(m["id"])), -2)
		b.disabled = int(entry["count"]) < int(entry["goal"])
		row.add_child(b)
	return card


func _claim(mid: String) -> void:
	if Missions.claim_daily(mid):
		Audio.play_sfx("coin")
		Game.save_now()
	rebuild()
