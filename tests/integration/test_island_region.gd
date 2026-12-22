extends "res://tests/test_case.gd"
## W4 3D 탐험 섬(셈셈 들판, docs/world3d/03 §9)을 실제 main.tscn에서 이어 본다.
## 모험 지도 섬 버튼 → 섬(첫 구역·판) → 흐림이 돌아다니고 가까이 오면 멈춤 → 닿으면 문제 카드 → 반짝이·블록 조각 →
## 조각 3개로 색 블록 → 큰 흐림이가 막다가 열림 → 큰 등불: 옆 시점과 같은 기록·다리 → 다음 구역 →
## 안개 바다에 빠지면 구역 처음 자리 → 상자·도감 카드(구름 장화) → 옆 시점에서 깬 기록은 켠 등불(OD-W02 B) → 저장 왕복.
## 테스트는 차례로 이어진다.

const Oracle := preload("res://tests/fixtures/answer_oracle.gd")

var tree: SceneTree
var main
var _old_repo
var _old_cfg := ""
var _old_reduce := false


func before_all() -> void:
	tree = Engine.get_main_loop()
	_old_repo = Game.repository
	Game.repository = JsonFileRepository.new("user://test_island_region")
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)
	_old_cfg = Settings.config_path
	Settings.config_path = "user://test_island_region_settings.cfg"
	_old_reduce = Settings.reduce_motion
	Settings.reduce_motion = true
	main = load("res://scenes/main.tscn").instantiate()
	tree.root.add_child(main)
	await _frames(3)
	Game.new_profile(1, "섬셋", 2, {})
	Game.complete_tutorial()
	Game.state.adventure.open_world("w1")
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


func _isl() -> IslandRegion:
	return main.regions.current as IslandRegion


## 흐림이 카드에서 맞힌다(문지기면 결과에서 확인까지)
func _win(card: EncounterCard) -> void:
	card.answer_with(Oracle.right(card._p["q"]))
	await _frames(1)
	card.confirm()
	await _frames(2)


func test_01_map_island_button() -> void:
	await _go(AdventureMapRegion.ID, "from_town")
	var map := main.regions.current as AdventureMapRegion
	ok(map != null, "모험 지도")
	ok(map.button_text("isl_w1").begins_with("1. 셈셈 들판 섬"), "섬 버튼: %s" % map.button_text("isl_w1"))
	ok(map.button_text("isl_w1").contains("등불 0/3"))
	eq(map.button_text("w1_s1"), "", "옆 시점 스테이지 버튼 숨김(OD-W02 B)")
	ok(map.button_text("w1_boss") != "", "보스 버튼은 그대로(W5 전)")
	ok(map.enter_island("isl_w1"), "섬으로")
	await _frames(3)
	await _wait_idle()
	ok(_isl() != null, "섬 지역 (%s)" % main.regions.current_id())


func test_02_enter_first_zone() -> void:
	var r := _isl()
	eq(r.zone_cur, 0, "첫 구역")
	ok(r.player.position.distance_to(r.start_point(0)) < 0.6, "구역 시작 자리 %s" % r.player.position)
	ok(Adventure.has_run() and Adventure.run.stage_id == "w1_s1", "구역 판 = 옆 시점 스테이지 id")
	eq(Adventure.run.enemies.size(), 4, "흐림이 3 + 큰 흐림이 1")
	eq(Adventure.run.shards_placed, 8)
	ok(r.info_text().contains("빛 조각 0/"), r.info_text())
	ok(r.land.blockers.size() >= 8, "큰 흐림이가 울타리 틈을 막음")
	ok(r.ui.find_child("IslandHudCard", true, false) != null, "Q6: 섬 이름·모은 것이 카드 위에")
	ok(r.find_child("Sea", false, false) != null, "Q6: 섬 아래 바다 판")
	ok(not main._hud_wanted(), "마을 HUD는 숨김(섬 화면 버튼)")
	ok(r.ui.visible)


