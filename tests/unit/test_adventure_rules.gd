extends "res://tests/test_case.gd"
## 모험 모드 A2 규칙: 만남(EncounterRules)·한 판 상태(AdventureRun)·별(StageScore)·통통 꽃·책 발판.
## CP-11 틀려도 잃지 않음, CP-12 응답 시간을 보상에 쓰지 않음을 규칙 수준에서 확인한다.


func test_normal_correct_becomes_friend() -> void:
	var s := EncounterRules.new_state(EncounterRules.NORMAL)
	ok(EncounterRules.triggers(s), "처음엔 닿으면 문제")
	ok(not EncounterRules.blocks(s), "보통 흐림이는 길을 막지 않음")
	eq(EncounterRules.plan(s)["hints_open"], 0, "첫 문제 힌트 닫힘")
	var r := EncounterRules.on_answer(s, true)
	eq(r["outcome"], "friend")
	eq(r["shards"], 3, "빛 조각 3개")
	ok(EncounterRules.is_friend(r["state"]))
	ok(not EncounterRules.triggers(r["state"]), "친구는 다시 문제 안 냄")


func test_normal_wrong_gives_retry_or_pass_and_loses_nothing() -> void:
	var s := EncounterRules.new_state(EncounterRules.NORMAL)
	var r := EncounterRules.on_answer(s, false)
	eq(r["outcome"], "retry")
	eq(r["choices"], ["retry", "pass"])
	eq(r["hearts_lost"], 0, "CP-11 하트")
	eq(r["coins_lost"], 0, "CP-11 코인")
	eq(r["shards_lost"], 0, "CP-11 빛 조각")
	eq(EncounterRules.plan(r["state"])["hints_open"], 1, "두 번째부터 힌트 열림")
	var p := EncounterRules.on_pass(r["state"])
	ok(p["ok"])
	eq(p["state"]["status"], EncounterRules.PASSED)
	ok(not EncounterRules.triggers(p["state"]), "지나간 흐림이는 다시 안 막음")
	ok(not EncounterRules.is_friend(p["state"]))


func test_gate_escalates_and_always_opens() -> void:
	var s := EncounterRules.new_state(EncounterRules.GATE)
	ok(EncounterRules.blocks(s), "문지기는 길을 막음")
	ok(not EncounterRules.on_pass(s)["ok"], "문지기는 지나가기 없음")
	var plans: Array = []
	var outcome := ""
	for i in 10:
		plans.append(EncounterRules.plan(s))
		var r := EncounterRules.on_answer(s, false)
		eq(r["hearts_lost"] + r["coins_lost"] + r["shards_lost"], 0, "CP-11 문지기")
		s = r["state"]
		outcome = String(r["outcome"])
		if outcome == "helped_open":
			ok(r["reveal"], "미미가 정답을 읽어 줌")
			eq(r["shards"], 3)
			eq(i, 3, "4번째 틀림에서 열림")
			break
		eq(r["choices"], ["retry"], "문지기는 다시 도전만")
	eq(outcome, "helped_open", "결국 열림")
	ok(not EncounterRules.blocks(s), "열린 뒤 길 막지 않음")
	ok(EncounterRules.is_friend(s), "도움 받아 열려도 친구(별 ③ 인정)")
	eq(plans[0], {"hints_open": 0, "level_drop": 0}, "1회차")
	eq(plans[1], {"hints_open": 0, "level_drop": 0}, "2회차")
	eq(plans[2], {"hints_open": 1, "level_drop": 0}, "2번 틀린 뒤 힌트")
	eq(plans[3], {"hints_open": 1, "level_drop": 1}, "3번 틀린 뒤 쉬운 문제")


func test_gate_correct_on_retry_opens() -> void:
	var s := EncounterRules.new_state(EncounterRules.GATE)
	s = EncounterRules.on_answer(s, false)["state"]
	var r := EncounterRules.on_answer(s, true)
	eq(r["outcome"], "friend")
	ok(not EncounterRules.blocks(r["state"]))


func test_no_time_input_in_rules() -> void:
	# CP-12: 만남 규칙과 별 규칙에는 시간이 들어갈 자리가 없다. 보상 규칙도 시간을 받지 않는다.
	var src := FileAccess.get_file_as_string("res://scripts/domain/adventure/encounter_rules.gd")
	src += FileAccess.get_file_as_string("res://scripts/domain/adventure/stage_score.gd")
	src += FileAccess.get_file_as_string("res://scripts/domain/adventure/adventure_run.gd")
	for w in ["msec", "_ms", "elapsed", "seconds", "time_"]:
		ok(src.find(w) < 0, "모험 규칙에 시간 단어 없음: " + w)
	# 같은 답·같은 힌트면 빠르든 느리든 경험치·코인이 같다(보상은 시간을 받지 않음)
	eq(RewardRules.answer_exp(2, 0, true), 20)
	eq(RewardRules.answer_coins(true, 0), 5)
	eq(RewardRules.answer_coins(false, 0), 0, "틀려도 코인을 빼지 않고 0")


