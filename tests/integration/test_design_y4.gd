extends "res://tests/test_case.gd"
## Y4 대화창·퀴즈(PLAN_Y): 대화는 화면 아래 띠(큰 얼굴·이름표·한 글자씩, 움직임 줄이기면 바로),
## 알림 띠 자리는 비워 둠. 퀴즈는 가운데 큰 문제 카드 + 2×2 보기 카드, 결과는 별 그림.

var tree: SceneTree
var _old_hc := false
var _old_rm := false
var _old_font := 1
var _old_cfg := ""
var _old_repo


func before_all() -> void:
	tree = Engine.get_main_loop()
	_old_hc = Settings.high_contrast
	_old_rm = Settings.reduce_motion
	_old_font = Settings.font_scale_index
	_old_cfg = Settings.config_path
	Settings.config_path = "user://test_design_y4_settings.cfg"
	Settings.high_contrast = false
	_old_repo = Game.repository
	Game.repository = JsonFileRepository.new("user://test_design_y4")
	Game.unload()
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)
	Game.new_profile(1, "하늘", 3, {"hair_style": "short", "hair": "#6d4c41", "outfit": "#4caf50", "pet": "pet_puppy"})


func after_all() -> void:
	Game.unload()
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)
	Game.repository = _old_repo
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Settings.config_path))
	Settings.config_path = _old_cfg
	Settings.high_contrast = _old_hc
	Settings.reduce_motion = _old_rm
	Settings.font_scale_index = _old_font
	UiTheme.build()


func _frames(n: int = 1) -> void:
	for i in n:
		await tree.process_frame


func _holder() -> Control:
	var h := Control.new()
	h.size = Vector2(1280, 720)
	h.theme = UiTheme.build()
	tree.root.add_child(h)
	return h


func _dialogue(npc := "npc_math") -> DialoguePanel:
	var h := _holder()
	var d := DialoguePanel.new()
	d.npc_id = npc
	h.add_child(d)
	await _frames(3)
	return d


func _free(n: Node) -> void:
	n.get_parent().queue_free()
	await _frames(1)


func test_01_dialogue_bottom_band() -> void:
	Settings.reduce_motion = true
	var d := await _dialogue()
	ok(d.dock_bottom, "대화창은 아래 띠")
	var fr := d.frame.get_global_rect()
	ok(absf(fr.end.y - (720.0 - ModalPanel.DOCK_GAP)) <= 2.0, "띠 아래 끝은 알림 띠 바로 위(%.0f)" % fr.end.y)
	ok(fr.position.y >= 300.0, "띠는 화면 아래쪽(위 끝 %.0f)" % fr.position.y)
	ok(fr.position.x >= ModalPanel.DOCK_SIDE - 1 and fr.end.x <= 1280 - ModalPanel.DOCK_SIDE + 1, "띠 좌우 여백")
	var toast_band := Rect2(0, 720.0 - 56.0, 1280, 56)
	ok(not toast_band.intersects(fr), "알림 띠와 안 겹침")
	ok(d._dim.color.a < UiTheme.c("dim").a, "뒤 마을이 더 보이게 덜 어둡게")
	var face := d.find_child("Speech", true, false).get_child(0) as Control
	ok(face.get_combined_minimum_size().y >= DialoguePanel.FACE_PX, "큰 얼굴(%.0f)" % face.get_combined_minimum_size().y)
	var lbl := d.find_child("SpeechText", true, false) as Label
	eq(lbl.visible_ratio, 1.0, "움직임 줄이기: 말이 바로 다 보임")
	await _free(d)


func test_02_typewriter() -> void:
	Settings.reduce_motion = false
	var d := await _dialogue()
	var lbl := d.find_child("SpeechText", true, false) as Label
	ok(lbl.text.length() > 3, "말 글 있음")
	ok(lbl.visible_ratio < 1.0 and d.is_typing(), "한 글자씩 나오는 중(%.2f)" % lbl.visible_ratio)
	d.finish_typing()
	eq(lbl.visible_ratio, 1.0, "말풍선을 누르면 바로 다 보임")
	ok(not d.is_typing(), "다 나옴")
	await _free(d)
	# 튜토리얼: 글이 나오는 중에도 다음 버튼은 바로 다음 쪽
	var m := await _dialogue("npc_mimi")
	m._tutorial = true
	m._page = 0
	m.rebuild()
	await _frames(1)
	ok(m.is_typing(), "튜토리얼 글 나오는 중")
	var next: Button = null
	for b in m.find_children("*", "Button", true, false):
		if (b as Button).text == "다음":
			next = b
	ok(next != null, "다음 버튼")
	next.pressed.emit()
	await _frames(1)
	eq(m._page, 1, "글이 다 나오기 전에도 다음 쪽으로")
	await _free(m)
	Settings.reduce_motion = true


