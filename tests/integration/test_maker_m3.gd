extends "res://tests/test_case.gd"
## M3 공방 놀이 판(docs/maker/PLAN_MAKER.md §5.3·§5.4·§7)을 실제 main.tscn에서 본다.
## 해 보기(등불·상자·안개 바다·흐림이 문제·큰 흐림이·도착) → 모험 기록·코인은 그대로 → 완성하기(못 가면 표시,
## 처음부터 깨면 완성·저장) → 고치면 완성 꺼짐 → 목록에서 완성 섬 놀기.

const Oracle := preload("res://tests/fixtures/answer_oracle.gd")

var tree: SceneTree
var main
var _old_repo
var _old_cfg := ""
var _old_reduce := false
var _coins := 0


func before_all() -> void:
	tree = Engine.get_main_loop()
	_old_repo = Game.repository
	Game.repository = JsonFileRepository.new("user://test_maker_m3")
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)
	_old_cfg = Settings.config_path
	Settings.config_path = "user://test_maker_m3_settings.cfg"
	_old_reduce = Settings.reduce_motion
	Settings.reduce_motion = true
	main = load("res://scenes/main.tscn").instantiate()
	tree.root.add_child(main)
	await _frames(3)
	Game.new_profile(1, "놀이", 2, {})
	Game.complete_tutorial()
	Game.state.adventure.open_world("w1")
	for st in ["w1_s1", "w1_s2", "w1_s3"]:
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
	var pl := _mk().play.player
	pl.teleport_local(p)
	await _phys(4)


func test_01_build_island() -> void:
	await _wait_idle()
	main.regions.switch_to(MakerRegion.ID, "from_town", true)
	await _frames(3)
	await _wait_idle()
	var r := _mk()
	eq(r.create_and_open(0, MakerCatalog.GROUND_FLAT, 0, [3, 3, 3]), "")
	_coins = Game.coins()
	ok(r.place_piece({"k": MakerCatalog.P_START, "a": [3, 2, 3]})["ok"])
	ok(r.place_piece({"k": MakerCatalog.P_LAMP, "a": [8, 2, 3]})["ok"])
	ok(r.place_piece({"k": MakerCatalog.P_CHEST, "a": [10, 2, 8]})["ok"])
	ok(r.place_piece({"k": MakerCatalog.P_ENEMY, "a": [12, 2, 14], "b": [12, 2, 14]})["ok"])
	# 벽 x=20 과 두 칸 틈(z 10, 11)에 큰 흐림이
	r.choose_block("leaves")
	ok(r.fill_box(Vector3i(20, 2, 0), Vector3i(20, 5, 9), false)["ok"])
	ok(r.fill_box(Vector3i(20, 2, 12), Vector3i(20, 5, 31), false)["ok"])
	ok(r.place_piece({"k": MakerCatalog.P_GATE, "a": [20, 2, 10]})["ok"], "큰 흐림이: " + r.message)
	ok(r.place_piece({"k": MakerCatalog.P_GOAL, "a": [27, 2, 27]})["ok"])
	ok(r.dig_at(Vector3i(5, 1, 8))["ok"] and r.dig_at(Vector3i(5, 0, 8))["ok"], "구멍")
	eq(r.save(), "")


