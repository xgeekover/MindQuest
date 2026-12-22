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
	Game.state.doc["review"]["forest_day"] = {"깨짐": 1}
	eq(Game.state.review.forest_day(), "", "깨진 forest_day")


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
	# Q7(재검토): 7일 → 14일 → 30일 뒤까지 맞혀야 숙달
	for day in ["2027-01-02", "2027-01-16", "2027-02-15"]:
		Learning.today_override = day
		Learning.start_session("science", "s1_living")
		var f3: Dictionary = Learning.session["questions"][0]
		ok(bool(f3.get("review", false)), day + " 복습")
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
	# Q7(재검토): 틀리면 바로 다음에 비슷한 문제가 한 번 끼어든다
	var q0 := Learning.current_question()
	var r0 := Learning.submit(Oracle.wrong(q0), 0, 100)
	ok(bool(r0.get("retry_next", false)), "틀리면 바로 한 번 더 예고")
	eq(Learning.session["questions"].size(), base + 1, "한 번 더가 끼어듦")
	var x := Learning.current_question()
	ok(bool(x.get("extra", false)), "바로 다음이 한 번 더")
	ok(String(x.get("id", "")) != String(q0.get("id", "")), "같은 문제가 아님")
	var before: Dictionary = Game.topic_progress("s1_living").duplicate(true)
	var coins := Game.coins()
	var rx := Learning.submit(Oracle.right(x), 0, 100)
	ok(bool(rx.get("extra", false)))
	eq(int(Game.topic_progress("s1_living")["correct"]), int(before["correct"]), "주제 정답 수 그대로(별 영향 없음)")
	eq(Game.coins(), coins, "코인 그대로")
	while not Learning.is_finished():
		var q := Learning.current_question()
		var rr := Learning.submit(Oracle.wrong(q), 0, 100)
		ok(not bool(rr.get("retry_next", false)), "한 번 더는 판에 한 번만")
	ok(not Learning.extra_pending(), "끝에 또 붙지 않음")
	ok(not Learning.add_extra_if_needed(), "판에 한 번만")
	var sum := Learning.finish_session()
	eq(int(sum["total"]), base, "판 문제 수는 원래 수")
	eq(int(sum["correct"]), 0, "한 번 더는 판 정답 수에 안 들어감")


## 리뷰 지적: 끼어든 한 번 더 문제 때문에 진행 번호가 앞서가지 않는다
func test_progress_pos_skips_extra() -> void:
	_fresh()
	Learning.start_session("science", "s1_living")
	var base: int = Learning.session["questions"].size()
	eq(QuizPanel.progress_pos(Learning.session), 0)
	Learning.submit(Oracle.wrong(Learning.current_question()), 0, 100)
	eq(QuizPanel.progress_pos(Learning.session), 1, "한 번 더 문제는 2번째 자리")
	Learning.submit(Oracle.right(Learning.current_question()), 0, 100)
	eq(QuizPanel.progress_pos(Learning.session), 1, "한 번 더를 푼 뒤 실제 두 번째 문제는 여전히 2번")
	Learning.submit(Oracle.right(Learning.current_question()), 0, 100)
	eq(QuizPanel.progress_pos(Learning.session), 2)
	while not Learning.is_finished():
		ok(QuizPanel.progress_pos(Learning.session) < base, "번호가 판 문제 수를 넘지 않음")
		Learning.submit(Oracle.right(Learning.current_question()), 0, 100)
	Learning.abort_session()


## 생성 문항을 틀리면 같은 꼴·다른 숫자 문제가 바로 끼어든다
func test_generated_retry_same_form() -> void:
	_fresh()
	Learning.start_session("math", "m1_addsub")
	var q0 := Learning.current_question()
	if not String(q0.get("id", "")).begins_with("gen:"):
		ok(true, "첫 문제가 은행 문항(건너뜀)")
		Learning.abort_session()
		return
	Learning.submit(Oracle.wrong(q0), 0, 100)
	var x := Learning.current_question()
	ok(bool(x.get("extra", false)), "한 번 더")
	eq(ReviewRules.form_of(x), ReviewRules.form_of(q0), "같은 꼴")
	ok(String(x["prompt"]) != String(q0["prompt"]), "다른 숫자")
	var ids := {}
	for q in Learning.session["questions"]:
		ok(not ids.has(String(q["id"])), "판 안에 같은 id 없음")
		ids[String(q["id"])] = true
	Learning.abort_session()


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


## 리뷰 지적 2: 같은 주제·난이도 항목 둘(상자 0과 1)이 함께 복습 날이어도 한 판에 같은 문항이 두 번 나오지 않음
func test_two_items_no_duplicate() -> void:
	for trial in 40:
		_fresh()
		Learning.today_override = "2026-12-20"
		var qa := _bank_q("s1_living", "s1_living_01")
		var qb := _bank_q("s1_living", "s1_living_02")
		Learning.submit_one("s1_living", qa, Oracle.wrong(qa), 0, 1)
		Learning.submit_one("s1_living", qb, Oracle.wrong(qb), 0, 1)
		var it := Game.state.review.items_w()
		it["s1_living_02"]["box"] = 1
		it["s1_living_01"]["d"] = int(qb.get("difficulty", 1))
		Learning.today_override = "2026-12-30"
		Learning.start_session("science", "s1_living")
		var seen := {}
		for x in Learning.session["questions"]:
			if seen.has(String(x["id"])):
				fail("같은 문항 두 번: %s (시도 %d)" % [x["id"], trial])
			seen[String(x["id"])] = true
		Learning.abort_session()
	ok(true)


