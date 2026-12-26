extends "res://tests/test_case.gd"
## 이어 하기(3.13.0): 마지막 마을과 자리를 저장하고, 기록을 열면 거기서 시작한다. 실제 main.tscn에서 껐다 켜는 길을 그대로 돈다.

const DIR := "user://test_resume"
var tree: SceneTree
var main
var _old_repo
var _old_cfg := ""
var _old_reduce := false


func before_all() -> void:
	tree = Engine.get_main_loop()
	_old_repo = Game.repository
	Game.repository = JsonFileRepository.new(DIR)
	_wipe()
	_old_cfg = Settings.config_path
	Settings.config_path = "user://test_resume_settings.cfg"
	_old_reduce = Settings.reduce_motion
	Settings.reduce_motion = true   # 지역을 페이드 없이 바로 바꾼다
	main = load("res://scenes/main.tscn").instantiate()
	tree.root.add_child(main)
	await _frames(3)


func before_each() -> void:
	main.show_title()
	_wipe()
	Game.new_profile(1, "이어", 2, {})
	main.enter_town()
	await _physics(2)


func after_all() -> void:
	main.show_title()
	main.queue_free()
	await _frames(2)
	_wipe()
	Game.repository = _old_repo
	Settings.reduce_motion = _old_reduce
	Settings.config_path = _old_cfg


func _wipe() -> void:
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)


func _frames(n: int) -> void:
	for i in n:
		await tree.process_frame


func _physics(n: int) -> void:
	for i in n:
		await tree.physics_frame


func _player() -> PlayerController:
	return main.regions.current.get_player()


func _local() -> Vector3:
	return main.regions.current.to_local(_player().global_position)


func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


## 창 닫기와 같은 저장(request_quit의 save_now) 뒤 다시 켜기: 처음 화면을 거치지 않은 새 상태로 파일을 다시 읽는다.
func _restart() -> void:
	Game.save_now()
	main.resume.active = false
	main.in_town = false
	main.show_title()
	Game.slot = 0
	main._on_slot_chosen(1, true)
	await _physics(3)


## 이 지역에서 기본 자리와 떨어진 빈 자리
func _open_spot() -> Vector3:
	var r: RegionBase = main.regions.current
	var p := _player()
	var spawn := r.to_local(r.spawn_point())
	for i in 24:
		var q := r.to_global(spawn + Vector3(6.0, 0, 0).rotated(Vector3.UP, TAU * i / 24.0))
		if Vector2(q.x - p.bounds_center.x, q.z - p.bounds_center.z).length() < p.bounds_radius - 1.0 and p._body_fits(q):
			return r.to_local(q)
	fail("빈 자리를 못 찾음: " + r.region_id)
	return spawn


func test_01_new_game_starts_at_plaza() -> void:
	eq(main.regions.current_id(), "town")
	ok(_flat(_local(), TownWorld.SPAWN) < 0.1, "새 기록은 광장에서")
	main.show_title()
	Game.state = GameState.new()
	ok(Game.repository.load_slot(1)["data"]["world"].has("resume"), "처음 화면으로 갈 때 자리를 적음")


func test_02_every_walkable_place_resumes_at_same_spot() -> void:
	var places := ["town", "forest", "seashore"]
	for t in Content.towns():
		if not places.has(String(t["region"])):
			places.append(String(t["region"]))
	eq(places.size(), 8, "마을 여섯 곳과 숲·바닷가")
	for rid in places:
		if main.regions.current_id() != rid:
			ok(main.regions.switch_to(rid, "", true), "가기 " + rid)
		await _physics(2)
		main.close_all_modals()
		var want := _open_spot()
		_player().place_at(main.regions.current.to_global(want), 1.25)
		await _physics(2)
		var stood := _local()
		await _restart()
		eq(main.regions.current_id(), rid, "같은 곳: " + rid)
		ok(_flat(_local(), stood) < 0.05, "%s 같은 자리: %s 기대 %s" % [rid, _local(), stood])
		ok(absf(angle_difference(_player().rotation.y, 1.25)) < 0.02, "%s 보던 쪽 %.2f" % [rid, _player().rotation.y])
		ok(_flat(main.active_rig().global_position, _player().global_position) < 1.0, "카메라도 그 자리")
		eq(tree.get_nodes_in_group("player").size(), 1, "플레이어는 하나")
		ok(main.hud.visible or main.top_modal() != null, "HUD 보임")
		main.close_all_modals()