func test_02_test_play() -> void:
	var r := _mk()
	(_find(r.ui, "TryIsland") as Button).pressed.emit()
	await _frames(2)
	ok(r.play != null and r.screen == "play", "해 보기 시작")
	ok(not r.ui.visible, "만드는 판 화면 숨김")
	eq(Adventure.run.stage_id, MakerPlay.RUN_ID, "공방 판(콘텐츠 스테이지 아님)")
	ok(r.play.player.position.distance_to(Vector3(3.5, 2, 3.5)) < 0.6, "시작 자리")
	ok(r.land.blockers.has(Vector3i(20, 2, 10)), "큰 흐림이 칸 막힘")
	ok(r.land.blockers.has(Vector3i(-1, 2, 5)), "섬 둘레 벽")
	await _go_to(Vector3(8.5, 2, 3.5))
	ok(r.play.lamps[0]["lit"], "등불 켜짐")
	eq(r.play.respawn, Vector3(8.5, 2, 3.5), "다시 시작 자리")
	await _go_to(Vector3(10.5, 2, 8.5))
	eq(r.play.stars_found(), 1, "상자")
	await _go_to(Vector3(5.5, 2.2, 8.5))
	await _phys(40)
	eq(r.play.falls, 1, "구멍으로 빠짐")
	ok(r.play.player.position.distance_to(Vector3(8.5, 2, 3.5)) < 0.8, "등불에서 다시")
	# 흐림이
	await _go_to(Vector3(12.5, 2, 13.6))
	ok(r.play.encounter != null, "흐림이 문제")
	if r.play.encounter:
		await _win(r.play.encounter)
	await _frames(2)
	ok(r.play.encounter == null, "문제 창 닫힘")
	eq(r.play.friends(), 1, "친구")
	# 큰 흐림이
	await _go_to(Vector3(18.6, 2, 11.0))
	ok(r.play.encounter != null and r.play.encounter.role == EncounterRules.GATE, "큰 흐림이 문제")
	if r.play.encounter:
		await _win(r.play.encounter)
		await _frames(2)
		if r.play.encounter:
			r.play.encounter.confirm()
			await _frames(2)
	ok(not r.land.blockers.has(Vector3i(20, 2, 10)), "길 열림")
	_coins = Game.coins()   # 문제를 맞힌 보상(학습과 같음)은 받고, 섬 끝 보상은 없다(§7)
	await _go_to(Vector3(27.5, 2, 27.5))
	ok(r.play.done, "도착")
	eq(String(r.play_result.get("mode", "")), "test")
	ok(not r.map.cleared, "해 보기로는 완성 안 됨")
	eq(Game.state.adventure.stage(MakerPlay.RUN_ID), {}, "모험 기록 없음")
	eq(Game.coins(), _coins, "도착해도 코인 없음")
	(_find(r.play, "PlayBack") as Button).pressed.emit()
	await _frames(2)
	ok(r.play == null and r.screen == "edit", "만들기로")
	ok(r.ui.visible)
	ok(r.land.blockers.is_empty(), "막는 칸 치움")
	ok(Adventure.run == null, "판 끝")


func test_03_complete() -> void:
	var r := _mk()
	# 도착을 벽 안으로 가두면 완성 못 함
	r.choose_block("plank")
	for c in [Vector3i(26, 2, 27), Vector3i(28, 2, 27), Vector3i(27, 2, 26), Vector3i(27, 2, 28)]:
		r.fill_box(c, c + Vector3i(0, 3, 0), false)
	(_find(r.ui, "CompleteIsland") as Button).pressed.emit()
	await _frames(2)
	ok(r.play == null, "못 가면 시작 안 함")
	ok(r.message.contains("도착 깃발까지 갈 수 없어요"), r.message)
	ok(r.warn_count() >= 1, "빨간 표시")
	r.undo()
	r.undo()
	r.undo()
	r.undo()
	eq(r.warn_count(), 0, "고치면 표시 지움")
	eq(r.complete(), "", "완성하기 시작")
	ok(r.play != null and r.play_mode == "clear")
	await _go_to(Vector3(27.5, 2, 27.5))
	ok(r.map.cleared, "완성")
	ok(bool(Maker.entry(r.map_id)["cleared"]), "저장됨")
	r.stop_play()
	await _frames(1)
	ok((_find(r.ui, "MakerTop") as Control).find_child("*", true, false) != null)
	r.choose_block("plank")
	r.place_at(Vector3i(1, 2, 30))
	ok(not r.map.cleared, "고치면 완성 꺼짐")
	r.undo()
	eq(r.complete(), "")
	await _go_to(Vector3(27.5, 2, 27.5))
	ok(r.map.cleared)
	r.stop_play()


func test_04_play_from_list() -> void:
	var r := _mk()
	var id := r.map_id
	r.show_list()
	await _frames(1)
	ok(_find(r.ui, "Play_" + id) != null, "놀기 단추")
	(_find(r.ui, "Play_" + id) as Button).pressed.emit()
	await _frames(2)
	ok(r.play != null and r.play_mode == "play", "놀기")
	_coins = Game.coins()
	await _go_to(Vector3(27.5, 2, 27.5))
	ok(r.play.done)
	(_find(r.play, "PlayBack") as Button).pressed.emit()
	await _frames(2)
	eq(r.screen, "list", "목록으로 돌아옴")
	ok(r.map == null)
	eq(Game.coins(), _coins, "내 섬 놀기는 코인 없음")
	# 완성 안 한 섬은 놀기 없음
	var e := Maker.create(0, 1, 0, [0, 0, 0])
	r.show_list()
	ok(_find(r.ui, "Play_" + String(e["id"])) == null)
	ok(r.play_map(String(e["id"])) != "")
