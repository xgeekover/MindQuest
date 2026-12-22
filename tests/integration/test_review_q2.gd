extends "res://tests/test_case.gd"
## Q2(ADR-025): 실제 학습 흐름에서 복습 상자. 날짜를 바꿔 가며(Learning.today_override) 7일을 돌린다.

const Oracle := preload("res://tests/fixtures/answer_oracle.gd")

var tree: SceneTree
var _old_repo


func before_all() -> void:
	tree = Engine.get_main_loop()
	_old_repo = Game.repository
	Game.repository = JsonFileRepository.new("user://test_review_q2")
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)


func after_all() -> void:
	Learning.today_override = ""
	if Learning.has_session():
		Learning.abort_session()
	Game.unload()
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)
	Game.repository = _old_repo


func _fresh(band: int = 1) -> void:
	if Learning.has_session():
		Learning.abort_session()
	Game.unload()
	Game.repository.delete_slot(1)
	Game.new_profile(1, "복습", band, {})


func _bank_q(topic: String, id: String) -> Dictionary:
	for q in Content.questions_for(topic):
		if String(q["id"]) == id:
			return Learning.prepare_question(q)
	return {}


func test_old_save_without_section() -> void:
	_fresh()
	ok(not Game.state.doc.has("review"), "새 세이브에도 읽기만 하면 섹션을 만들지 않음")
	eq(Game.state.review.count(), 0)
	eq(Learning.due_today_count(), 0)
	Game.state.doc["review"] = {"items": {"x": "깨짐", "s1_living_01": {"t": "s1_living", "due": "2026-12-01", "seen": "2026-12-01"}}, "mastered": "깨짐"}
	eq(Game.state.review.count(), 1, "깨진 항목은 버리고 읽음")
	eq(Game.state.review.mastered("s1_living"), 0)


func test_seven_day_flow() -> void:
	_fresh()
	Learning.today_override = "2026-12-22"
	var q := _bank_q("s1_living", "s1_living_01")
	ok(not q.is_empty())
	var r := Learning.submit_one("s1_living", q, Oracle.wrong(q), 0, 100)
	eq(String(r["review"]["event"]), "added", "틀리면 복습 상자에")
	ok(Game.state.doc.has("review"), "쓸 때 섹션이 생김")
	# 같은 날: 판 앞에 안 나옴
	Learning.start_session("science", "s1_living")
	ok(not bool(Learning.session["questions"][0].get("review", false)), "같은 날은 복습 아님")
	Learning.abort_session()
	# 다음 날: 과학 시설의 다른 주제를 열어도 판 앞에 나옴(같은 시설·학년군)
	Learning.today_override = "2026-12-23"
	eq(Learning.due_today_count(), 1, "마을 띠 복습 수")
	Learning.start_session("science", "s1_season")
	var first: Dictionary = Learning.session["questions"][0]
	ok(bool(first.get("review", false)), "다음 날 판 앞에 복습")
	eq(String(first["id"]), "s1_living_01", "상자 0은 원래 문항")
	eq(Learning.session["questions"].size(), Learning.session_length(1), "판 길이 그대로")
	var ids := {}
	for x in Learning.session["questions"]:
		ok(not ids.has(String(x["id"])), "한 판에 같은 문항 두 번 없음")
		ids[String(x["id"])] = true
	var res := Learning.submit(Oracle.right(first), 0, 100)
	eq(String(res["review"]["event"]), "up", "복습 날에 맞히면 상자 1")
	eq(String(res["question"].get("topic", "")), "s1_living")
	ok(Game.topic_progress("s1_living")["correct"] >= 1, "복습 문항은 그 문항의 주제로 기록")
	Learning.abort_session()
	var it: Dictionary = Game.state.review.items()
	eq(String(it["s1_living_01"]["due"]), "2026-12-26")
	# 3일 뒤: 상자 1이면 같은 주제·난이도의 다른 문항을 먼저(원래 항목이 움직임)
	Learning.today_override = "2026-12-26"
	Learning.start_session("science", "s1_living")
	var f2: Dictionary = Learning.session["questions"][0]
	ok(bool(f2.get("review", false)), "3일 뒤 다시 나옴")
	ok(String(f2["id"]) != "s1_living_01" and String(f2.get("review_key", "")) == "s1_living_01", "상자 1은 다른 문항으로")
	Learning.submit(Oracle.right(f2), 0, 100)
	Learning.abort_session()
	eq(int(Game.state.review.items()["s1_living_01"]["box"]), 2, "다른 문항으로 맞혀도 원래 항목이 올라감")
	Learning.today_override = "2027-01-02"
	Learning.start_session("science", "s1_living")
	var f3: Dictionary = Learning.session["questions"][0]
	Learning.submit(Oracle.right(f3), 0, 100)
	Learning.abort_session()
	ok(not Game.state.review.items().has("s1_living_01"), "숙달하면 빠짐")
	eq(Game.state.review.mastered("s1_living"), 1, "숙달 수")


