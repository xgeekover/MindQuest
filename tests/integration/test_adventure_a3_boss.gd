extends "res://tests/test_case.gd"
## 모험 모드 A3: 숨은 시험 보스 방 `adv_a3_boss` (T-A3-01~04). 실제 main.tscn에서 마을 → 보스 방으로 가서
## 피하기 구간(안개 공·하트)·내려앉기·특별 문제 카드·게이지·하트 0이면 피하기만 다시·도움 모드·이기기·중간에 나가기를 본다.
## 마지막 두 테스트는 봇이 처음부터 끝까지 싸운다(다 맞히기 / 다 틀리기 → 미미 도움으로도 결국 이김).
## 걸음은 player.step_once로 직접 진행한다(같은 입력이면 같은 결과).

const Oracle := preload("res://tests/fixtures/answer_oracle.gd")
const Bot := preload("res://tests/fixtures/dodge_bot.gd")

var tree: SceneTree
var main
var _old_repo
var _old_cfg := ""
var _boss_signals: Array = []


func before_all() -> void:
	tree = Engine.get_main_loop()
	_old_repo = Game.repository
	Game.repository = JsonFileRepository.new("user://test_adventure_a3")
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)
	_old_cfg = Settings.config_path
	Settings.config_path = "user://test_adventure_a3_settings.cfg"
	main = load("res://scenes/main.tscn").instantiate()
	tree.root.add_child(main)
	await _frames(3)
	Game.new_profile(1, "보스셋", 2, {})
	main.enter_town()
	await _frames(3)
	EventBus.adventure_boss_cleared.connect(func(w): _boss_signals.append(w))


func after_all() -> void:
	if main.regions.current is StageRegion:
		main.regions.switch_to("town", "", true)
	main.queue_free()
	await _frames(2)
	Game.unload()
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)
	Game.repository = _old_repo
	Settings.config_path = _old_cfg


func _frames(n: int = 1) -> void:
	for i in n:
		await tree.process_frame


func _wait_idle() -> void:
	for i in 180:
		if not main.regions.busy:
			return
		await tree.process_frame


## 보스 방에 (다시) 들어가 새 싸움을 연다. assist를 주면 그 값으로 다시 시작한다.
func _enter(assist = null) -> BossRegion:
	var host: RegionHost = main.regions
	await _wait_idle()
	if host.current is StageRegion:
		host.switch_to("town", "", true)
		await _frames(2)
	main.close_all_modals()   # 앞 테스트가 열어 둔 카드(보스 방을 나간 뒤에 닫는다)
	await _frames(2)
	host.switch_to(AdvA3Boss.ID, "", true)
	# 바로(같은 호출 안에서) 입력을 끈다. 프레임을 기다린 뒤에 끄면 그사이 물리 틱이 실제 시간만큼 걸음을 진행해
	# (무거운 첫 프레임이면 한 프레임에 여러 틱) 피하기 시간이 컴퓨터 빠르기에 따라 달라진다.
	var st := host.current as BossRegion
	if st:
		st.player.input_enabled = false   # 걸음은 테스트가 직접
	await _frames(3)
	if st:
		if assist != null:
			st.assist = bool(assist)
			st.start_fight()
	return st


## 피하기 구간을 걷는 봇 입력: 굴러오는 공은 뛰어넘고, 떨어지는 공 그림자에서는 비킨다(tests/fixtures/dodge_bot.gd)
func _dodge_bits(st: BossRegion) -> int:
	return Bot.bits(st.arena, st.player.motor)


## 카드가 뜰 때까지 걷는다(bits가 -1이면 봇 피하기). 돌려주는 값: 걸은 걸음 수
func _until_card(st: BossRegion, bits: int = 0, limit: int = 2000) -> int:
	for i in limit:
		if st.card != null or st.win_panel != null:
			return i
		st.player.step_once(_dodge_bits(st) if bits < 0 else bits)
	return limit


# ------------------------------------------------------------ 기본

