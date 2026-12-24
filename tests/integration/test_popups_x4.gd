extends "res://tests/test_case.gd"
## X4(Joon 2026-12-19 "미션/퀘스트 등의 팝업 창도 최신 캐주얼 게임의 UIUX를 따라서 읽기 쉽고 감성적으로"):
## 미션·퀘스트·업적·대화·이야기·퀴즈 결과·모험 결과 창을 카드 모양(GameCard)으로 바꿨다.
## - 각 창에 카드(색 띠·그림·제목)와 보상 칩·진행 막대가 들어 있다.
## - 대화·이야기 창은 얼굴 그림·이름표·말풍선·쪽 점을 쓴다. 마음(하트)은 그림이다.
## - 글자가 좁은 칸에 갇혀 세로로 쌓이지 않는다(X4 화면 확인에서 모험 결과 줄이 그랬다).
## - 고대비에서도 같은 구조로 만들어진다.
## 실제 main.tscn 위에서 돈다.

var tree: SceneTree
var main
var _old_repo
var _old_cfg := ""
var _old_hc := false


func before_all() -> void:
	tree = Engine.get_main_loop()
	_old_repo = Game.repository
	Game.repository = JsonFileRepository.new("user://test_popups_x4")
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)
	_old_cfg = Settings.config_path
	_old_hc = Settings.high_contrast
	Settings.config_path = "user://test_popups_x4_settings.cfg"
	Settings.high_contrast = false
	main = load("res://scenes/main.tscn").instantiate()
	tree.root.add_child(main)
	await _frames(3)
	Game.new_profile(1, "창시험", 3, {})
	Game.complete_tutorial()
	main.enter_town()
	await _frames(3)


func after_all() -> void:
	main.close_all_modals()
	main.queue_free()
	await _frames(2)
	Game.unload()
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)
	Game.repository = _old_repo
	Settings.high_contrast = _old_hc
	Settings.config_path = _old_cfg


func after_each() -> void:
	# 중간에 실패해도 고대비가 다음 시험으로 새지 않게
	Settings.high_contrast = false


func _frames(n: int = 1) -> void:
	for i in n:
		await tree.process_frame


func _open_menu(id: String):
	# 퀘스트 받기·복구 축하 창이 한 박자 늦게 뜰 수 있어 빌 때까지 닫는다
	for i in 6:
		main.close_all_modals()
		await _frames(2)
		if main.top_modal() == null:
			break
	main.open_menu(id)
	await _frames(4)
	return main.top_modal()


func _open(panel: ModalPanel):
	main.close_all_modals()
	await _frames(2)
	main.open_modal(panel)
	await _frames(4)
	return panel


func _named(root: Node, prefix: String) -> Array:
	var out: Array = []
	for n in root.find_children("*", "", true, false):
		if String(n.name).begins_with(prefix):
			out.append(n)
	return out


func _exact(root: Node, name: String) -> Array:
	return root.find_children(name, "", true, false)


func _buttons(root: Node) -> String:
	var t := ""
	for b in root.find_children("*", "Button", true, false):
		t += (b as Button).text + "\n"
	return t


func _texts(root: Node) -> String:
	var t := ""
	for l in root.find_children("*", "Label", true, false):
		t += (l as Label).text + "\n"
	return t


## 글자가 0에 가까운 너비로 눌려 한 글자씩 세로로 쌓이지 않았는지 본다.
## 3.12.4: 픽셀 너비(40) 대신 "한 줄에 평균 2.5글자 이하로 3줄 넘게 쌓였는지"로 본다. 글자 크기 설정과 상관없다.
func _no_squeezed_labels(root: Node, where: String) -> void:
	var bad := _squeezed(root)
	eq(bad.size(), 0, "%s: 눌린 글자 없음 %s" % [where, str(bad)])


