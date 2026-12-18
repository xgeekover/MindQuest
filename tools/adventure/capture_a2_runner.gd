extends Node
## A2 시험 스테이지(adv_a2): 시작 HUD, 흐림이·문제 카드(맞힘·틀림), 반짝이, 문지기 벽·도움, 책 발판·통통 꽃,
## 별 결과 창을 찍고, 같은 장면에서 드로우콜·노드·메모리·짓는 시간을 잰다.
## 임시 저장소(user://capture_a2)를 쓰고 끝나면 지운다. 문제 답은 시험용 정답표(tests/fixtures/answer_oracle.gd)로 넣는다.

const Oracle := preload("res://tests/fixtures/answer_oracle.gd")

var out_dir := ""
var main
var n := 0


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
	var d := {
		"label": label,
		"draw_calls": Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
		"draw_calls_3d_visible": get_viewport().get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME),
		"draw_calls_canvas": get_viewport().get_render_info(Viewport.RENDER_INFO_TYPE_CANVAS, Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME),
		"primitives": Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME),
		"nodes": Performance.get_monitor(Performance.OBJECT_NODE_COUNT),
		"static_mem_mb": snappedf(Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0, 0.1),
		"region": main.regions.current_id(),
		"last_build_ms": snappedf(main.regions.last_build_ms, 0.1),
	}
	print("PERF ", JSON.stringify(d))


func _place(st: StageRegion, feet: Vector2) -> void:
	st.player.respawn(feet)
	st.player.motor.last_safe = feet
	for i in 3:
		st.player.step_once(0)
	st.cam.follow(st.player.motor.pos, st.player.motor.facing, 0.0, true)
	await _wait(4)


func _enemy(st: StageRegion, col: int) -> AdvEnemy:
	for id in st.enemies:
		if int(st.enemies[id].get_meta("col")) == col:
			return st.enemies[id]
	return null


func _touch(st: StageRegion, col: int) -> EncounterCard:
	var e := _enemy(st, col)
	await _place(st, Vector2(e.feet.x - 1.6, e.feet.y))
	for i in 40:
		st.player.step_once(PlatformerMotor.IN_RIGHT)
		if st.encounter:
			break
	st.cam.follow(st.player.motor.pos, st.player.motor.facing, 0.0, true)
	return st.encounter


func run() -> void:
	if out_dir != "":
		DirAccess.make_dir_recursive_absolute(out_dir)
	Game.repository = JsonFileRepository.new("user://capture_a2")
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)
	Settings.config_path = "user://capture_a2_settings.cfg"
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
	if not main.regions.has_region(AdvA2Stage.ID):
		push_error("A2 시험 스테이지가 등록되지 않음(디버그 실행인지 확인)")
		get_tree().quit(1)
		return
	main.regions.switch_to(AdvA2Stage.ID, "", true)
	await _wait(10)
	var st := main.regions.current as StageRegion
	st.player.input_enabled = false
	print("MEM ", JSON.stringify({"step": "adv_a2_build_ms", "ms": snappedf(main.regions.last_build_ms, 0.1)}))
	await _place(st, st.grid.cell_to_feet(4, 9))
	await _shot("stage_start_hud")
	await _sample("B_stage_start")
	# 흐림이와 만남: 문제 카드
	var card := await _touch(st, 7)
	await _shot("encounter_question")
	await _sample("C_encounter_card")
	card.answer_with(Oracle.right(card._p["q"]))
	await _shot("encounter_correct")
	card.confirm()
	await _wait(10)
	st.player.input_enabled = false
	await _place(st, st.grid.cell_to_feet(5, 9))
	await _shot("friend_sparkle")
	# 등불 기둥 켜기 + 책 발판(오른 곳)
	await _place(st, st.grid.cell_to_feet(10, 9))
	for i in 3:
		st.player.step_once(PlatformerMotor.IN_RIGHT)
	await _place(st, Vector2(23.0, 2))
	while st._mover_frame % 300 != 120:
		st.player.step_once(0)
	await _place(st, Vector2(25.0, float(st.player.motor.movers[0]["y"])))
	await _shot("book_lift_top")
	await _sample("D_book_lift")
	# 틀림 → 다시 도전 / 지나가기
	card = await _touch(st, 28)
	card.answer_with(Oracle.wrong(card._p["q"]))
	await _shot("encounter_wrong")
	card.choose_pass()
	await _wait(10)
	st.player.input_enabled = false
	# 통통 꽃 선반
	await _place(st, Vector2(42.8, 5.0))
	await _shot("flower_shelf")
	await _sample("E_flower_shelf")
	# 문지기 벽 → 도움
	card = await _touch(st, 54)
	await _wait(4)
	var wrongs := 0
	while card.phase != "done" and wrongs < 6:
		if card.phase == "question":
			card.answer_with(Oracle.wrong(card._p["q"]))
			wrongs += 1
		if String(card.last.get("outcome", "")) == "helped_open":
			break
		if wrongs == 3:
			await _shot("gate_easier_hint")
		card.choose_retry()
	await _shot("gate_helped")
	card.confirm()
	await _wait(10)
	st.player.input_enabled = false
	await _place(st, st.grid.cell_to_feet(52, 9))
	await _shot("gate_open_friend")
	await _sample("F_gate_open")
	# 큰 등불 → 결과
	await _place(st, st.goal_feet + Vector2(-1.5, 0))
	for i in 30:
		st.player.step_once(PlatformerMotor.IN_RIGHT)
		if st.result_panel:
			break
	await _shot("stage_result")
	await _sample("G_result_panel")
	st.result_panel._choose("town")
	await _wait(40)
	# 드나들기 5번 뒤 마을 메모리
	for i in 5:
		main.regions.switch_to(AdvA2Stage.ID, "", true)
		await _wait(6)
		main.regions.switch_to("town", "", true)
		await _wait(6)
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
	}))
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)
	Audio.shutdown()
	await get_tree().create_timer(0.3).timeout
	get_tree().quit()
