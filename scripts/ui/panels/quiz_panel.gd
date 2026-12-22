class_name QuizPanel
extends ModalPanel
## 학습 세션 화면: 문제 → 답하기(유형별) → 피드백(정답/해설) → … → 결과.
## 채점·보상·난이도 조정은 Learning 서비스가 맡고, 문제 한 장의 입력·힌트는 QuizCard가 맡는다.
## 시간 제한이 없다(ADR-004: 실패 부담 줄이기). 걸린 시간은 기록만 한다.

var facility_id := ""
var topic_id := ""
var _q: Dictionary = {}
var _phase := "question"   # question | feedback | result | confirm_quit
var _last_result: Dictionary = {}
var _summary: Dictionary = {}
var _suggest_hint := false
var _card: QuizCard
## 문제 카드 안쪽을 그대로 들여다보는 이름(테스트·캡처 도구가 쓴다).
var _choice_buttons: Array[Button]:
	get: return _card.choice_buttons if is_instance_valid(_card) else ([] as Array[Button])
var _submit_btn: Button:
	get: return _card.submit_btn if is_instance_valid(_card) else null
var _answer:
	get: return _card.answer if is_instance_valid(_card) else null
var _hints_shown: int:
	get: return _card.hints_shown if is_instance_valid(_card) else 0
var _number_edit: LineEdit:
	get: return _card.number_edit if is_instance_valid(_card) else null
var _color: Color


func _ready() -> void:
	var t := Content.topic(topic_id)
	var f := Content.facility(facility_id)
	_color = Color(String(f.get("color", "#3B6FE0")))
	accent = _color
	title_text = "%s · %s" % [f.get("name", ""), t.get("name", "")]
	panel_size = Vector2(1100, 640)
	Learning.start_session(facility_id, topic_id)
	Audio.push_scene("quiz", self)   # 문제를 푸는 동안 퀴즈·공부 곡(W1)
	EventBus.toast_hold.emit(true)   # Q7: 문제·해설 위에 알림이 뜨지 않게
	super._ready()


func request_close() -> void:
	if _phase == "result" or not Learning.has_session():
		close()
		return
	_phase = "confirm_quit"
	rebuild()


func close() -> void:
	if Learning.has_session():
		Learning.abort_session()
	Tts.stop()
	EventBus.toast_hold.emit(false)
	super.close()


func _exit_tree() -> void:
	EventBus.toast_hold.emit(false)   # 창이 어떤 길로 닫혀도 알림을 풀어 준다


func on_settings_changed() -> void:
	rebuild()


func _build() -> void:
	match _phase:
		"question":
			_build_question()
		"feedback":
			_build_feedback()
		"result":
			_build_result()
		"confirm_quit":
			_build_confirm()


# ------------------------------------------------------------ question

## 지금 문제가 판에서 몇 번째인지(0부터). Q7: 틀린 문제 바로 뒤에 "한 번 더"가 끼어들 수 있어,
## 앞에 지나간 한 번 더 문제는 번호에서 뺀다.
## 1~2학년(학년군 1)이 틀렸고 "왜 아닐까요" 줄이 있으면 해설을 접는다
static func fold_explanation(ok: bool, has_why: bool) -> bool:
	return not ok and has_why and Game.has_profile() and Game.band() == 1


## 피드백 아래 한 줄. 맞히면 얻은 것(0인 것은 빼고), 틀리면 다음에 할 일.
static func feedback_gain(r: Dictionary, ok: bool) -> String:
	if ok:
		var parts: Array = ["EXP +%d" % int(r.get("exp", 0))]
		if int(r.get("coins", 0)) > 0:
			parts.append("코인 +%d" % int(r.get("coins", 0)))
		return " · ".join(parts)
	if bool(r.get("retry_next", false)):
		if String(r.get("retry_kind", "similar")) == "topic":
			return "같은 주제 문제가 바로 한 번 더 나와요. 해설을 읽고 풀어 봐요."
		return "비슷한 문제가 바로 한 번 더 나와요. 해설을 읽고 풀어 봐요."
	return "해설을 읽어 봐요."


static func progress_pos(s: Dictionary) -> int:
	var idx := int(s.get("index", 0))
	var qs: Array = s.get("questions", [])
	var pos := idx
	for i in mini(idx, qs.size()):
		if bool((qs[i] as Dictionary).get("extra", false)):
			pos -= 1
	return pos