func test_generated_review_same_form() -> void:
	_fresh()
	Learning.today_override = "2026-12-22"
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var g := MathGenerator.generate("m1_addsub", 2, rng)
	Learning.submit_one("m1_addsub", g, Oracle.wrong(g), 0, 100)
	Learning.today_override = "2026-12-23"
	var qs := Learning.review_questions("math", 2)
	eq(qs.size(), 1, "생성 문항 복습")
	eq(ReviewRules.form_of(qs[0]), ReviewRules.form_of(g), "같은 꼴")
	eq(int(qs[0]["difficulty"]), 2, "같은 난이도")


func test_extra_question_does_not_change_score() -> void:
	_fresh()
	Learning.today_override = "2026-12-22"
	Learning.start_session("science", "s1_living")
	var base: int = Learning.session["questions"].size()
	var first := true
	while not Learning.is_finished():
		var q := Learning.current_question()
		Learning.submit(Oracle.wrong(q) if first else Oracle.right(q), 0, 100)
		first = false
	var before: Dictionary = Game.topic_progress("s1_living").duplicate(true)
	var coins := Game.coins()
	ok(Learning.extra_pending(), "틀린 문제가 있으면 한 번 더 예정")
	ok(Learning.add_extra_if_needed(), "한 번 더 붙음")
	ok(not Learning.add_extra_if_needed(), "판에 한 번만")
	var x := Learning.current_question()
	ok(bool(x.get("extra", false)), "한 번 더 표시")
	var rx := Learning.submit(Oracle.right(x), 0, 100)
	ok(bool(rx.get("extra", false)))
	eq(int(Game.topic_progress("s1_living")["correct"]), int(before["correct"]), "주제 정답 수 그대로(별 영향 없음)")
	eq(Game.coins(), coins, "코인 그대로")
	var sum := Learning.finish_session()
	eq(int(sum["total"]), base, "판 문제 수는 원래 수")
	eq(int(sum["correct"]), base - 1, "판 정답 수에 안 들어감")


func test_perm_and_pick() -> void:
	_fresh()
	var q := {"id": "dup", "topic": "s1_living", "type": "choice", "prompt": "?", "choices": ["같아", "같아", "달라"], "answer": 1, "difficulty": 1}
	var hit := false
	for i in 20:
		var p := Learning.prepare_question(q)
		var perm: Array = p["perm"]
		eq(perm.size(), 3)
		eq(int(perm[int(p["answer"])]), 1, "섞어도 정답 원래 번호 1")
		eq(Learning.original_pick(p, p["answer"]), 1, "고른 보기의 원래 번호")
		if int(p["answer"]) != 1:
			hit = true
	ok(hit, "같은 글 보기가 있어도 번호를 정확히 따라감")
	eq(Learning.original_pick({"type": "ox"}, "X"), 1)
	eq(Learning.original_pick({"type": "number"}, 3), -1)


func test_assisted_does_not_raise_box() -> void:
	_fresh()
	Learning.today_override = "2026-12-22"
	var q := _bank_q("s1_living", "s1_living_02")
	Learning.submit_one("s1_living", q, Oracle.wrong(q), 0, 100)
	Learning.today_override = "2026-12-23"
	var r := Learning.submit_one("s1_living", q, Oracle.right(q), 0, 100, 1)
	eq(String(r["review"]["event"]), "held", "깃털·힌트·친구 도움으로 맞히면 상자 그대로")
