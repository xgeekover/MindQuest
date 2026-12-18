extends "res://tests/test_case.gd"

const Bot := preload("res://tests/fixtures/dodge_bot.gd")
## 모험 모드 A3 보스 규칙: BossRules(게이지·구간·도움 사다리·특별 문제 고르기)와 BossArena(안개 공).
## 완료 기준: 게이지가 절대 다시 차지 않음, 오답만 해도 결국 이김, 학년군별 칸 수(docs/adventure/04 §3).


func test_gauge_by_band() -> void:
	eq(BossRules.gauge_for(1), 5, "1~2학년 5칸")
	eq(BossRules.gauge_for(2), 6, "3~4학년 6칸")
	eq(BossRules.gauge_for(3), 7, "5~6학년 7칸")
	for b in [1, 2, 3]:
		var s := BossRules.new_state(b)
		eq(s["total"], BossRules.gauge_for(b), "새 싸움 게이지 %d" % b)
		eq(s["cleared"], 0)
		eq(s["phase"], BossRules.DODGE, "피하기 구간부터")
	eq(BossRules.dodge_steps(1), 360, "피하기 6초")
	eq(BossRules.dodge_steps(3), 480, "피하기 8초")


func test_assist_skips_dodge() -> void:
	var s := BossRules.new_state(1, true)
	eq(s["phase"], BossRules.QUESTION, "도움 모드는 바로 문제")
	var r := BossRules.on_answer(s, true, "number")
	eq(r["state"]["phase"], BossRules.QUESTION, "맞힌 뒤에도 피하기 없이 다음 문제")
	r = BossRules.on_answer(r["state"], false, "choice")
	eq(r["state"]["phase"], BossRules.QUESTION, "틀린 뒤에도 피하기 없음")


func test_cycle_dodge_question_dodge() -> void:
	var s := BossRules.new_state(2)
	var r := BossRules.on_answer(s, true)
	eq(r["outcome"], "ignored", "피하기 중에는 답을 받지 않음")
	eq(r["state"]["cleared"], 0)
	s = BossRules.on_dodge_done(s)
	eq(s["phase"], BossRules.QUESTION, "피하기가 끝나면 문제")
	r = BossRules.on_answer(s, true, "number")
	eq(r["outcome"], "cleared")
	eq(r["cleared_now"], 1)
	eq(r["state"]["cleared"], 1, "1칸 걷힘")
	eq(r["state"]["phase"], BossRules.DODGE, "다음 피하기 구간")
	eq(r["state"]["round"], 2)
	s = BossRules.on_dodge_done(r["state"])
	r = BossRules.on_answer(s, false, "choice")
	eq(r["outcome"], "retry")
	eq(r["state"]["cleared"], 1, "틀려도 칸이 다시 차지 않음")
	eq(r["state"]["phase"], BossRules.DODGE, "틀린 뒤에도 피하기 구간")
	eq(r["hearts_lost"] + r["coins_lost"], 0, "CP-11")


func test_hearts_out_keeps_gauge() -> void:
	var s := BossRules.new_state(1)
	s = BossRules.on_dodge_done(s)
	s = BossRules.on_answer(s, true)["state"]
	s = BossRules.on_dodge_done(s)
	s = BossRules.on_answer(s, true)["state"]
	eq(s["cleared"], 2)
	var s2 := BossRules.on_hearts_out(s)
	eq(s2["cleared"], 2, "OD-A05 A: 하트 0이어도 걷힌 칸 유지")
	eq(s2["phase"], BossRules.DODGE, "피하기 구간만 다시")
	eq(s2["dodge_restarts"], 1)


func test_help_ladder_and_final_flag() -> void:
	var s := BossRules.on_dodge_done(BossRules.new_state(1))
	eq(BossRules.plan(s, 1)["level"], 2, "난이도 2~3: 적응 단계 1이어도 2")
	eq(BossRules.plan(s, 5)["level"], 3, "난이도 최대 3")
	eq(BossRules.plan(s, 3)["hints_open"], 0)
	var plans: Array = []
	var outcome := ""
	for i in 6:
		plans.append(BossRules.plan(s, 3))
		var r := BossRules.on_answer(s, false, "number")
		outcome = String(r["outcome"])
		s = BossRules.on_dodge_done(r["state"])
		if outcome == "helped":
			ok(r["reveal"], "미미가 정답을 읽어 줌")
			eq(i, 3, "4번째 틀림에서 도움")
			break
	eq(outcome, "helped")
	eq(s["cleared"], 1, "도움으로 1칸 걷힘")
	eq(s["wrong_on_cell"], 0, "다음 칸은 처음부터")
	eq(plans[1]["hints_open"], 0)
	eq(plans[2]["hints_open"], 1, "2번 틀린 뒤 힌트")
	eq(plans[3]["level"], 2, "3번 틀린 뒤 가장 쉬운 단계")
	ok(plans[3]["easier"], "쉬운 문제 표시")
	# 마지막 큰 문제
	while int(s["cleared"]) < int(s["total"]) - 1:
		s = BossRules.on_dodge_done(BossRules.on_answer(s, true)["state"])
	ok(BossRules.is_final(s), "남은 칸 1이면 마지막 큰 문제")
	ok(BossRules.plan(s, 2)["final"])
	var r := BossRules.on_answer(s, true, "number")
	eq(r["outcome"], "won")
	ok(BossRules.is_won(r["state"]))
	eq(BossRules.remaining(r["state"]), 0)


