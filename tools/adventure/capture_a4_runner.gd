extends Node
## A4 첫 세계(셈셈 들판): 마을 모험 문(닫힘·열림), 모험 지도(처음·깬 뒤), 들판 입구(시작·흐림이 문제·높은 바위 카드),
## 결과 창(처음 보상 줄·다시 깬 보상 줄), 보스와 친구가 된 창(구름 장화·도감 카드), 구름 장화로 카드 줍기,
## 도감 "모험 기록" 탭을 찍고, 같은 장면에서 드로우콜·노드·메모리·짓는 시간을 잰다.
## 임시 저장소(user://capture_a4)를 쓰고 끝나면 지운다. 답은 시험용 정답표(tests/fixtures/answer_oracle.gd).

const Oracle := preload("res://tests/fixtures/answer_oracle.gd")

var out_dir := ""
var main
var n := 0
var max_draw := 0


func _wait(f: int = 6) -> void:
	for i in f:
		await get_tree().process_frame


func _idle() -> void:
	for i in 240:
		if not main.regions.busy:
			return
		await get_tree().process_frame


func _go(region: String, gate: String = "") -> void:
	await _idle()
	main.close_all_modals()
	await _wait(1)
	main.regions.switch_to(region, gate, true)
	await _wait(3)
	await _idle()
	await _wait(6)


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
		"primitives": Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME),
		"nodes": Performance.get_monitor(Performance.OBJECT_NODE_COUNT),
		"static_mem_mb": snappedf(Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0, 0.1),
		"region": main.regions.current_id(),
		"last_build_ms": snappedf(main.regions.last_build_ms, 0.1),
	}
	print("PERF ", JSON.stringify(d))


func _town_at_door() -> void:
	var g: Vector3 = TownWorld.ADV_GATE_POS
	main.world.player.global_position = Vector3(g.x - 1.5, 0, g.z + 4.0)
	await _wait(40)


func _follow(st: StageRegion) -> void:
	st.cam.follow(st.player.motor.pos, st.player.motor.facing, 0.0, true)


func _card_def(st: StageRegion) -> Dictionary:
	for it in st._item_defs:
		if String(it["kind"]) == "codex":
			return it
	return {}


func _beat_boss() -> void:
	var d := Adventure.region_data("w1_boss")
	d["spawn"] = Vector2.ZERO
	Adventure.start_boss(d, false)
	for guard in 60:
		if BossRules.is_won(Adventure.boss):
			break
		if String(Adventure.boss["phase"]) == BossRules.DODGE:
			Adventure.boss_dodge_done()
		var p := Adventure.boss_question()
		if not p.is_empty():
			Adventure.boss_answer(Oracle.right(p["q"]))


