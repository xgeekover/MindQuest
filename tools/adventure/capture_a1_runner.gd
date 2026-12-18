extends Node
## A1 시험 스테이지: 시작·가시·언덕·큰 등불(녹화 입력으로 도착)·1~2학년 도움 모드를 찍고,
## 같은 장면에서 드로우콜·노드·메모리·짓는 시간을 잰다. 임시 저장소(user://capture_a1)를 쓰고 끝나면 지운다.

const FIXTURE := "res://tests/fixtures/adventure/adv_test_clear.inputs.json"

var out_dir := ""
var main
var n := 0


func _wait(f: int = 6) -> void:
	for i in f:
		await get_tree().process_frame


func _shot(name: String) -> void:
	await _wait(8)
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


## 모터를 그 칸 위에 세우고 카메라를 바로 맞춘다
func _place(st: StageRegion, col: int, row: int) -> void:
	var p := st.grid.cell_to_feet(col, row)
	st.player.respawn(p)
	for i in 3:
		st.player.step_once(0)
	st.cam.follow(st.player.motor.pos, st.player.motor.facing, 0.0, true)
	await _wait(4)


func run() -> void:
	if out_dir != "":
		DirAccess.make_dir_recursive_absolute(out_dir)
	Game.repository = JsonFileRepository.new("user://capture_a1")
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)
	Settings.config_path = "user://capture_a1_settings.cfg"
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
	if not main.regions.has_region(AdvTestStage.ID):
		push_error("시험 스테이지가 등록되지 않음(디버그 실행인지 확인)")
		get_tree().quit(1)
		return
	main.regions.switch_to(AdvTestStage.ID, "", true)
	await _wait(10)
	var st := main.regions.current as StageRegion
	print("MEM ", JSON.stringify({"step": "adv_test_build_ms", "ms": snappedf(main.regions.last_build_ms, 0.1)}))
	await _shot("stage_start")
	await _sample("B_stage_start")
	# 1칸 계단 위, 앞에 2칸 낭떠러지와 2칸 벽
	await _place(st, 13, 8)
	await _shot("stage_pit_wall")
	await _sample("C_stage_pit_wall")
	# 가시 앞
	await _place(st, 28, 9)
	await _shot("stage_thorns")
	await _sample("D_stage_thorns")
	# 높은 언덕 위(가장 넓게 보이는 곳)
	await _place(st, 49, 5)
	await _shot("stage_hill_top")
	await _sample("E_stage_hill_top")
	# 녹화 입력으로 큰 등불까지
	var doc = JSON.parse_string(FileAccess.get_file_as_string(FIXTURE))
	st.on_enter()
	st.set_input_enabled(false)
	for b in InputReplay.decode(doc["inputs"]):
		st.player.step_once(b)
	st.cam.follow(st.player.motor.pos, st.player.motor.facing, 0.0, true)
	st.set_input_enabled(true)
	print("MEM ", JSON.stringify({"step": "goal_reached", "ok": st.goal_reached}))
	await _shot("stage_goal")
	await _sample("F_stage_goal")
	# 1~2학년: 도움 모드
	main.regions.switch_to("town", "", true)
	await _wait(10)
	Game.new_profile(2, "별이", 1, {})
	Game.complete_tutorial()
	main.enter_town()
	await _wait(10)
	main.regions.switch_to(AdvTestStage.ID, "", true)
	await _wait(10)
	st = main.regions.current as StageRegion
	print("MEM ", JSON.stringify({"step": "band1_assist", "assist": st.assist, "motor_assist": st.player.motor.assist}))
	await _place(st, 10, 8)
	await _shot("stage_assist_band1")
	# 드나들기 5번 뒤 마을 메모리
	for i in 5:
		main.regions.switch_to("town", "", true)
		await _wait(6)
		main.regions.switch_to(AdvTestStage.ID, "", true)
		await _wait(6)
	main.regions.switch_to("town", "", true)
	await _wait(30)
	main.world.player.global_position = Vector3(0, 0, 4)
	await _sample("G_town_after_5_round_trips")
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