func test_03_enemy_walks_and_waits() -> void:
	var r := _isl()
	var en: IslandEnemy = r.enemies["i1z1_e1"]
	var p0 := en.position
	await _phys(30)
	ok(en.position.distance_to(p0) > 0.2, "흐림이가 길을 따라 움직임")
	# 가까이 가면 멈춤(닿지는 않게 2칸 떨어져 섬)
	r.player.teleport_local(en.position + Vector3(2.2, 0, 0))
	await _phys(2)
	var p1 := en.position
	await _phys(20)
	ok(en.position.distance_to(p1) < 0.01, "가까이 있으면 멈춰 기다림")


func test_04_touch_enemy_question_friend_piece() -> void:
	var r := _isl()
	var en: IslandEnemy = r.enemies["i1z1_e1"]
	r.player.teleport_local(en.position + Vector3(0.4, 0, 0))
	await _phys(3)
	ok(r.encounter != null, "닿으면 문제 카드")
	if r.encounter == null:
		return
	ok(main.top_modal() is EncounterCard, "카드가 위에 뜸")
	await _win(r.encounter)
	eq(String(Adventure.run.enemies["i1z1_e1"]["status"]), EncounterRules.FRIEND, "반짝이")
	eq(Game.state.explore3d.pieces("isl_w1"), 1, "블록 조각 1")
	ok(r.message_text().contains("블록 조각"), r.message_text())
	ok(r.encounter == null and r.ui.visible, "카드가 닫히고 화면이 돌아옴")
	await _phys(5)
	ok(r.encounter == null, "반짝이는 다시 문제를 내지 않음")


func test_05_three_pieces_open_color() -> void:
	var r := _isl()
	for id in ["i1z1_e2", "i1z1_e3"]:
		var en: IslandEnemy = r.enemies[id]
		r.player.teleport_local(en.position + Vector3(0.3, 0, 0))
		await _phys(3)
		ok(r.encounter != null, "%s 문제" % id)
		if r.encounter:
			await _win(r.encounter)
	var first := String(Content.adv_island("isl_w1")["piece_order"][0])
	ok(Game.state.explore3d.opened("isl_w1").has(first), "조각 3개로 %s 열림" % first)
	eq(Game.state.build.count(first), 16, "내 땅 가방에 16개")
	eq(Game.state.explore3d.pieces("isl_w1"), 0)


func test_06_gate_blocks_then_opens() -> void:
	var r := _isl()
	var gate: IslandEnemy = r.enemies["i1z1_g"]
	# 큰 흐림이 앞에서 지나가려 해도 막힘
	r.player.teleport_local(Vector3(17.5, 2, 16.0))
	r.player.walk_to(r.to_global(Vector3(24.5, 2, 16.0)))
	await _phys(40)
	ok(r.encounter != null or r.player.position.x < 20.0, "울타리 틈을 지나지 못함(x %.1f)" % r.player.position.x)
	if r.encounter == null:
		r.player.teleport_local(gate.position + Vector3(-1.2, 0, 0))
		await _phys(3)
	ok(r.encounter != null and r.encounter.role == EncounterRules.GATE, "큰 흐림이 문제")
	if r.encounter:
		await _win(r.encounter)
	ok(not r.land.blockers.has(Vector3i(20, 2, 15)), "길이 열림")
	r.player.forget_target()


func test_07_shards_and_lantern_record_bridge() -> void:
	var r := _isl()
	for s in r._shard_xf:
		if int(s["zone"]) == 0:
			r.take_shard(int(s["index"]))
	eq(Adventure.run.shards.size(), 8, "빛 조각 8개")
	r.player.teleport_local(r._c(r.zones()[0]["lantern"]) + Vector3(-0.6, 0, 0))
	await _phys(3)
	ok(r.result_panel != null, "큰 등불 → 결과 창")
	ok(Adventure.stage_record("w1_s1").get("clear", false), "옆 시점과 같은 기록(w1_s1 clear)")
	eq(Adventure.stars_of("w1_s1"), [true, true, true], "별 3개(빛 조각·흐림이 모두)")
	eq(r.land.get_block(Vector3i(29, 1, 15)), Content.block_types().num_of("plank"), "다리가 놓임")
	ok(r.lit_zones().has(0))
	if r.result_panel:
		r.result_panel.chose.emit("town")
		r.result_panel.close()
	await _frames(2)
	ok(r.ui.visible and r.result_panel == null, "계속 탐험")


