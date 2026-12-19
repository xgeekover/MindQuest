class_name QuestPanel
extends ModalPanel
## 퀘스트(E3): 진행 중인 퀘스트(안내·목표·진행 막대·"추적하기"), 지금 받을 수 있는 퀘스트("받기"), 끝낸 수.
## 이야기 퀘스트는 저절로 시작하고, 배움터·주민 퀘스트는 여기나 주민 대화에서 받는다.
## 문장은 Quests.summary(지금 학년군의 단계)에서 온다. 규칙은 Quests 서비스에 있다.


func _ready() -> void:
	title_text = "퀘스트"
	super._ready()


func _build() -> void:
	# X4: 카드형. 종류(이야기·배움터·주민)마다 색 띠·아이콘, 단계 칩, 할 일 줄, 둥근 진행 막대.
	var content := UiTheme.vbox(12)
	body.add_child(UiTheme.scroll(content, 500))
	var cards: Array = []
	var active := Quests.active_ids()
	content.add_child(GameCard.section("진행 중인 퀘스트 %d개" % active.size(), "story"))
	if active.is_empty():
		content.add_child(_note("지금 하고 있는 퀘스트가 없어요. 아래에서 받거나, 배움터를 복구하면 새 퀘스트가 생겨요."))
	var tracked := Quests.tracked_id()
	for id in active:
		var c := _active_card(Quests.summary(String(id)), String(id) == tracked)
		content.add_child(c)
		cards.append(c)
	var avail := Quests.available_ids()
	content.add_child(GameCard.section("받을 수 있는 퀘스트 %d개" % avail.size(), "npc"))
	if avail.is_empty():
		content.add_child(_note("배움터를 더 복구하거나 주민과 친해지면 새 퀘스트가 생겨요."))
	for id in avail:
		var c2 := _offer_card(String(id))
		content.add_child(c2)
		cards.append(c2)
	var total := Content.quests().size()
	var foot := UiTheme.hbox(10)
	foot.add_child(GameCard.chip("끝낸 퀘스트 %d / %d" % [Quests.done_count(), total], "check", "soft", GameCard.color_of("daily")))
	foot.add_child(GameCard.chip("진행 중인 프로젝트 %d개" % Projects.active_ids().size(), "target", "soft", GameCard.color_of("facility")))
	foot.add_child(UiTheme.spacer())
	# 통합 프로젝트(E4)는 게시판에서 따로 본다.
	foot.add_child(UiTheme.ghost_button("프로젝트 게시판 열기", _open_projects, -2))
	content.add_child(foot)
	GameCard.appear(cards)


func _note(text: String) -> Label:
	var l := UiTheme.label(text, 0, "ink_soft")
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


## 퀘스트 종류(Quests.KIND_LABEL) → 카드 색·아이콘 종류
static func _card_kind(kind: String) -> String:
	return {"main": "story", "facility": "facility", "resident": "npc"}.get(kind, "explore")


func _active_card(s: Dictionary, is_tracked: bool) -> Control:
	var kind := String(s["kind"])
	var sub := String(Quests.KIND_LABEL.get(kind, ""))
	if String(s["giver_name"]) != "":
		sub += " · %s 준 퀘스트" % Josa.i(String(s["giver_name"]))
	var c := GameCard.make(_card_kind(kind), String(s["title"]), sub)
	c["root"].name = "Quest_" + String(s["id"])
	c["body"].add_child(GameCard.chip("%d / %d 단계" % [int(s["step_index"]) + 1, int(s["step_count"])], "", "info"))
	if String(s["hint"]) != "":
		var h := UiTheme.label(String(s["hint"]), 0, "ink")
		h.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		c["body"].add_child(h)
	var goal := UiTheme.hbox(8)
	var gi := ItemIcon.for_art("target", 28, GameCard.color_of(_card_kind(kind)))
	gi.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	goal.add_child(gi)
	var g := UiTheme.label("할 일: " + String(s["goal"]), -2, "ink", "bold")
	g.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	g.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	goal.add_child(g)
	c["body"].add_child(goal)
	if int(s["need"]) > 1:
		c["body"].add_child(GameCard.progress(int(s["have"]), int(s["need"]), _card_kind(kind)))
	if is_tracked:
		c["side"].add_child(GameCard.chip("화면에 보는 중", "check", "good", Color.WHITE))
	else:
		c["side"].add_child(UiTheme.ghost_button("화면에 보기", _track.bind(String(s["id"])), -2))
	return c["root"]


func _offer_card(id: String) -> Control:
	var q := Quests.definition(id)
	var kind := String(q.get("kind", ""))
	var sub := String(Quests.KIND_LABEL.get(kind, ""))
	var giver := String(Content.npc(String(q.get("giver", ""))).get("name", ""))
	if giver != "":
		sub += " · 주는 사람: " + giver
	var c := GameCard.make(_card_kind(kind), String(q.get("title", id)), sub)
	c["root"].name = "Offer_" + id
	var d := UiTheme.label(String(q.get("desc", "")), -2, "ink")
	d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	c["body"].add_child(d)
	var b := UiTheme.button("받기", _accept.bind(id), -2)
	b.custom_minimum_size = Vector2(120, UiTheme.min_button_height())
	c["side"].add_child(b)
	return c["root"]


func _track(id: String) -> void:
	Quests.set_tracked(id)
	rebuild()


func _accept(id: String) -> void:
	if Quests.accept(id):
		Audio.play_sfx("pop")
		# 시작 대사가 있으면 창을 닫아 바로 보여 준다.
		if Quests.has_story():
			close()
			return
	rebuild()


func _open_projects() -> void:
	close()
	EventBus.request_screen.emit.call_deferred("projects")
