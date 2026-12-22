class_name BossCard
extends ModalPanel
## 보스 특별 문제 카드 (T-A3-01·02, docs/adventure/01 §7.4). 보스가 지쳐 내려앉으면 뜬다(제목은 보스 이름, A5).
## 문제 한 장은 QuizCard(학습 세션과 같은 화면), 채점·기록·보상은 Adventure.boss_answer → Learning.submit_one.
## 맞힘 → 안개 1칸이 걷힘. 틀림 → 정답과 해설, 칸은 그대로(다시 차지 않음). 같은 칸에서 4번째로 틀리면 미미가 정답을 읽어 주고 칸이 걷힌다.
## 마지막 칸은 "마지막 큰 문제". 시간 제한이 없고, 닫기 버튼 대신 "계속" 하나로 끝낸다.

signal resolved(outcome: String)

var phase := "question"     # question | result | done
var quiz: QuizCard
var last: Dictionary = {}
var _p: Dictionary = {}
var _color := Color("#8d86ad")


func _ready() -> void:
	closable = false
	panel_size = Vector2(1060, 620)
	accent = _color
	_p = Adventure.boss_question()
	title_text = "마지막 큰 문제!" if bool(_p.get("final", false)) else Adventure.boss_name() + "의 특별 문제"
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
		body.add_child(UiTheme.label("지금은 낼 문제가 없어요. 잠깐 쉬었다가 다시 해요!", 2, "ink", "bold"))
		var row := UiTheme.hbox(12)
		row.add_child(UiTheme.spacer())
		row.add_child(UiTheme.color_button("알겠어요", _color, func(): _finish("none"), 2))
		body.add_child(row)
		return
	var notes := PackedStringArray()
	if bool(_p.get("final", false)):
		notes.append("이것만 맞히면 안개가 모두 걷혀요.")
	if bool(_p.get("easier", false)):
		notes.append("조금 쉬운 문제로 바꿨어요.")
	if int(_p.get("hints_open", 0)) > 0:
		notes.append("힌트를 열어 뒀어요.")
	if not notes.is_empty():
		body.add_child(UiTheme.label(" ".join(notes), -2, "primary", "bold"))
	quiz = QuizCard.new()
	quiz.hints_open = int(_p.get("hints_open", 0))
	quiz.setup(_p["q"], _color)
	quiz.submitted.connect(_on_submitted)
	body.add_child(quiz)


func _on_submitted(answer, hints_shown: int, ms: int) -> void:
	if phase != "question":
		return
	last = Adventure.boss_answer(answer, hints_shown, ms)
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
	var good := outcome in ["cleared", "won"] and bool(r.get("correct", false))
	var helped := bool(r.get("reveal", false))
	var card := PanelContainer.new()
	var col := UiTheme.c("success") if (good or helped) else UiTheme.c("warn")
	card.add_theme_stylebox_override("panel", UiTheme.box(UiTheme.c("bg"), col, 18, 6, 20))
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(card)
	var v := UiTheme.vbox(10)
	card.add_child(v)
	var head_text := "안개가 한 칸 걷혔어요!"
	if outcome == "won" and good:
		head_text = "마지막 안개까지 걷혔어요!"
	elif helped:
		head_text = "미미가 알려 줄게요"
	elif not good:
		head_text = "괜찮아요, 같이 알아봐요"
	var head := UiTheme.title(head_text, 38)
	head.add_theme_color_override("font_color", col)
	v.add_child(head)
	if good:
		v.add_child(UiTheme.label(String(r.get("message", "")), 2, "ink", "bold"))
	var q: Dictionary = r.get("question", {})
	v.add_child(UiTheme.label("문제: %s" % q.get("prompt", ""), -2, "ink_soft"))
	v.add_child(UiTheme.label("정답: %s" % r.get("answer_text", ""), 4, "ink", "bold"))
	var why := AnswerCompare.why_wrong_label(q, r.get("given"), good)
	if why != null:
		v.add_child(why)
	if String(r.get("explanation", "")) != "":
		v.add_child(UiTheme.label("해설: %s" % r["explanation"], 0, "ink"))
	var left := int(r.get("total", 0)) - int(r.get("cleared", 0))
	if good:
		v.add_child(UiTheme.label("EXP +%d · 코인 +%d" % [int(r.get("exp", 0)), int(r.get("coins", 0))], -2, "ink_soft"))
	elif helped:
		v.add_child(UiTheme.label("미미가 도와서 안개 한 칸이 걷혔어요.", 0, "success", "bold"))
	else:
		v.add_child(UiTheme.label("틀려도 걷힌 안개는 다시 끼지 않아요. 하트·코인도 그대로예요.", -2, "ink_soft"))
		var st: Dictionary = Adventure.boss
		var w := int(st.get("wrong_on_cell", 0))
		if w + 1 >= BossRules.HELP_AFTER:
			v.add_child(UiTheme.label("다음엔 미미가 꼭 도와줄게요.", -2, "primary", "bold"))
		elif w + 1 >= BossRules.EASIER_AFTER:
			v.add_child(UiTheme.label("다음엔 조금 쉬운 문제를 낼게요.", -2, "primary", "bold"))
		elif w + 1 >= BossRules.HINT_AFTER:
			v.add_child(UiTheme.label("다음 문제는 힌트를 열어 둘게요.", -2, "primary", "bold"))
	if left > 0:
		v.add_child(UiTheme.label("남은 안개 %d칸" % left, 0, "ink", "bold"))
	var row := UiTheme.hbox(12)
	body.add_child(row)
	row.add_child(UiTheme.spacer())
	var b := UiTheme.color_button("고마워요" if helped else "계속", _color, func(): _finish(outcome), 2)
	b.custom_minimum_size = Vector2(220, 64)
	row.add_child(b)
	if Tts.active() or helped:
		Tts.speak("정답은 %s. %s" % [r.get("answer_text", ""), r.get("explanation", "")])


func _finish(outcome: String) -> void:
	if phase == "done":
		return
	phase = "done"
	resolved.emit(outcome)
	close()


## 테스트·봇: 지금 문제에 이 값으로 답한다
func answer_with(value) -> void:
	if phase != "question" or quiz == null:
		return
	quiz.set_answer(value)
	quiz.submit()


## 테스트·봇: 결과 화면에서 "계속"
func confirm() -> void:
	if phase == "result":
		_finish(String(last.get("outcome", "")))