func test_01_registration_and_enter() -> void:
	var host: RegionHost = main.regions
	ok(host.has_region(AdvA3Boss.ID), "디버그 빌드에서 A3 보스 방 등록")
	ok(not (AdvA3Boss.ID in host.region_ids()), "지도에는 안 보임")
	var st := await _enter()
	ok(st != null, "지금 지역이 보스 방")
	if st == null:
		return
	ok(Adventure.has_boss(), "보스 싸움 시작(Adventure.boss)")
	eq(int(Adventure.boss["total"]), 6, "3~4학년 게이지 6칸")
	eq(int(Adventure.boss["cleared"]), 0)
	ok(not st.assist, "3~4학년 기본은 도움 모드 꺼짐")
	eq(st.phase(), BossRules.DODGE, "피하기 구간부터")
	eq(st.dodge_left, BossRules.dodge_steps(2), "피하기 7초가 가득(걸음은 테스트만 진행)")
	eq(st.boss_hud.total_cells(), 6, "게이지 막대 6칸")
	eq(st.boss_hud.cleared_cells(), 0)
	ok(st.boss_hud.caption.text.contains("6칸"), "게이지 글자: " + st.boss_hud.caption.text)
	eq(st.boss_hud.hearts_label.text, "♥♥♥", "하트 3")
	ok(st.ui.visible and st.boss_hud.is_visible_in_tree(), "보스 HUD 보임")
	ok(not main.hud.visible, "마을 HUD 숨김")
	ok(st.get_node_or_null("GoalLantern") == null, "보스 방에는 큰 등불 없음")
	ok(st.boss_node != null and st.boss_node.state == "float", "뭉게셈이 떠 있음")
	ok(st.status_text().contains("안개 공"), "안내: " + st.status_text())


func test_02_dodge_then_land_then_card() -> void:
	var st := await _enter(false)
	var n := _until_card(st, -1)
	ok(st.card != null, "피하기 구간이 끝나면 특별 문제 카드")
	if st.card == null:
		return
	var need := BossRules.dodge_steps(2) + BossRegion.LAND_STEPS
	ok(n >= need - 1 and n <= need + 2, "피하기 7초 + 내려앉기 뒤 (%d걸음)" % n)
	eq(st.phase(), BossRules.QUESTION)
	eq(st.boss_node.state, "tired", "뭉게셈이 내려앉아 눈을 감음")
	eq(st.ball_nodes_visible(), 0, "안개 공은 모두 사라짐")
	ok(main.top_modal() == st.card, "창으로 뜸")
	await _frames(2)
	ok(not st.player.input_enabled, "세상이 멈춤")
	ok(not st.ui.visible, "카드가 뜬 동안 보스 HUD·화면 버튼 숨김")
	ok(not st.card.closable, "닫기 버튼 없음")
	var q: Dictionary = st.card._p["q"]
	var d := int(q.get("difficulty", 0))
	ok(d >= 2 and d <= 3, "특별 문제 난이도 2~3 (%d)" % d)
	ok(String(st.card._p["topic"]) in Adventure.run.topics, "이번 판 주제")
	eq(st.card.title_text, "뭉게셈의 특별 문제")


func test_03_right_answer_clears_cell() -> void:
	var st := await _enter(false)
	_until_card(st, -1)
	var card := st.card
	if card == null:
		fail("카드가 안 뜸")
		return
	var coins0 := Game.coins()
	var log0: int = Game.data["answer_log"].size()
	card.answer_with(Oracle.right(card._p["q"]))
	eq(card.phase, "result", "결과 화면")
	eq(String(card.last["outcome"]), "cleared", "맞힘 → 1칸 걷힘")
	eq(int(card.last["cleared"]), 1)
	ok(Game.coins() > coins0, "코인 받음(학습 세션과 같은 채점)")
	eq(Game.data["answer_log"].size(), log0 + 1, "답 기록 1개")
	card.confirm()
	ok(st.card == null, "카드 닫힘")
	eq(st.phase(), BossRules.DODGE, "다음 피하기 구간")
	eq(st.boss_hud.cleared_cells(), 1, "게이지 막대 1칸 걷힘")
	ok(st.boss_node.clear_ratio > 0.1, "뭉게셈 몸이 밝아짐")
	eq(st.boss_node.state, "float", "다시 떠오름")
	eq(st.dodge_left, BossRules.dodge_steps(2), "피하기 시간 다시 가득")
	await _frames(2)
	ok(st.player.input_enabled, "다시 움직일 수 있음")
	ok(st.ui.visible, "보스 HUD 다시 보임")
	st.player.input_enabled = false