func _squeezed(root: Node) -> Array:
	var bad: Array = []
	for n in root.find_children("*", "Label", true, false):
		var l := n as Label
		var txt := l.text.strip_edges()
		if not l.is_visible_in_tree() or txt.length() < 4:
			continue
		var lines := maxi(l.get_line_count(), 1)
		var stacked := lines >= 3 and float(txt.length()) / float(lines) <= 2.5
		if stacked or l.size.x < 8.0:
			bad.append("%s(%dx%d, %d줄)" % [l.text.left(12), int(l.size.x), int(l.size.y), lines])
	return bad


func _cards_ok(root: Node, where: String, min_cards: int) -> void:
	var titles := _named(root, "CardTitle")
	ok(titles.size() >= min_cards, "%s: 카드 %d개 이상 (%d)" % [where, min_cards, titles.size()])
	ok(root.find_children("*", "ItemIcon", true, false).size() >= min_cards, where + ": 카드마다 그림")


func test_01_missions_cards() -> void:
	var p = await _open_menu("missions")
	ok(p is MissionsPanel, "미션 창 열림")
	await _frames(3)
	_cards_ok(p, "미션", 2)
	ok(_named(p, "Rewards").size() >= 1, "미션: 보상 칩 줄")
	ok(p.find_children("*", "ProgressBar", true, false).size() >= 1, "미션: 진행 막대")
	_no_squeezed_labels(p, "미션")


func test_02_quests_cards() -> void:
	_unlock_math_quest()
	var p = await _open_menu("quests")
	ok(p is QuestPanel, "퀘스트 창 열림")
	var av: Array = Quests.available_ids()
	ok(not av.is_empty(), "받을 수 있는 퀘스트가 생김")
	if not av.is_empty():
		ok(_named(p, "Offer_" + String(av[0])).size() == 1, "받을 퀘스트 카드 Offer_" + String(av[0]))
		ok(_texts(p).contains("받을 수 있는 퀘스트"), "받을 수 있는 퀘스트 제목")
		var id := String(av[0])
		ok(Quests.accept(id), "퀘스트 받기")
		p = await _open_menu("quests")
		ok(_named(p, "Quest_" + id).size() == 1, "진행 중 퀘스트 카드 Quest_" + id)
		ok(_texts(p).contains("진행 중인 퀘스트 1개"), "진행 중 제목 글")
		var qcard: Node = _named(p, "Quest_" + id)[0] if _named(p, "Quest_" + id).size() == 1 else p
		ok(_texts(qcard).contains("할 일: "), "퀘스트 카드: 할 일 줄")
		ok(_texts(qcard).contains("단계"), "퀘스트 카드: 단계 칩")
		ok(_texts(qcard).contains("화면에 보는 중"), "처음 받은 퀘스트는 화면에 보는 중")
		eq(GameCard.color_of(QuestPanel._card_kind(String(Quests.definition(id).get("kind", "")))) != Color(), true, "퀘스트 종류 색")
	else:
		ok(_texts(p).length() > 0, "퀘스트 없음 안내")
	_no_squeezed_labels(p, "퀘스트")
	for k in ["main", "facility", "resident", "adventure", "기타"]:
		ok(GameCard.ICONS.has(QuestPanel._card_kind(k)), "퀘스트 종류 %s → 카드 종류" % k)


func test_03_achievements_cards() -> void:
	var p = await _open_menu("achievements")
	ok(p is AchievementsPanel, "업적 창 열림")
	await _frames(3)
	var visible_n := 0
	for a in Content.achievements():
		if Achievements.visible(a):
			visible_n += 1
	eq(_named(p, "Ach_").size(), visible_n, "업적 카드 수 = 보이는 업적 수")
	ok(_texts(p).contains("달성 "), "달성 수 글")
	_no_squeezed_labels(p, "업적")