## 리뷰 지적 3: 다른 주제의 복습을 맞히면 판을 끝낼 때 그 주제의 별도 갱신
func test_other_topic_stars_refreshed() -> void:
	_fresh()
	Learning.today_override = "2026-12-22"
	var prog := Game.topic_progress("s1_living")
	prog["correct"] = 4
	var q := _bank_q("s1_living", "s1_living_03")
	Learning.submit_one("s1_living", q, Oracle.wrong(q), 0, 1)
	prog["correct"] = 4
	Learning.today_override = "2026-12-23"
	Learning.start_session("science", "s1_season")
	while not Learning.is_finished():
		var x := Learning.current_question()
		Learning.submit(Oracle.right(x), 0, 1)
	Learning.finish_session()
	eq(int(Game.topic_progress("s1_living")["stars"]), 1, "복습으로 5개째를 맞힌 다른 주제도 별 1")


## 리뷰 지적 4: 낼 수 없게 된 항목은 빠짐
func test_undeliverable_dropped() -> void:
	_fresh()
	Learning.today_override = "2026-12-23"
	var it := Game.state.review.items_w()
	it["s1_living_999"] = {"t": "s1_living", "d": 1, "box": 0, "due": "2026-12-22", "seen": "2026-12-21", "miss": 1, "form": ""}
	it["zz_gone_01"] = {"t": "zz_gone", "d": 1, "box": 0, "due": "2026-12-22", "seen": "2026-12-21", "miss": 1, "form": ""}
	eq(Learning.due_today_count(), 1, "지금 학년군 주제만 셈")
	Learning.start_session("science", "s1_living")
	Learning.abort_session()
	eq(Game.state.review.count(), 0, "사라진 문항·주제 항목은 빠짐")
	eq(Learning.due_today_count(), 0)


## 리뷰 지적 6: "한 번 더" 단추 글과 실제 동작이 같음
func test_extra_pending_matches_add() -> void:
	_fresh()
	Learning.start_session("science", "s1_living")
	var first := true
	while not Learning.is_finished():
		var q := Learning.current_question()
		Learning.submit(Oracle.wrong(q) if first else Oracle.right(q), 0, 1)
		first = false
	var pending := Learning.extra_pending()
	eq(Learning.add_extra_if_needed(), pending, "예정이면 실제로 붙음")
	Learning.abort_session()


## 리뷰 지적 7: 세이브를 열고 다시 저장해도 모르는 섹션·새 키가 그대로(3.3.0과 같은 GameState 경로)
func test_resave_keeps_sections() -> void:
	_fresh()
	Learning.today_override = "2026-12-22"
	var q := _bank_q("s1_living", "s1_living_04")
	Learning.submit_one("s1_living", q, Oracle.wrong(q), 0, 1)
	Game.state.doc["future_section"] = {"x": 1}
	ok(Game.save_now(), "저장")
	Game.unload()
	ok(Game.load_profile(1), "다시 열기")
	ok(Game.state.doc.has("future_section"), "모르는 섹션 유지")
	ok(Game.state.review.items().has("s1_living_04"), "복습 섹션 유지")
	ok(Game.topic_progress("s1_living").has("recent_nh"), "recent_nh 유지")
	ok(Game.data["answer_log"].back().has("pick"), "답 기록 pick 유지")


## 재검토 2회차: 덧셈을 틀리면 바로 다시 풀기가 같은 받아올림 여부·다른 답이다
func test_generated_retry_keeps_skill() -> void:
	for i in 12:
		_fresh()
		Learning.start_session("math", "m1_addsub")
		var q0 := Learning.current_question()
		if not String(q0.get("id", "")).begins_with("gen:"):
			Learning.abort_session()
			continue
		Learning.submit(Oracle.wrong(q0), 0, 100)
		var x := Learning.current_question()
		if not bool(x.get("extra", false)):
			Learning.abort_session()
			continue
		if String(x.get("id", "")).begins_with("gen:"):
			ok(MathGenerator.same_skill(q0, x), "같은 기능: %s → %s" % [q0["prompt"], x["prompt"]])
			ok(MathGenerator.answer_text(q0) != MathGenerator.answer_text(x), "답이 다름")
		Learning.abort_session()


## 재검토 2회차: 은행 문항을 틀리면 같은 지식(글이 많이 겹치는) 문항을 먼저 고른다
func test_bank_retry_prefers_similar() -> void:
	_fresh(3)
	Learning.start_session("museum", "h3_ancient")
	var q0 := Learning.current_question()
	var r := Learning.submit(Oracle.wrong(q0), 0, 100)
	ok(bool(r.get("retry_next", false)))
	var x := Learning.current_question()
	var used := {}
	for q in Learning.session["questions"]:
		if q != x:
			used[String(q["id"])] = true
	var best := QuestionPicker.most_similar(q0, Content.questions_for("h3_ancient"), used)
	if String(r.get("retry_kind", "")) == "similar":
		eq(String(x["id"]), String(best.get("id", "")), "가장 비슷한 문항")
	else:
		ok(best.is_empty(), "비슷한 문항이 없을 때만 같은 주제")
	Learning.abort_session()