func test_04_wrong_answer_keeps_gauge() -> void:
	var st := await _enter(false)
	_until_card(st, -1)
	st.card.answer_with(Oracle.right(st.card._p["q"]))
	st.card.confirm()
	_until_card(st, -1)
	var card := st.card
	var hearts0 := Adventure.run.hearts
	var coins0 := Game.coins()
	card.answer_with(Oracle.wrong(card._p["q"]))
	eq(String(card.last["outcome"]), "retry", "틀림")
	eq(int(card.last["cleared"]), 1, "걷힌 칸 그대로(다시 차지 않음)")
	eq(Adventure.run.hearts, hearts0, "CP-11 틀려도 하트 그대로")
	ok(Game.coins() >= coins0, "CP-11 틀려도 코인 그대로")
	ok(String(card.last.get("explanation", "")) != "" or String(card.last.get("answer_text", "")) != "", "정답·해설")
	card.confirm()
	eq(st.boss_hud.cleared_cells(), 1)
	eq(st.phase(), BossRules.DODGE, "틀려도 다음 피하기 구간")


func test_05_fog_ball_hits_and_hearts_out_restart() -> void:
	var st := await _enter(false)
	# 1칸 걷어 두고
	_until_card(st, -1)
	st.card.answer_with(Oracle.right(st.card._p["q"]))
	st.card.confirm()
	var run := Adventure.run
	run.hearts = 1   # 이미 두 번 맞은 셈(한 구간에 공은 2~3개뿐이라)
	var start_hearts := run.hearts
	var hits := 0
	var restarted := false
	var cleared_seen: Array = []
	# 가만히 서 있으면 안개 공에 맞는다
	for i in 3000:
		var h0 := run.hearts
		st.player.step_once(0)
		cleared_seen.append(int(Adventure.boss["cleared"]))
		if run.hearts < h0 or int(Adventure.boss["dodge_restarts"]) > 0:
			hits += 1   # 하트 0이 되는 걸음에는 곧바로 하트 3개로 다시 찬다
		if int(Adventure.boss["dodge_restarts"]) > 0:
			restarted = true
			break
		if st.card != null:
			break
	ok(start_hearts >= 1, "시작 하트 %d" % start_hearts)
	ok(hits >= 1, "안개 공에 맞으면 하트 -1 (%d번)" % hits)
	ok(restarted, "하트가 다 떨어지면 피하기 구간만 다시")
	eq(run.hearts, 3, "하트 3개로 다시")
	eq(int(Adventure.boss["cleared"]), 1, "OD-A05 A: 걷힌 칸 그대로")
	eq(st.phase(), BossRules.DODGE)
	eq(st.dodge_left, BossRules.dodge_steps(2), "피하기 시간 처음부터")
	ok(st.player.motor.pos.distance_to(st.spawn_feet) < 0.01, "처음 자리에서 다시")
	ok(st.status_text().contains("걷힌 안개는 그대로"), "안내: " + st.status_text())
	var never_less := true
	for c in cleared_seen:
		if int(c) < 1:
			never_less = false
	ok(never_less, "피하는 동안 게이지가 다시 차지 않음")


func test_06_assist_skips_dodge() -> void:
	var st := await _enter(true)
	eq(st.phase(), BossRules.QUESTION, "도움 모드는 바로 문제 차례")
	ok(st.status_text().contains("도움 모드"), "윗줄에 도움 모드")
	var n := _until_card(st, 0, 200)
	ok(st.card != null and n <= BossRegion.BETWEEN_STEPS + 1, "피하기 없이 곧 카드 (%d걸음)" % n)
	eq(st.arena.throws, 0, "안개 공을 던지지 않음")
	st.card.answer_with(Oracle.right(st.card._p["q"]))
	st.card.confirm()
	eq(st.phase(), BossRules.QUESTION, "맞힌 뒤에도 피하기 없이 다음 문제")
	n = _until_card(st, 0, 200)
	ok(st.card != null and n <= BossRegion.BETWEEN_STEPS + 1, "다음 카드 (%d걸음)" % n)
	eq(st.arena.throws, 0)
	eq(Adventure.run.hearts, 3)