func _progress_row() -> HBoxContainer:
	var row := UiTheme.hbox(10)
	var s: Dictionary = Learning.session
	var total: int = int(s.get("base_count", s.get("questions", []).size()))
	var idx := progress_pos(s)
	# Q2: "한 번 더" 문제는 점에 넣지 않고 따로 표시한다
	if bool(_q.get("extra", false)):
		row.add_child(UiTheme.pill("한 번 더 연습", "success"))
		row.add_child(UiTheme.spacer())
		row.add_child(UiTheme.label("판 성적에는 들어가지 않아요", -4, "ink_soft"))
		return row
	var dots := ""
	for i in total:
		dots += "●" if i < idx else ("◉" if i == idx else "○")
	var dl := UiTheme.label(dots, 4, "primary", "bold")
	dl.add_theme_color_override("font_color", _color if not Settings.high_contrast else UiTheme.c("accent"))
	row.add_child(dl)
	row.add_child(UiTheme.label("%d / %d번" % [mini(idx + 1, total), total], -2, "ink_soft"))
	if bool(_q.get("review", false)):
		var rp := UiTheme.pill("복습", "warn")
		rp.name = "ReviewPill"
		row.add_child(rp)
	row.add_child(UiTheme.spacer())
	var diff := int(_q.get("difficulty", 1)) if not _q.is_empty() else 1
	row.add_child(UiTheme.label("어려움 %d단계" % clampi(diff, 1, 3), -2, "ink_soft", "bold"))   # Q7: ★는 별(보상)에만 쓴다
	return row


func _build_question() -> void:
	_q = Learning.current_question()
	_card = null
	if _q.is_empty():
		_finish()
		return
	body.add_child(_progress_row())
	_card = QuizCard.new()
	_card.suggest_hint = _suggest_hint
	_card.setup(_q, _color)
	_card.submitted.connect(_on_card_submitted)
	body.add_child(_card)


func _submit() -> void:
	if is_instance_valid(_card):
		_card.submit()


## 화면 숫자판 한 칸 누르기(테스트가 쓴다).
func _pad_key(k: String) -> void:
	if is_instance_valid(_card):
		_card.pad_key(k)


func _on_card_submitted(answer, hints_shown: int, ms: int) -> void:
	if _phase != "question":
		return
	_last_result = Learning.submit(answer, hints_shown, ms)
	_suggest_hint = bool(_last_result.get("suggest_hint", false))
	_phase = "feedback"
	if _last_result.get("correct", false):
		Audio.play_correct(int(_last_result.get("streak", 0)))
	else:
		Audio.play_sfx("wrong")
	rebuild()


# ------------------------------------------------------------ feedback

func _build_feedback() -> void:
	var r := _last_result
	var ok := bool(r.get("correct", false))
	body.add_child(_progress_row())
	var card := PanelContainer.new()
	var col := UiTheme.c("success") if ok else UiTheme.c("warn")
	card.add_theme_stylebox_override("panel", UiTheme.box(UiTheme.c("bg"), col, 18, 6, 20))
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(card)
	# Q7(재검토): 글자 아주 크게·긴 해설에서도 "다음 문제" 단추가 창 안에 남게, 카드 안은 스크롤
	var sc := ScrollContainer.new()
	sc.name = "FeedbackScroll"
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	card.add_child(sc)
	var v := UiTheme.vbox(12)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(v)
	# Q1: 제목은 한 줄(예전에는 "정답!" 뒤에 "정답이에요!"처럼 같은 말이 두 번 나왔다)
	var head := UiTheme.title(String(r.get("message", "정답!" if ok else "아깝다!")), 40)
	head.name = "FeedbackHead"
	head.add_theme_color_override("font_color", col)
	v.add_child(head)
	var q: Dictionary = r.get("question", {})
	var p := UiTheme.label(String(q.get("prompt", "")), 0, "ink_soft")
	p.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(p)
	# Q1: 내 답과 정답을 나란히(보기 카드를 다시 그림)
	v.add_child(AnswerCompare.make(q, r.get("given"), ok, String(r.get("answer_text", ""))))
	var why := AnswerCompare.why_wrong_label(q, r.get("given"), ok)
	if why != null:
		v.add_child(why)
	if String(r.get("explanation", "")) != "":
		var ex := UiTheme.label("해설: %s" % r["explanation"], 2, "ink")
		ex.name = "Explanation"
		ex.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		v.add_child(ex)
		# Q7(재검토 2회차): 1~2학년은 "왜 아닐까요" 한 줄만 먼저 보여 읽을 글을 줄이고, 해설은 단추로 펼친다
		if fold_explanation(ok, why != null):
			ex.visible = false
			var more := UiTheme.ghost_button("해설 더 보기", Callable(), -2)
			more.name = "MoreExplanation"
			more.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
			more.pressed.connect(func():
				ex.visible = true
				more.queue_free())
			v.add_child(more)
	var gain := feedback_gain(r, ok)
	v.add_child(UiTheme.label(gain, -2, "ink_soft"))
	if r.get("promoted", false):
		v.add_child(UiTheme.label("잘하고 있어요! 다음 문제부터 조금 더 어려워져요.", -2, "success", "bold"))
	elif r.get("demoted", false):
		v.add_child(UiTheme.label("조금 쉬운 문제로 연습해 볼게요.", -2, "primary", "bold"))
	# Q1: 교육과정 표시는 아이 화면에서 뺐다(보호자용 학습 기록에 있음)
	var row := UiTheme.hbox(12)
	body.add_child(row)
	row.add_child(UiTheme.spacer())
	var last := Learning.is_finished()
	var label := "다음 문제"
	if last:
		label = "한 번 더 연습" if Learning.extra_pending() else "결과 보기"
	var nb := UiTheme.color_button(label, _color, _next, 2)
	nb.custom_minimum_size = Vector2(220, 64)
	row.add_child(nb)


