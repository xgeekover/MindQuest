extends "res://tests/test_case.gd"
## Q4(PLAN_Q, OD-Q01 B): 1~2학년 그림 보기 40종, 문제 그림, 열 칸 틀.

const Metrics := preload("res://tests/fixtures/content_metrics.gd")


func test_forty_fixed_names_all_draw() -> void:
	eq(ChoiceArt.names().size(), 40, "그림 목록 40종 고정")
	var seen := {}
	for n in ChoiceArt.names():
		ok(not seen.has(n), "이름 겹침 없음: " + n)
		seen[n] = true
		var t := ChoiceArt.texture(n)
		ok(t != null and t.get_width() == ChoiceArt.SIZE, "그림 만들어짐: " + n)
		if t != null:
			var img := t.get_image()
			var painted := 0
			for y in range(0, ChoiceArt.SIZE, 4):
				for x in range(0, ChoiceArt.SIZE, 4):
					if img.get_pixel(x, y).a > 0.5:
						painted += 1
			ok(painted >= 8, "%s: 빈 그림 아님(%d)" % [n, painted])
	ok(ChoiceArt.texture("없는 그림") == null, "모르는 이름은 null")
	ok(ChoiceArt.texture("해") == ChoiceArt.texture("해"), "한 번 만들어 다시 씀")


func test_bank_art_names_are_valid() -> void:
	var n := 0
	for q in Metrics.bank():
		if q.has("choice_art"):
			n += 1
			eq(Array(q["choice_art"]).size(), Array(q["choices"]).size(), "%s 그림 수 = 보기 수" % q["id"])
			for a in q["choice_art"]:
				ok(ChoiceArt.has(String(a)), "%s 그림 이름 %s" % [q["id"], a])
			ok(not q.has("visual"), "%s 보기 그림과 문제 그림을 함께 쓰지 않음" % q["id"])
		var v = q.get("visual", {})
		if typeof(v) == TYPE_DICTIONARY and String(v.get("kind", "")) == "art":
			n += 1
			for a in v.get("names", []):
				ok(ChoiceArt.has(String(a)), "%s 문제 그림 이름 %s" % [q["id"], a])
	ok(n >= 30, "그림 붙은 문항 %d개" % n)


func test_art_follows_shuffle() -> void:
	var src := {"id": "art_t", "type": "choice", "prompt": "빨간색은?", "choices": ["빨강", "파랑", "노랑"], "answer": 0,
		"choice_art": ["빨강", "파랑", "노랑"]}
	for s in 12:
		Learning.rng.seed = s
		var q := Learning.prepare_question(src)
		for i in 3:
			eq(String(q["choice_art"][i]), String(q["choices"][i]), "섞어도 그림이 제 보기와 같이")
	var bad := Learning.prepare_question({"id": "art_b", "type": "choice", "prompt": "?", "choices": ["a", "b"], "answer": 0, "choice_art": ["해"]})
	ok(not bad.has("choice_art"), "그림 수가 틀리면 그림을 쓰지 않음")


func test_tenframe_on_easy_addsub() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	for i in 20:
		var q := MathGenerator.generate("m1_addsub", 1, rng)
		var v: Dictionary = q.get("visual", {})
		eq(String(v.get("kind", "")), "tenframe", "한 자리 덧셈·뺄셈에 열 칸 틀")
		for f in v.get("frames", []):
			ok(int(f) >= 1 and int(f) <= 10, "틀 하나에 1~10개")
	var q2 := MathGenerator.generate("m1_addsub", 2, rng)
	ok(not q2.has("visual"), "두 자리 계산에는 그림 없음")
	var tf := QuizVisual.make({"kind": "tenframe", "frames": [7, 5]})
	ok(tf.custom_minimum_size.x >= 500, "틀 두 개 폭")
	tf.free()
