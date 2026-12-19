extends "res://tests/test_case.gd"
## W5 섬 2·3과 3D 보스 마당(docs/world3d/03 §10)을 실제 main.tscn에서 이어 본다.
## 모험 지도(세계 2·3도 섬 버튼, 보스 버튼은 3D 보스 마당) → 섬 2(회로 동굴): 등불 랜턴이 없으면 숨은 빛 발판 없음·카드 도움말,
## 랜턴을 받으면 발판 → 옆 시점에서 이긴 보스는 섬에 들어올 때 모양 블록 → 보스 마당: 피하기(안개 공·하트) → 특별 문제 →
## 다 맞혀 친구(도구·도감·모양 블록, 섬으로) → 도움 모드는 피하기 없이 문제 → 저장 왕복. 테스트는 차례로 이어진다.

const Oracle := preload("res://tests/fixtures/answer_oracle.gd")
const DodgeBot := preload("res://tests/fixtures/dodge_bot_3d.gd")

var tree: SceneTree
var main
var _old_repo
var _old_cfg := ""
var _old_reduce := false


func before_all() -> void:
	tree = Engine.get_main_loop()
	_old_repo = Game.repository
	Game.repository = JsonFileRepository.new("user://test_island_w5_region")
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)
	_old_cfg = Settings.config_path
	Settings.config_path = "user://test_island_w5_region_settings.cfg"
	_old_reduce = Settings.reduce_motion
	Settings.reduce_motion = true
	main = load("res://scenes/main.tscn").instantiate()
	tree.root.add_child(main)
	await _frames(3)
	Game.new_profile(1, "섬다섯", 2, {})
	Game.complete_tutorial()
	for w in ["w1", "w2", "w3"]:
		Game.state.adventure.open_world(w)
	Adventure.set_assist(false)
	main.enter_town()
	await _frames(3)


func after_all() -> void:
	var host: RegionHost = main.regions
	main.close_all_modals()
	if host.current_id() != "town":
		host.switch_to("town", "", true)
	main.queue_free()
	await _frames(2)
	Game.unload()
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)
	Game.repository = _old_repo
	Settings.config_path = _old_cfg
	Settings.reduce_motion = _old_reduce


func _frames(n: int = 1) -> void:
	for i in n:
		await tree.process_frame


func _phys(n: int = 1) -> void:
	for i in n:
		await tree.physics_frame


func _wait_idle() -> void:
	for i in 240:
		if not main.regions.busy:
			return
		await tree.process_frame


func _go(region: String, gate: String = "") -> void:
	await _wait_idle()
	main.close_all_modals()
	await _frames(1)
	main.regions.switch_to(region, gate, true)
	await _frames(3)
	await _wait_idle()


func test_01_map_buttons_and_boss_button() -> void:
	await _go(AdventureMapRegion.ID, "from_stage")
	var map := main.regions.current as AdventureMapRegion
	ok(map != null, "모험 지도")
	for w in ["w2", "w3"]:
		map.show_world(w)
		await _frames(1)
		var isl := Content.adv_island_for_world(w)
		ok(map.button_text(String(isl["id"])).begins_with("1. " + String(isl["title"])), "섬 버튼 " + map.button_text(String(isl["id"])))
		eq(map.button_text("%s_s1" % w), "", "옆 시점 스테이지 버튼 없음 " + w)
		ok(map.button_text("%s_boss" % w).begins_with("2."), "보스 버튼 " + w)
	map.show_world("w2")
	await _frames(1)
	for s in ["w2_s1", "w2_s2", "w2_s3"]:
		Game.state.adventure.record_clear(s, {"goal": true, "shards": false, "friends": false})
	ok(map.enter_stage("w2_boss"), "보스 버튼")
	await _frames(3)
	await _wait_idle()
	eq(main.regions.current_id(), "isl_w2_boss", "보스 버튼은 3D 보스 마당(W5)")