func test_04_dialogue_speech_and_hearts() -> void:
	var bond_id := ""
	for n in Content.npcs():
		if TownLife.has_bond(String(n["id"])):
			bond_id = String(n["id"])
			break
	ok(bond_id != "", "친밀도가 있는 주민")
	var d := DialoguePanel.new()
	d.npc_id = bond_id
	await _open(d)
	ok(_exact(d, "Speech").size() == 1, "대화: 얼굴·말풍선 줄")
	ok(_exact(d, "Bubble").size() == 1, "대화: 말풍선")
	var st := _named(d, "SpeechText")
	ok(st.size() == 1 and (st[0] as Label).text.length() > 0, "대화: 말 글")
	if st.size() == 1:
		eq((st[0] as Label).vertical_alignment, VERTICAL_ALIGNMENT_TOP, "말 글은 위에서부터")
	var hearts := _exact(d, "Hearts")
	ok(hearts.size() == 1, "대화: 마음 줄")
	if hearts.size() == 1:
		ok(_named(hearts[0], "Heart").size() >= 1, "마음은 그림(Heart*)")
	_no_squeezed_labels(d, "대화")


func test_05_tutorial_page_dots() -> void:
	var d := DialoguePanel.new()
	d.npc_id = "npc_mimi"
	await _open(d)
	d._tutorial = true
	d._page = 1
	d.rebuild()
	await _frames(3)
	var dots := _named(d, "PageDots")
	ok(dots.size() == 1, "안내: 쪽 점")
	if dots.size() == 1:
		ok(_texts(dots[0]).contains("2 / %d" % DialoguePanel.TUTORIAL.size()), "쪽 글 2 / n")
	ok(_buttons(d).contains("다음"), "다음 버튼")
	_no_squeezed_labels(d, "안내")


func test_06_quest_story() -> void:
	var qs := QuestStoryPanel.new()
	qs.story = {"title": "연습", "speaker": "npc_library", "lines": ["첫째 줄이에요.", "둘째 줄이에요."]}
	await _open(qs)
	ok(_exact(qs, "Speech").size() == 1, "이야기: 얼굴·말풍선")
	ok(_named(qs, "PageDots").size() == 1, "이야기: 쪽 점")
	ok(_texts(qs).contains("1 / 2"), "이야기 쪽 글")
	_no_squeezed_labels(qs, "이야기")


func test_07_quiz_result_chips() -> void:
	var qp := QuizPanel.new()
	qp.facility_id = "math"
	qp.topic_id = "m1_addsub"
	await _open(qp)
	qp._summary = {"total": 5, "correct": 5, "stars": 3, "bonus_exp": 40, "bonus_coins": 25, "perfect": true, "new_star": true, "new_codex": true, "level": 3}
	qp._phase = "result"
	qp.rebuild()
	await _frames(3)
	var r := _named(qp, "Rewards")
	ok(r.size() >= 1, "퀴즈 결과: 보상 칩")
	var t := _texts(qp)
	ok(t.contains("40") and t.contains("25"), "경험치·코인 숫자")
	_no_squeezed_labels(qp, "퀴즈 결과")


func test_08_stage_result_lines_not_squeezed() -> void:
	var sr := StageResultPanel.new({"stars": 2, "goal": true, "shards": true, "friends": false, "shards_got": 40, "shards_total": 44,
		"shards_need": 35, "friends_got": 3, "friends_total": 4, "reward": {"exp": 50, "coins": 10}, "first": true}, "셈셈 들판 1", "모험 지도로")
	await _open(sr)
	await _frames(3)
	ok(_named(sr, "Rewards").size() >= 1, "모험 결과: 보상 칩")
	ok(_texts(sr).contains("빛 조각 40/44"), "빛 조각 줄")
	_no_squeezed_labels(sr, "모험 결과")


func test_09_high_contrast_same_structure() -> void:
	Settings.high_contrast = true
	var p = await _open_menu("missions")
	await _frames(3)
	_cards_ok(p, "고대비 미션", 2)
	_no_squeezed_labels(p, "고대비 미션")
	var d := DialoguePanel.new()
	d.npc_id = "npc_math"
	await _open(d)
	ok(_named(d, "Bubble").size() == 1, "고대비 대화: 말풍선")
	Settings.high_contrast = false
	main.close_all_modals()
	await _frames(2)


