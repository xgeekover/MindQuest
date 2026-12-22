extends "res://tests/test_case.gd"
## Q2(ADR-025): 복습 상자 규칙, 적응형 개정(확률 시험).

const QB := {"id": "bank_01", "topic": "s1_living", "difficulty": 1, "type": "choice"}


func _gen(a: int, b: int) -> Dictionary:
	return {"id": "gen:m1_addsub:%d%d" % [a, b], "topic": "m1_addsub", "difficulty": 2, "type": "choice",
		"generated": true, "prompt": "%d - %d = ?" % [a, b]}


func test_add_and_intervals_and_mastery() -> void:
	var it := {}
	var r := ReviewRules.on_answer(it, QB, false, false, "2026-12-22")
	eq(String(r["event"]), "added")
	eq(String(it["bank_01"]["due"]), "2026-12-23", "틀리면 내일")
	eq(String(ReviewRules.on_answer(it, QB, true, false, "2026-12-22")["event"]), "none", "복습 날 전에 맞혀도 그대로(벼락치기 방지)")
	r = ReviewRules.on_answer(it, QB, true, false, "2026-12-23")
	eq(String(r["event"]), "up")
	eq(int(it["bank_01"]["box"]), 1)
	eq(String(it["bank_01"]["due"]), "2026-12-26", "상자 1은 3일 뒤")
	r = ReviewRules.on_answer(it, QB, true, false, "2026-12-26")
	eq(int(it["bank_01"]["box"]), 2)
	eq(String(it["bank_01"]["due"]), "2027-01-02", "상자 2는 7일 뒤(해 넘김)")
	r = ReviewRules.on_answer(it, QB, true, false, "2027-01-02")
	eq(int(it["bank_01"]["box"]), 3)
	eq(String(it["bank_01"]["due"]), "2027-01-16", "상자 3은 14일 뒤")
	r = ReviewRules.on_answer(it, QB, true, false, "2027-01-16")
	eq(int(it["bank_01"]["box"]), 4)
	eq(String(it["bank_01"]["due"]), "2027-02-15", "상자 4는 30일 뒤")
	r = ReviewRules.on_answer(it, QB, true, false, "2027-02-15")
	eq(String(r["event"]), "mastered", "간격 두고 5번 맞히면 숙달")
	ok(not it.has("bank_01"), "숙달하면 빠짐")


func test_wrong_resets_and_assisted_holds() -> void:
	var it := {}
	ReviewRules.on_answer(it, QB, false, false, "2026-12-22")
	ReviewRules.on_answer(it, QB, true, false, "2026-12-23")
	eq(int(it["bank_01"]["box"]), 1)
	ReviewRules.on_answer(it, QB, false, false, "2026-12-26")
	eq(int(it["bank_01"]["box"]), 0, "상자 1에서 틀리면 상자 0(한 칸 내림)")
	eq(int(it["bank_01"]["miss"]), 2)
	eq(String(ReviewRules.on_answer(it, QB, true, true, "2026-12-27")["event"]), "held", "도움 받아 맞히면 그대로")
	eq(int(it["bank_01"]["box"]), 0)
	eq(String(it["bank_01"]["due"]), "2026-12-28")
	# Q7(재검토): 높은 상자에서 틀리면 한 칸만 내린다
	var it2 := {"bank_01": {"t": "s1_living", "d": 1, "box": 3, "due": "2027-01-10", "miss": 1, "seen": "2026-12-27", "form": ""}}
	ReviewRules.on_answer(it2, QB, false, false, "2027-01-10")
	eq(int(it2["bank_01"]["box"]), 2, "상자 3에서 틀리면 상자 2")
	eq(String(it2["bank_01"]["due"]), "2027-01-11", "다시 내일")
	# 힌트로 맞힌 새 문제도 상자에
	var it3 := {}
	eq(String(ReviewRules.on_answer(it3, QB, true, true, "2026-12-22")["event"]), "added", "도움 받아 맞힌 문제도 상자에")
	eq(int(it3["bank_01"]["box"]), 0)
	eq(int(it3["bank_01"]["miss"]), 0, "틀린 횟수는 0")
	eq(String(ReviewRules.on_answer({}, QB, true, false, "2026-12-22")["event"]), "none", "혼자 맞힌 새 문제는 안 넣음")
	# 상자 0에서 틀리면 0에 머문다
	var it4 := {}
	ReviewRules.on_answer(it4, QB, false, false, "2026-12-22")
	ReviewRules.on_answer(it4, QB, false, false, "2026-12-23")
	eq(int(it4["bank_01"]["box"]), 0, "상자 0 아래로는 안 감")
	# 상자 4에서 틀린 뒤 다시 맞히면 다시 올라간다
	var it5 := {"bank_01": {"t": "s1_living", "d": 1, "box": 4, "due": "2027-02-01", "miss": 1, "seen": "2027-01-02", "form": ""}}
	ReviewRules.on_answer(it5, QB, false, false, "2027-02-01")
	eq(int(it5["bank_01"]["box"]), 3)
	ReviewRules.on_answer(it5, QB, true, false, "2027-02-02")
	eq(int(it5["bank_01"]["box"]), 4, "다시 맞히면 상자 4")
	eq(String(it5["bank_01"]["due"]), "2027-03-04", "30일 뒤")


