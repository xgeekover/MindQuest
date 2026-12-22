class_name EncounterCard
extends ModalPanel
## 흐림이 문제 카드 (T-A2-04, docs/adventure/01 §7). 세상이 멈춘 동안 뜨는 작은 문제 창.
## 문제 한 장은 QuizCard(학습 세션과 같은 화면), 채점·기록·보상은 Adventure → Learning.submit_one.
## 결과: 맞힘 → 반짝이·빛 조각 3. 틀림 → 정답과 해설, "다시 도전"(같은 주제 새 문제) 또는 "지나가기".
## 큰 흐림이(문지기)는 "다시 도전"만 있고, 결국 미미가 정답을 알려 주며 길을 연다.
## 닫기 버튼이 없다: 흐림이는 반짝이가 되거나(맞힘·문지기 도움) 지나가기로 끝난다. 틀려도 잃는 것은 없다(CP-11).

signal resolved(enemy_id: String, status: String)
## X8: 블록 친구 힌트를 썼다(섬이 구역마다 한 번으로 센다).
signal friend_hint_used

var enemy_id := ""
var role := EncounterRules.NORMAL
var phase := "question"     # question | result | done
var quiz: QuizCard
var last: Dictionary = {}
var _p: Dictionary = {}
var _color := Color("#7a6fd6")
## X8: 블록 친구 힌트 단추를 보일지(섬이 정한다: 친구가 있고, 설정이 켜져 있고, 이 구역에서 아직 안 썼을 때)
var friend_hint_ok := false
var friend_btn: Button


func _init(id: String = "", role_: String = EncounterRules.NORMAL) -> void:
	enemy_id = id
	role = role_


func _ready() -> void:
	closable = false
	panel_size = Vector2(1060, 620)
	accent = _color
	title_text = "큰 흐림이가 길을 막고 있어요" if role == EncounterRules.GATE else "흐림이를 만났어요!"
	_p = Adventure.next_question(enemy_id)
	Audio.push_scene("quiz", self)   # 문제 카드가 떠 있는 동안 퀴즈·공부 곡(W1)
	super._ready()


func _build() -> void:
	match phase:
		"question":
			_build_question()
		"result":
			_build_result()


func _build_question() -> void:
	if _p.is_empty():
		# 낼 문제가 없으면(드묾) 흐림이를 그냥 친구로 만들지 않고 지나가기와 같게 끝낸다
		body.add_child(UiTheme.label("지금은 낼 문제가 없어요. 다음에 다시 만나요!", 2, "ink", "bold"))
		var row := UiTheme.hbox(12)
		row.add_child(UiTheme.spacer())
		row.add_child(UiTheme.color_button("알겠어요", _color, _finish, 2))
		body.add_child(row)
		return
	var notes := PackedStringArray()
	if bool(_p.get("feather", false)):
		notes.append("힌트 깃털로 보기 하나를 지웠어요." if int(_p.get("removed_choice", -1)) >= 0 else "힌트 깃털로 힌트를 하나 열어 뒀어요.")
	if bool(_p.get("easier", false)):
		notes.append("조금 쉬운 문제로 바꿨어요.")
	elif int(_p.get("hints_open", 0)) > 0 and not bool(_p.get("feather", false)):
		notes.append("힌트를 열어 뒀어요.")
	if not notes.is_empty():
		body.add_child(UiTheme.label(" ".join(notes), -2, "primary", "bold"))
	quiz = QuizCard.new()
	quiz.hints_open = int(_p.get("hints_open", 0))
	quiz.removed_choice = int(_p.get("removed_choice", -1))
	quiz.setup(_p["q"], _color)
	quiz.submitted.connect(_on_submitted)
	body.add_child(quiz)
	if friend_hint_ok and (quiz.wrong_choices_left().size() > 1 or quiz.hints_left() > 0) and quiz.hint_btn:
		# 힌트 보기 옆에 둔다(문제 카드 높이가 늘지 않게)
		friend_btn = UiTheme.ghost_button("친구 힌트 (이 구역 한 번)", use_friend_hint)
		friend_btn.tooltip_text = "블록 친구가 틀린 보기를 지우거나 힌트를 열어 줘요. 힌트 하나를 쓴 것으로 세요."
		var row := quiz.hint_btn.get_parent()
		row.add_child(friend_btn)
		row.move_child(friend_btn, quiz.hint_btn.get_index() + 1)


## X8: 블록 친구 힌트. 보기 문제면 틀린 보기 하나를 지우고(남은 보기가 둘 이상일 때), 아니면 힌트 하나를 연다.
## 힌트를 하나 쓴 것으로 센다. 썼으면 true.
func use_friend_hint() -> bool:
	if not friend_hint_ok or quiz == null or phase != "question":
		return false
	var wrong := quiz.wrong_choices_left()
	var used := false
	if wrong.size() > 1:
		used = quiz.remove_choice(int(wrong[randi() % wrong.size()]))
		if used:
			quiz.extra_hints += 1    # 힌트 하나를 쓴 것으로 센다(힌트 목록 번호는 그대로)
	elif quiz.hints_left() > 0:
		quiz.show_hint()
		used = true
	if not used:
		return false
	friend_hint_ok = false
	if friend_btn:
		friend_btn.text = "친구가 도와줬어요"
		friend_btn.disabled = true
	Audio.play_sfx("pop")
	friend_hint_used.emit()
	return true


