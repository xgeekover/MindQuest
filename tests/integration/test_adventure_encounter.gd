extends "res://tests/test_case.gd"
## 모험 모드 A2: 흐림이 문제(Adventure 서비스 ↔ Learning).
## 답 기록·적응형 level·보상이 학습 세션과 같은지, 틀려도 잃지 않는지(CP-11),
## 응답 시간이 보상에 들어가지 않는지(CP-12), 문지기가 결국 열리는지, 한 판에서 문제가 겹치지 않는지 본다.

const Oracle := preload("res://tests/fixtures/answer_oracle.gd")

var _old_repo


func before_all() -> void:
	_old_repo = Game.repository
	Game.repository = JsonFileRepository.new("user://test_adv_enc")
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)
	Game.new_profile(1, "모험시험", 1, {})


func after_all() -> void:
	Adventure.end_stage()
	Game.unload()
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)
	Game.repository = _old_repo


func _stage(n_normal: int, gate: bool = false, topics: Array = []) -> Dictionary:
	var es: Array = []
	for i in n_normal:
		es.append({"id": "e%d" % i, "role": "normal"})
	if gate:
		es.append({"id": "g", "role": "gate"})
	return {"id": "t_enc", "band": 1, "topics": topics, "enemies": es, "shards_placed": 10}


func _log() -> Array:
	return Game.data["answer_log"]


func test_correct_answer_records_like_session() -> void:
	Adventure.start_stage(_stage(1), false)
	var p := Adventure.next_question("e0")
	ok(not p.is_empty(), "문제가 나옴")
	var topic := String(p["topic"])
	var att := int(Game.topic_progress(topic)["attempts"])
	var answers := Game.stat("answers")
	var coins := Game.coins()
	var exp0 := Game.exp_points()
	var lv0 := Game.level()
	var r := Adventure.answer("e0", Oracle.right(p["q"]), 0, 1234)
	ok(r["correct"], "정답")
	eq(r["outcome"], "friend")
	eq(int(Game.topic_progress(topic)["attempts"]), att + 1, "주제 시도 수 +1")
	eq(Game.stat("answers"), answers + 1, "답 통계 +1")
	var last: Dictionary = _log().back()
	eq(String(last["q"]), String(p["q"]["id"]), "answer_log에 남음")
	eq(String(last["topic"]), topic)
	eq(int(last["ms"]), 1234, "응답 시간은 기록만")
	eq(int(r["coins"]), RewardRules.answer_coins(true, 0), "코인이 세션과 같음")
	ok(Game.coins() - coins >= int(r["coins"]), "코인이 실제로 들어옴(미션 보상이 더해질 수 있음)")
	if Game.level() == lv0:
		eq(Game.exp_points() - exp0, RewardRules.answer_exp(int(p["q"].get("difficulty", 1)), 0, true), "경험치가 세션과 같음")
	eq(Adventure.run.shards_got(), 3, "빛 조각 3개")
	ok(Adventure.next_question("e0").is_empty(), "친구는 다시 문제 안 냄")


func test_wrong_loses_nothing_cp11() -> void:
	var run := Adventure.start_stage(_stage(1), false)
	run.take_shard("s1")
	var hearts := run.hearts
	var coins := Game.coins()
	var exp0 := Game.exp_points()
	var shards := run.shards_got()
	for i in 3:
		var p := Adventure.next_question("e0")
		var r := Adventure.answer("e0", Oracle.wrong(p["q"]), 0, 500)
		ok(not r["correct"])
		eq(r["choices"], ["retry", "pass"])
		eq(run.hearts, hearts, "하트 그대로")
		eq(Game.coins(), coins, "코인 그대로")
		ok(Game.exp_points() >= exp0, "경험치 줄지 않음")
		eq(run.shards_got(), shards, "빛 조각 그대로")
		eq(String(_log().back()["q"]), String(p["q"]["id"]), "틀린 답도 기록")
	var p2 := Adventure.next_question("e0")
	ok(int(p2["hints_open"]) >= 1, "다시 도전은 힌트가 열린 채로")
	eq(String(p2["topic"]), String(Adventure.run.enemies["e0"]["topic"]), "다시 도전은 같은 주제")
	ok(Adventure.pass_enemy("e0"), "지나가기")
	eq(Adventure.run.enemies["e0"]["status"], EncounterRules.PASSED)
	ok(Adventure.next_question("e0").is_empty(), "지나간 흐림이는 문제 없음")


func test_time_does_not_change_reward_cp12() -> void:
	Adventure.start_stage(_stage(2), false)
	var p0 := Adventure.next_question("e0")
	var r0 := Adventure.answer("e0", Oracle.right(p0["q"]), 0, 1)
	var p1 := Adventure.next_question("e1")
	var r1 := Adventure.answer("e1", Oracle.right(p1["q"]), 0, 600000)
	eq(int(r0["coins"]), int(r1["coins"]), "1ms와 10분의 코인이 같음")
	eq(int(r0["exp"]), RewardRules.answer_exp(int(p0["q"].get("difficulty", 1)), 0, true))
	eq(int(r1["exp"]), RewardRules.answer_exp(int(p1["q"].get("difficulty", 1)), 0, true))


