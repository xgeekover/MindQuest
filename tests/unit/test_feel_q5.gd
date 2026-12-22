extends "res://tests/test_case.gd"
## Q5(PLAN_Q): 연속 정답 소리와 만남 카드 흐림이 그림.

const Oracle := preload("res://tests/fixtures/answer_oracle.gd")

var _old_repo
var _old_reduce := false


func before_all() -> void:
	_old_repo = Game.repository
	Game.repository = JsonFileRepository.new("user://test_feel_q5")
	Game.repository.delete_slot(1)
	Game.new_profile(1, "이음", 1, {}, 1)
	_old_reduce = Settings.reduce_motion


func after_all() -> void:
	Settings.reduce_motion = _old_reduce
	Game.unload()
	Game.repository.delete_slot(1)
	Game.repository = _old_repo


func test_streak_counts_and_resets() -> void:
	var topic := "m1_shapes"
	var q := Learning.prepare_question(Content.questions_for(topic)[0])
	Learning.streak = 0
	var r1 := Learning.submit_one(topic, q, Oracle.right(q))
	eq(int(r1.get("streak", -1)), 1, "맞히면 1")
	var r2 := Learning.submit_one(topic, q, Oracle.right(q))
	eq(int(r2.get("streak", -1)), 2, "이어서 2")
	var r3 := Learning.submit_one(topic, q, Oracle.wrong(q))
	eq(int(r3.get("streak", -1)), 0, "틀리면 0")


func test_streak_pitch_rises_and_caps() -> void:
	eq(Audio.streak_freq(2), 0.0, "3 미만은 더하는 소리 없음")
	ok(Audio.streak_freq(3) > 500.0, "3부터 소리")
	ok(Audio.streak_freq(4) > Audio.streak_freq(3), "한 칸씩 올라감")
	eq(Audio.streak_freq(9), Audio.streak_freq(30), "6칸에서 멈춤")
	Audio.play_correct(5)  # 소리 장치가 없어도 오류 없이 지나가야 함
	ok(true, "play_correct 호출")


func test_foe_morph_respects_reduce_motion() -> void:
	Settings.reduce_motion = true
	var f := EncounterFoe.new()
	eq(f.t, 0.0, "처음엔 흐림이")
	f.morph_to_friend()
	eq(f.t, 1.0, "움직임 줄이기면 바로 반짝이")
	f.t = 5.0
	eq(f.t, 1.0, "값은 0~1")
	f.free()
