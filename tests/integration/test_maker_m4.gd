extends "res://tests/test_case.gd"
## M4 공방 함정·보스 문·순간이동 문(docs/maker/PLAN_MAKER.md §4)을 실제 main.tscn에서 본다.
## 거리 고르기(보스 문은 친구가 된 보스만) → 구름·가시·안개 공·순간이동 문·보스 문 놓기 → 해 보기에서
## 가시·안개 공(하트·안전한 자리·다 떨어지면 등불)·도움 모드·구름(사라짐·다시 나옴)·순간이동·보스 문제 세 개 → 완성하기.

const Oracle := preload("res://tests/fixtures/answer_oracle.gd")

var tree: SceneTree
var main
var _old_repo
var _old_cfg := ""
var _old_reduce := false


func before_all() -> void:
	tree = Engine.get_main_loop()
	_old_repo = Game.repository
	Game.repository = JsonFileRepository.new("user://test_maker_m4")
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)
	_old_cfg = Settings.config_path
	Settings.config_path = "user://test_maker_m4_settings.cfg"
	_old_reduce = Settings.reduce_motion
	Settings.reduce_motion = true
	main = load("res://scenes/main.tscn").instantiate()
	tree.root.add_child(main)
	await _frames(3)
	Game.new_profile(1, "함정", 2, {})
	Game.complete_tutorial()
	Game.state.adventure.open_world("w1")
	for st in ["w1_s1", "w1_s2", "w1_s3", "w2_s1"]:
		Game.state.adventure.record_clear(st, {})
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


func _mk() -> MakerRegion:
	return main.regions.current as MakerRegion


func _find(n: Node, nm: String) -> Node:
	return n.find_child(nm, true, false)


func _win(card: EncounterCard) -> void:
	card.answer_with(Oracle.right(card._p["q"]))
	await _frames(1)
	card.confirm()
	await _frames(2)


func _go_to(p: Vector3) -> void:
	_mk().play.player.teleport_local(p)
	await _phys(4)


func test_01_locked_pieces() -> void:
	await _wait_idle()
	main.regions.switch_to(MakerRegion.ID, "from_town", true)
	await _frames(3)
	await _wait_idle()
	var r := _mk()
	eq(r.create_and_open(0, MakerCatalog.GROUND_FLAT, 0, [4, 4, 4]), "")
	r.set_side_tab("pieces")
	await _frames(1)
	for k in [MakerCatalog.P_THORN, MakerCatalog.P_FOG_BALL, MakerCatalog.P_CLOUD, MakerCatalog.P_BOSS_DOOR, MakerCatalog.P_PORTAL]:
		ok(_find(r.ui, "Piece_%d" % k) != null, "거리 판 단추 %d" % k)
	# 구름은 섬 2 첫 등불로 열림, 가시·안개 공·보스 문·순간이동 문은 아직 닫힘
	r.choose_piece(MakerCatalog.P_CLOUD)
	eq(r.piece_kind, MakerCatalog.P_CLOUD)
	r.choose_piece(MakerCatalog.P_THORN)
	ok(r.piece_kind != MakerCatalog.P_THORN and r.message.contains("보스와 친구"), r.message)
	r.choose_piece(MakerCatalog.P_PORTAL)
	ok(r.message.contains("순간이동 문을 얻으면"), r.message)
	ok(not r.place_piece({"k": MakerCatalog.P_BOSS_DOOR, "a": [20, 2, 20]})["ok"], "보스 문 닫힘")
	# 보스 둘과 친구, 순간이동 문을 얻음 → 열림. 보스 문은 친구가 된 보스 가운데 첫째로 고름
	Game.state.adventure.mark_boss("w1")
	Game.state.adventure.mark_boss("w2")
	Game.state.build.note_got({"portal": 1})
	r.choose_piece(MakerCatalog.P_BOSS_DOOR)
	eq(r.piece_kind, MakerCatalog.P_BOSS_DOOR)
	eq(r.piece_n, 0)
	await _frames(1)
	ok(_find(r.ui, "Boss_2") != null, "보스 모습 단추")
	r.choose_piece(MakerCatalog.P_BOSS_DOOR, 2)
	ok(r.message.contains("보스와 친구"), "부엉이는 아직: " + r.message)
	eq(r.piece_n, 0)
	r.choose_piece(MakerCatalog.P_BOSS_DOOR, 1)
	eq(r.piece_n, 1)