func test_run_hurt_reasons() -> void:
	var run := AdventureRun.new("t", 1, ["a"], Vector2(1, 1))
	for reason in ["wrong", "enemy", "touch", "pass", ""]:
		eq(run.hurt(reason)["lost"], 0, "다치지 않음: " + reason)
	eq(run.hearts, 3)
	eq(run.hurt("thorn")["lost"], 1)
	eq(run.hearts, 2)
	ok(run.eat_fruit("f1"))
	eq(run.hearts, 3)
	ok(not run.eat_fruit("f1"), "같은 열매 두 번 못 먹음")
	ok(run.eat_fruit("f2"))
	eq(run.hearts, 3, "최대 3")
	run.hurt("pit")
	run.hurt("thorn")
	var r := run.hurt("thorn")
	ok(r["restart"], "하트 0이면 다시 하기")
	eq(run.hearts, 3, "다시 하면 하트 3")
	eq(run.restarts, 1)


func test_run_assist_pit_free() -> void:
	var run := AdventureRun.new("t", 1, ["a"], Vector2.ZERO, true)
	eq(run.hurt("pit")["lost"], 0, "도움 모드 낭떠러지는 하트 그대로")
	eq(run.hurt("thorn")["lost"], 1, "도움 모드에서도 가시는 아픔")


func test_run_keeps_shards_and_friends_after_restart() -> void:
	var run := AdventureRun.new("t", 1, ["a", "b"], Vector2.ZERO)
	run.shards_placed = 10
	run.add_enemy("e1", "normal")
	run.take_shard("s1")
	run.take_shard("s2")
	run.enemies["e1"] = EncounterRules.on_answer(run.enemies["e1"], true)["state"]
	run.bonus_shards += 3
	ok(run.light("L1", Vector2(5, 2)))
	ok(not run.light("L1", Vector2(9, 9)), "같은 기둥 두 번 안 켬")
	eq(run.checkpoint, Vector2(5, 2))
	for i in 3:
		run.hurt("thorn")
	eq(run.shards_got(), 5, "다시 해도 빛 조각 그대로")
	eq(run.friends(), 1, "다시 해도 친구 그대로")
	eq(run.shards_total(), 13)
	eq(run.next_topic(), "a")
	eq(run.next_topic(), "b")
	eq(run.next_topic(), "a")


func test_feathers() -> void:
	var run := AdventureRun.new()
	ok(not run.use_feather())
	ok(run.take_feather("h1"))
	ok(not run.take_feather("h1"))
	ok(run.use_feather())
	eq(run.feathers, 0)


func test_stage_score_boundaries() -> void:
	var friend: Dictionary = EncounterRules.on_answer(EncounterRules.new_state("normal"), true)["state"]
	var passed: Dictionary = EncounterRules.on_pass(EncounterRules.on_answer(EncounterRules.new_state("normal"), false)["state"])["state"]
	eq(StageScore.need(40), 32)
	eq(StageScore.need(13), 11)
	eq(StageScore.compute(true, 32, 40, [friend])["stars"], 3, "80% 딱")
	eq(StageScore.compute(true, 31, 40, [friend])["stars"], 2, "80% 아래")
	eq(StageScore.compute(true, 40, 40, [friend, passed])["stars"], 2, "지나가기 쓰면 ③ 없음")
	eq(StageScore.compute(false, 40, 40, [friend])["stars"], 0, "등불을 안 켜면 별 없음")
	eq(StageScore.compute(true, 0, 0, [])["stars"], 3, "빈 스테이지")


func test_set_tile_and_copy() -> void:
	var g := StageGrid.parse(["....", "....", "####"])
	var c := g.copy()
	g.set_tile(1, 1, StageGrid.SOLID)
	ok(g.is_solid(1, 1))
	ok(not c.is_solid(1, 1), "복사본은 따로")
	g.set_tile(99, 1, StageGrid.SOLID)   # 지도 밖은 무시


func _flat() -> StageGrid:
	var rows: Array = []
	for i in 10:
		rows.append(".".repeat(40))
	rows.append("#".repeat(40))
	return StageGrid.parse(rows)


