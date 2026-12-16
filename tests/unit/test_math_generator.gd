extends "res://tests/test_case.gd"
## 생성기 왕복 검사: 주제 × 난이도 × 300회. 정답이 보기 안에 있고, 채점기가 정답을 맞다고 판정하는지.


func test_generator_roundtrip() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261216
	var bad := 0
	for topic in MathGenerator.TOPICS:
		var uniq := {}
		for d in [1, 2, 3]:
			for i in 300:
				var q := MathGenerator.generate(topic, d, rng)
				if q.is_empty():
					fail("%s d%d 빈 문항" % [topic, d])
					bad += 1
					break
				uniq[q["id"]] = true
				var t := String(q["type"])
				var given
				match t:
					"choice":
						var ch: Array = q["choices"]
						if int(q["answer"]) < 0 or int(q["answer"]) >= ch.size():
							fail("%s 정답 인덱스 범위 밖: %s" % [topic, q["prompt"]])
							bad += 1
							continue
						var dup := {}
						for c in ch:
							dup[c] = true
						if dup.size() != ch.size():
							fail("%s 중복 보기: %s %s" % [topic, q["prompt"], str(ch)])
							bad += 1
						if ch.size() < 3:
							fail("%s 보기 부족: %s" % [topic, q["prompt"]])
							bad += 1
						given = int(q["answer"])
					"number":
						given = AnswerChecker.answer_text(q).trim_suffix(String(q.get("unit", "")))
					_:
						given = q["answer"]
				if not AnswerChecker.check(q, given):
					fail("%s 왕복 실패: %s" % [topic, q["prompt"]])
					bad += 1
				if String(q.get("explanation", "")) == "" or (q.get("hints", []) as Array).is_empty():
					fail("%s 해설·힌트 누락" % topic)
					bad += 1
				if bad > 20:
					return
		ok(uniq.size() >= 10, "%s 다양성 부족(%d)" % [topic, uniq.size()])
	checks += 1


func test_band_choice_count() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	for topic in MathGenerator.TOPICS:
		var q := MathGenerator.generate(topic, 2, rng)
		if q["type"] == "choice" and q["band"] == 1:
			ok((q["choices"] as Array).size() == 3, "%s 1~2학년 보기 3개" % topic)