func test_02_place() -> void:
	var r := _mk()
	ok(r.place_piece({"k": MakerCatalog.P_START, "a": [3, 2, 3]})["ok"])
	ok(r.place_piece({"k": MakerCatalog.P_LAMP, "a": [8, 2, 3]})["ok"])
	ok(r.place_piece({"k": MakerCatalog.P_THORN, "a": [12, 2, 3]})["ok"], r.message)
	ok(r.place_piece({"k": MakerCatalog.P_FOG_BALL, "a": [14, 2, 8], "b": [20, 2, 8]})["ok"], r.message)
	# x 22..25 구덩이(안개 바다) + 구름 다리
	for x in range(22, 26):
		for z in 32:
			r.dig_at(Vector3i(x, 1, z))
			r.dig_at(Vector3i(x, 0, z))
	for x in range(22, 26):
		ok(r.place_piece({"k": MakerCatalog.P_CLOUD, "a": [x, 1, 16]})["ok"], "구름 %d: %s" % [x, r.message])
	r.choose_block("plank")
	ok(not r.place_at(Vector3i(23, 2, 16))["ok"], "구름 위 설 자리에는 블록 못 놓음")
	ok(r.place_piece({"k": MakerCatalog.P_PORTAL, "a": [10, 2, 26], "b": [28, 2, 26]})["ok"], r.message)
	ok(r.place_piece({"k": MakerCatalog.P_BOSS_DOOR, "a": [29, 2, 4], "n": 1})["ok"], r.message)
	ok(not r.place_piece({"k": MakerCatalog.P_GOAL, "a": [29, 2, 10]})["ok"], "보스 문이 있으면 도착 깃발 못 놓음")
	eq(MakerRules.check_all(r.map, r.types), [])
	ok(MakerReach.analyze(r.map, r.types)["ok"], "도달 검사: " + str(MakerReach.analyze(r.map, r.types)["problems"]))
	# 구름 빼기·되돌리기
	var n := r.map.pieces.size()
	ok(r.remove_piece_at(Vector3i(25, 1, 16))["ok"])
	eq(r.map.pieces.size(), n - 1)
	r.undo()
	eq(r.map.pieces.size(), n)
	eq(r.save(), "")
	var back := Maker.load_map(r.map_id)
	ok((back["map"] as MakerMap).same_as(r.map), "저장한 섬 그대로")


func test_03_thorn_and_hearts() -> void:
	var r := _mk()
	eq(r.start_play("test"), "")
	await _frames(2)
	var pl := r.play
	ok(pl != null)
	eq(pl.thorns.size(), 1)
	eq(pl.balls.size(), 1)
	eq(pl.clouds.size(), 4)
	ok(r.land.blockers.has(Vector3i(23, 1, 16)), "구름은 설 수 있는 칸")
	ok(pl.boss_node != null and pl.boss_node.look == "eolkimi", "얽힘이 보스")
	ok(Adventure.run.enemies.has("boss3"), "보스 문제 셋")
	# 가시: 하트 하나, 안전한 자리로
	await _go_to(Vector3(10.5, 2, 3.5))
	await _phys(3)
	var safe := pl._safe
	await _go_to(Vector3(12.5, 2, 3.5))
	eq(Adventure.run.hearts, 2, "하트 하나 잃음")
	eq(pl.hits, 1)
	ok(pl.player.position.distance_to(safe) < 0.3, "안전한 자리로")
	ok(_find(pl, "MakerPlayUi").find_child("*", true, false) != null)
	ok(pl._info.text.contains("하트 2/3"), pl._info.text)
	# 잠깐은 다시 안 다침
	await _go_to(Vector3(12.5, 2, 3.5))
	eq(Adventure.run.hearts, 2, "다친 뒤 잠깐은 그대로")
	# 등불 켜고 하트 다 잃으면 등불에서 다시, 하트 가득
	await _go_to(Vector3(8.5, 2, 3.5))
	ok(pl.lamps[0]["lit"])
	pl._hurt_cool = 0.0
	pl.hurt("thorn")
	pl._hurt_cool = 0.0
	var res: Dictionary = pl.hurt("thorn")
	ok(res.get("restart", false), "하트가 다 떨어짐")
	eq(Adventure.run.hearts, AdventureRun.MAX_HEARTS, "하트 다시 가득")
	ok(pl.player.position.distance_to(Vector3(8.5, 2, 3.5)) < 0.3, "등불에서 다시")
	# 도움 모드면 하트 그대로
	Adventure.run.assist = true
	pl._hurt_cool = 0.0
	pl.hurt("boss_puff")
	eq(Adventure.run.hearts, AdventureRun.MAX_HEARTS, "도움 모드")
	Adventure.run.assist = false