func test_03_home_far_away_resumes_on_ground() -> void:
	ok(main.regions.switch_to("home", "", true))
	await _physics(2)
	var home: HomeRegion = main.regions.current
	home.teleport_to_cell(Vector3i(200, 0, -150))
	await _physics(30)
	var stood := _local()
	await _restart()
	eq(main.regions.current_id(), "home")
	home = main.regions.current
	await _physics(10)
	ok(_local().distance_to(stood) < 0.2, "먼 땅 같은 자리: %s 기대 %s" % [_local(), stood])
	eq(home.view.center_col, Vector2i(3, -3), "그 둘레 땅을 바로 지음")
	# 날다가 끔 → 아래 땅에 내려선다
	(home.player as LandPlayer).teleport_local(Vector3(3.5, 130.0, 20.5))
	(home.player as LandPlayer).set_flying(true)
	await _physics(2)
	await _restart()
	await _physics(600)
	home = main.regions.current
	ok((home.player as LandPlayer).motor.on_floor, "땅에 섬 %s" % home.player.position)
	ok(absf(home.player.position.y - home.session.land.top_y(3, 20)) < 0.1, "그 아래 땅")


func test_04_unsafe_places_resume_at_the_door() -> void:
	# 탈것·모험 지도·공방에서 끄면 들어가기 전에 서 있던 자리에서
	for rid in [TrainRideRegion.ID, AdventureMapRegion.ID, MakerRegion.ID, String(Content.adv_islands()[0]["id"])]:
		ok(not ResumeSpot.allowed(rid), "자리를 적지 않는 곳 " + rid)
		main._back_to_town()
		var door: Vector3 = main.town_region.spawn_point("from_adv")
		_player().place_at(door, 0.0)
		await _physics(2)
		var gate := "town>snow_town" if rid == TrainRideRegion.ID else ""
		ok(main.regions.switch_to(rid, gate, true), "들어감 " + rid)
		await _frames(2)
		await _restart()
		eq(main.regions.current_id(), "town", rid + "에서 끄면 마을")
		ok(_flat(_local(), door) < 0.1, "%s 문 앞: %s" % [rid, _local()])