func test_03_dialogue_fits_sizes() -> void:
	Settings.reduce_motion = true
	Game.set_band(1)
	for hc in [false, true]:
		Settings.high_contrast = hc
		for fi in [0, 1, 2]:
			Settings.font_scale_index = fi
			UiTheme.build()
			var d := await _dialogue("npc_math")
			var fr := d.frame.get_global_rect()
			var where := "글자%d 고대비%s" % [fi, str(hc)]
			ok(fr.position.y >= 0 and fr.end.y <= 720.0 - ModalPanel.DOCK_GAP + 2.0, "대화 띠 화면 안: %s %s" % [where, fr])
			var squeezed: Array = []
			for n in d.find_children("*", "Label", true, false):
				var l := n as Label
				if l.is_visible_in_tree() and l.text.strip_edges().length() >= 4 and l.size.x < 40.0:
					squeezed.append(l.text.left(8))
			eq(squeezed.size(), 0, "눌린 글자 없음: %s %s" % [where, str(squeezed)])
			await _free(d)
	Settings.high_contrast = false
	Settings.font_scale_index = _old_font
	Game.set_band(2)
	UiTheme.build()
	# 퀘스트 이야기 창도 같은 아래 띠
	var h := _holder()
	var qs := QuestStoryPanel.new()
	qs.story = {"title": "연습", "speaker": "npc_library", "lines": ["첫째 줄이에요."]}
	h.add_child(qs)
	await _frames(3)
	ok(qs.dock_bottom and absf(qs.frame.get_global_rect().end.y - (720.0 - ModalPanel.DOCK_GAP)) <= 2.0, "이야기 창도 아래 띠")
	await _free(qs)


func _card(q: Dictionary) -> QuizCard:
	var h := _holder()
	var c := QuizCard.new()
	c.size = Vector2(1000, 520)
	c.setup(q, Color("#3B6FE0"))
	h.add_child(c)
	await _frames(2)
	return c


const Q4 := {"type": "choice", "prompt": "3 - 2 = ?", "choices": ["2", "1", "0", "3"], "answer": 1, "hints": ["손가락으로 세어 봐요."]}


func test_04_quiz_question_card_and_choices() -> void:
	var c := await _card(Q4)
	var qc := c.find_child("QuestionCard", true, false) as PanelContainer
	ok(qc != null, "문제 카드")
	var qt := c.find_child("QuestionText", true, false) as Label
	eq(qt.horizontal_alignment, HORIZONTAL_ALIGNMENT_CENTER, "문제 글 가운데")
	ok(qt.get_theme_font_size("font_size") >= UiTheme.body_size() + 10, "문제 글 크게(%d)" % qt.get_theme_font_size("font_size"))
	var grid := c.find_child("Choices", true, false) as GridContainer
	eq(grid.columns, 2, "보기 4개는 2×2")
	ok(grid.get_parent() is CenterContainer, "보기 묶음 가운데")
	eq(c.choice_buttons.size(), 4, "보기 카드 4개")
	var lips: Array = []
	for b in c.choice_buttons:
		ok(b.size.y >= 88.0, "보기 카드 높이 88 이상: " + b.text)
		var sb := b.get_theme_stylebox("normal") as StyleBoxFlat
		ok(sb.border_width_bottom >= 5 and sb.border_width_left == 0, "보기 카드 아래 턱: " + b.text)
		lips.append(sb.border_color.to_html(false))
		ok(not bool(b.get_meta("choice_selected", true)), "처음엔 안 고름")
	eq(lips.size(), 4)
	var uniq := {}
	for x in lips:
		uniq[x] = true
	eq(uniq.size(), 1, "Q1: 보기 턱은 모두 같은 중립색(초록·주황은 정답·오답 표시에만)")
	c.choice_buttons[2].pressed.emit()
	eq(c.answer, 2, "고른 답")
	ok(bool(c.choice_buttons[2].get_meta("choice_selected")), "고른 카드 표시")
	ok(c.choice_buttons[2].text.begins_with("✓"), "Q1: 고른 카드 글 앞 ✓")
	var sel := c.choice_buttons[2].get_theme_stylebox("normal") as StyleBoxFlat
	eq(sel.border_color, UiTheme.c("accent"), "고른 카드는 노란 테두리")
	ok(sel.border_width_top >= 4, "고른 카드 테두리 둘레")
	ok(not bool(c.choice_buttons[0].get_meta("choice_selected")), "다른 카드는 풀림")
	ok(not c.submit_btn.disabled, "고르면 정답 확인 켜짐")
	# 친구가 지운 보기는 고를 수 없고 다른 카드 모양은 그대로
	ok(c.remove_choice(3), "보기 지우기")
	c.pick_choice(0)
	ok(c.choice_buttons[3].disabled, "지운 보기는 꺼짐")
	await _free(c)
	# 보기 3개는 한 줄
	var q3 := Q4.duplicate(true)
	q3["choices"] = ["2", "1", "0"]
	var c3 := await _card(q3)
	eq((c3.find_child("Choices", true, false) as GridContainer).columns, 3, "보기 3개는 한 줄")
	await _free(c3)