func run() -> void:
	if out_dir != "":
		DirAccess.make_dir_recursive_absolute(out_dir)
	Game.repository = JsonFileRepository.new("user://capture_a4")
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)
	Settings.config_path = "user://capture_a4_settings.cfg"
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
	if not main.regions.has_region(AdventureMapRegion.ID):
		push_error("모험 지도가 등록되지 않음(디버그 실행인지 확인)")
		get_tree().quit(1)
		return
	main.world.player.global_position = Vector3(0, 0, 4)
	await _sample("A_town_before")
	var mem_town := Performance.get_monitor(Performance.MEMORY_STATIC)
	var nodes_town := Performance.get_monitor(Performance.OBJECT_NODE_COUNT)
	# 1) 닫힌 모험 문
	await _town_at_door()
	await _shot("town_door_closed")
	await _sample("B_town_door_closed")
	# 2) 수학 배움터 1단계 → 모험 문 열림
	var topics: Array = []
	for t in Content.topics_for("math", Game.band()):
		topics.append(String(t["id"]))
	var guard := 0
	while Progression.facility_stage("math") < 1 and guard < 40:
		Learning.start_session("math", topics[guard % topics.size()])
		while not Learning.is_finished():
			Learning.submit(Oracle.right(Learning.current_question()), 0, 1500)
		Learning.finish_session()
		guard += 1
	await _wait(4)
	main.close_all_modals()
	await _town_at_door()
	await _shot("town_door_open")
	# 3) 모험 지도(처음)
	main.world.adv_gate.interact()
	await _wait(3)
	await _idle()
	await _wait(10)
	await _shot("adventure_map_first")
	await _sample("C_map")
	# 4) 들판 입구 시작
	var map := main.regions.current as AdventureMapRegion
	map.enter_stage("w1_s1")
	await _wait(3)
	await _idle()
	await _wait(10)
	var st := main.regions.current as StageRegion
	st.player.set_input_enabled(false)
	_follow(st)
	await _shot("w1_s1_start")
	await _sample("D_w1_s1_start")
	# 5) 흐림이 문제 카드
	var first_enemy := ""
	for id in st.enemies:
		first_enemy = String(id)
		break
	if first_enemy != "":
		var e: AdvEnemy = st.enemies[first_enemy]
		st.player.respawn(e.feet - Vector2(2.5, 0))
		_follow(st)
		st.start_encounter(first_enemy)
		await _wait(6)
		await _shot("w1_s1_encounter")
		await _sample("E_encounter")
		main.close_all_modals()
		await _wait(4)
		st.player.set_input_enabled(false)
	# 6) 높은 바위 위 도감 카드(아직 장화 없음)
	var cd := _card_def(st)
	if not cd.is_empty():
		st.player.respawn(Vector2(float(cd["feet"].x) - 3.0, st.spawn_feet.y))
		st.player.step_once(0)
		_follow(st)
		await _shot("w1_s1_codex_ledge_no_boots")
		await _sample("F_codex_ledge")
	# 7) 처음 깬 결과 창
	st._finish_stage()
	await _wait(6)
	await _shot("w1_s1_result_first")
	# 8) 다시 깬 결과 창
	st.result_panel._choose("again")
	await _wait(4)
	st.player.set_input_enabled(false)
	st._finish_stage()
	await _wait(6)
	await _shot("w1_s1_result_repeat")
	st.result_panel._choose("town")
	await _wait(3)
	await _idle()
	await _wait(10)
	await _shot("adventure_map_after_clear")
	# 9) 보스 방 모습과 친구가 된 창(보상 줄)
	await _go("w1_boss", "from_map")
	var bs := main.regions.current as BossRegion
	if bs:
		bs.player.input_enabled = false
		bs.cam.follow(bs.player.motor.pos, bs.player.motor.facing, 0.0, true)
		await _shot("w1_boss_start")
		await _sample("G_w1_boss")
	await _go(AdventureMapRegion.ID)
	_beat_boss()
	var r := Adventure.last_boss_reward.duplicate(true)
	Adventure.end_stage()
	var panel := BossWinPanel.new({"total": 6, "right": 6, "helped": 0, "reward": r, "back": "모험 지도로"})
	main.open_modal(panel)
	await _wait(6)
	await _shot("boss_win_reward")
	main.close_all_modals()
	await _wait(3)
	# 10) 구름 장화로 카드 줍기
	await _go("w1_s1", "from_map")
	st = main.regions.current as StageRegion
	st.player.set_input_enabled(false)
	cd = _card_def(st)
	if not cd.is_empty():
		st.player.respawn(cd["feet"])
		st.player.step_once(0)
		_follow(st)
		await _shot("w1_s1_codex_taken_with_boots")
	# 11) 도감 "모험 기록" 탭
	await _go(AdventureMapRegion.ID)
	await _shot("adventure_map_boss_done")
	var cp := CodexPanel.new()
	cp.facility_id = CodexPanel.ADV_TAB
	main.open_modal(cp)
	await _wait(6)
	await _shot("codex_adventure_tab")
	main.close_all_modals()
	await _wait(3)
	# 12) 마을로(모험 문 앞), 드나들기 5번 뒤 메모리
	map = main.regions.current as AdventureMapRegion
	map.go_town()
	await _wait(3)
	await _idle()
	await _wait(20)
	await _shot("town_back_at_door")
	var mems: Array = []
	for i in 5:
		await _go(AdventureMapRegion.ID)
		await _go("w1_s1", "from_map")
		await _go("w1_boss", "from_map")
		await _go("town")
		await _wait(20)
		mems.append(snappedf(Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0, 0.01))
	print("MEM ", JSON.stringify({"step": "town_after_each_round_trip", "static_mb": mems}))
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
