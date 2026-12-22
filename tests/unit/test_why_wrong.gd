extends "res://tests/test_case.gd"
## Q3b(PLAN_Q): 보기별 "왜 아닌지"(why_wrong). 열쇠는 섞기 전 원래 번호(0부터), 정답 번호에는 없다.
## 화면은 섞인 위치로 고른 답을 perm으로 되돌려 그 문장을 보여 준다.

const Metrics := preload("res://tests/fixtures/content_metrics.gd")

const Q := {"id": "ww_t", "type": "choice", "prompt": "가을에 익는 것은?", "choices": ["감", "딸기", "수박"], "answer": 0,
	"explanation": "감은 가을에 익어요.", "why_wrong": {"1": "딸기는 봄에 나와요.", "2": "수박은 여름 과일이에요."}}


func test_every_bank_choice_has_valid_why_wrong() -> void:
	var n := 0
	for q in Metrics.bank():
		if String(q.get("type", "")) != "choice":
			continue
		n += 1
		var ww = q.get("why_wrong")
		ok(typeof(ww) == TYPE_DICTIONARY, "%s why_wrong 없음" % q.get("id"))
		if typeof(ww) != TYPE_DICTIONARY:
			continue
		var want := {}
		for i in Array(q["choices"]).size():
			if i != int(q["answer"]):
				want[str(i)] = true
		eq(ww.size(), want.size(), "%s 열쇠 수" % q.get("id"))
		for k in ww:
			ok(want.has(String(k)), "%s 열쇠 %s는 오답 번호여야 해요" % [q.get("id"), k])
			var t := String(ww[k])
			ok(t.strip_edges() != "" and t.length() <= 90, "%s 문장 길이" % q.get("id"))
			ok(not t.contains("오답") and RegEx.create_from_string("보기 ?\\d").search(t) == null, "%s 아이 화면에 번호·'오답' 말 없음" % q.get("id"))
	ok(n > 900, "고르기 문항 수 %d" % n)


func test_text_follows_shuffle() -> void:
	var rng := RandomNumberGenerator.new()
	for s in 20:
		rng.seed = s
		Learning.rng.seed = s
		var q := Learning.prepare_question(Q)
		for shown in Array(q["choices"]).size():
			var orig := Learning.original_pick(q, shown)
			var t := AnswerCompare.why_wrong_text(q, shown, false)
			if orig == 0:
				eq(t, "", "정답 보기에는 문장 없음")
			else:
				eq(t, String(Q["why_wrong"][str(orig)]), "섞인 위치 %d → 원래 %d" % [shown, orig])
				ok(String(q["choices"][shown]) == String(Q["choices"][orig]), "보기 글과 문장이 같은 보기")


func test_no_text_when_correct_or_other_types() -> void:
	eq(AnswerCompare.why_wrong_text(Q, 1, true), "", "맞았으면 없음")
	eq(AnswerCompare.why_wrong_text(Q, null, false), "", "안 골랐으면 없음")
	eq(AnswerCompare.why_wrong_text({"type": "ox", "answer": "O", "why_wrong": {"1": "x"}}, "X", false), "", "OX는 해설만")
	eq(AnswerCompare.why_wrong_text({"type": "choice", "choices": ["a", "b"], "answer": 0}, 1, false), "", "생성 문항처럼 없으면 없음")
	var l := AnswerCompare.why_wrong_label(Q, 2, false)
	ok(l != null and l.text.contains("수박은 여름 과일이에요."), "라벨 글")
	l.free()
