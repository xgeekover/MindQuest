extends "res://tests/test_case.gd"


func test_level_curve() -> void:
	eq(LevelCurve.exp_to_next(1), 100)
	eq(LevelCurve.exp_to_next(3), 200)
	var r := LevelCurve.apply_exp(1, 90, 30)
	eq(r["level"], 2, "레벨업")
	eq(r["exp"], 20, "남은 EXP")
	var big := LevelCurve.apply_exp(1, 0, 100000)
	eq(big["level"], LevelCurve.MAX_LEVEL, "최대 레벨 고정")
	ok(LevelCurve.progress_ratio(1, 50) > 0.49 and LevelCurve.progress_ratio(1, 50) < 0.51)


func test_adaptive_promote() -> void:
	var s := AdaptiveRules.new_state()
	var promoted := false
	for i in 6:
		var r := AdaptiveRules.update(s, true)
		s = r["state"]
		promoted = promoted or r["promoted"]
	ok(promoted, "6연속 정답이면 승급(ADR-025 §4: 힌트 없이 6개 중 5개)")
	eq(s["level"], 2)


func test_adaptive_demote_and_floor() -> void:
	var s := {"level": 2, "recent": [], "wrong_streak": 0}
	var r: Dictionary
	for i in 5:
		r = AdaptiveRules.update(s, false)
		s = r["state"]
	eq(s["level"], 1, "5연속 오답이면 강등(ADR-025 §4: 최근 5개 중 1개 이하)")
	ok(r["suggest_hint"], "연속 오답이면 힌트 제안")
	for i in 6:
		s = AdaptiveRules.update(s, false)["state"]
	eq(s["level"], 1, "레벨 1 아래로 내려가지 않음")


func test_adaptive_mixed_stays() -> void:
	var s := AdaptiveRules.new_state()
	for c in [true, false, true, false, true, false]:
		s = AdaptiveRules.update(s, c)["state"]
	eq(s["level"], 1, "반반이면 유지")


func test_rewards() -> void:
	eq(RewardRules.answer_exp(2, 0, true), 20)
	eq(RewardRules.answer_exp(1, 1, true), 5)
	eq(RewardRules.answer_exp(3, 0, false), 0)
	ok(RewardRules.answer_exp(1, 2, true) >= 3, "힌트 써도 최소 3")
	var b := RewardRules.session_bonus(4, 4)
	ok(int(b["coins"]) > int(RewardRules.session_bonus(3, 4)["coins"]), "만점 보너스")


func test_stars_stage_grade() -> void:
	eq(StarRules.stars_for({"correct": 4}), 0)
	eq(StarRules.stars_for({"correct": 5}), 1)
	eq(StarRules.stars_for({"correct": 12, "correct_d2": 4}), 2)
	eq(StarRules.stars_for({"correct": 12, "correct_d2": 3}), 1)
	eq(StarRules.stars_for({"correct": 25, "correct_d2": 5, "correct_d3": 5}), 3)
	eq(StarRules.facility_stage(0), 0)
	eq(StarRules.facility_stage(2), 1)
	eq(StarRules.facility_stage(6), 2)
	eq(StarRules.facility_stage(99), 3)
	# 주제 4개 이상(별 12개 이상)이면 기준 그대로, 3개(별 9개)면 비율대로 줄어 마지막 단계에 닿는다.
	eq(StarRules.stage_thresholds(12), [2, 6, 10])
	eq(StarRules.stage_thresholds(15), [2, 6, 10])
	eq(StarRules.stage_thresholds(9), [2, 5, 8])
	eq(StarRules.facility_stage(9, 9), 3, "주제 3개 시설도 별을 다 모으면 3단계")
	eq(StarRules.facility_stage(9, 12), 2, "별 12개 시설은 9개로 2단계")
	eq(StarRules.town_grade(0)["name"], "꺼진 마을")
	eq(StarRules.town_grade(18)["name"], "지식의 도시")


func test_nickname_policy() -> void:
	eq(NicknamePolicy.validate("별빛탐험가"), "")
	ok(NicknamePolicy.validate("") != "")
	ok(NicknamePolicy.validate("가나다라마바사아자차카") != "", "11자 거절")
	ok(NicknamePolicy.validate("me@mail") != "", "이메일 거절")
	ok(NicknamePolicy.validate("민수010123") != "", "6자리 숫자 거절")
	eq(NicknamePolicy.validate("민수12345"), "", "5자리 숫자는 허용")
	ok(NicknamePolicy.validate("a<b>") != "", "기호 거절")
	# 2.0.0: 하이픈·점·띄어쓰기로 나눈 전화번호·생일도 거절(제목 필터와 같은 규칙)
	ok(NicknamePolicy.validate("1234-5678") != "", "하이픈 전화번호 거절")
	ok(NicknamePolicy.validate("민수 15.03.04") != "", "점 생일 거절")
	ok(NicknamePolicy.validate("12 34 56") != "", "띄어 쓴 숫자 거절")
	eq(NicknamePolicy.validate("3학년-2반"), "", "짧은 숫자와 하이픈은 허용")
	eq(NicknamePolicy.validate("곰돌이 7"), "", "숫자 하나는 허용")