func test_02_island2_lantern_steps() -> void:
	ok(not Character.has_tool(Adventure.LANTERN), "랜턴 없음")
	await _go("isl_w2")
	var r := main.regions.current as IslandRegion
	ok(r != null, "섬 2")
	var steps := IslandMap.tool_cell_list(r.def, Adventure.LANTERN)
	eq(steps.size(), 6, "숨은 빛 발판 구역마다 둘")
	for c in steps:
		eq(r.land.get_block(c), 0, "랜턴이 없으면 발판 없음 %s" % c)
	# 카드 기둥 아래에서 도움말
	var card := IslandMap.v3(r.zones()[0]["codex_at"])
	r.player.teleport_local(Vector3(card.x + 3.5, 2, card.z + 0.5))
	await _phys(3)
	ok(r.message_text().contains("등불 랜턴이 있으면"), "카드 도움말: " + r.message_text())
	# 랜턴을 받고 다시 들어오면 발판
	Game.add_item(Adventure.LANTERN)
	await _go(AdventureMapRegion.ID, "from_island")
	await _go("isl_w2")
	r = main.regions.current as IslandRegion
	for c in steps:
		eq(r.land.get_block(c), Content.block_types().num_of("lamp_sky"), "랜턴이 있으면 빛 발판 %s" % c)


func test_03_side_boss_record_gives_shape_blocks() -> void:
	Game.state.adventure.mark_boss("w1")
	await _go("isl_w1")
	var r := main.regions.current as IslandRegion
	for b in r.def["boss_blocks"]:
		ok(Game.state.explore3d.opened("isl_w1").has(String(b)), "옆 시점에서 이긴 보스 → 모양 블록 " + String(b))
		eq(Game.state.build.count(String(b)), 16)
	ok(r.message_text().contains("보스 친구가 준 선물"), r.message_text())
	eq(r.sync_boss_blocks(), 0, "두 번은 안 줌")


func _yard() -> IslandBossRegion:
	return main.regions.current as IslandBossRegion


func test_04_yard_dodge_hit_and_card() -> void:
	await _go("isl_w2_boss")
	var y := _yard()
	ok(y != null, "보스 마당")
	y.manual(true)
	y.start_fight()
	eq(y.phase(), BossRules.DODGE, "피하기 구간부터")
	eq(String(Adventure.boss_enemy), "eolkimi", "세계 2 보스 얽힘이")
	eq(Adventure.run.stage_id, "w2_boss", "기록은 옆 시점 보스 스테이지 칸")
	for i in BossArena.FIRST_THROW + 2:
		y.step_once()
	ok(y.ball_nodes_visible() >= 1, "안개 공이 보임")
	# 머리 위 공에 맞으면 하트 1개
	var hearts := Adventure.run.hearts
	y.arena.invuln = 0
	y.arena.balls.append({"kind": "drop", "p": y.player.position + Vector3(0, 0.6, 0), "v": Vector3(0, -3, 0), "r": 0.5})
	y.step_once()
	eq(Adventure.run.hearts, hearts - 1, "안개 공에 맞으면 하트 1개")
	ok(y.message_text().contains("안개 공에 맞았어요"), y.message_text())
	# 봇으로 피하다 보면 내려앉고 카드
	for i in 2000:
		if y.card != null:
			break
		var inp := DodgeBot.input(y.arena, y.player.motor)
		y.step_once(inp["wish"], inp["jump"])
	ok(y.card != null, "특별 문제 카드")
	eq(y.phase(), BossRules.QUESTION)


func test_05_yard_win_rewards() -> void:
	var y := _yard()
	var guard := 0
	while guard < 20000 and y.win_panel == null:
		guard += 1
		if y.card != null:
			if y.card.phase == "question":
				y.card.answer_with(Oracle.right(y.card._p["q"]))
			elif y.card.phase == "result":
				y.card.confirm()
			continue
		if BossRules.is_won(Adventure.boss):
			await _frames(1)
			continue
		var inp := DodgeBot.input(y.arena, y.player.motor)
		y.step_once(inp["wish"], inp["jump"])
	await _frames(2)
	ok(y.win_panel != null, "다 맞히면 친구")
	ok(Adventure.boss_done("w2"), "세계 2 보스 기록")
	eq(y.boss_node.state, "friend")
	for b in Content.adv_island("isl_w2")["boss_blocks"]:
		ok(Game.state.explore3d.opened("isl_w2").has(String(b)), "모양 블록 열림 " + String(b))
	eq(y.last_blocks.size(), 3, "이긴 창에 모양 블록 셋")
	var bl := y.win_panel.find_child("Blocks", true, false) as Label
	ok(bl != null and bl.text.contains("돌 기둥"), "이긴 창: " + (bl.text if bl else ""))
	var rw := y.win_panel.find_child("Reward", true, false) as Label
	ok(rw != null and rw.text.contains("모양 블록 3종"), "받은 것: " + (rw.text if rw else ""))
	y.win_panel._choose("town")
	await _frames(3)
	await _wait_idle()
	eq(main.regions.current_id(), "isl_w2", "섬으로")
	# 리뷰 M3: 보스 문 앞에 서고, 이미 켠 구역의 큰 흐림이는 비켜서 길을 막지 않는다
	var r := main.regions.current as IslandRegion
	var bd := IslandMap.v3(r.def["boss_door"]["at"])
	ok(Vector2(r.player.position.x - bd.x, r.player.position.z - bd.z).length() < 3.0, "보스 문 앞으로 돌아옴 %s" % r.player.position)
	ok(r.near_boss_door(), "보스 문 버튼")
	ok(r.message_text().contains("돌아왔어요"), r.message_text())
	var gate: IslandEnemy = r.enemies["i2z3_g"]
	for c in IslandMap.gate_cells(IslandMap.v3(r.zones()[2]["enemies"][3]["at"])):
		ok(not r.land.blockers.has(c), "켠 구역은 큰 흐림이 벽 없음 %s" % c)
	ok(gate.position.distance_to(gate.a) > 2.0, "큰 흐림이가 틈 옆으로 비킴")
	ok(not r.gate_open(2), "그래도 등불을 다시 켜려면 큰 흐림이와 문제")