func test_05_blocked_or_broken_spot_is_safe() -> void:
	# 건물 속에 저장된 자리(판이 바뀌어 배치가 달라진 경우) → 3m 안 빈 자리
	var wall := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(2, 3, 2)
	cs.shape = box
	wall.add_child(cs)
	main.world.add_child(wall)
	var at := TownWorld.SPAWN + Vector3(0, 0, 1.5)
	wall.position = at + Vector3(0, 1.5, 0)
	await _physics(2)
	Game.state.world.set_resume_spot("town", at, 0.0)
	main.resume.active = false
	eq(main.resume.restore(), "town")
	var d := _flat(_local(), at)
	ok(d > 1.0 and d <= 3.01, "막힌 자리 옆으로 %.2f" % d)
	ok(_player()._body_fits(_player().global_position), "빈 자리")
	wall.queue_free()
	await _physics(2)
	# 걸을 수 있는 끝에 붙어 서 있던 자리도 그대로
	for i in 24:
		var edge := Vector3(_player().bounds_radius, 0, 0).rotated(Vector3.UP, TAU * i / 24.0)
		if not _player()._body_fits(edge):
			continue
		Game.state.world.set_resume_spot("town", edge, 0.0)
		main.resume.restore()
		ok(_flat(_local(), edge) < 0.02, "가장자리 %d: %s 기대 %s" % [i, _local(), edge])
	# 범위 밖·모르는 곳·이상한 값 → 광장
	for bad in [{"region": "town", "pos": [500, 0, 0], "face": 0}, {"region": "없는마을", "pos": [0, 0, 0]},
			{"region": TrainRideRegion.ID, "pos": [0, 0, 0]}, {"region": "test_empty", "pos": [0, 0, 0]},
			{"region": "town", "pos": ["a", 0, 0]}, {"region": "town", "pos": [1, 2]}, {"region": 3, "pos": [0, 0, 0]},
			{"region": "town", "pos": [0, 0, INF]}, {"region": "town", "pos": [0, 0, 0], "face": "x"}, "글", [], null,
			{"region": "home", "pos": [1.0e12, 0, 0]}]:
		main.resume.active = false
		main._back_to_town()
		Game.state.doc["world"]["resume"] = bad
		main.enter_town()
		await _physics(1)
		if typeof(bad) == TYPE_DICTIONARY and typeof(bad["region"]) == TYPE_STRING and bad["region"] == "home":
			eq(main.regions.current_id(), "home")
			ok(_flat(_local(), main.regions.current.to_local(main.regions.current.spawn_point())) < 0.1, "내 집 기본 자리")
		else:
			eq(main.regions.current_id(), "town", str(bad))
			ok(_flat(_local(), TownWorld.SPAWN) < 0.1, "광장: %s" % str(bad))


func test_06_walking_marks_dirty_and_profiles_do_not_mix() -> void:
	Game.save_now()
	main.resume.check_moved()
	ok(not Game.dirty, "가만히 있으면 저장할 것 없음")
	var at := _open_spot()
	_player().place_at(at, 0.0)
	for i in 180:   # main이 1초마다 살핀다
		if Game.dirty:
			break
		await _frames(1)
		OS.delay_msec(10)
	ok(Game.dirty, "걸으면 자동 저장 대상")
	# 새 곳에 닿으면 바로 저장
	ok(main.regions.switch_to("forest", "", true))
	eq(String(Game.repository.load_slot(1)["data"]["world"]["resume"]["region"]), "forest", "닿자마자 저장")
	# 다른 칸은 자기 자리에서
	Game.new_profile(3, "셋째", 1, {})   # 처음 화면을 거치지 않아도 섞이지 않는다
	ok(Game.state.world.resume_spot().is_empty(), "새 기록에 앞 기록 자리가 안 들어감(바로 만들기)")
	main.show_title()
	Game.new_profile(2, "둘째", 1, {})
	ok(Game.state.world.resume_spot().is_empty(), "새 기록에 앞 기록 자리가 안 들어감")
	main.enter_town()
	eq(main.regions.current_id(), "town")
	main.show_title()
	main._on_slot_chosen(1, true)
	eq(main.regions.current_id(), "forest", "첫째 칸은 숲에서 이어짐")


## 바닷가 물가 벽에 걸린 자리는 뭍 쪽으로 비켜 선다
func test_08_seashore_wall_goes_inland() -> void:
	ok(main.regions.switch_to("seashore", "", true))
	await _physics(2)
	var x := KnowledgeRegion.SEA_X - 0.3
	Game.state.world.set_resume_spot("seashore", Vector3(x, 0, 0), 0.0)
	eq(main.resume.restore(), "seashore")
	ok(_local().x < x - 0.4, "뭍 쪽: %s" % _local())


func test_07_old_save_without_spot_opens_at_plaza() -> void:
	main.resume.active = false
	Game.state.doc["world"].erase("resume")
	Game.state.doc["world"]["region"] = "snow_town"   # 3.12.4까지는 지역 이름만 적혀 있었다
	Game.save_now()
	Game.unload()
	main._on_slot_chosen(1, true)
	eq(main.regions.current_id(), "town")
	ok(_flat(_local(), TownWorld.SPAWN) < 0.1, "예전 기록은 광장에서")
