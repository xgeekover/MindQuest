class_name ProjectPanel
extends ModalPanel
## 프로젝트 게시판 (확장 E4). 진행 중인 프로젝트(단계 칩 4개: 준비, 조사, 만들기, 발표),
## 지금 학년군에서 시작할 수 있는 프로젝트, 끝낸 프로젝트 기록(스스로 고른 별)을 보여 준다.
## - 조사 단계의 "공부하기"는 그 주제 공부 창을 바로 열고, 닫으면 게시판으로 돌아온다.
## - 만들기 단계의 "만들기 시작"은 프로젝트 만들기 활동을 연다(보상 없음. 보상은 발표 뒤 한 번).
## - 교사 검수 상태(content manifest의 review)를 카드마다 보여 준다(OD-09).
## 규칙과 문장은 Projects 서비스에 있다. 이 화면은 보여 주고 버튼만 연결한다.

const CHIP_DONE := "끝"
const CHIP_NOW := "지금"
const CHIP_NEXT := "다음"

var host: Node


func _ready() -> void:
	title_text = "프로젝트 게시판"
	accent = Color("#2E9B57")
	panel_size = Vector2(1100, 640)
	super._ready()


func _build() -> void:
	var content := UiTheme.vbox(10)
	body.add_child(UiTheme.scroll(content, 520))
	var intro := UiTheme.label("여러 배움터에서 배운 것을 엮어 마을을 바꾸는 큰 활동이에요. 준비, 조사, 만들기, 발표 차례로 해요.", -2, "ink_soft")
	intro.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.add_child(intro)
	var active := Projects.active_ids()
	content.add_child(UiTheme.label("진행 중인 프로젝트 %d개" % active.size(), 2, "ink", "bold"))
	if active.is_empty():
		content.add_child(_note("지금 하고 있는 프로젝트가 없어요. 아래에서 시작해 보세요."))
	for id in active:
		content.add_child(_active_card(Projects.summary(String(id))))
	var board := Projects.board_ids()
	content.add_child(UiTheme.label("시작할 수 있는 프로젝트", 2, "ink", "bold"))
	if board.is_empty():
		content.add_child(_note("지금 학년군의 프로젝트를 이미 시작했거나 끝냈어요. 학년군을 바꾸면 다른 프로젝트가 보여요."))
	for id in board:
		content.add_child(_offer_card(Projects.summary(String(id))))
	# Q5: 내 땅 설계 과제(배운 것을 블록으로 지어 확인)
	var drow := UiTheme.hbox(10)
	var dl := UiTheme.label("내 땅 설계 과제: 넓이, 규칙, 대칭을 블록으로 지어 봐요.", 0, "ink")
	dl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	drow.add_child(dl)
	var db := UiTheme.button("설계 과제 보기", open_design_tasks, -2)
	db.name = "DesignTasksButton"
	drow.add_child(db)
	content.add_child(drow)
	var done := Projects.done_ids()
	content.add_child(UiTheme.label("끝낸 프로젝트 %d개 / 전체 %d개" % [done.size(), Content.projects().size()], 2, "ink", "bold"))
	for id in done:
		content.add_child(_done_card(Projects.summary(String(id))))


## Q5: 설계 과제 창을 이 게시판 위에 연다(닫으면 게시판으로 돌아온다)
func open_design_tasks() -> void:
	if host != null and host.has_method("open_modal"):
		host.open_modal(DesignTasksPanel.new())


func _note(text: String) -> Label:
	var l := UiTheme.label(text, 0, "ink_soft")
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


func _review_label(pid: String) -> Label:
	var r := Content.project_review(pid)
	return UiTheme.label(Content.review_label(r), -4, "success" if r == "reviewed" else "ink_soft")


func _head(s: Dictionary, color_key: String) -> HBoxContainer:
	var row := UiTheme.hbox(10)
	var t := UiTheme.label(String(s["title"]), 2, color_key, "bold")
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(t)
	row.add_child(UiTheme.label(_band_text(s["band"]), -4, "ink_soft"))
	row.add_child(_review_label(String(s["id"])))
	return row


static func _band_text(bands) -> String:
	var parts: Array = []
	for b in bands:
		parts.append("%d~%d학년" % [int(b) * 2 - 1, int(b) * 2])
	return ", ".join(PackedStringArray(parts))


## 단계 칩 4개. 끝난 단계, 지금 단계, 다음 단계를 글자로도 구분한다(색만 쓰지 않음).
func _chips(phase_index: int) -> HBoxContainer:
	var row := UiTheme.hbox(8)
	for i in ProjectRules.PHASES.size():
		var label := String(ProjectRules.PHASE_LABEL[ProjectRules.PHASES[i]])
		var state := CHIP_DONE if i < phase_index else (CHIP_NOW if i == phase_index else CHIP_NEXT)
		var bg := UiTheme.c("success") if i < phase_index else (UiTheme.c("accent") if i == phase_index else UiTheme.c("bg"))
		var pc := PanelContainer.new()
		pc.add_theme_stylebox_override("panel", UiTheme.box(bg, bg.darkened(0.25), 10, 2, 6))
		pc.custom_minimum_size = Vector2(150, 0)
		var l := UiTheme.label("%d %s: %s" % [i + 1, label, state], -2, "ink", "bold")
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		if i < phase_index:
			l.add_theme_color_override("font_color", Color.WHITE)
		pc.add_child(l)
		row.add_child(pc)
	return row