func test_gauge_never_refills_and_always_wins() -> void:
	# 모든 순서의 맞힘·틀림·하트 0을 섞어도 cleared는 줄지 않고, 오답만 해도 이긴다
	for band in [1, 2, 3]:
		var s := BossRules.new_state(band)
		var prev := 0
		var answers := 0
		var guard := 0
		while not BossRules.is_won(s) and guard < 500:
			guard += 1
			if String(s["phase"]) == BossRules.DODGE:
				s = BossRules.on_hearts_out(s) if guard % 3 == 0 else BossRules.on_dodge_done(s)
			else:
				s = BossRules.on_answer(s, false, "choice")["state"]
				answers += 1
			ok(int(s["cleared"]) >= prev, "게이지가 다시 차지 않음")
			prev = int(s["cleared"])
		ok(BossRules.is_won(s), "학년군 %d: 오답만 해도 결국 이김" % band)
		eq(answers, BossRules.gauge_for(band) * BossRules.HELP_AFTER, "칸마다 4번(미미 도움)")
		eq(int(s["helped"]), BossRules.gauge_for(band))


func test_no_time_input() -> void:
	# on_answer는 응답 시간을 받지 않는다(CP-12): 인자 수로 확인
	for m in BossRules.new().get_script().get_script_method_list():
		if String(m["name"]) == "on_answer":
			var names: Array = []
			for a in m["args"]:
				names.append(String(a["name"]))
			ok(not ("ms" in names) and not ("time" in names) and not ("secs" in names), "응답 시간 인자 없음 %s" % [names])


func test_pick_prefers_types_and_difficulty() -> void:
	var c1 := {"id": "a", "type": "choice", "difficulty": 2}
	var c2 := {"id": "b", "type": "number", "difficulty": 2}
	var c3 := {"id": "c", "type": "number", "difficulty": 1}
	var c4 := {"id": "d", "type": "order", "difficulty": 3}
	eq(BossRules.pick([c1, c2], false)["id"], "b", "숫자 입력 먼저")
	eq(BossRules.pick([c3, c1], false)["id"], "a", "난이도 2~3 먼저(같은 점수면 난이도)")
	eq(BossRules.pick([c1, c2], false, "number")["id"], "a", "바로 앞과 같은 유형은 피해 섞기")
	eq(BossRules.pick([c1, c2], true, "number")["id"], "b", "마지막 큰 문제는 유형 우선")
	eq(BossRules.pick([c1, c3], true)["id"], "c", "마지막: 난이도보다 유형")
	eq(BossRules.pick([c1, c4, c2], true)["id"], "d", "순서 유형도 마지막 후보")
	eq(BossRules.pick([], false), {}, "후보 없으면 빈 값")


# ------------------------------------------------------------ 안개 공

func test_arena_throws_alternate_and_deterministic() -> void:
	var a := BossArena.new(1, 1.0, 1.0, 23.0, 19.0)
	var b := BossArena.new(1, 1.0, 1.0, 23.0, 19.0)
	var log_a: Array = []
	var log_b: Array = []
	var feet := Vector2(4.0, 1.0)
	for i in 600:
		feet.x = 4.0 + sin(i * 0.05) * 2.0
		for e in a.step(feet):
			log_a.append("%d:%s" % [i, e])
		for e in b.step(feet):
			log_b.append("%d:%s" % [i, e])
	eq(log_a, log_b, "같은 입력이면 같은 결과")
	var kinds: Array = []
	for e in log_a:
		var k := String(e).split(":")[1]
		if k.begins_with("throw"):
			kinds.append(k)
	ok(kinds.size() >= 3, "10초에 공 3개 이상 (%d)" % kinds.size())
	eq(kinds[0], "throw_roll", "처음엔 굴러오는 공")
	eq(kinds[1], "throw_drop", "다음엔 떨어지는 공")


