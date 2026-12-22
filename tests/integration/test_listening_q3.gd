extends "res://tests/test_case.gd"
## Q3c(PLAN_Q): 듣기 문항. 소리 파일 없이 SongSynth.clip으로 만들고, 문제 카드에 "소리 듣기" 단추가 나온다.

var tree: SceneTree


func before_all() -> void:
	tree = Engine.get_main_loop()


func _frames(n: int = 1) -> void:
	for i in n:
		await tree.process_frame


func _secs(w: AudioStreamWAV) -> float:
	return float(w.data.size()) / 2.0 / float(w.mix_rate)


func test_clip_length_and_gap() -> void:
	var one := SongSynth.clip([{"notes": ["도", "레"], "step": 0.5}])
	ok(absf(_secs(one) - 1.0) < 0.01, "두 박 × 0.5초 = 1초")
	var two := SongSynth.clip([{"notes": ["도"], "step": 0.5}, {"notes": [["도", 4]], "step": 0.5}], 0.6)
	ok(absf(_secs(two) - (0.5 + 0.6 + 2.0)) < 0.01, "조각 사이 쉼 0.6초, 4박 음")


func test_clip_is_safe_with_bad_data() -> void:
	var w := SongSynth.clip([{"notes": ["없는 음", ["", 2], 7, ["솔", 99, 5.0]], "step": -3}, "엉뚱한 값"])
	ok(w.data.size() > 0, "잘못된 값도 멈추지 않음")
	ok(_secs(w) < 20.0, "길이·세기를 범위 안으로")
	eq(_secs(SongSynth.clip([])), 0.0, "빈 목록은 빈 소리")


func test_loud_part_is_louder() -> void:
	var w := SongSynth.clip([{"notes": [["미", 1, 0.25]], "step": 0.5}, {"notes": [["미", 1, 1.0]], "step": 0.5}], 0.0)
	var half := w.data.size() / 2
	var a := 0
	var b := 0
	for i in range(0, half, 2):
		a = maxi(a, absi(w.data.decode_s16(i)))
	for i in range(half, w.data.size(), 2):
		b = maxi(b, absi(w.data.decode_s16(i)))
	ok(b > a * 3, "세기 1.0이 0.25보다 큼(%d > %d)" % [b, a])


func test_bank_listening_questions() -> void:
	var n := 0
	for t in ["w1_sound", "w2_rhythm", "w3_music"]:
		for q in Content.questions_for(t):
			if typeof(q.get("audio")) == TYPE_DICTIONARY:
				n += 1
				var w := SongSynth.clip(Array(q["audio"]["parts"]))
				ok(_secs(w) > 0.3 and _secs(w) < 12.0, "%s 소리 길이 %.1f초" % [q["id"], _secs(w)])
	ok(n >= 12, "듣기 문항 %d개" % n)


func test_card_has_play_button() -> void:
	var q: Dictionary = {}
	for x in Content.questions_for("w1_sound"):
		if String(x.get("id", "")) == "w1_sound_21":
			q = Learning.prepare_question(x)
	ok(not q.is_empty(), "문항을 찾음")
	var c := QuizCard.new()
	c.setup(q, Color("#3B6FE0"))
	tree.root.add_child(c)
	await _frames(2)
	var b := c.find_child("PlayAudio", true, false) as Button
	ok(b != null, "소리 듣기 단추")
	if b != null:
		b.pressed.emit()
		await _frames(1)
		var p := c.find_child("AudioPlayer", true, false) as AudioStreamPlayer
		ok(p != null and p.stream != null, "누르면 소리를 만들어 재생")
	var plain := QuizCard.new()
	plain.setup({"id": "x", "type": "ox", "prompt": "물은 젖어요.", "answer": "O"}, Color("#3B6FE0"))
	tree.root.add_child(plain)
	await _frames(1)
	ok(plain.find_child("PlayAudio", true, false) == null, "소리 없는 문항엔 단추 없음")
	c.queue_free()
	plain.queue_free()
	await _frames(1)


## Q4: 그림 보기 카드는 버튼 그림(icon)으로 보이고 글자도 남는다.
func test_card_shows_choice_art() -> void:
	var c := QuizCard.new()
	c.setup({"id": "art_c", "type": "choice", "prompt": "파란색은?", "choices": ["빨강", "파랑", "노랑"], "answer": 1,
		"choice_art": ["빨강", "파랑", "노랑"]}, Color("#3B6FE0"))
	tree.root.add_child(c)
	await _frames(2)
	for i in 3:
		ok(c.choice_buttons[i].icon != null, "보기 %d 그림" % i)
		eq(String(c.choice_buttons[i].get_meta("art", "")), String(["빨강", "파랑", "노랑"][i]))
	ok(c.choice_buttons[1].text.contains("파랑"), "글자도 그대로")
	c.queue_free()
	await _frames(1)