func test_answer_checker() -> void:
	ok(AnswerChecker.check({"type": "choice", "answer": 1}, 1))
	ok(not AnswerChecker.check({"type": "choice", "answer": 1}, 0))
	ok(AnswerChecker.check({"type": "ox", "answer": "O"}, "O"))
	ok(AnswerChecker.check({"type": "number", "answer": 12}, "12"))
	ok(AnswerChecker.check({"type": "number", "answer": 12}, " 12 "))
	ok(AnswerChecker.check({"type": "number", "answer": 2.5}, "2.5"))
	ok(not AnswerChecker.check({"type": "number", "answer": 12}, "abc"))
	ok(AnswerChecker.check({"type": "text", "answer": ["사과"]}, " 사과 "))
	ok(AnswerChecker.check({"type": "order", "answer": ["a", "b", "c"]}, ["a", "b", "c"]))
	ok(not AnswerChecker.check({"type": "order", "answer": ["a", "b", "c"]}, ["b", "a", "c"]))
	ok(AnswerChecker.check({"type": "match", "answer": [["x", "1"], ["y", "2"]]}, {"x": "1", "y": "2"}))
	ok(not AnswerChecker.check({"type": "match", "answer": [["x", "1"], ["y", "2"]]}, {"x": "2", "y": "1"}))


func test_question_picker() -> void:
	var bank: Array = []
	for i in 12:
		bank.append({"id": "q%d" % i, "difficulty": 1 + i % 3})
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var got := QuestionPicker.pick(bank, 2, ["q1", "q4"], 4, rng)
	eq(got.size(), 4)
	var ids := {}
	for q in got:
		ids[q["id"]] = true
		ok(q["id"] != "q1" and q["id"] != "q4", "최근 문항 회피")
	eq(ids.size(), 4, "중복 없음")
	var small := QuestionPicker.pick(bank.slice(0, 2), 1, [], 5, rng)
	eq(small.size(), 2, "은행보다 많이 요청하면 있는 만큼")


func test_question_picker_cycles_oldest_first() -> void:
	# 20문항을 다 본 뒤에는 가장 오래전에 본 문항부터 다시 나와야 한다.
	var bank: Array = []
	for i in 20:
		bank.append({"id": "q%d" % i, "difficulty": 2})
	var recent: Array = []
	for i in 20:
		recent.append("q%d" % i)  # q0이 가장 최근, q19가 가장 오래전
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var got := QuestionPicker.pick(bank, 2, recent, 4, rng)
	var ids := []
	for q in got:
		ids.append(q["id"])
	eq(ids, ["q19", "q18", "q17", "q16"], "가장 오래전에 본 문항부터")
	# 본 적 없는 문항이 하나라도 있으면 그것이 먼저 나온다.
	bank.append({"id": "new", "difficulty": 2})
	var got2 := QuestionPicker.pick(bank, 2, recent, 2, rng)
	eq(got2[0]["id"], "new", "새 문항 우선")
	eq(got2[1]["id"], "q19")


func test_question_picker_session_coverage() -> void:
	# 20문항 은행에서 5문항씩 4번 풀면 모든 문항이 한 번씩 나와야 한다.
	var bank: Array = []
	for i in 20:
		bank.append({"id": "q%d" % i, "difficulty": [1, 2, 3][i % 3]})
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var log: Array = []
	for s in 4:
		var recent: Array = log.duplicate()
		recent.reverse()
		for q in QuestionPicker.pick(bank, 2, recent, 5, rng):
			log.append(q["id"])
	var seen := {}
	for id in log:
		seen[id] = true
	eq(seen.size(), 20, "4번 만에 20문항 모두 출제")


func test_daily_missions_deterministic() -> void:
	var pool := [{"id": "a"}, {"id": "b"}, {"id": "c"}, {"id": "d"}, {"id": "e"}]
	var a := DailyMissions.pick("2026-12-16", pool, 3)
	var b := DailyMissions.pick("2026-12-16", pool, 3)
	eq(a, b, "같은 날 같은 미션")
	eq(a.size(), 3)
