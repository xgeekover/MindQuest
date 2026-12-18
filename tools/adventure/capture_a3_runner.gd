extends Node
## A3 시험 보스 방(adv_a3_boss): 피하기 구간(굴러오는 공·떨어지는 공 그림자), 내려앉은 뭉게셈과 특별 문제 카드,
## 맞힘 결과·게이지, 틀림 → 미미 도움, 마지막 큰 문제, 친구가 된 창, 도움 모드를 찍고,
## 같은 장면에서 드로우콜·노드·메모리·짓는 시간을 잰다.
## 임시 저장소(user://capture_a3)를 쓰고 끝나면 지운다. 답은 시험용 정답표(tests/fixtures/answer_oracle.gd), 피하기는 시험용 봇.

const Oracle := preload("res://tests/fixtures/answer_oracle.gd")
const Bot := preload("res://tests/fixtures/dodge_bot.gd")

var out_dir := ""
var main
var n := 0
var max_draw := 0


func _wait(f: int = 6) -> void:
	for i in f:
		await get_tree().process_frame


func _shot(name: String) -> void:
	await _wait(10)
	if out_dir == "":
		return
	await RenderingServer.frame_post_draw
	var img := get_tree().root.get_texture().get_image()
	n += 1
	var path := "%s/%02d_%s.png" % [out_dir, n, name]
	img.save_png(path)
	print("saved ", path)


func _sample(label: String) -> void:
	await _wait(30)
	var dc := int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	max_draw = maxi(max_draw, dc)
	var d := {
		"label": label,
		"draw_calls": dc,
		"draw_calls_3d_visible": get_viewport().get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME),
		"draw_calls_canvas": get_viewport().get_render_info(Viewport.RENDER_INFO_TYPE_CANVAS, Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME),
		"primitives": Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME),
		"nodes": Performance.get_monitor(Performance.OBJECT_NODE_COUNT),
		"static_mem_mb": snappedf(Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0, 0.1),
		"region": main.regions.current_id(),
		"last_build_ms": snappedf(main.regions.last_build_ms, 0.1),
	}
	print("PERF ", JSON.stringify(d))


func _follow(st: BossRegion) -> void:
	st.cam.follow(st.player.motor.pos, st.player.motor.facing, 0.0, true)


## 봇으로 피하면서 cond가 참이 될 때까지(최대 limit걸음)
func _dodge_until(st: BossRegion, cond: Callable, limit: int = 2000) -> void:
	for i in limit:
		if cond.call() or st.card != null:
			break
		st.player.step_once(Bot.bits(st.arena, st.player.motor))
	_follow(st)


func _until_card(st: BossRegion) -> BossCard:
	_dodge_until(st, func(): return st.card != null, 3000)
	return st.card


func _answer(card: BossCard, right: bool) -> void:
	card.answer_with(Oracle.right(card._p["q"]) if right else Oracle.wrong(card._p["q"]))


func _confirm(st: BossRegion, card: BossCard) -> void:
	card.confirm()
	await _wait(6)
	st.player.input_enabled = false