func _next() -> void:
	if Learning.is_finished():
		# Q2: 판에서 틀린 문제가 있으면 결과 전에 같은 주제의 다른 문제 하나
		if not Learning.add_extra_if_needed():
			_finish()
			return
	_phase = "question"
	rebuild()


func _finish() -> void:
	_summary = Learning.finish_session()
	_phase = "result"
	EventBus.toast_hold.emit(false)
	if not body.get_children().is_empty():
		rebuild()
	else:
		_build_result()


# ------------------------------------------------------------ result

func _build_result() -> void:
	var s := _summary
	var total := int(s.get("total", 0))
	var correct := int(s.get("correct", 0))
	var center := CenterContainer.new()
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(center)
	var v := UiTheme.vbox(12)
	v.custom_minimum_size = Vector2(700, 0)
	center.add_child(v)
	var head := UiTheme.title("%d문제 중 %d개 맞혔어요!" % [total, correct], 44)
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(head)
	# Q7(재검토): 별 그림은 "이번 판" 성적(3/4면 별 2개). 주제에 모은 별은 그 아래 작은 줄로 따로.
	var rc := UiTheme.label("이번 판", -2, "ink_soft", "bold")
	rc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(rc)
	v.add_child(result_stars(round_stars(correct, total)))
	var ts := UiTheme.label("이 주제에서 모은 별 %d/3" % clampi(int(s.get("stars", 0)), 0, 3), -2, "ink_soft")
	ts.name = "TopicStars"
	ts.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(ts)
	# X4: 보상·소식을 칩으로(경험치·코인 그림, 만점·새 별·새 도감 카드)
	var chips := GameCard.rewards(int(s.get("bonus_exp", 0)), int(s.get("bonus_coins", 0)))
	chips.alignment = FlowContainer.ALIGNMENT_CENTER
	# 칩 위 그림 색: 고대비에서는 칩 글자색(진한 색)으로, 보통 화면에서는 밝은 노랑
	var art_c := UiTheme.c("primary_ink") if Settings.high_contrast else Color("#ffd54f")
	if s.get("perfect", false):
		chips.add_child(GameCard.chip("만점! 보너스 코인", "trophy", "warn", art_c))
	if s.get("new_star", false):
		chips.add_child(GameCard.chip("새 별! 시설 복구에 한 걸음", "exp", "good", art_c))
	if int(s.get("review_ok", 0)) > 0:
		chips.add_child(GameCard.chip("복습 성공 %d개" % int(s["review_ok"]), "exp", "good", art_c))
	if s.get("new_codex", false):
		chips.add_child(GameCard.chip("지식 도감 새 카드", "quest_story", "info", art_c))
	v.add_child(chips)
	# Q1: 다음 별까지 남은 조건(조건마다 막대). 별은 이 주제에서 맞힌 문제를 모아 받는다.
	v.add_child(next_star_box(String(s.get("topic", ""))))
	var lvl := int(s.get("level", 1))
	# 1단계일 때는 "다음엔 1단계 문제도"가 뜻이 없어 2단계부터만 보인다(재검토 3회차)
	if lvl >= 2:
		var lv := UiTheme.label("다음엔 %d단계 문제도 나와요" % clampi(lvl, 1, 3), -2, "ink_soft")
		lv.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(lv)
	var row := UiTheme.hbox(16)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(row)
	row.add_child(UiTheme.color_button("한 번 더", _color, _again, 2))
	row.add_child(UiTheme.ghost_button("시설로 돌아가기", close, 2))
	Audio.play_sfx("levelup" if s.get("perfect", false) else "coin")


