extends Node
## A5 세 세계: 모험 지도 세계 탭 셋, 새 스테이지 8개(시작·장치 자리), 흐림이 무늬(깜빡·잎새) 문제 카드,
## 보스 방 둘(얽힘이·졸음 안개 부엉이), 마을 보스 친구 장식, 도감 "모험 기록" 탭을 찍고,
## 스테이지마다 네 자리에서 드로우콜·노드·메모리를 잰다. 드나들기 5번 뒤 메모리도 본다.
## 임시 저장소(user://capture_a5)를 쓰고 끝나면 지운다. 진행은 저장 칸에 바로 써서 만든다(봇 완주는 시험이 본다).

const NEW_STAGES := ["w1_s2", "w1_s3", "w2_s1", "w2_s2", "w2_s3", "w3_s1", "w3_s2", "w3_s3"]

var out_dir := ""
var main
var n := 0
var max_draw := 0
var max_label := ""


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
	if dc > max_draw:
		max_draw = dc
		max_label = label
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


func _follow(st) -> void:
	st.cam.follow(st.player.motor.pos, st.player.motor.facing, 0.0, true)


## col 열에서 가장 높은 발 디딜 자리(모터 좌표). 없으면 시작 자리.
func _stand(st: StageRegion, col: int) -> Vector2:
	var g := st.base_grid
	for cy in range(g.height - 2, 0, -1):
		if g.is_standable_top(col, cy - 1) and g.tile_at(col, cy) == StageGrid.EMPTY and g.tile_at(col, cy + 1) == StageGrid.EMPTY:
			return Vector2(col + 0.5, cy)
	return st.spawn_feet


func _put(st: StageRegion, col: int) -> void:
	st.player.respawn(_stand(st, col))
	st.player.step_once(0)
	_follow(st)


func run() -> void:
	if out_dir != "":
		DirAccess.make_dir_recursive_absolute(out_dir)
	Game.repository = JsonFileRepository.new("user://capture_a5")
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)
	Settings.config_path = "user://capture_a5_settings.cfg"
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
	# 진행 만들기: 세 세계 열림, 도구 셋
	for w in ["w1", "w2", "w3"]:
		Game.state.adventure.open_world(w)
	for t in [Adventure.BOOTS, Adventure.LANTERN, Adventure.GLOVES]:
		Game.add_item(t)
	# 1) 모험 지도 세계 탭 셋
	await _go(AdventureMapRegion.ID)
	for w in ["w1", "w2", "w3"]:
		var map := main.regions.current as AdventureMapRegion
		map.show_world(w)
		await _wait(10)
		await _shot("map_%s" % w)
		await _sample("B_map_%s" % w)
	# 2) 새 스테이지 8개: 시작 + 장치 자리 셋
	for sid in NEW_STAGES:
		await _go(sid, "from_map")
		var st := main.regions.current as StageRegion
		st.player.set_input_enabled(false)
		_follow(st)
		await _shot("%s_start" % sid)
		await _sample("C_%s_start" % sid)
		var w: int = st.grid.width
		for k in [1, 2, 3]:
			_put(st, int(w * k / 4))
			await _shot("%s_part%d" % [sid, k])
			await _sample("C_%s_part%d" % [sid, k])
		# 흐림이 문제 카드(세계마다 첫 스테이지)
		if sid in ["w2_s1", "w3_s1"]:
			var first := ""
			for id in st.enemies:
				first = String(id)
				break
			var e: AdvEnemy = st.enemies[first]
			st.player.respawn(e.feet - Vector2(2.5, 0))
			_follow(st)
			st.start_encounter(first)
			await _wait(6)
			await _shot("%s_encounter" % sid)
			await _sample("D_%s_encounter" % sid)
			main.close_all_modals()
			await _wait(4)
	# 3) 보스 방 둘
	for bid in ["w2_boss", "w3_boss"]:
		await _go(bid, "from_map")
		var bs := main.regions.current as BossRegion
		bs.player.input_enabled = false
		bs.cam.follow(bs.player.motor.pos, bs.player.motor.facing, 0.0, true)
		await _shot("%s_start" % bid)
		await _sample("E_%s" % bid)
	# 4) 보스 친구 셋 → 마을 장식, 도감 탭
	for w in ["w1", "w2", "w3"]:
		Game.state.adventure.mark_boss(w)
	await _go(AdventureMapRegion.ID)
	var cp := CodexPanel.new()
	cp.facility_id = CodexPanel.ADV_TAB
	main.open_modal(cp)
	await _wait(6)
	await _shot("codex_adventure_tab")
	main.close_all_modals()
	await _wait(3)
	await _go("town")
	await _wait(20)
	var g: Vector3 = TownWorld.ADV_GATE_POS
	main.world.player.global_position = Vector3(g.x - 1.5, 0, g.z + 4.0)
	await _wait(40)
	await _shot("town_boss_friends")
	await _sample("F_town_friends")
	# 5) 드나들기 5번 뒤 메모리
	var mems: Array = []
	for i in 5:
		await _go(AdventureMapRegion.ID)
		await _go(NEW_STAGES[i % NEW_STAGES.size()], "from_map")
		await _go(["w1_boss", "w2_boss", "w3_boss"][i % 3], "from_map")
		await _go("town")
		await _wait(20)
		mems.append(snappedf(Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0, 0.01))
	print("MEM ", JSON.stringify({"step": "town_after_each_round_trip", "static_mb": mems}))
	main.close_all_modals()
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
		"max_draw_calls": max_draw,
		"max_at": max_label,
	}))
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)
	Audio.shutdown()
	await get_tree().create_timer(0.3).timeout
	get_tree().quit()