func test_gate_opens_after_help() -> void:
	Adventure.start_stage(_stage(0, true), false)
	var coins := Game.coins()
	var levels: Array = []
	var opened := false
	for i in 6:
		var p := Adventure.next_question("g")
		if p.is_empty():
			break
		levels.append(p)
		var r := Adventure.answer("g", Oracle.wrong(p["q"]), 0, 100)
		if r["outcome"] == "helped_open":
			ok(r["reveal"], "정답·해설을 보여 줌")
			ok(String(r["answer_text"]) != "", "정답 글자 있음")
			opened = true
			break
	ok(opened, "4번 틀리면 문이 열림")
	eq(levels.size(), 4)
	eq(int(levels[0]["hints_open"]), 0)
	eq(int(levels[2]["hints_open"]), 1, "2번 틀린 뒤 힌트 열림")
	ok(bool(levels[3]["easier"]), "3번 틀린 뒤 쉬운 문제")
	ok(int(levels[3]["level"]) <= maxi(1, int(levels[2]["level"])), "level이 낮아지거나 1")
	ok(not EncounterRules.blocks(Adventure.run.enemies["g"]), "길이 열림")
	eq(Game.coins(), coins, "틀려도 코인 그대로")
	eq(Adventure.run.shards_got(), 3, "도움 받아 열려도 빛 조각 3")


func test_no_repeat_in_one_stage() -> void:
	# 보기 문항만 있는 주제(m1_shapes)로 많이 내도 한 판에서 같은 문제가 없다
	Adventure.start_stage(_stage(1, false, ["m1_shapes"]), false)
	var bank := Content.questions_for("m1_shapes").size()
	var seen := {}
	var dup := 0
	var n := mini(bank, 25)
	for i in n:
		var p := Adventure.next_question("e0")
		var id := String(p["q"]["id"])
		if seen.has(id):
			dup += 1
		seen[id] = true
		Adventure.answer("e0", Oracle.wrong(p["q"]), 0, 0)
	eq(dup, 0, "%d문제 중 겹침 없음" % n)
	# 생성기 주제도
	Adventure.start_stage(_stage(1, false, ["m1_addsub"]), false)
	seen.clear()
	dup = 0
	for i in 30:
		var p := Adventure.next_question("e0")
		var id := String(p["q"]["id"])
		if seen.has(id):
			dup += 1
		seen[id] = true
		Adventure.answer("e0", Oracle.wrong(p["q"]), 0, 0)
	eq(dup, 0, "생성기 주제 30문제 겹침 없음")


func test_feather_removes_wrong_choice_and_keeps_coins() -> void:
	var run := Adventure.start_stage(_stage(6, false, ["m1_shapes"]), false)
	run.take_feather("h1")
	var p := Adventure.next_question("e0")
	ok(bool(p["feather"]), "깃털 사용")
	eq(run.feathers, 0)
	if String(p["q"]["type"]) == "choice" and p["q"]["choices"].size() > 2:
		ok(int(p["removed_choice"]) >= 0 and int(p["removed_choice"]) != int(p["q"]["answer"]), "오답 보기 하나를 지움")
	var rf := Adventure.answer("e0", Oracle.right(p["q"]), 2, 0)
	eq(int(rf["coins"]), RewardRules.answer_coins(true, 0), "깃털 문제는 힌트를 써도 코인 5")
	var p2 := Adventure.next_question("e1")
	ok(not bool(p2["feather"]), "깃털은 한 문제만")


func test_answer_saved_immediately() -> void:
	Adventure.start_stage(_stage(1), false)
	var p := Adventure.next_question("e0")
	Adventure.answer("e0", Oracle.right(p["q"]), 0, 0)
	ok(not Game.dirty, "답 뒤 바로 저장")
	var loaded = Game.repository.load_slot(1)
	ok(typeof(loaded) == TYPE_DICTIONARY, "저장 파일 읽힘")


## Q2: 문항이 바닥난 대체 경로에서도 다시 도전은 방금 문항과 다름
func test_retry_fallback_differs() -> void:
	var run := Adventure.start_stage(_stage(1, false, ["s1_living"]), false)
	var p := Adventure.next_question("e0")
	ok(not p.is_empty())
	var first := String(p["q"]["id"])
	Adventure.answer("e0", Oracle.wrong(p["q"]), 0, 1)
	var all: Array = []
	for q in Content.questions_for("s1_living"):
		if String(q["id"]) != first:
			all.append(String(q["id"]))
	all.append(first)   # 방금 문항이 마지막
	run.used_qids = all
	var p2 := Adventure.next_question("e0")
	ok(not p2.is_empty(), "다시 도전 문제")
	ok(String(p2["q"]["id"]) != first, "바닥나도 방금 문항은 다시 안 냄")