## Q7(재검토): 이번 판 별. 다 맞히면 3, 3/4 이상 2, 절반 이상 1.
static func round_stars(correct: int, total: int) -> int:
	if total <= 0:
		return 0
	var r := float(correct) / float(total)
	return 3 if r >= 1.0 else (2 if r >= 0.75 else (1 if r >= 0.5 else 0))


## Q1: 이 주제의 다음 별까지 남은 조건. 별 3개면 "별을 다 모았어요".
static func next_star_box(topic_id: String) -> VBoxContainer:
	var box := UiTheme.vbox(6)
	box.name = "NextStar"
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	var prog: Dictionary = Game.topic_progress(topic_id) if Game.has_profile() and topic_id != "" else {}
	var needs := StarRules.next_star_needs(prog)
	if needs.is_empty():
		var done := UiTheme.label("이 주제의 별을 다 모았어요!", 0, "success", "bold")
		done.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		box.add_child(done)
		return box
	var t := UiTheme.label("다음 별까지", 0, "ink", "bold")
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(t)
	# Q7: 막대 시작점을 맞추려고 2칸 격자(막대 | 글)
	var grid := GridContainer.new()
	grid.name = "NextStarGrid"
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 6)
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	box.add_child(grid)
	for n in needs:
		var have := int(n["have"])
		var need := int(n["need"])
		var left := maxi(0, need - have)
		var what := "맞힌 문제"
		if String(n["kind"]) == "d2":
			what = "2단계 이상 문제 맞히기"
		elif String(n["kind"]) == "d3":
			what = "3단계 문제 맞히기"
		var bar := UiTheme.progress(mini(have, need), need)
		bar.custom_minimum_size = Vector2(260, 16)
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		grid.add_child(bar)
		var l := UiTheme.label("%s %d/%d" % [what, mini(have, need), need] + ("" if left == 0 else " · %d개 더" % left), -2, "ink")
		l.autowrap_mode = TextServer.AUTOWRAP_OFF   # Q7(재검토): 가로 상자 안 긴 글이 한 글자 폭으로 무너지지 않게
		grid.add_child(l)
	return box


## Y4: 결과 별 세 개(얻은 별은 채운 노란 별, 못 얻은 별은 빈 별). 글 "★★☆"는 말풍선 도움말에.
## 움직임 줄이기가 꺼져 있으면 하나씩 나타난다.
static func result_stars(n: int, total: int = 3, px: int = 76) -> HBoxContainer:
	var row := UiTheme.hbox(14)
	row.name = "ResultStars"
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.tooltip_text = UiTheme.stars_text(n, total)
	row.set_meta("stars", n)
	var on_c := UiTheme.c("accent") if not Settings.high_contrast else UiTheme.c("primary")
	var off_c := UiTheme.c("border")
	for i in total:
		var got := i < n
		var spx := px if i == 1 else int(px * 0.82)   # 가운데 별을 조금 크게
		var tr := UiTheme.icon_rect("star_fill" if got else "star", spx, "ink")
		tr.texture = UiIcons.texture("star_fill" if got else "star", spx, on_c if got else off_c)
		tr.name = "Star%d_%s" % [i, "on" if got else "off"]
		tr.size_flags_vertical = Control.SIZE_SHRINK_END
		if not Settings.reduce_motion:
			tr.modulate.a = 0.0
			var tw := tr.create_tween()
			tw.tween_interval(0.15 + i * 0.25)
			tw.tween_property(tr, "modulate:a", 1.0, 0.2)
		row.add_child(tr)
	return row


func _again() -> void:
	_summary = {}
	_suggest_hint = false
	Learning.start_session(facility_id, topic_id)
	_phase = "question"
	rebuild()


func _build_confirm() -> void:
	var center := CenterContainer.new()
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(center)
	var v := UiTheme.vbox(14)
	center.add_child(v)
	var l := UiTheme.title("여기서 그만할까요?", 40)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(l)
	v.add_child(UiTheme.label("지금까지 푼 문제와 받은 EXP·코인은 저장돼요. 보너스는 끝까지 풀어야 받아요.", 0, "ink_soft"))
	var row := UiTheme.hbox(16)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(row)
	row.add_child(UiTheme.button("계속 풀기", func():
		_phase = "question"
		rebuild()))
	row.add_child(UiTheme.ghost_button("그만하기", close))