func _on_submitted(answer, hints_shown: int, ms: int) -> void:
	if phase != "question":
		return
	last = Adventure.answer(enemy_id, answer, hints_shown, ms)
	if last.is_empty():
		return
	phase = "result"
	if bool(last.get("correct", false)):
		Audio.play_correct(int(last.get("streak", 0)))
	else:
		Audio.play_sfx("wrong")
	rebuild()


func _build_result() -> void:
	var r := last
	var outcome := String(r.get("outcome", ""))
	var ok := outcome == "friend"
	var helped := outcome == "helped_open"
	var card := PanelContainer.new()
	var col := UiTheme.c("success") if (ok or helped) else UiTheme.c("warn")
	card.add_theme_stylebox_override("panel", UiTheme.box(UiTheme.c("bg"), col, 18, 6, 20))
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(card)
	var v := UiTheme.vbox(10)
	card.add_child(v)
	var head_text := "반짝! 흐림이가 반짝이가 됐어요"
	if helped:
		head_text = "미미가 알려 줄게요"
	elif not ok:
		head_text = "괜찮아요, 같이 알아봐요"
	var head := UiTheme.title(head_text, 38)
	head.add_theme_color_override("font_color", col)
	# Q5: 카드 안 흐림이 그림. 맞히면 반짝이로 바뀐다.
	var head_row := UiTheme.hbox(14)
	var foe := EncounterFoe.new(false)
	head_row.add_child(foe)
	head.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head_row.add_child(head)
	v.add_child(head_row)
	if ok:
		foe.morph_to_friend.call_deferred()
		v.add_child(UiTheme.label(String(r.get("message", "")), 2, "ink", "bold"))
	var q: Dictionary = r.get("question", {})
	var pr := UiTheme.label(String(q.get("prompt", "")), -2, "ink_soft")
	pr.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(pr)
	# Q1: 내 답과 정답을 나란히
	v.add_child(AnswerCompare.make(q, r.get("given"), ok, String(r.get("answer_text", ""))))
	var why := AnswerCompare.why_wrong_label(q, r.get("given"), ok)
	if why != null:
		v.add_child(why)
	if String(r.get("explanation", "")) != "":
		var ex := UiTheme.label("해설: %s" % r["explanation"], 0, "ink")
		ex.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		v.add_child(ex)
	if ok:
		v.add_child(UiTheme.label("EXP +%d · 코인 +%d · 빛 조각 +%d" % [int(r.get("exp", 0)), int(r.get("coins", 0)), int(r.get("shards", 0))], -2, "ink_soft"))
	elif helped:
		v.add_child(UiTheme.label("큰 흐림이가 고마워하며 길을 열어 줬어요. 빛 조각 +%d" % int(r.get("shards", 0)), 0, "success", "bold"))
	else:
		v.add_child(UiTheme.label("틀려도 하트·코인·빛 조각은 그대로예요.", -2, "ink_soft"))
		if role == EncounterRules.GATE:
			var st: Dictionary = Adventure.run.enemies.get(enemy_id, {}) if Adventure.has_run() else {}
			var w := int(st.get("wrong", 0))
			if w + 1 >= EncounterRules.GATE_EASIER_AFTER:
				v.add_child(UiTheme.label("다음엔 조금 쉬운 문제를 낼게요.", -2, "primary", "bold"))
			elif w + 1 >= EncounterRules.GATE_HINT_AFTER:
				v.add_child(UiTheme.label("다음 문제는 힌트를 열어 둘게요.", -2, "primary", "bold"))
	var row := UiTheme.hbox(12)
	body.add_child(row)
	row.add_child(UiTheme.spacer())
	if ok or helped:
		var b := UiTheme.color_button("고마워요" if helped else "좋아요", _color, _finish, 2)
		b.custom_minimum_size = Vector2(220, 64)
		row.add_child(b)
	else:
		var choices: Array = r.get("choices", [])
		if "pass" in choices:
			var pb := UiTheme.ghost_button("지나가기", choose_pass, 2)
			pb.custom_minimum_size = Vector2(200, 64)
			row.add_child(pb)
		if "retry" in choices:
			var rb := UiTheme.color_button("다시 도전", _color, choose_retry, 2)
			rb.custom_minimum_size = Vector2(220, 64)
			row.add_child(rb)
	if Tts.active() or helped:
		Tts.speak("정답은 %s. %s" % [r.get("answer_text", ""), r.get("explanation", "")])


## 다시 도전: 같은 주제의 새 문제(두 번째부터 힌트가 열려 있음)
func choose_retry() -> void:
	if phase != "result":
		return
	_p = Adventure.next_question(enemy_id)
	phase = "question"
	rebuild()


## 지나가기(보통 흐림이만)
func choose_pass() -> void:
	if phase != "result" or role == EncounterRules.GATE:
		return
	if Adventure.pass_enemy(enemy_id):
		_finish()


func _finish() -> void:
	if phase == "done":
		return
	phase = "done"
	var st := ""
	if Adventure.has_run() and Adventure.run.enemies.has(enemy_id):
		st = String(Adventure.run.enemies[enemy_id]["status"])
	resolved.emit(enemy_id, st)
	close()


## 테스트·봇: 지금 문제에 이 값으로 답한다
func answer_with(value) -> void:
	if phase != "question" or quiz == null:
		return
	quiz.set_answer(value)
	quiz.submit()


## 테스트·봇: 결과 화면에서 끝내기(맞힘·문지기 도움)
func confirm() -> void:
	if phase == "result" and String(last.get("outcome", "")) in ["friend", "helped_open"]:
		_finish()
