class_name QuestPanel
extends ModalPanel
## 퀘스트(E3): 진행 중인 퀘스트(안내·목표·진행 막대·"추적하기"), 지금 받을 수 있는 퀘스트("받기"), 끝낸 수.
## 이야기 퀘스트는 저절로 시작하고, 배움터·주민 퀘스트는 여기나 주민 대화에서 받는다.
## 문장은 Quests.summary(지금 학년군의 단계)에서 온다. 규칙은 Quests 서비스에 있다.


func _ready() -> void:
	title_text = "퀘스트"
	super._ready()


func _build() -> void:
	var content := UiTheme.vbox(10)
	body.add_child(UiTheme.scroll(content, 500))
	var active := Quests.active_ids()
	content.add_child(UiTheme.label("진행 중인 퀘스트 %d개" % active.size(), 2, "ink", "bold"))
	if active.is_empty():
		content.add_child(_note("지금 하고 있는 퀘스트가 없어요. 아래에서 받거나, 배움터를 복구하면 새 퀘스트가 생겨요."))
	var tracked := Quests.tracked_id()
	for id in active:
		content.add_child(_active_card(Quests.summary(String(id)), String(id) == tracked))
	var avail := Quests.available_ids()
	content.add_child(UiTheme.label("받을 수 있는 퀘스트 %d개" % avail.size(), 2, "ink", "bold"))
	if avail.is_empty():
		content.add_child(_note("배움터를 더 복구하거나 주민과 친해지면 새 퀘스트가 생겨요."))
	for id in avail:
		content.add_child(_offer_card(String(id)))
	content.add_child(UiTheme.label("끝낸 퀘스트 %d개 / 전체 %d개" % [Quests.done_count(), Content.quests().size()], -2, "ink_soft"))
	# 통합 프로젝트(E4)는 게시판에서 따로 본다.
	var prow := UiTheme.hbox(10)
	var pl := UiTheme.label("진행 중인 프로젝트 %d개" % Projects.active_ids().size(), -2, "ink_soft")
	pl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	prow.add_child(pl)
	prow.add_child(UiTheme.ghost_button("프로젝트 게시판 열기", _open_projects, -2))
	content.add_child(prow)


func _note(text: String) -> Label:
	var l := UiTheme.label(text, 0, "ink_soft")
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


func _active_card(s: Dictionary, is_tracked: bool) -> Control:
	var card := UiTheme.card("bg2", 12)
	var row := UiTheme.hbox(12)
	card.add_child(row)
	var v := UiTheme.vbox(4)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(v)
	var head := "[%s] %s" % [Quests.KIND_LABEL.get(s["kind"], ""), s["title"]]
	v.add_child(UiTheme.label(head, 0, "primary", "bold"))
	var meta := "%d / %d 단계" % [int(s["step_index"]) + 1, int(s["step_count"])]
	if String(s["giver_name"]) != "":
		meta = "%s 준 퀘스트 - %s" % [Josa.i(String(s["giver_name"])), meta]
	v.add_child(UiTheme.label(meta, -4, "ink_soft"))
	if String(s["hint"]) != "":
		var h := UiTheme.label(String(s["hint"]), 0, "ink")
		h.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		v.add_child(h)
	var g := UiTheme.label("할 일: " + String(s["goal"]), -2, "ink_soft")
	g.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(g)
	if int(s["need"]) > 1:
		var bar := UiTheme.progress(int(s["have"]), int(s["need"]))
		bar.custom_minimum_size = Vector2(300, 16)
		v.add_child(bar)
		v.add_child(UiTheme.label("%d / %d" % [int(s["have"]), int(s["need"])], -4, "ink_soft"))
	if is_tracked:
		row.add_child(UiTheme.label("화면에 보는 중", -2, "success", "bold"))
	else:
		row.add_child(UiTheme.ghost_button("화면에 보기", _track.bind(String(s["id"])), -2))
	return card


func _offer_card(id: String) -> Control:
	var q := Quests.definition(id)
	var card := UiTheme.card("bg2", 12)
	var row := UiTheme.hbox(12)
	card.add_child(row)
	var v := UiTheme.vbox(4)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(v)
	v.add_child(UiTheme.label("[%s] %s" % [Quests.KIND_LABEL.get(String(q.get("kind", "")), ""), q.get("title", id)], 0, "ink", "bold"))
	var d := UiTheme.label(String(q.get("desc", "")), -2, "ink_soft")
	d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(d)
	var giver := String(Content.npc(String(q.get("giver", ""))).get("name", ""))
	if giver != "":
		v.add_child(UiTheme.label("주는 사람: " + giver, -4, "ink_soft"))
	row.add_child(UiTheme.button("받기", _accept.bind(id), -2))
	return card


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