func run() -> void:
	if out_dir != "":
		DirAccess.make_dir_recursive_absolute(out_dir)
	Game.repository = JsonFileRepository.new("user://capture_a3")
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)
	Settings.config_path = "user://capture_a3_settings.cfg"
	Settings.reduce_motion = true
	Settings.master_volume = 0.0
	get_tree().root.size = Vector2i(1280, 720)
	main = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	await _wait(20)
	Game.new_profile(1, "하늘", 2, {})
	Game.complete_tutorial()
	main.enter_town()
	await _wait(20)
	main.world.player.global_position = Vector3(0, 0, 4)
	await _sample("A_town_before")
	var mem_town := Performance.get_monitor(Performance.MEMORY_STATIC)
	var nodes_town := Performance.get_monitor(Performance.OBJECT_NODE_COUNT)
	if not main.regions.has_region(AdvA3Boss.ID):
		push_error("A3 보스 방이 등록되지 않음(디버그 실행인지 확인)")
		get_tree().quit(1)
		return
	main.regions.switch_to(AdvA3Boss.ID, "", true)
	await _wait(10)
	var st := main.regions.current as BossRegion
	st.player.input_enabled = false
	print("MEM ", JSON.stringify({"step": "adv_a3_build_ms", "ms": snappedf(main.regions.last_build_ms, 0.1)}))
	_follow(st)
	await _shot("boss_start_hud")
	await _sample("B_boss_start")
	# 피하기: 굴러오는 공이 다가올 때
	_dodge_until(st, func():
		for b in st.arena.balls:
			if String(b["kind"]) == "roll" and float(b["x"]) - st.player.motor.pos.x < 3.0:
				return true
		return false)
	await _shot("dodge_roll_ball")
	await _sample("C_dodge_roll")
	# 피하기: 떨어지는 공과 그림자
	_dodge_until(st, func():
		for b in st.arena.balls:
			if String(b["kind"]) == "drop" and float(b["y"]) < st.arena.floor_y + 4.0:
				return true
		return false)
	await _shot("dodge_drop_shadow")
	await _sample("D_dodge_drop")
	# 내려앉은 뭉게셈 + 특별 문제
	var card := _until_card(st)
	await _shot("boss_question")
	await _sample("E_boss_card")
	_answer(card, true)
	await _shot("boss_right")
	await _confirm(st, card)
	await _shot("gauge_one_cleared")
	# 틀림 4번 → 미미 도움
	for k in 4:
		card = _until_card(st)
		_answer(card, false)
		if k == 1:
			await _shot("boss_wrong_retry")
		if k == 3:
			await _shot("boss_mimi_helped")
		await _confirm(st, card)
	# 마지막 큰 문제까지 맞히기
	while BossRules.remaining(Adventure.boss) > 1:
		card = _until_card(st)
		_answer(card, true)
		await _confirm(st, card)
	card = _until_card(st)
	await _shot("boss_final_question")
	_answer(card, true)
	await _shot("boss_final_right")
	card.confirm()
	for i in 20:
		if st.win_panel != null:
			break
		await _wait(1)
	await _shot("boss_friend_win")
	await _sample("F_win_panel")
	# 도움 모드
	st.win_panel._choose("again")
	await _wait(6)
	st.player.input_enabled = false
	st.assist = true
	st.start_fight()
	card = _until_card(st)
	await _shot("assist_mode_question")
	card.answer_with(Oracle.right(card._p["q"]))
	card.confirm()
	await _wait(2)
	st.player.input_enabled = false
	# 새는지 보기: 싸움을 처음부터 끝까지 4번(맞힘·틀림 섞어서) 하고 판마다 메모리
	var mems: Array = []
	for k in 4:
		main.close_all_modals()
		await _wait(3)
		st.player.input_enabled = false
		st.assist = false
		st.start_fight()
		var answers := 0
		for guard in 60:
			if BossRules.is_won(Adventure.boss):
				break
			card = _until_card(st)
			if card == null or card.phase != "question":
				push_error("측정: 카드가 안 뜨거나 질문 화면이 아님")
				break
			_answer(card, answers % 3 != 1)
			answers += 1
			card.confirm()
			await _wait(1)
			st.player.input_enabled = false
		for i in 20:
			if st.win_panel != null:
				break
			await _wait(1)
		if st.win_panel:
			st.win_panel.close()
		await _wait(10)
		st.player.input_enabled = false
		mems.append(snappedf(Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0, 0.01))
	print("MEM ", JSON.stringify({"step": "full_fights_x4", "static_mb_after_each": mems,
		"nodes": Performance.get_monitor(Performance.OBJECT_NODE_COUNT)}))
	main.close_all_modals()
	main.regions.switch_to("town", "", true)
	await _wait(40)
	# 드나들기 5번 뒤 마을 메모리
	for i in 5:
		main.regions.switch_to(AdvA3Boss.ID, "", true)
		await _wait(6)
		main.regions.switch_to("town", "", true)
		await _wait(6)
	main.close_all_modals()
	await _wait(30)
	main.world.player.global_position = Vector3(0, 0, 4)
	await _sample("H_town_after_5_round_trips")
	print("MEM ", JSON.stringify({
		"step": "round_trips",
		"town_before_mb": snappedf(mem_town / 1048576.0, 0.1),
		"town_after_mb": snappedf(Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0, 0.1),
		"nodes_before": nodes_town,
		"nodes_after": Performance.get_monitor(Performance.OBJECT_NODE_COUNT),
		"orphans": Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT),
		"max_draw_calls": max_draw,
	}))
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)
	Audio.shutdown()
	await get_tree().create_timer(0.3).timeout
	get_tree().quit()
