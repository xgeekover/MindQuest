class_name FacilityPanel
extends ModalPanel
## 시설 안: 선생님 인사, 복구 단계, 학년군별 주제 목록(별·난이도·추천), 미니게임·활동 목록.

var facility_id := ""
var host: Node
var view_band := 0
var _f: Dictionary


func _ready() -> void:
	_f = Content.facility(facility_id)
	title_text = String(_f.get("name", "시설"))
	accent = Color(String(_f.get("color", "#888888")))
	if view_band == 0:
		view_band = Game.band()
	super._ready()
	Audio.play_music("study")


func close() -> void:
	if not Learning.has_session():
		Audio.play_music("town")
	super.close()


func _build() -> void:
	var stage := Progression.facility_stage(facility_id)
	var star_sum := Progression.facility_star_sum(facility_id)
	var top := UiTheme.hbox(16)
	body.add_child(top)
	var teacher := _teacher()
	var greet := UiTheme.card("bg2", 12)
	greet.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(greet)
	var gv := UiTheme.vbox(4)
	greet.add_child(gv)
	gv.add_child(UiTheme.label("%s: %s" % [teacher.get("name", "선생님"), _teacher_line(teacher)], 0, "ink"))
	gv.add_child(UiTheme.label(String(_f.get("desc", "")), -4, "ink_soft"))
	var st := UiTheme.card("bg2", 12)
	top.add_child(st)
	var sv := UiTheme.vbox(4)
	st.add_child(sv)
	sv.add_child(UiTheme.label("복구 %d / 3단계" % stage, 0, "ink", "bold"))
	var next_need := _next_stage_need(star_sum)
	sv.add_child(UiTheme.label("별 %d개" % star_sum + ("" if next_need <= 0 else " · 다음 단계까지 %d개" % next_need), -4, "ink_soft"))

	var tabs := UiTheme.hbox(8)
	body.add_child(tabs)
	tabs.add_child(UiTheme.label("주제", 2, "ink", "bold"))
	tabs.add_child(UiTheme.spacer())
	for b in [1, 2, 3]:
		var tab_text: String = ["1~2학년", "3~4학년", "5~6학년"][b - 1] + (" (내 학년)" if b == Game.band() else "")
		var btn := UiTheme.button(tab_text, _set_band.bind(b), -4) if b == view_band else UiTheme.ghost_button(tab_text, _set_band.bind(b), -4)
		tabs.add_child(btn)
	if view_band != Game.band():
		body.add_child(UiTheme.label("다른 학년 주제도 풀 수 있어요. 별은 이 학년군 칸에 모여요.", -4, "ink_soft"))

	var list := UiTheme.vbox(8)
	var topics := Content.topics_for(facility_id, view_band)
	var rec := _recommended(topics)
	for t in topics:
		list.add_child(_topic_row(t, String(t["id"]) == rec))
	if topics.is_empty():
		list.add_child(UiTheme.label("이 학년군에는 아직 주제가 없어요.", 0, "ink_soft"))
	body.add_child(UiTheme.scroll(list, 250))

	var games := Content.minigames_for(facility_id, Game.band())
	if not games.is_empty():
		var gr := UiTheme.hbox(10)
		body.add_child(gr)
		gr.add_child(UiTheme.label("놀이·활동", 2, "ink", "bold"))
		for mg in games:
			var rec_mg: Dictionary = Game.data["minigames"].get(mg["id"], {})
			var label := String(mg["name"])
			if not rec_mg.is_empty() and String(mg.get("kind", "")) == "minigame":
				label += " (최고 %d)" % int(rec_mg.get("best", 0))
			var b := UiTheme.color_button(label, accent, _open_minigame.bind(String(mg["id"])), -4)
			b.tooltip_text = String(mg.get("desc", ""))
			gr.add_child(b)


