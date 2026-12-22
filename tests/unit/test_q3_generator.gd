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


## Q7 리뷰 지적: 분모가 배수인 분수 덧셈(5~6학년 첫 단계)에서 "통분 안 함" 보기의 이유가 덮어써지지 않는다
func test_fracops_d1_why_wrong_keys() -> void:
	var rng := _rng(77)
	var seen_nc := 0
	for i in 300:
		var q: Dictionary = MathGenerator.generate("m3_fracops", 1, rng)
		var m := RegEx.create_from_string("^(\\d+)/(\\d+) \\+ (\\d+)/(\\d+)").search(String(q["prompt"]))
		ok(m != null, "식 꼴")
		if m == null:
			continue
		var a := int(m.get_string(1))
		var b := int(m.get_string(3))
		var den := int(m.get_string(4))
		var nc := MathGenerator.frac_str(a + b, den)
		var ww: Dictionary = q.get("why_wrong", {})
		for k in ww.keys():
			ok(int(k) != int(q["answer"]), "정답에는 이유 없음")
			if String(q["choices"][int(k)]) == nc:
				seen_nc += 1
				ok(String(ww[k]).contains("바꾸지 않고"), "통분 안 한 보기의 이유: %s" % ww[k])
			for fm in RegEx.create_from_string("(\\d+)(/\\d+)?(으로|로) ").search_all(String(ww[k])):
				var last := fm.get_string(1).right(1)
				eq(fm.get_string(3), "으로" if last in ["0", "3", "6"] else "로", "조사(분수는 분자로 읽음): %s" % ww[k])
	ok(seen_nc > 20, "통분 안 한 보기가 충분히 나옴(%d)" % seen_nc)


## 뺄셈 받아내림 실수의 이유가 바른 쪽에 붙는다
func test_addsub_d2_borrow_reasons() -> void:
	var rng := _rng(5)
	var checked := 0
	for i in 400:
		var q: Dictionary = MathGenerator.generate("m1_addsub", 2, rng)
		var m := RegEx.create_from_string("^(\\d+) ([+-]) (\\d+)").search(String(q["prompt"]))
		if m == null:
			continue
		var a := int(m.get_string(1))
		var b := int(m.get_string(3))
		var plus := m.get_string(2) == "+"
		var r := a + b if plus else a - b
		var ww: Dictionary = q.get("why_wrong", {})
		for k in ww.keys():
			var c := int(q["choices"][int(k)])
			if c == r + 10:
				checked += 1
				ok(String(ww[k]).contains("두 번" if plus else "빼지 않았어요"), "r+10 이유: %s" % ww[k])
			elif c == r - 10:
				checked += 1
				ok(String(ww[k]).contains("잊었어요" if plus else "두 번"), "r-10 이유: %s" % ww[k])
	ok(checked > 50, "십의 자리 실수 보기 %d개 확인" % checked)