func test_arena_roll_hits_standing_player_once_then_invuln() -> void:
	var a := BossArena.new(1, 1.0, 1.0, 23.0, 19.0)
	var feet := Vector2(6.0, 1.0)
	var hits := 0
	var first_hit := -1
	for i in 400:
		for e in a.step(feet):
			if e == "hit":
				hits += 1
				if first_hit < 0:
					first_hit = i
	ok(hits >= 1, "가만히 있으면 굴러오는 공에 맞음")
	ok(first_hit > BossArena.FIRST_THROW, "던진 뒤에 맞음")
	var a2 := BossArena.new(1, 1.0, 1.0, 23.0, 19.0)
	var double := 0
	for i in 400:
		var ev := a2.step(feet)
		var c := 0
		for e in ev:
			if e == "hit":
				c += 1
		if c > 1:
			double += 1
	eq(double, 0, "한 걸음에 두 번 맞지 않음")


func test_arena_skilled_bot_never_hit_all_bands() -> void:
	# 공정함: 굴러오는 공은 뛰어넘고 떨어지는 공은 비키는 봇은 50초 동안 한 번도 안 맞는다(모든 학년대, A6: 보스 셋 모두)
	for look in BossArena.PATTERNS.keys():
		for band in [1, 2, 3]:
			var grid := StageGrid.parse(AdvA3Boss.data()["rows"])
			var m := PlatformerMotor.new(grid, grid.cell_to_feet(3, 9))
			var a := BossArena.new(band, m.pos.y, 1.0, float(grid.width - 1), 15.0, look)
			for i in 3000:
				m.step(Bot.bits(a, m))
				a.step(m.pos)
			ok(a.throws >= 13, "%s 학년대 %d: 공을 충분히 던짐 (%d)" % [look, band, a.throws])
			eq(a.hits, 0, "%s 학년대 %d: 잘 피하면 안 맞음" % [look, band])


func test_arena_never_sends_both_kinds_at_once() -> void:
	# 굴러오는 공이 주인공을 지나가기 전에는 떨어지는 공이 없고, 떨어지는 공이 있는 동안 굴러오는 공을 던지지 않는다
	for look in BossArena.PATTERNS.keys():
		for band in [1, 2, 3]:
			var a := BossArena.new(band, 1.0, 1.0, 23.0, 19.0, look)
			var feet := Vector2(5.0, 1.0)
			var bad := 0
			var two_drops := 0
			for i in 2000:
				feet.x = 5.0 + sin(i * 0.013) * 3.0
				for e in a.step(feet):
					if e == "throw_drop":
						for b in a.balls:
							if String(b["kind"]) == "roll" and float(b["x"]) + float(b["r"]) > feet.x - 1.0:
								bad += 1
					elif e == "throw_roll":
						for b in a.balls:
							if String(b["kind"]) == "drop":
								bad += 1
				if a.drop_targets().size() > 1:
					two_drops += 1
			eq(bad, 0, "%s 학년대 %d: 두 가지 공이 함께 오지 않음" % [look, band])
			eq(two_drops, 0, "%s 학년대 %d: 떨어지는 공은 한 번에 하나" % [look, band])


## A6: 보스마다 던지는 차례가 다르다(피하기 길이는 학년군만 따름)
func test_arena_patterns_per_boss() -> void:
	var want := {"mungesem": ["throw_roll", "throw_drop", "throw_roll", "throw_drop"],
		"eolkimi": ["throw_roll", "throw_roll", "throw_drop", "throw_roll"],
		"owl": ["throw_roll", "throw_drop", "throw_drop", "throw_roll"]}
	for look in want.keys():
		var a := BossArena.new(1, 1.0, 1.0, 23.0, 19.0, look)
		var kinds: Array = []
		var feet := Vector2(4.0, 1.0)
		for i in 3000:
			feet.x = 4.0 + sin(i * 0.05) * 2.0
			for e in a.step(feet):
				if String(e).begins_with("throw"):
					kinds.append(e)
			if kinds.size() >= 4:
				break
		eq(kinds.slice(0, 4), want[look], "%s 던지는 차례" % look)
	eq(BossArena.new(1).pattern, "rd", "모르는 모습은 번갈아(뭉게셈과 같음)")
	eq(BossArena.new(1, 1.0, 1.0, 23.0, 19.0, "nobody").pattern, "rd")


func test_arena_drop_targets_player_and_pops() -> void:
	var a := BossArena.new(2, 1.0, 1.0, 23.0, 19.0)
	var feet := Vector2(10.0, 1.0)
	var saw_drop := false
	for i in 400:
		a.step(feet)
		if not a.drop_targets().is_empty():
			saw_drop = true
			eq(float(a.drop_targets()[0]), 10.0, "떨어지는 공은 던질 때 주인공 자리 위")
			break
	ok(saw_drop, "떨어지는 공 던짐")
	a.clear_balls()
	eq(a.balls.size(), 0, "피하기 구간 끝에 공을 치움")
	a.reset()
	eq(a.frame, 0)