func test_07_band_gauges() -> void:
	var b0 := Game.band()
	for band in [1, 3]:
		Game.set_band(band)
		var st := await _enter(false)
		eq(int(Adventure.boss["total"]), BossRules.gauge_for(band), "학년군 %d 게이지" % band)
		eq(st.boss_hud.total_cells(), BossRules.gauge_for(band), "막대 칸 수 %d" % band)
		eq(st.dodge_left, BossRules.dodge_steps(band), "피하기 걸음 %d" % band)
	Game.set_band(b0)
	await _enter()


func test_08_exit_mid_fight() -> void:
	var st := await _enter(false)
	_until_card(st, -1)
	st.card.answer_with(Oracle.right(st.card._p["q"]))
	st.card.confirm()
	await _frames(2)
	st.player.input_enabled = false
	for i in 30:
		st.player.step_once(0)
	main.regions.switch_to("town", "", true)
	await _frames(3)
	ok(not Adventure.has_run() and not Adventure.has_boss(), "중간에 나가면 싸움이 사라짐")
	eq(main.regions.current_id(), "town")
	ok(main.hud.visible, "마을 HUD 다시 보임")


func test_09_fade_in_pauses_fight() -> void:
	# 실제 놀이처럼 페이드로 들어오면, 화면이 밝아지는 동안 안개 공과 피하기 시간이 멈춰 있다(3.11.3)
	var host: RegionHost = main.regions
	await _wait_idle()
	if host.current is StageRegion:
		host.switch_to("town", "", true)
		await _frames(2)
	main.close_all_modals()
	await _frames(2)
	var rm := Settings.reduce_motion
	Settings.reduce_motion = false
	ok(host.switch_to(AdvA3Boss.ID), "페이드로 보스 방에 들어감")
	var seen := 0
	var moved := 0
	for i in 240:
		if not host.busy:
			break
		var st := host.current as BossRegion
		if st != null and st.phase() == BossRules.DODGE:
			seen += 1
			if st.dodge_left != BossRules.dodge_steps(2) or st.arena.frame != 0:
				moved += 1
		await tree.process_frame
	Settings.reduce_motion = rm
	ok(not host.busy, "페이드가 끝남")
	ok(seen > 0, "페이드 중에 보스 방을 봄 (%d프레임)" % seen)
	eq(moved, 0, "페이드 중에는 피하기 시간과 안개 공이 그대로")
	var st2 := host.current as BossRegion
	if st2:
		st2.player.input_enabled = false


# ------------------------------------------------------------ 봇: 처음부터 끝까지

var _bot_log: Array = []


## 싸움 하나를 끝까지. right면 다 맞히고, 아니면 다 틀린다. 돌려주는 값: {steps, answers, won}
func _fight(st: BossRegion, right: bool) -> Dictionary:
	_bot_log = []
	var steps := 0
	var answers := 0
	var prev_cleared := 0
	var refilled := false
	var qids: Array = []
	var types: Array = []
	var finals: Array = []
	for guard in 40000:
		if st.win_panel != null:
			break
		if st.card == null and BossRules.is_won(Adventure.boss):
			break   # 이긴 창은 다음 프레임에 뜬다
		if st.card != null:
			var card := st.card
			if card.phase == "question":
				var q: Dictionary = card._p["q"]
				qids.append(String(q["id"]))
				types.append(String(q.get("type", "")))
				if bool(card._p.get("final", false)):
					finals.append(String(q.get("type", "")))
				card.answer_with(Oracle.right(q) if right else Oracle.wrong(q))
				answers += 1
				_bot_log.append([answers, String(card.last.get("outcome", "")), int(card.last.get("cleared", -1))])
			elif card.phase == "result":
				card.confirm()
			if int(Adventure.boss.get("cleared", 0)) < prev_cleared:
				refilled = true
			prev_cleared = int(Adventure.boss.get("cleared", 0))
			continue
		st.player.step_once(_dodge_bits(st))
		steps += 1
		if int(Adventure.boss.get("cleared", 0)) < prev_cleared:
			refilled = true
		prev_cleared = int(Adventure.boss.get("cleared", 0))
	for i in 10:
		if st.win_panel != null:
			break
		await _frames(1)
	return {"steps": steps, "answers": answers, "won": st.win_panel != null, "refilled": refilled,
		"restarts": int(Adventure.boss.get("dodge_restarts", 0)),
		"qids": qids, "types": types, "finals": finals}