func test_08_cross_bridge_next_zone() -> void:
	var r := _isl()
	r.player.teleport_local(Vector3(26.5, 2, 15.5))
	r.player.walk_to(r.to_global(Vector3(34.5, 2, 15.5)))
	for i in 240:
		await tree.physics_frame
		if r.zone_cur == 1:
			break
	eq(r.zone_cur, 1, "다리를 건너 구역 2")
	eq(Adventure.run.stage_id, "w1_s2", "구역 2 판")
	r.player.forget_target()


func test_08b_back_over_bridge_keeps_finished_zone() -> void:
	# 리뷰 H2: 끝난 구역으로 되돌아가도 판이 되살아나지 않고, 등불이 다시 켜져 보상이 또 나오지 않는다
	var r := _isl()
	var clears := int(Adventure.stage_record("w1_s1").get("clears", 0))
	r.player.teleport_local(r._c(r.zones()[0]["lantern"]) + Vector3(0.6, 0, 0))
	await _phys(3)
	eq(r.zone_cur, 0)
	ok(Adventure.run.goal_lit, "끝난 판 그대로")
	eq(String(Adventure.run.enemies["i1z1_e1"]["status"]), EncounterRules.FRIEND, "반짝이 그대로")
	ok(r.result_panel == null, "등불 결과 창이 다시 뜨지 않음")
	eq(int(Adventure.stage_record("w1_s1").get("clears", 0)), clears, "깬 횟수 그대로")
	r.player.teleport_local(r.start_point(1))
	await _phys(2)
	eq(r.zone_cur, 1)


func test_08c_gate_help_gives_no_piece() -> void:
	# 리뷰 M2: 큰 흐림이가 정답을 알려 주며 열어 준 때(4번 틀림)는 블록 조각이 없다
	var r := _isl()
	var pieces := Game.state.explore3d.pieces("isl_w1")
	var gate: IslandEnemy = r.enemies["i1z2_g"]
	r.player.teleport_local(gate.position + Vector3(-1.2, 0, 0))
	await _phys(3)
	ok(r.encounter != null and r.encounter.role == EncounterRules.GATE, "구역 2 큰 흐림이")
	var card := r.encounter
	for i in 4:
		if card == null or card.phase != "question":
			break
		card.answer_with(Oracle.wrong(card._p["q"]))
		await _frames(1)
		if String(card.last.get("outcome", "")) == "helped_open":
			break
		card.choose_retry()
		await _frames(1)
	ok(card != null and String(card.last.get("outcome", "")) == "helped_open", "네 번째에 도와서 열림")
	if card:
		card.confirm()
	await _frames(2)
	eq(Game.state.explore3d.pieces("isl_w1"), pieces, "도움으로 열린 때는 조각 없음")
	ok(not r.land.blockers.has(Vector3i(44, 2, 15)), "길은 열림")


func test_09_fall_into_fog() -> void:
	var r := _isl()
	r.player.teleport_local(Vector3(40.5, 2, 15.5))
	await _phys(3)
	var safe := r.player.position
	r.player.teleport_local(Vector3(45.5, 0, -6.5))
	await _phys(3)
	ok(r.player.position.distance_to(safe) < 0.6, "안개 바다에 빠지면 마지막으로 서 있던 자리(%s)" % r.player.position)
	ok(r.message_text().contains("안개 바다"), r.message_text())


