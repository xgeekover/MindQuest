class_name DesignTasksPanel
extends ModalPanel
## Q5(PLAN_Q): 내 땅 설계 과제 6가지. 하나를 고르면 내 땅 "블록 짓기"에 "과제 확인" 버튼이 생긴다.
## 처음 끝낸 과제는 도감 카드를 준다(수학 탭). 규칙과 판정은 DesignTasks에 있다. 이 화면은 고르기만 한다.


func _ready() -> void:
	title_text = "내 땅 설계 과제"
	accent = Color("#2E9B57")
	panel_size = Vector2(1000, 620)
	super._ready()


func _build() -> void:
	var content := UiTheme.vbox(10)
	body.add_child(UiTheme.scroll(content, 500))
	var done := Game.state.build.design_done()
	var intro := UiTheme.label("배운 것을 블록으로 지어 봐요. 과제를 고르고 내 땅에서 '블록 짓기'를 켜면 '과제 확인' 버튼이 나와요. 마지막에 놓은 블록이 있는 모양을 세어요.", -2, "ink_soft")
	intro.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.add_child(intro)
	content.add_child(UiTheme.label("끝낸 과제 %d개 / 전체 %d개" % [_count_known(done), DesignTasks.TASKS.size()], 2, "ink", "bold"))
	var now := Game.state.build.design_now()
	for t in DesignTasks.TASKS:
		content.add_child(_card(t, now, done))


static func _count_known(done: Array) -> int:
	var n := 0
	for id in done:
		if not DesignTasks.task(String(id)).is_empty():
			n += 1
	return n


func _card(t: Dictionary, now: String, done: Array) -> Control:
	var id := String(t["id"])
	var card := UiTheme.card("bg2", 12)
	card.name = "Design_" + id
	var v := UiTheme.vbox(6)
	card.add_child(v)
	var head := UiTheme.hbox(10)
	var title := UiTheme.label(String(t["title"]), 2, "primary" if id == now else "ink", "bold")
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	if done.has(id):
		head.add_child(UiTheme.label("끝냈어요", -2, "success", "bold"))
	if id == now:
		head.add_child(UiTheme.label("지금 과제", -2, "primary", "bold"))
		var stop := UiTheme.ghost_button("그만하기", choose.bind(""), -4)
		stop.disabled = Game.read_only
		head.add_child(stop)
	else:
		var b := UiTheme.button("이걸로 하기", choose.bind(id), -4)
		b.name = "Choose"
		b.disabled = Game.read_only   # 보기만 하는 세이브는 고치지 않는다
		head.add_child(b)
	v.add_child(head)
	var g := UiTheme.label(String(t["goal"]), -2, "ink")
	g.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(g)
	var topic := Content.topic(String(t["topic"]))
	if not topic.is_empty():
		v.add_child(UiTheme.label("같이 배우는 주제: %s" % String(topic.get("name", "")), -4, "ink_soft"))
	return card


## 과제 고르기("" = 그만하기)
func choose(id: String) -> void:
	if Game.read_only or (id != "" and DesignTasks.task(id).is_empty()):
		return
	Game.state.build.set_design_now(id)
	Game.mark_dirty()
	Audio.play_sfx("click")
	rebuild()