func test_05_quiz_high_contrast() -> void:
	Settings.high_contrast = true
	UiTheme.build()
	var c := await _card(Q4)
	var sb := c.choice_buttons[0].get_theme_stylebox("normal") as StyleBoxFlat
	ok(sb.border_width_left >= 2 and sb.border_width_top >= 2, "고대비 보기: 테두리 둘레")
	var qsb := (c.find_child("QuestionCard", true, false) as PanelContainer).get_theme_stylebox("panel") as StyleBoxFlat
	ok(qsb.border_width_left >= 2, "고대비 문제 카드 테두리")
	c.pick_choice(1)
	ok((c.choice_buttons[1].get_theme_stylebox("normal") as StyleBoxFlat).border_width_top >= 5, "고대비 고른 보기 굵은 테두리")
	await _free(c)
	Settings.high_contrast = false
	UiTheme.build()


func _alpha_at_center(t: Texture2D) -> float:
	var img := t.get_image()
	return img.get_pixel(img.get_width() / 2, img.get_height() / 2 + 2).a


func test_06_result_stars() -> void:
	ok(UiIcons.has("star_fill"), "채운 별 그림")
	ok(_alpha_at_center(UiIcons.texture("star_fill", 48, Color.BLACK)) > 0.9, "채운 별은 가운데가 차 있음")
	ok(_alpha_at_center(UiIcons.texture("star", 48, Color.BLACK)) < 0.1, "빈 별은 가운데가 비어 있음")
	Settings.reduce_motion = true
	var row := QuizPanel.result_stars(2)
	eq(row.get_child_count(), 3, "별 세 개")
	var on := 0
	for ch in row.get_children():
		if String(ch.name).ends_with("_on"):
			on += 1
	eq(on, 2, "얻은 별 2개")
	eq(row.tooltip_text, UiTheme.stars_text(2), "말풍선 도움말에 글 별")
	row.free()
	# 퀴즈 결과 화면에 별 그림
	var h := _holder()
	var qp := QuizPanel.new()
	qp.facility_id = "math"
	qp.topic_id = "m1_addsub"
	h.add_child(qp)
	await _frames(2)
	qp._summary = {"total": 5, "correct": 4, "stars": 2, "bonus_exp": 30, "bonus_coins": 10, "perfect": false, "new_star": false, "new_codex": false, "level": 2}
	qp._phase = "result"
	qp.rebuild()
	await _frames(2)
	var rs := qp.find_child("ResultStars", true, false)
	ok(rs != null and int(rs.get_meta("stars")) == 2, "퀴즈 결과 별 그림 2개")
	qp._phase = "question"
	await _free(qp)


func test_07_choice_text_has_no_number() -> void:
	# Joon 2026-12-22: 숫자 보기(3, 4…)에 번호(1. 2.)를 붙이면 헷갈린다 → 보기 글만
	var q := {"type": "choice", "prompt": "1 + 2 = ?", "choices": ["3", "4", "2", "1"], "answer": 0, "hints": ["세어 봐요."]}
	var c := await _card(q)
	var texts: Array = []
	for b in c.choice_buttons:
		texts.append(b.text)
	eq(texts, ["3", "4", "2", "1"], "보기 글 그대로, 번호 없음")
	ok(c.remove_choice(1, "친구가 지웠어요"), "보기 지우기")
	eq(c.choice_buttons[1].text, "(친구가 지웠어요)", "지운 보기에도 번호 없음")
	await _free(c)
	var q2 := q.duplicate(true)
	var c2 := QuizCard.new()
	c2.removed_choice = 2
	c2.setup(q2, Color("#3B6FE0"))
	var h := _holder()
	h.add_child(c2)
	await _frames(1)
	eq(c2.choice_buttons[2].text, "(힌트 깃털이 지웠어요)", "깃털로 지운 보기에도 번호 없음")
	await _free(c2)
