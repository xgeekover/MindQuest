extends "res://tests/test_case.gd"
## Q7(재검토 2회차) 수정: 바로 다시 풀기 짝, 피드백 한 줄, 긴 보기 너비, 1~2학년 해설 접기, 퀴즈 중 알림 모으기.

var tree: SceneTree


func before_all() -> void:
	tree = Engine.get_main_loop()


func _rng(seed: int) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = seed
	return r


func test_same_skill_keeps_carry() -> void:
	ok(MathGenerator.same_skill({"prompt": "9 + 8 = ?"}, {"prompt": "7 + 6 = ?"}), "둘 다 10을 넘는 한 자리 덧셈")
	ok(not MathGenerator.same_skill({"prompt": "9 + 8 = ?"}, {"prompt": "8 + 2 = ?"}), "8 + 2 = 10은 10을 넘지 않음")
	ok(MathGenerator.same_skill({"prompt": "47 + 15 = ?"}, {"prompt": "28 + 34 = ?"}), "받아올림 있음끼리")
	ok(not MathGenerator.same_skill({"prompt": "47 + 15 = ?"}, {"prompt": "42 + 15 = ?"}), "받아올림 있음/없음")
	ok(MathGenerator.same_skill({"prompt": "52 - 17 = ?"}, {"prompt": "63 - 28 = ?"}), "받아내림 있음끼리")
	ok(not MathGenerator.same_skill({"prompt": "52 - 17 = ?"}, {"prompt": "58 - 17 = ?"}), "받아내림 있음/없음")
	ok(MathGenerator.same_skill({"prompt": "3 × 4 = ?"}, {"prompt": "5 × 2 = ?"}), "덧셈·뺄셈 꼴이 아니면 따지지 않음")
	eq(MathGenerator.answer_text({"type": "choice", "choices": ["2", "7"], "answer": 1}), "7")
	eq(MathGenerator.answer_text({"type": "number", "answer": 12}), "12")


func test_ten_making_explanation() -> void:
	var t := MathGenerator.addsub_steps(9, 8, true, 17)
	ok(t.contains("10이 돼요"), "10 만들기: %s" % t)
	ok(t.contains("1을 더하면") and t.contains("7을 10에"), t)
	ok(MathGenerator.addsub_steps(8, 2, true, 10).contains("이어"), "합이 10이면 이어 세기")


func test_feedback_gain_hides_zero_coins() -> void:
	eq(QuizPanel.feedback_gain({"exp": 5, "coins": 0}, true), "EXP +5", "코인 0은 안 보임")
	eq(QuizPanel.feedback_gain({"exp": 5, "coins": 3}, true), "EXP +5 · 코인 +3")
	ok(QuizPanel.feedback_gain({"retry_next": true, "retry_kind": "topic"}, false).begins_with("같은 주제"), "짝이 없으면 같은 주제라고 말함")
	ok(QuizPanel.feedback_gain({"retry_next": true, "retry_kind": "similar"}, false).begins_with("비슷한"), "짝이 있으면 비슷한 문제")
	eq(QuizPanel.feedback_gain({}, false), "해설을 읽어 봐요.")


func test_similarity_prefers_same_knowledge() -> void:
	var miss := {"id": "a", "type": "choice", "prompt": "신라의 수도였던 도시는?", "choices": ["경주", "부여", "공주"], "answer": 0}
	var same := {"id": "b", "type": "choice", "prompt": "불국사와 첨성대가 있는 신라의 수도는?", "choices": ["경주", "서울", "개성"], "answer": 0}
	var other := {"id": "c", "type": "choice", "prompt": "조선 왕이 살던 궁궐은?", "choices": ["경복궁", "불국사", "석굴암"], "answer": 0}
	ok(QuestionPicker.similarity(miss, same) > QuestionPicker.similarity(miss, other), "같은 지식이 더 비슷함")
	eq(String(QuestionPicker.most_similar(miss, [other, same], {}).get("id", "")), "b")
	eq(QuestionPicker.most_similar(miss, [other, same], {"b": true}).is_empty(), true, "이미 낸 문항·낮은 점수는 고르지 않음")
	ok(QuestionPicker.similarity({"prompt": "[지문] 가나다라"}, {"prompt": "[지문] 마바사아"}) == 0.0, "대괄호 지문 표시는 안 셈")


func test_chip_width() -> void:
	eq(AnswerCompare.chip_width("경주"), 180)
	eq(AnswerCompare.chip_width("우리 학교에는 운동"), 360)
	eq(AnswerCompare.chip_width("운동장에서 노는 것이 좋다고 생각한다."), 560)


func test_long_choices_one_per_row() -> void:
	var card := QuizCard.new().setup({"id": "x", "type": "choice", "prompt": "바른 문장은?", "choices": ["우리 학교에는 운동장이 있다.", "운동장에서 노는 것이 좋다고 생각한다.", "나는 2015년에 태어났다."], "answer": 0, "difficulty": 1}, Color.BLUE)
	tree.root.add_child(card)
	await tree.process_frame
	var g := card.find_child("Choices", true, false) as GridContainer
	ok(g != null and g.columns == 1, "긴 보기 셋은 한 줄에 하나")
	card.queue_free()
	var card2 := QuizCard.new().setup({"id": "y", "type": "choice", "prompt": "?", "choices": ["가", "나", "다"], "answer": 0, "difficulty": 1}, Color.BLUE)
	tree.root.add_child(card2)
	await tree.process_frame
	var g2 := card2.find_child("Choices", true, false) as GridContainer
	ok(g2 != null and g2.columns == 3, "짧은 보기 셋은 한 줄에 셋")
	card2.queue_free()


func test_toast_hold_during_quiz() -> void:
	var tl := ToastLayer.new()
	var holder := Control.new()
	holder.size = Vector2(1280, 720)
	tree.root.add_child(holder)
	holder.add_child(tl)
	await tree.process_frame
	var box: Control = tl.get_child(0)
	EventBus.toast_hold.emit(true)
	EventBus.toast.emit("새 도감 카드", "codex")
	await tree.process_frame
	eq(box.get_child_count(), 0, "퀴즈 중에는 알림을 모아 둠")
	eq(tl.pending_count(), 1)
	EventBus.toast.emit("저장하지 못했어요", "warn")
	await tree.process_frame
	eq(box.get_child_count(), 1, "경고는 바로 보임")
	EventBus.toast_hold.emit(false)
	await tree.process_frame
	ok(tl.pending_count() <= 1, "풀면 차례대로 보임")
	holder.queue_free()
	await tree.process_frame


## 재검토 3회차: 한 자리 계산의 보기 이유에 "십의 자리"가 나오지 않는다
func test_single_digit_reasons_no_tens() -> void:
	var rng := _rng(9)
	for i in 300:
		var q: Dictionary = MathGenerator.generate("m1_addsub", 1, rng)
		for k in q.get("why_wrong", {}):
			ok(not String(q["why_wrong"][k]).contains("십의 자리"), "%s: %s" % [q["prompt"], q["why_wrong"][k]])


## 재검토 3회차: "내 답·정답"은 그 보기 안에 작은 글로
func test_answer_chip_captions() -> void:
	var q := {"type": "choice", "choices": ["옷", "학용품", "음식"], "answer": 1}
	var a := AnswerCompare.make(q, 2, false, "학용품")
	tree.root.add_child(a)
	await tree.process_frame
	var caps := []
	for c in a.find_children("ChipCaption", "Label", true, false):
		caps.append((c as Label).text)
	caps.sort()
	eq(caps, ["내 답", "정답"], "고른 보기와 정답 보기에만")
	a.queue_free()
