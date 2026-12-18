class_name TownPanel
extends ModalPanel
## 마을 정보(E2, T-E2-07): 마을 발전도 단계·막대, 다음 단계에서 생기는 것, 주민 친밀도, 배움터 발전, 오늘의 부탁.
## 상시 HUD 버튼을 늘리지 않으려고 마을 게시판과 미션 창의 "마을 정보 보기"로만 연다(확장 GDD §11).
## 글자 크기·고대비는 UiTheme을 따르므로 설정이 바뀌면 같이 바뀐다.


func _ready() -> void:
	title_text = "마을 정보"
	super._ready()


func _build() -> void:
	var content := UiTheme.vbox(10)
	body.add_child(UiTheme.scroll(content, 500))
	content.add_child(_td_card())
	content.add_child(UiTheme.label("주민 친밀도", 2, "ink", "bold"))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 8)
	content.add_child(grid)
	for id in Content.bond_npcs():
		grid.add_child(_resident_card(String(id)))
	content.add_child(UiTheme.label("배움터 발전", 2, "ink", "bold"))
	content.add_child(UiTheme.label("배움터를 완전히 복구하고 마을이 자라면 한 단계 더 발전해요. 코인으로는 살 수 없어요.", -4, "ink_soft"))
	for f in Content.core_facilities():
		content.add_child(_facility_row(f))
	content.add_child(UiTheme.label("오늘의 부탁", 2, "ink", "bold"))
	var reqs := TownLife.request_list()
	if reqs.is_empty():
		content.add_child(UiTheme.label("오늘은 부탁이 없어요.", 0, "ink_soft"))
	for e in reqs:
		var r := UiTheme.hbox(10)
		var l := UiTheme.label("%s: %s" % [e["npc_name"], e["text"]], -2, "success" if e["done"] else "ink")
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		r.add_child(l)
		if e["claimed"]:
			r.add_child(UiTheme.label("받았어요", -2, "success", "bold"))
		elif e["done"]:
			r.add_child(UiTheme.button("보상 받기", _claim.bind(String(e["id"])), -2))
		else:
			r.add_child(UiTheme.label("아직이에요", -2, "ink_soft"))
		content.add_child(r)
	if not reqs.is_empty():
		content.add_child(UiTheme.label("놓쳐도 괜찮아요. 내일 새 부탁이 와요.", -4, "ink_soft"))
	var row := UiTheme.hbox(10)
	row.add_child(UiTheme.spacer())
	row.add_child(UiTheme.ghost_button("미션 창 열기", _open_missions, -2))
	content.add_child(row)


func _td_card() -> Control:
	var p := TownLife.td_progress()
	var card := UiTheme.card("bg2", 14)
	var v := UiTheme.vbox(6)
	card.add_child(v)
	var lv := int(p["level"])
	v.add_child(UiTheme.label("마을 발전도 %d단계 / %d" % [lv, TownDevRules.MAX_LEVEL], 4, "primary", "bold"))
	v.add_child(UiTheme.label("지금 마을 등급: %s" % String(Progression.town_grade().get("name", "")), -2, "ink_soft"))
	if int(p["next"]) < 0:
		v.add_child(UiTheme.label("최고 단계예요! 마을이 축제처럼 빛나요.", 0, "success", "bold"))
		return card
	var bar := UiTheme.progress(int(p["into"]), int(p["next"]) - int(p["base"]))
	bar.custom_minimum_size = Vector2(600, 22)
	v.add_child(bar)
	v.add_child(UiTheme.label("다음 단계까지 %d점" % int(p["need"]), -2, "ink"))
	var feats := TownLife.level_features(lv + 1)
	if not feats.is_empty():
		var l := UiTheme.label("다음 단계에서 생겨요: " + ", ".join(feats), -2, "ink")
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		v.add_child(l)
	v.add_child(UiTheme.label("공부·미니게임·부탁 해결·배움터 복구로 점수가 쌓여요. 쉬어도 줄지 않아요.", -4, "ink_soft"))
	return card


func _resident_card(id: String) -> Control:
	var n := Content.npc(id)
	var card := UiTheme.card("bg2", 10)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var v := UiTheme.vbox(4)
	card.add_child(v)
	if not TownLife.npc_present(id):
		v.add_child(UiTheme.label("??? (곧 이사 와요)", 0, "ink_soft", "bold"))
		v.add_child(UiTheme.label("마을 발전도 %d단계에 만날 수 있어요." % int(n.get("min_td", 1)), -4, "ink_soft"))
		return card
	v.add_child(UiTheme.label("%s · %s" % [n.get("name", ""), n.get("role", "")], 0, "ink", "bold"))
	var h := TownLife.hearts(id)
	var hearts := ""
	for i in BondRules.MAX_HEARTS:
		hearts += "♥" if i < h else "♡"
	var row := UiTheme.hbox(8)
	row.add_child(UiTheme.label(hearts, 0, "warn", "bold"))
	row.add_child(UiTheme.label("%d / %d" % [h, BondRules.MAX_HEARTS], -4, "ink_soft"))
	v.add_child(row)
	if TownLife.talked_today(id):
		v.add_child(UiTheme.label("오늘 이야기했어요", -4, "success"))
	return card


func _facility_row(f: Dictionary) -> Control:
	var fid := String(f["id"])
	var row := UiTheme.hbox(10)
	var lv := TownLife.facility_level(fid)
	row.add_child(UiTheme.label(String(f.get("name", "")), 0, "ink", "bold"))
	row.add_child(UiTheme.label("%d / 5단계" % lv, -2, "primary"))
	row.add_child(UiTheme.spacer())
	var nxt := TownLife.next_upgrade(fid)
	var note := ""
	if nxt.is_empty():
		note = "최고로 발전했어요"
	elif Progression.facility_stage(fid) < 3:
		note = "먼저 완전히 복구해요(지금 %d/3)" % Progression.facility_stage(fid)
	else:
		note = "다음: %s · 마을 발전도 %d단계" % [nxt.get("name", ""), _td_need(nxt)]
	var l := UiTheme.label(note, -4, "ink_soft")
	row.add_child(l)
	return row


func _td_need(u: Dictionary) -> int:
	var c: Dictionary = u.get("cond", {})
	for sub in c.get("of", []):
		if String(sub.get("type", "")) == "td_level":
			return int(sub.get("n", 0))
	return 0


func _claim(req_id: String) -> void:
	if TownLife.claim_request(req_id):
		Audio.play_sfx("coin")
	rebuild()


func _open_missions() -> void:
	close()
	EventBus.request_screen.emit.call_deferred("missions")