func _active_card(s: Dictionary) -> Control:
	var card := UiTheme.card("bg2", 12)
	var v := UiTheme.vbox(6)
	card.add_child(v)
	v.add_child(_head(s, "primary"))
	v.add_child(_chips(int(s["phase_index"])))
	if String(s["hint"]) != "":
		var h := UiTheme.label(String(s["hint"]), 0, "ink")
		h.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		v.add_child(h)
	match String(s["phase"]):
		"prepare":
			v.add_child(_note("할 일: " + String(s["goal"])))
		"research":
			for r in s["research"]:
				v.add_child(_research_row(r))
		"make":
			var row := UiTheme.hbox(10)
			var g := UiTheme.label("할 일: " + String(s["goal"]), -2, "ink_soft")
			g.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.add_child(g)
			row.add_child(UiTheme.button("만들기 시작", _open_make.bind(String(s["id"])), -2))
			v.add_child(row)
		"present":
			v.add_child(UiTheme.label("할 일: %s에게 가서 '발표하기'를 눌러요." % String(s["present_npc_name"]), 0, "success", "bold"))
	return card


func _research_row(r: Dictionary) -> Control:
	var row := UiTheme.hbox(10)
	var f := Content.facility(String(r["facility"]))
	var text := "%s (%s) 한 번에 정답 %d개 이상" % [String(r["name"]), String(f.get("name", "")), int(r["min_correct"])]
	var l := UiTheme.label(text, -2, "ink")
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	row.add_child(l)
	if bool(r["done"]):
		row.add_child(UiTheme.label("끝", 0, "success", "bold"))
	else:
		row.add_child(UiTheme.button("공부하기", _open_study.bind(String(r["facility"]), String(r["topic"])), -4))
	return row


func _offer_card(s: Dictionary) -> Control:
	var card := UiTheme.card("bg2", 12)
	var v := UiTheme.vbox(6)
	card.add_child(v)
	v.add_child(_head(s, "ink"))
	var d := UiTheme.label(String(s["desc"]), -2, "ink")
	d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(d)
	var names: Array = []
	for r in s["research"]:
		names.append(String(r["name"]))
	var p := Projects.definition(String(s["id"]))
	if names.is_empty():
		for t in p.get("topics", []):
			names.append(String(Content.topic(String(t)).get("name", t)))
	var m := UiTheme.label("엮는 공부: %s\n완성하면: %s" % [", ".join(PackedStringArray(names)), String(s["result"])], -4, "ink_soft")
	m.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(m)
	var row := UiTheme.hbox(10)
	v.add_child(row)
	if bool(s["locked"]):
		var need := UiTheme.label("먼저 할 일: " + ", ".join(PackedStringArray(s["missing"])), -2, "warn")
		need.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		need.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		row.add_child(need)
	else:
		row.add_child(UiTheme.spacer())
		row.add_child(UiTheme.button("시작하기", _accept.bind(String(s["id"])), -2))
	return card


func _done_card(s: Dictionary) -> Control:
	var card := UiTheme.card("bg2", 10)
	var row := UiTheme.hbox(10)
	card.add_child(row)
	var l := UiTheme.label("%s (%s)" % [String(s["title"]), String(s["result"])], 0, "ink", "bold")
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(l)
	var n := int(s["self"])
	if n > 0:
		row.add_child(UiTheme.label("스스로 고른 별 %s" % UiTheme.stars_text(n), -2, "ink_soft"))
	else:
		row.add_child(UiTheme.label("스스로 별 고르기:", -4, "ink_soft"))
		for k in [1, 2, 3]:
			row.add_child(UiTheme.ghost_button("별 %d개" % k, _rate.bind(String(s["id"]), k), -4))
	return card


func _accept(pid: String) -> void:
	if Projects.accept(pid):
		Audio.play_sfx("pop")
		if Quests.has_story():
			close()
			return
	rebuild()


func _rate(pid: String, n: int) -> void:
	Projects.set_self_rating(pid, n)
	Audio.play_sfx("pop")
	rebuild()


func _open_study(fid: String, tid: String) -> void:
	var q := QuizPanel.new()
	q.facility_id = fid
	q.topic_id = tid
	_swap_to(q)


func _open_make(pid: String) -> void:
	var m := MinigameHost.new()
	m.project_id = pid
	_swap_to(m)


## 다른 창으로 바꿨다가 그 창이 닫히면 게시판을 다시 연다(시설 창과 같은 방식).
## 발표할 차례가 되었으면 게시판 대신 마을로 돌아가 주민을 찾아가게 한다.
func _swap_to(panel: ModalPanel) -> void:
	var h := host if host else get_tree().current_scene
	panel.closed.connect(func():
		if h and is_instance_valid(h) and h.has_method("open_modal") and not Projects.has_result():
			var again := ProjectPanel.new()
			again.host = h
			h.open_modal.call_deferred(again))
	_closing = true
	closed.emit()
	queue_free()
	if h and h.has_method("open_modal"):
		h.open_modal(panel)