func test_20_bot_all_right_wins() -> void:
	var st := await _enter(false)
	_boss_signals.clear()
	var r: Dictionary = await _fight(st, true)
	ok(r["won"], "다 맞히면 이김 (걸음 %d, 답 %d)" % [r["steps"], r["answers"]])
	eq(r["answers"], 6, "6칸 = 특별 문제 6개")
	eq(r["restarts"], 0, "잘 피하는 봇은 하트가 다 떨어지지 않음")
	ok(not r["refilled"], "게이지가 다시 차지 않음")
	var uniq := {}
	for id in r["qids"]:
		uniq[id] = true
	eq(uniq.size(), r["qids"].size(), "한 판 안에서 같은 문제 없음")
	eq(r["finals"].size(), 1, "마지막 큰 문제 1번")
	if r["finals"].size() == 1:
		ok(String(r["finals"][0]) in BossRules.PREFERRED_TYPES, "마지막 큰 문제 유형: " + String(r["finals"][0]))
	eq(_boss_signals, ["w_test"], "보스 친구 신호 1번")
	eq(st.boss_node.state, "friend", "뭉게셈이 노랗게 웃음")
	ok(BossRules.is_won(Adventure.boss))
	var summary := st.win_panel.find_child("Summary", true, false) as Label
	ok(summary != null and summary.text.contains("6개"), "결과: 맞힌 특별 문제 수")
	ok(not summary.text.contains("초"), "걸린 시간 안 보임(CP-12)")
	print("    봇(다 맞힘): 걸음 %d, 답 %d, 유형 %s" % [r["steps"], r["answers"], str(r["types"])])
	# 한 번 더
	st.win_panel._choose("again")
	await _frames(2)
	eq(int(Adventure.boss["cleared"]), 0, "한 번 더: 새 싸움")
	eq(st.phase(), BossRules.DODGE)
	eq(st.boss_node.state, "float")


func test_21_bot_all_wrong_still_wins() -> void:
	var st := await _enter(false)
	_boss_signals.clear()
	var r: Dictionary = await _fight(st, false)
	ok(r["won"], "다 틀려도 결국 이김 (걸음 %d, 답 %d)" % [r["steps"], r["answers"]])
	eq(r["answers"], 6 * BossRules.HELP_AFTER, "칸마다 4번째에 미미 도움")
	eq(r["restarts"], 0, "피하기 24번 동안 하트가 다 떨어지지 않음")
	ok(not r["refilled"], "게이지가 다시 차지 않음")
	var helped := 0
	for e in _bot_log:
		if String(e[1]) in ["helped", "won"]:
			helped += 1
	eq(helped, 6, "미미 도움 6번")
	eq(_boss_signals, ["w_test"], "보스 친구 신호")
	var summary := st.win_panel.find_child("Summary", true, false) as Label
	ok(summary != null and summary.text.contains("미미와 함께 6칸"), "결과: " + (summary.text if summary else ""))
	print("    봇(다 틀림): 걸음 %d, 답 %d" % [r["steps"], r["answers"]])
	st.win_panel._choose("town")
	await _frames(3)
	await _wait_idle()
	eq(main.regions.current_id(), "town", "마을로")


func test_30_debug_launch_option() -> void:
	await _wait_idle()
	if main.regions.current is StageRegion:
		main.regions.switch_to("town", "", true)
		await _frames(2)
	ok(not main.adv_boss_on_enter, "시험 실행에서는 꺼져 있음")
	main.adv_boss_on_enter = true
	Settings.reduce_motion = true
	main.enter_town()
	for i in 60:
		if not main.regions.busy and main.regions.current_id() == AdvA3Boss.ID:
			break
		await _frames(1)
	eq(main.regions.current_id(), AdvA3Boss.ID, "켜면 마을에 들어오자마자 보스 방으로")
	ok(not main.adv_boss_on_enter, "한 번만")
	ok(Adventure.has_boss(), "새 싸움이 열림")
	main.regions.switch_to("town", "", true)
	await _frames(3)
	Settings.reduce_motion = false
	eq(main.regions.current_id(), "town", "마을로 돌아옴")