func test_06_yard_assist_and_island_door() -> void:
	Adventure.set_assist(true)
	await _go("isl_w3_boss")
	var y := _yard()
	y.manual(true)
	y.start_fight()
	eq(y.phase(), BossRules.QUESTION, "도움 모드: 피하기 없이 문제")
	for i in IslandBossRegion.BETWEEN_STEPS + 2:
		y.step_once()
	ok(y.card != null, "곧 카드")
	main.close_all_modals()
	Adventure.set_assist(false)
	ok(y.go_island(), "섬으로 버튼")
	await _frames(3)
	await _wait_idle()
	eq(main.regions.current_id(), "isl_w3")
	# 섬 3 보스 문: 구역 3 전에는 닫힘, 켜면 3D 마당
	var r := main.regions.current as IslandRegion
	var bd := IslandMap.v3(r.def["boss_door"]["at"])
	r.player.teleport_local(Vector3(bd.x + 0.5, bd.y, bd.z + 1.5))
	await _phys(2)
	ok(not r.go_boss(), "구역 3 등불 전에는 닫힘")
	for s in ["w3_s1", "w3_s2", "w3_s3"]:
		Game.state.adventure.record_clear(s, {"goal": true, "shards": false, "friends": false})
	ok(r.go_boss(), "보스 문 → 3D 마당")
	await _frames(3)
	await _wait_idle()
	eq(main.regions.current_id(), "isl_w3_boss")


func test_06b_first_person_becomes_third_in_yard() -> void:
	var old := Settings.camera_mode
	Settings.camera_mode = "first"
	await _go("isl_w1_boss")
	var y := _yard()
	eq(y.rig.current_mode(), "third", "마당에서는 내 눈으로 대신 뒤에서 보기(떨어지는 공이 보이게)")
	Settings.camera_mode = "iso"
	EventBus.settings_changed.emit()
	eq(y.rig.current_mode(), "iso")
	ok(y.rig.target != y.player, "위에서 보기는 주인공과 보스 사이를 봄")
	Settings.camera_mode = old


func test_06c_map_syncs_old_boss_blocks() -> void:
	Game.state.adventure.mark_boss("w3")
	ok(not Game.state.explore3d.opened("isl_w3").has("pillar_wood"), "아직 없음")
	await _go(AdventureMapRegion.ID, "from_island")
	for b in Content.adv_island("isl_w3")["boss_blocks"]:
		ok(Game.state.explore3d.opened("isl_w3").has(String(b)), "섬에 가지 않아도 지도에서 맞춤 " + String(b))
	var map := main.regions.current as AdventureMapRegion
	ok(map.status_text().contains("보스 친구가 준 선물"), map.status_text())


func test_07_save_roundtrip() -> void:
	await _go(AdventureMapRegion.ID, "from_island")
	ok(Game.save_now())
	var opened := Game.state.explore3d.opened("isl_w2")
	var bag := Game.state.build.count("pillar_stone")
	Game.unload()
	ok(Game.load_profile(1), "다시 열기")
	eq(Game.state.explore3d.opened("isl_w2"), opened, "섬 2 연 블록 그대로")
	eq(Game.state.build.count("pillar_stone"), bag, "가방 그대로")
	ok(Adventure.boss_done("w2"), "보스 기록 그대로")
	main.enter_town()
	await _frames(3)
