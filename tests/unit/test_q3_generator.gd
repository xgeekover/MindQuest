extends "res://tests/test_case.gd"
## Q3a(PLAN_Q): 생성 문항 해설에 풀이 과정, 분수 문항 세로 분수 그림, 조사, 약분 문구.

const Metrics := preload("res://tests/fixtures/content_metrics.gd")


func _rng(seed: int) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = seed
	return r


func test_fraction_topics_have_frac_visual() -> void:
	var rng := _rng(11)
	for tid in ["m2_fraction", "m3_fracops"]:
		var ds: Array = [1, 2] if tid == "m2_fraction" else [1, 2, 3]
		for d in ds:
			for i in 8:
				var q: Dictionary = MathGenerator.generate(tid, d, rng)
				var v: Dictionary = q.get("visual", {})
				eq(String(v.get("kind", "")), "frac", "%s d%d 그림 종류" % [tid, d])
				var terms: Array = v.get("terms", [])
				ok(terms.size() >= 3, "%s d%d 분수식 항" % [tid, d])
				for t in terms:
					if typeof(t) == TYPE_ARRAY:
						eq(t.size(), 2, "분수는 [분자, 분모]")
						ok(int(t[1]) > 0, "분모는 0보다 커요")


func test_frac_visual_size_grows_with_terms() -> void:
	var small := QuizVisual.make({"kind": "frac", "terms": [[1, 2], "+", [1, 3]]})
	var big := QuizVisual.make({"kind": "frac", "terms": [[1, 2], "+", [1, 3], "=", [5, 6]]})
	ok(big.custom_minimum_size.x > small.custom_minimum_size.x, "항이 많으면 더 넓어요")
	small.free()
	big.free()


func test_no_restating_explanations() -> void:
	eq(Metrics.generator_restate_ratio(), 0.0, "생성 문항 해설은 풀이 과정을 담아요")


func test_reduce_wording() -> void:
	var rng := _rng(5)
	for i in 60:
		var q: Dictionary = MathGenerator.generate("m3_fracops", 1 + i % 3, rng)
		var e := String(q.get("explanation", ""))
		var m := RegEx.create_from_string("(\\d+/\\d+), 약분하면 (\\d+(?:/\\d+)?) 이에요").search(e)
		if m != null:
			ok(m.get_string(1) != m.get_string(2), "약분해도 같으면 '약분하면'이라고 하지 않아요: " + e)


func test_josa_and_spacing() -> void:
	var rng := _rng(3)
	for t in Content.all_topics():
		var tid := String(t["id"])
		if not MathGenerator.supports(tid):
			continue
		for i in 30:
			var q: Dictionary = MathGenerator.generate(tid, 1 + i % 3, rng)
			var e := String(q.get("explanation", ""))
			for bad in ["받아올림 이", "받아내림 이", "받아올림 을", "받아내림 을", "3를", "0 를", "10는", "20 를"]:
				ok(not e.contains(bad), "%s 해설 표기: %s" % [tid, e])


func test_clock_on_the_hour_asks_hour_only() -> void:
	var rng := _rng(1)
	for i in 30:
		var q: Dictionary = MathGenerator.generate("m1_clock", 1, rng)
		var v: Dictionary = q.get("visual", {})
		if int(v.get("m", -1)) == 0:
			ok(String(q["prompt"]).contains("몇 시일까요"), "정각은 몇 시만 물어요")
