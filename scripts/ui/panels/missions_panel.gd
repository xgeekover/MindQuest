class_name MissionsPanel
extends ModalPanel
## 미션: 지금 할 메인 미션, 끝낸 메인 미션, 오늘의 미션(보상 받기), 주민 부탁(E2).


func _ready() -> void:
	title_text = "미션"
	super._ready()


func _build() -> void:
	# X4: 카드형(색 띠·아이콘·보상 칩·둥근 진행 막대). 문구·규칙은 그대로.
	var content := UiTheme.vbox(12)
	body.add_child(UiTheme.scroll(content, 500))
	var cards: Array = []
	content.add_child(GameCard.section("이야기 미션", "main"))
	var cur := Missions.current_main()
	if cur.is_empty():
		var done_card := GameCard.make("main", "모든 이야기 미션을 마쳤어요!", "마인드 타운이 다시 빛나고 있어요.")
		done_card["body"].add_child(GameCard.chip("다 마쳤어요", "check", "good", Color.WHITE))
		content.add_child(done_card["root"])
		cards.append(done_card["root"])
	else:
		var c := GameCard.make("main", String(cur["title"]), "지금 할 이야기 미션", 64)
		c["root"].name = "MainMission"
		var d := UiTheme.label(String(cur.get("desc", "")), 0, "ink")
		d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		c["body"].add_child(d)
		c["body"].add_child(GameCard.rewards(int(cur.get("exp", 0)), int(cur.get("coins", 0))))
		content.add_child(c["root"])
		cards.append(c["root"])
	var mains := Content.main_missions()
	var idx := Missions.main_index()
	if idx > 0:
		var done := HFlowContainer.new()
		done.name = "DoneMissions"
		done.add_theme_constant_override("h_separation", 8)
		done.add_theme_constant_override("v_separation", 6)
		done.add_child(UiTheme.label("마친 미션", -2, "ink_soft", "bold"))
		for i in mini(idx, mains.size()):
			done.add_child(GameCard.chip(String(mains[i]["title"]), "check", "soft", GameCard.color_of("daily")))
		content.add_child(done)
	var daily := Missions.daily_list()
	var ready := 0
	for entry in daily:
		if not bool(entry["claimed"]) and int(entry["count"]) >= int(entry["goal"]):
			ready += 1
	content.add_child(GameCard.section("오늘의 미션", "daily", ("받을 보상 %d개" % ready) if ready > 0 else ""))
	if daily.is_empty():
		content.add_child(UiTheme.label("오늘의 미션을 준비하고 있어요.", 0, "ink_soft"))
	for entry in daily:
		var r := _daily_row(entry)
		content.add_child(r)
		cards.append(r)
	var head := UiTheme.hbox(10)
	head.add_child(GameCard.section("주민 부탁", "request"))
	head.add_child(UiTheme.spacer())
	head.add_child(UiTheme.ghost_button("마을 정보 보기", _open_town, -2))
	content.add_child(head)
	var reqs := TownLife.request_list()
	if reqs.is_empty():
		content.add_child(UiTheme.label("오늘은 부탁이 없어요. 내일 다시 와 볼까요?", 0, "ink_soft"))
	else:
		content.add_child(UiTheme.label("놓쳐도 괜찮아요. 내일 새 부탁이 와요.", -4, "ink_soft"))
	for e in reqs:
		var r2 := _request_row(e)
		content.add_child(r2)
		cards.append(r2)
	GameCard.appear(cards)


func _request_row(e: Dictionary) -> Control:
	var c := GameCard.make("request", String(e["text"]), "%s의 부탁" % String(e["npc_name"]))
	c["body"].add_child(GameCard.rewards(int(e["reward"]["exp"]), int(e["reward"]["coins"]),
		[GameCard.chip("친밀도·마을 발전도", "heart", "soft", GameCard.color_of("request"))]))
	if bool(e["claimed"]):
		c["side"].add_child(GameCard.chip("받았어요", "check", "good", Color.WHITE))
	else:
		var b := UiTheme.button("보상 받기", _claim_request.bind(String(e["id"])), -2)
		b.disabled = not bool(e["done"])
		b.custom_minimum_size = Vector2(150, UiTheme.min_button_height())
		c["side"].add_child(b)
		if not bool(e["done"]):
			c["side"].add_child(UiTheme.label("아직이에요", -4, "ink_soft"))
	return c["root"]


func _claim_request(req_id: String) -> void:
	if TownLife.claim_request(req_id):
		Audio.play_sfx("coin")
	rebuild()


func _open_town() -> void:
	close()
	EventBus.request_screen.emit.call_deferred("town")


func _daily_row(entry: Dictionary) -> Control:
	var m: Dictionary = entry["mission"]
	var c := GameCard.make("daily", String(m["title"]))
	c["body"].add_child(GameCard.progress(int(entry["count"]), int(entry["goal"]), "daily"))
	c["body"].add_child(GameCard.rewards(int(m.get("exp", 30)), int(m.get("coins", 20))))
	if bool(entry["claimed"]):
		c["side"].add_child(GameCard.chip("받았어요", "check", "good", Color.WHITE))
	else:
		var b := UiTheme.button("보상 받기", _claim.bind(String(m["id"])), -2)
		b.disabled = int(entry["count"]) < int(entry["goal"])
		b.custom_minimum_size = Vector2(150, UiTheme.min_button_height())
		c["side"].add_child(b)
	return c["root"]


func _claim(mid: String) -> void:
	if Missions.claim_daily(mid):
		Audio.play_sfx("coin")
		Game.save_now()
	rebuild()