static func _lum(c: Color) -> float:
	var f := func(v: float) -> float: return v / 12.92 if v <= 0.03928 else pow((v + 0.055) / 1.055, 2.4)
	return 0.2126 * f.call(c.r) + 0.7152 * f.call(c.g) + 0.0722 * f.call(c.b)


static func _contrast(a: Color, b: Color) -> float:
	var la := _lum(a)
	var lb := _lum(b)
	return (maxf(la, lb) + 0.05) / (minf(la, lb) + 0.05)


func test_10_chip_text_contrast() -> void:
	# 칩 글(작은 굵은 글)은 바탕과 4.5:1 이상(리뷰에서 초록 3.3·주황 2.8이던 것을 고침)
	for hc in [false, true]:
		Settings.high_contrast = hc
		for tone in ["soft", "good", "info", "warn"]:
			var pc := GameCard.chip("받았어요", "check", tone)
			var sb := pc.get_theme_stylebox("panel") as StyleBoxFlat
			var l := pc.find_children("*", "Label", true, false)[0] as Label
			var fg := l.get_theme_color("font_color")
			var r := _contrast(sb.bg_color, fg)
			ok(r >= 4.5, "칩 %s%s 대비 %.1f" % [tone, " 고대비" if hc else "", r])
			eq(l.autowrap_mode, TextServer.AUTOWRAP_OFF, "칩 글 줄바꿈 꺼짐 " + tone)
			pc.free()
	Settings.high_contrast = false


## 수학 아카데미를 1단계로 복구해 선생님 퀘스트가 생기게 한다(test_ui_smoke와 같은 길).
func _unlock_math_quest() -> void:
	var guard := 0
	while Progression.facility_stage("math") < 1 and guard < 10:
		var topic := ""
		for t in Content.facility("math")["topics"]:
			if int(t["band"]) == Game.band():
				topic = String(t["id"])
				break
		Learning.start_session("math", topic)
		while not Learning.is_finished():
			Learning.submit(_answer_for(Learning.current_question()), 0, 1000)
		Learning.finish_session()
		guard += 1


func _answer_for(q: Dictionary):
	match String(q["type"]):
		"choice": return int(q["answer"])
		"number": return AnswerChecker.answer_text(q).trim_suffix(String(q.get("unit", "")))
		"match":
			var dd := {}
			for p in q["answer"]:
				dd[p[0]] = p[1]
			return dd
		"text": return q["answer"][0]
		_: return q["answer"]


## 3.12.4: 작은 글자·아주 큰 글자에서도 미션·업적·이야기 창 글이 눌리지 않는다(Windows 시험 3-5)
func test_11_font_sizes_not_squeezed() -> void:
	var old := Settings.font_scale_index
	for idx in [0, 2]:
		Settings.font_scale_index = idx
		EventBus.settings_changed.emit()
		await _frames(2)
		for id in ["missions", "achievements"]:
			var p = await _open_menu(id)
			await _frames(3)
			ok(p != null, "%s 창 열림(글자 %d)" % [id, idx])
			if p:
				_no_squeezed_labels(p, "%s 글자 %d" % [id, idx])
	Settings.font_scale_index = old
	EventBus.settings_changed.emit()
	main.close_all_modals()
	# 기준이 진짜 눌린 글자는 잡는지(폭 14픽셀에 줄바꿈 글)
	var box := Control.new()
	var l := Label.new()
	l.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	l.text = "미션 진행 상황"
	l.size = Vector2(14, 200)
	box.add_child(l)
	tree.root.add_child(box)
	await _frames(2)
	ok(_squeezed(box).size() == 1, "기준이 세로로 쌓인 글자를 잡음 %s" % str(_squeezed(box)))
	box.queue_free()
	await _frames(2)