func test_clock_back() -> void:
	var it := {}
	ReviewRules.on_answer(it, QB, false, false, "2026-12-22")
	eq(String(ReviewRules.on_answer(it, QB, true, false, "2026-12-01")["event"]), "none", "시계가 거꾸로면 앞당기지 않음")
	eq(String(it["bank_01"]["seen"]), "2026-12-01")
	eq(int(it["bank_01"]["box"]), 0)


func test_generated_one_key_per_form() -> void:
	var it := {}
	ReviewRules.on_answer(it, _gen(9, 5), false, false, "2026-12-22")
	ReviewRules.on_answer(it, _gen(7, 3), false, false, "2026-12-22")
	eq(it.size(), 1, "같은 꼴은 항목 하나")
	var only: Dictionary = it.values()[0]
	eq(int(only["miss"]), 2)
	eq(String(only["form"]), ReviewRules.form_of(_gen(1, 1)))
	var plus := _gen(4, 4)
	plus["prompt"] = "4 + 4 = ?"
	ReviewRules.on_answer(it, plus, false, false, "2026-12-22")
	eq(it.size(), 2, "다른 꼴(덧셈)은 다른 항목")


func test_sanitize_huge_is_capped() -> void:
	var big := {}
	for i in 5000:
		big["k%d" % i] = {"t": "s1_living", "due": "2026-12-23", "seen": "2026-12-%02d" % (1 + i % 28), "box": i % 3}
	var t0 := Time.get_ticks_msec()
	var s2 := ReviewRules.sanitize(big)
	eq(s2.size(), ReviewRules.MAX_ITEMS, "큰 세이브도 한도까지만")
	ok(Time.get_ticks_msec() - t0 < 2000, "빨리 끝남")
	for e in s2.values():
		eq(int(e["box"]), 0, "상자 낮은 것부터 남김")
		break


func test_due_keys_and_trim() -> void:
	var it := {}
	for i in 90:
		var q := QB.duplicate()
		q["id"] = "b_%02d" % i
		ReviewRules.on_answer(it, q, false, false, "2026-12-%02d" % (1 + i % 20))
	eq(it.size(), ReviewRules.MAX_ITEMS, "80개 한도")
	var due := ReviewRules.due_keys(it, "2026-12-05", ["s1_living"], 3)
	eq(due.size(), 3)
	ok(String(it[due[0]]["due"]) <= String(it[due[2]]["due"]), "이른 순")
	eq(ReviewRules.due_keys(it, "2026-12-30", ["s9_none"]).size(), 0, "주제 거르기")
	# Q7(재검토): 한도를 넘으면 힌트로만 넣은 항목(틀린 적 없음)을 먼저 뺀다
	var it2 := {}
	for i in ReviewRules.MAX_ITEMS:
		var q := QB.duplicate()
		q["id"] = "m_%02d" % i
		ReviewRules.on_answer(it2, q, false, false, "2026-12-01")
		it2["m_%02d" % i]["box"] = 3
	var qa := QB.duplicate()
	qa["id"] = "hint_only"
	ReviewRules.on_answer(it2, qa, true, true, "2026-12-02")
	eq(it2.size(), ReviewRules.MAX_ITEMS)
	ok(not it2.has("hint_only"), "힌트로만 넣은 항목이 먼저 빠짐")


