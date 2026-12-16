extends "res://tests/test_case.gd"
## 프로필 생성 → 학습 세션 → 보상·별·도감·미션·업적 → 저장 → 다시 불러오기.

var _old_repo


func before_all() -> void:
	_old_repo = Game.repository
	Game.repository = JsonFileRepository.new("user://test_loop")
	Missions.day_override = "2026-12-16"


func after_all() -> void:
	Game.unload()
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)
	Game.repository = _old_repo
	Missions.day_override = ""


func _answer_for(q: Dictionary):
	match String(q["type"]):
		"choice": return int(q["answer"])
		"number": return AnswerChecker.answer_text(q).trim_suffix(String(q.get("unit", "")))
		"match":
			var d := {}
			for p in q["answer"]:
				d[p[0]] = p[1]
			return d
		"text": return q["answer"][0]
		_: return q["answer"]


func test_full_loop() -> void:
	ok(Game.new_profile(1, "루프", 2, {}), "프로필 생성")
	eq(Game.coins(), 50)
	var start_exp := Game.exp_points()
	Learning.start_session("science", "s2_magnet")
	var n := 0
	while not Learning.is_finished():
		var q := Learning.current_question()
		var r := Learning.submit(_answer_for(q), 0, 1000)
		ok(r["correct"], "정답 처리: " + String(q["prompt"]))
		n += 1
	eq(n, 5, "3~4학년 세션 5문항")
	var sum := Learning.finish_session()
	eq(int(sum["correct"]), 5)
	ok(Game.exp_points() > start_exp or Game.level() > 1, "EXP 증가")
	ok(Game.coins() > 50, "코인 증가")
	ok(Game.stat("sessions") == 1 and Game.stat("perfect_sessions") == 1, "통계")
	# 별 1개 조건(정답 5개) 달성 → 도감 해금
	eq(int(Game.topic_progress("s2_magnet")["stars"]), 1, "별 1")
	ok(Game.has_codex("cx_s2_magnet"), "도감 해금")
	ok(Game.save_now(), "저장")
	Game.unload()
	ok(not Game.has_profile())
	ok(Game.load_profile(1), "불러오기")
	eq(int(Game.topic_progress("s2_magnet")["stars"]), 1, "별 유지")
	ok(Game.has_codex("cx_s2_magnet"), "도감 유지")


func test_wrong_answers_no_penalty() -> void:
	Game.new_profile(2, "오답", 1, {})
	var coins := Game.coins()
	Learning.start_session("library", "l1_opposite")
	while not Learning.is_finished():
		var q := Learning.current_question()
		var wrong
		match String(q["type"]):
			"choice": wrong = (int(q["answer"]) + 1) % (q["choices"] as Array).size()
			"ox": wrong = "X" if q["answer"] == "O" else "O"
			"match": wrong = {}
			_: wrong = "???"
		var r := Learning.submit(wrong)
		ok(not r["correct"])
		ok(String(r["explanation"]) != "", "오답에도 해설 제공")
	Learning.finish_session()
	ok(Game.coins() >= coins, "오답으로 코인이 줄지 않음")
	eq(int(Game.topic_progress("l1_opposite")["level"]), 1)


func test_shop_and_decor() -> void:
	Game.new_profile(3, "상점", 3, {})
	Progression.grant_coins(500)
	var item := {}
	for it in Content.items():
		if it.get("kind", "") == "decor":
			item = it
			break
	ok(not item.is_empty(), "장식 아이템 존재")
	var before := Game.coins()
	ok(Progression.spend_coins(int(item["price"])), "구매")
	Game.add_item(item["id"])
	eq(Game.coins(), before - int(item["price"]))
	ok(Game.place_decor(0, item["id"]), "장식 배치")
	ok(not Game.place_decor(1, item["id"]), "보유 수보다 많이 배치 불가")
	ok(not Progression.spend_coins(999999), "코인 부족 시 실패")
	ok(Game.coins() >= 0)


func test_daily_missions() -> void:
	Game.new_profile(3, "미션", 2, {})
	var list := Missions.daily_list()
	eq(list.size(), Missions.DAILY_COUNT)