func test_10_chest_and_card_needs_boots() -> void:
	var r := _isl()
	var ch: Dictionary = r.zones()[1]["chest"]
	r.player.teleport_local(r._c(ch["at"]) + Vector3(0.5, 0, 0))
	await _phys(3)
	ok(Game.state.explore3d.chest_open("isl_w1", String(ch["id"])), "상자 열림")
	eq(Game.state.build.count(String(ch["block"])), 16, "상자 색 블록 16")
	ok(not (r._chests[String(ch["id"])] as Node3D).visible, "상자가 사라짐")
	# 도감 카드: 구름 장화가 없으면 보통 점프(두 칸)로는 기둥에 못 오른다, 있으면 세 칸
	eq(r.player.motor.jump_v, VoxelMotor.JUMP_V, "장화 없음")
	Game.add_item(Adventure.BOOTS)
	await _go(AdventureMapRegion.ID, "from_island")
	await _go("isl_w1", "from_map")
	r = _isl()
	eq(r.player.motor.jump_v, IslandRegion.BOOTS_JUMP_V, "구름 장화: 세 칸 점프")
	var card := IslandMap.v3(r.zones()[r.zone_cur]["codex_at"])
	r.player.teleport_local(Vector3(card.x + 0.5, card.y, card.z + 0.5))
	await _phys(3)
	ok(Adventure.codex_taken(r.stage_id(r.zone_cur)), "기둥 위 도감 카드")


func test_11_side_records_become_lit_lanterns() -> void:
	# OD-W02 B: 옆 시점에서 깬 구역(같은 스테이지 id)은 섬에서 켠 등불·놓인 다리
	Game.state.adventure.record_clear("w1_s2", {"goal": true, "shards": false, "friends": false})
	await _go(AdventureMapRegion.ID, "from_island")
	await _go("isl_w1", "from_map")
	var r := _isl()
	eq(r.lit_zones(), [0, 1], "켠 등불 두 개")
	eq(r.zone_cur, 2, "아직 안 켠 구역 3에서 시작")
	eq(r.land.get_block(Vector3i(61, 1, 28)), Content.block_types().num_of("plank"), "구역 2 다리")
	ok(r.info_text().contains("등불 2/3"), r.info_text())


func test_11b_lantern_needs_gate_from_east() -> void:
	# 리뷰 H2: 섬에 다시 들어와 다리를 건너 거꾸로 와도, 큰 흐림이를 지나지 않으면 등불은 켜지지 않는다
	var r := _isl()
	r.player.teleport_local(r._c(r.zones()[0]["lantern"]) + Vector3(0.6, 0, 0))
	await _phys(3)
	eq(r.zone_cur, 0)
	ok(not Adventure.run.goal_lit and r.result_panel == null, "등불 안 켜짐")
	ok(r.message_text().contains("큰 흐림이"), r.message_text())


func test_12_boss_door_and_map() -> void:
	var r := _isl()
	var bd := IslandMap.v3(Content.adv_island("isl_w1")["boss_door"]["at"])
	r.player.teleport_local(Vector3(bd.x + 0.5, bd.y, bd.z + 1.5))
	await _phys(2)
	ok(r.near_boss_door(), "보스 문 앞")
	ok(not r.go_boss(), "구역 3 등불 전에는 보스 방 닫힘")
	ok(r.message_text().contains("등불"), r.message_text())
	Game.state.adventure.record_clear("w1_s3", {"goal": true, "shards": false, "friends": false})
	ok(r.go_boss(), "구역 3을 켜면 보스 언덕(W5: 3D 보스 마당)")
	await _frames(3)
	await _wait_idle()
	eq(main.regions.current_id(), "isl_w1_boss")


func test_13_save_roundtrip() -> void:
	await _go(AdventureMapRegion.ID, "from_stage")
	ok(Game.save_now())
	var pieces := Game.state.explore3d.pieces("isl_w1")
	var opened := Game.state.explore3d.opened("isl_w1")
	Game.unload()
	ok(Game.load_profile(1))
	eq(Game.state.explore3d.pieces("isl_w1"), pieces, "조각 그대로")
	eq(Game.state.explore3d.opened("isl_w1"), opened, "연 색 그대로")
	eq(Game.state.explore3d.chests("isl_w1").size(), 1, "연 상자 그대로")
	ok(Game.state.adventure.is_cleared("w1_s1"), "등불 기록")
	main.enter_town()
	await _frames(3)