func test_04_fog_ball() -> void:
	var pl := _mk().play
	var b: Dictionary = pl.balls[0]
	await _go_to(Vector3(17.5, 2, 8.5))
	# 공이 x 17.5 에 오는 때(a 14.5에서 3칸)로 맞춰 한 걸음
	var before := Adventure.run.hearts
	pl._hurt_cool = 0.0
	b["t"] = 3.0 / MakerPlay.BALL_SPEED - 1.0 / 60.0
	await _phys(2)
	eq(Adventure.run.hearts, before - 1, "안개 공에 맞음")
	ok(pl.player.position.distance_to(Vector3(17.5, 2, 8.5)) > 0.5, "안전한 자리로")


func test_05_cloud() -> void:
	var pl := _mk().play
	await _go_to(Vector3(21.5, 2, 16.5))
	pl.player.teleport_local(Vector3(22.5, 2.05, 16.5))
	await _phys(8)
	eq(pl.cloud_state(0), "shaking", "밟으면 흔들림")
	pl._step_clouds(MakerPlay.CLOUD_SHAKE, pl.player.position)
	eq(pl.cloud_state(0), "gone", "2초 뒤 사라짐")
	ok(not _mk().land.blockers.has(Vector3i(22, 1, 16)))
	pl.player.teleport_local(Vector3(5.5, 2, 20.5))
	await _phys(2)
	pl._step_clouds(MakerPlay.CLOUD_BACK, pl.player.position)
	eq(pl.cloud_state(0), "solid", "5초 뒤 다시")
	ok(_mk().land.blockers.has(Vector3i(22, 1, 16)))


func test_06_portal() -> void:
	var pl := _mk().play
	await _go_to(Vector3(10.5, 2, 26.5))
	ok(pl.player.position.distance_to(Vector3(28.5, 2, 26.5)) < 0.3, "건너편 문으로")
	await _phys(6)
	ok(pl.player.position.distance_to(Vector3(28.5, 2, 26.5)) < 0.5, "바로 되돌아가지 않음")
	await _go_to(Vector3(28.5, 2, 21.5))
	ok(not pl._portal_lock, "문에서 벗어나면 다시 쓸 수 있음")


func test_07_boss_door() -> void:
	var r := _mk()
	var pl := r.play
	_coins_before = Game.coins()
	await _go_to(Vector3(29.5, 2, 4.5))
	for q in MakerCatalog.BOSS_QUESTIONS:
		ok(pl.encounter != null, "보스 문제 %d" % (q + 1))
		if pl.encounter == null:
			break
		ok(pl.encounter.title_text.contains("얽힘이"), pl.encounter.title_text)
		await _win(pl.encounter)
		await _frames(3)
	ok(pl.done, "보스 문제 다 맞혀 끝")
	ok(bool(r.play_result.get("boss", false)))
	eq(Game.state.adventure.stage(MakerPlay.RUN_ID), {}, "모험 기록 없음")
	ok(not Game.state.adventure.boss_done("w3"), "모험 보스 기록 그대로")
	(_find(r.play, "PlayBack") as Button).pressed.emit()
	await _frames(2)
	ok(r.play == null and r.land.blockers.is_empty(), "만들기로·막는 칸 치움")


var _coins_before := 0


func test_08_complete() -> void:
	var r := _mk()
	eq(r.complete(), "")
	ok(r.play != null and r.play_mode == "clear")
	await _go_to(Vector3(29.5, 2, 4.5))
	for q in MakerCatalog.BOSS_QUESTIONS:
		if r.play == null or r.play.encounter == null:
			break
		await _win(r.play.encounter)
		await _frames(3)
	ok(r.map.cleared, "보스 문으로 완성")
	ok(bool(Maker.entry(r.map_id)["cleared"]))
	r.stop_play()
	await _frames(1)