func test_sanitize() -> void:
	var raw := {"ok": {"t": "s1_living", "d": 1, "box": 9, "due": "2026-12-23", "seen": "2026-12-22", "miss": 1},
		"bad_day": {"t": "s1_living", "due": "어제", "seen": "2026-12-22"}, "bad_type": [1, 2], 5: {"t": "x"},
		"no_topic": {"due": "2026-12-23", "seen": "2026-12-22"}}
	var s := ReviewRules.sanitize(raw)
	eq(s.size(), 1, "깨진 항목은 버림")
	eq(int(s["ok"]["box"]), ReviewRules.MAX_BOX, "상자 범위 맞춤")
	eq(ReviewRules.sanitize("문자열").size(), 0)
	# 리뷰 지적 1: form 같은 값이 다른 형식이어도 그 항목만 고치고 나머지는 지키기
	var mixed := {"a": {"t": "s1_living", "due": "2026-12-23", "seen": "2026-12-22", "form": 7},
		"b": {"t": "s1_living", "due": "2026-12-23", "seen": "2026-12-22", "form": {"x": 1}, "d": "셋", "miss": [1]},
		"c": {"t": "s1_living", "due": "2026-12-23", "seen": "2026-12-22"}}
	var ms := ReviewRules.sanitize(mixed)
	eq(ms.size(), 3, "형식이 다른 form이 있어도 항목을 잃지 않음")
	eq(String(ms["a"]["form"]), "")
	eq(int(ms["b"]["d"]), 1)
	eq(ReviewRules.sanitize(null).size(), 0)


## 확률 시험(ADR-025 §4): 3지선다 찍기는 2단계 이상에 오래 머물지 않는다.
func test_adaptive_guesser_stays_low() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var high := 0
	var total := 0
	for run in 200:
		var s := AdaptiveRules.new_state()
		for i in 60:
			s = AdaptiveRules.update(s, rng.randf() < 1.0 / 3.0)["state"]
			total += 1
			if int(s["level"]) >= 2:
				high += 1
	var ratio := float(high) / float(total)
	print("  [적응형] 3지선다 찍기: 2단계 이상 비율 %.3f" % ratio)
	# 예전 규칙(5개 중 4개 오르기, 4개 중 1개 이하 내리기)은 같은 시뮬레이션에서 0.110이었다.
	ok(ratio <= 0.07, "찍기 2단계 이상 비율 %.3f ≤ 0.07" % ratio)


## 힌트로만 맞히면 오르지 않고, 힌트를 써서 맞히면 내려가지도 않는다.
func test_adaptive_hint_rules() -> void:
	var s := AdaptiveRules.new_state()
	for i in 12:
		s = AdaptiveRules.update(s, true, true)["state"]
	eq(int(s["level"]), 1, "힌트로만 맞히면 오르지 않음")
	s = {"level": 2, "recent": [], "recent_nh": [], "wrong_streak": 0}
	for c in [false, true, false, true, false, true, false, true]:
		s = AdaptiveRules.update(s, c, c)["state"]
	eq(int(s["level"]), 2, "반은 힌트로 맞히면 그대로")


## 실력 70%: 단계가 자주 오르내리지 않는다.
func test_adaptive_stable_for_70() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var changes := 0
	for run in 100:
		var s := AdaptiveRules.new_state()
		var lv := 1
		for i in 100:
			s = AdaptiveRules.update(s, rng.randf() < 0.7)["state"]
			if int(s["level"]) != lv:
				changes += 1
				lv = int(s["level"])
	var avg := float(changes) / 100.0
	print("  [적응형] 실력 70%%: 100문제당 단계 바뀜 평균 %.2f" % avg)
	# 정답률이 늘 70%인 가상 아이라 위에서 가끔 내려온다. 예전 규칙은 같은 시뮬레이션에서 8.1이었다.
	ok(avg <= 5.0, "단계 바뀜 평균 %.2f ≤ 5" % avg)