func _topic_row(t: Dictionary, recommended: bool) -> Control:
	var tid := String(t["id"])
	var prog: Dictionary = Game.data["topics"].get(tid, {})
	var stars := int(prog.get("stars", 0))
	var card := UiTheme.card("bg2", 10)
	var row := UiTheme.hbox(12)
	card.add_child(row)
	var info := UiTheme.vbox(2)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(info)
	var name_row := UiTheme.hbox(8)
	info.add_child(name_row)
	name_row.add_child(UiTheme.label(String(t["name"]), 2, "ink", "bold"))
	if recommended:
		name_row.add_child(UiTheme.label("추천", -4, "success", "bold"))
	if String(t.get("goal", "")) != "":
		info.add_child(UiTheme.label(String(t["goal"]), -4, "ink_soft"))
	var detail := "아직 시작 전"
	if not prog.is_empty() and int(prog.get("attempts", 0)) > 0:
		var acc := int(round(100.0 * float(prog.get("correct", 0)) / max(1.0, float(prog.get("attempts", 0)))))
		detail = "난이도 %d · 정답률 %d%% · 푼 문제 %d" % [int(prog.get("level", 1)), acc, int(prog.get("attempts", 0))]
	info.add_child(UiTheme.label(detail, -6, "ink_soft"))
	var star_label := UiTheme.label(UiTheme.stars_text(stars), 8, "accent", "title")
	star_label.tooltip_text = _star_tip(stars)
	row.add_child(star_label)
	var b := UiTheme.color_button("공부하기", accent, _start_topic.bind(tid), 0)
	b.custom_minimum_size.x = 140
	row.add_child(b)
	return card


func _star_tip(stars: int) -> String:
	match stars:
		0:
			return "정답 5개를 모으면 별 1개"
		1:
			return "정답 12개(난이도 2 이상 4개)면 별 2개"
		2:
			return "정답 20개(난이도 3 5개)면 별 3개"
	return "별을 모두 모았어요!"


## 별이 가장 적고, 같으면 덜 푼 주제를 추천한다.
func _recommended(topics: Array) -> String:
	var best := ""
	var best_key := Vector2(99, 99999)
	for t in topics:
		var prog: Dictionary = Game.data["topics"].get(String(t["id"]), {})
		var stars := int(prog.get("stars", 0))
		if stars >= 3:
			continue
		var key := Vector2(stars, int(prog.get("attempts", 0)))
		if key.x < best_key.x or (key.x == best_key.x and key.y < best_key.y):
			best_key = key
			best = String(t["id"])
	return best


func _next_stage_need(star_sum: int) -> int:
	for th in StarRules.STAGE_THRESHOLDS:
		if star_sum < int(th):
			return int(th) - star_sum
	return 0


func _teacher() -> Dictionary:
	var tid := String(_f.get("teacher", ""))
	for n in Content.npcs():
		if n["id"] == tid:
			return n
	return {}


func _teacher_line(teacher: Dictionary) -> String:
	var lines: Array = teacher.get("lines", {}).get(str(Game.band()), [])
	if lines.is_empty():
		return "어서 와요!"
	return String(lines[randi() % lines.size()])


func _set_band(b: int) -> void:
	view_band = b
	rebuild()


func _start_topic(tid: String) -> void:
	var q := QuizPanel.new()
	q.facility_id = facility_id
	q.topic_id = tid
	_swap_to(q)


func _open_minigame(mid: String) -> void:
	var m := MinigameHost.new()
	m.minigame_id = mid
	_swap_to(m)


## 이 창을 닫고 새 창을 연다(돌아오면 시설 창을 다시 연다).
func _swap_to(panel: ModalPanel) -> void:
	var h := host if host else get_tree().current_scene
	var fid := facility_id
	var band := view_band
	panel.closed.connect(func():
		if h and is_instance_valid(h) and h.has_method("open_modal"):
			var again := FacilityPanel.new()
			again.facility_id = fid
			again.host = h
			again.view_band = band
			h.open_modal.call_deferred(again))
	_closing = true
	closed.emit()
	queue_free()
	if h and h.has_method("open_modal"):
		h.open_modal(panel)


func on_settings_changed() -> void:
	rebuild()