func test_bounce_height() -> void:
	var m := PlatformerMotor.new(_flat(), Vector2(5.5, 1))
	ok(m.on_ground)
	m.launch()
	ok("bounce" in m.events)
	var peak := m.pos.y
	for i in 120:
		m.step(PlatformerMotor.IN_JUMP_HELD)
		peak = maxf(peak, m.pos.y)
	# 15²/(2·30) = 3.75칸
	ok(absf(peak - 1.0 - 3.75) < 0.1, "통통 꽃 높이 3.75칸 (실제 %.3f)" % (peak - 1.0))
	ok(m.on_ground, "다시 땅에")


func test_bounce_not_cut_by_release() -> void:
	var m := PlatformerMotor.new(_flat(), Vector2(5.5, 1))
	m.launch()
	var peak := m.pos.y
	for i in 120:
		m.step(0)   # 버튼을 안 눌러도 높이가 줄지 않음
		peak = maxf(peak, m.pos.y)
	ok(peak - 1.0 > 3.6, "버튼을 떼도 통통 꽃 높이 유지")


## 구덩이 위 움직이는 발판에 올라타 함께 움직이기
func test_mover_ride() -> void:
	var rows: Array = []
	for i in 10:
		rows.append(".".repeat(40))
	rows.append("#####" + ".".repeat(30) + "#####")
	var g := StageGrid.parse(rows)
	var m := PlatformerMotor.new(g, Vector2(3.5, 1))
	var mv := {"x": 5.0, "y": 1.0, "w": 2.0, "dx": 0.0, "dy": 0.0}
	m.movers = [mv]
	# 오른쪽으로 걸어 발판에 올라섬
	for i in 30:
		m.step(PlatformerMotor.IN_RIGHT)
		if m.pos.x > 6.0:
			break
	ok(m.on_ground and m.riding == 0, "발판 위에 섬 (x=%.2f y=%.2f)" % [m.pos.x, m.pos.y])
	# 발판이 오른쪽으로 2초 동안 움직임(초당 2칸)
	var x0 := m.pos.x
	for i in 120:
		mv["x"] = float(mv["x"]) + 2.0 / 60.0
		mv["dx"] = 2.0 / 60.0
		m.step(0)
	ok(absf(m.pos.x - x0 - 4.0) < 0.05, "발판과 함께 4칸 이동 (실제 %.3f)" % (m.pos.x - x0))
	ok(m.on_ground and m.riding == 0, "계속 발판 위")
	eq(m.pos.y, 1.0)
	# 발판이 위로 1칸 올라감
	for i in 30:
		mv["y"] = float(mv["y"]) + 1.0 / 30.0
		mv["dx"] = 0.0
		mv["dy"] = 1.0 / 30.0
		m.step(0)
	ok(absf(m.pos.y - 2.0) < 0.01 and m.on_ground, "올라가는 발판을 따라 올라감 (y=%.3f)" % m.pos.y)


func test_mover_fall_onto_from_above() -> void:
	var g := _flat()
	var m := PlatformerMotor.new(g, Vector2(10.5, 6))
	m.movers = [{"x": 10.0, "y": 4.0, "w": 2.0, "dx": 0.0, "dy": 0.0}]
	for i in 60:
		m.step(0)
	ok(m.on_ground and absf(m.pos.y - 4.0) < 0.001, "위에서 떨어져 발판에 내려앉음 (y=%.3f)" % m.pos.y)
	# 아래에서 뛰어오르면 통과(얇은 발판처럼)
	var m2 := PlatformerMotor.new(g, Vector2(10.5, 1))
	m2.movers = [{"x": 10.0, "y": 2.5, "w": 2.0, "dx": 0.0, "dy": 0.0}]
	m2.step(PlatformerMotor.IN_JUMP_PRESSED | PlatformerMotor.IN_JUMP_HELD)
	var top := m2.pos.y
	for i in 60:
		m2.step(PlatformerMotor.IN_JUMP_HELD)
		top = maxf(top, m2.pos.y)
		if m2.on_ground and i > 5:
			break
	ok(top > 2.5, "아래에서 통과해 올라감")
	ok(absf(m2.pos.y - 2.5) < 0.001 and m2.on_ground, "내려오며 발판 윗면에 섬 (y=%.3f)" % m2.pos.y)


func test_no_movers_motor_unchanged() -> void:
	# movers가 비어 있으면 A1 재생 결과가 그대로(test_adventure_replay가 전체 확인). 여기선 간단히 riding만.
	var m := PlatformerMotor.new(_flat(), Vector2(5.5, 1))
	for i in 30:
		m.step(PlatformerMotor.IN_RIGHT)
	eq(m.riding, -1)
