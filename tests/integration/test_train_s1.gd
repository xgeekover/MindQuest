extends "res://tests/test_case.gd"
## S1(Joon 2026-12-23 "마을 간 이동을 기차역에서 기차 타는 것으로 … 기차 타는 것과 이동하는 장면을 직접 보여주면").
## 기차역 → "어디로 갈까요?" 창 → 기차 타기 장면 → 눈꽃 마을 → 돌아오기. 실제 main.tscn 위에서 돈다.

var tree: SceneTree
var main
var _old_repo
var _old_cfg := ""
var _old_reduce := false


func before_all() -> void:
	tree = Engine.get_main_loop()
	_old_repo = Game.repository
	Game.repository = JsonFileRepository.new("user://test_train_s1")
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)
	_old_cfg = Settings.config_path
	Settings.config_path = "user://test_train_s1_settings.cfg"
	_old_reduce = Settings.reduce_motion
	Settings.reduce_motion = false
	main = load("res://scenes/main.tscn").instantiate()
	tree.root.add_child(main)
	await _frames(3)
	Game.new_profile(1, "기차", 2, {})
	Game.complete_tutorial()
	Game.state.towns.set_seen("snow_town", "arrived")   # S5 첫날 안내 이야기는 test_snow_s5에서 본다
	main.enter_town()
	await _frames(3)


func after_all() -> void:
	main.close_all_modals()
	await _settle()
	if main.regions.current_id() != "town":
		main.regions.switch_to("town", "", true)
	main.queue_free()
	await _frames(2)
	Game.unload()
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)
	Game.repository = _old_repo
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Settings.config_path))
	Settings.config_path = _old_cfg
	Settings.reduce_motion = _old_reduce


func _frames(n: int = 1) -> void:
	for i in n:
		await tree.process_frame


func _settle() -> void:
	for i in 300:
		if not main.regions.busy:
			break
		await tree.process_frame
	await _frames(2)


func _light(n: int) -> void:
	for f in Content.core_facilities():
		Game.state.learning.set_facility_stage(String(f["id"]), n)
	main.world.refresh_all()


func _find(root: Node, node_name: String) -> Node:
	if root.name == node_name:
		return root
	for ch in root.get_children():
		var r := _find(ch, node_name)
		if r:
			return r
	return null


func test_01_station_in_town_locked() -> void:
	var st: StationGate = main.world.station
	ok(st != null, "마인드 타운에 기차역")
	ok(st.is_in_group("interactable"), "누를 수 있음")
	ok(st.global_position.length() > 30.0 and st.global_position.length() < 37.0, "마을 서쪽 끝")
	_light(0)
	ok(not st.is_active(), "배움터가 꺼져 있으면 기차가 멈춤")
	ok((st.get_node("Closed") as Node3D).visible, "멈춘 기차 팻말")
	ok(String(st.interact_info()["label"]).contains("멈춰"), "멈춤 안내")
	var info: Dictionary = main.regions.current.minimap_info()
	var found := false
	for p in info["points"]:
		if String(p["id"]) == "station":
			found = true
			ok(bool(p.get("dim", false)), "작은 지도: 닫힌 역은 흐리게")
	ok(found, "작은 지도에 기차역")
	# 창은 열리고, 닫힌 까닭을 보여 준다
	st.interact()
	await _frames(2)
	var p: ModalPanel = main.top_modal()
	ok(p is TravelPanel, "어디로 갈까요? 창")
	var card := _find(p, "Town_snow_town")
	ok(card != null, "눈꽃 마을 카드")
	ok((_find(card, "Ride") as Button).disabled, "닫혀 있으면 기차 타기 못 함")
	ok(String((_find(card, "Status") as Label).text).contains("여섯 배움터"), "여는 조건 안내")
	ok(_find(p, "Town_town") == null, "지금 마을 카드는 없음(3.12.1)")
	main.close_all_modals()
	await _frames(2)


func test_02_ride_to_snow_town() -> void:
	_light(1)
	var st: StationGate = main.world.station
	ok(st.is_active(), "여섯 배움터 1단계면 기차가 달림")
	ok(not (st.get_node("Closed") as Node3D).visible, "멈춘 기차 팻말이 사라짐")
	st.interact()
	await _frames(2)
	var p: TravelPanel = main.top_modal()
	var ride := _find(_find(p, "Town_snow_town"), "Ride") as Button
	ok(not ride.disabled, "기차 타기 가능")
	ride.pressed.emit()
	await _settle()
	eq(main.regions.current_id(), TrainRideRegion.ID, "기차 타기 장면")
	var r: TrainRideRegion = main.regions.current
	ok(not main.hud.visible, "장면 동안 마을 HUD 숨김")
	ok(not main.minimap.visible, "작은 지도 숨김")
	ok(r.camera.current, "장면 카메라")
	eq(r.to_region, SnowTownRegion.ID)
	ok(r.avatar != null, "내 캐릭터가 나옴")
	ok(r.shot_name() == "board", "처음은 타는 장면")
	ok(not r.is_boarded())
	var start_x: float = r.train.position.x
	# 시간을 앞으로 보내며 장면이 차례로 바뀌는지 본다(_process도 돌지만 시험은 직접 민다)
	r.set_process(false)
	var shots := {}
	var boarded_at := -1.0
	while r.t < TrainRideRegion.T_STOP - 0.1:
		r._tick(0.05)
		shots[r.shot_name()] = true
		if r.is_boarded() and boarded_at < 0.0:
			boarded_at = r.t
	ok(boarded_at > 0.0 and boarded_at < TrainRideRegion.T_BOARD, "출발 전에 기차에 탐(%.2f초)" % boarded_at)
	ok(r.avatar.get_parent() == r.train, "앉은 아이는 기차와 같이 움직임")
	ok(shots.has("side") and shots.has("front"), "옆에서 따라가기와 앞쪽 장면: %s" % str(shots.keys()))
	ok(r.train.position.x > start_x + TrainRideRegion.TRAVEL * 0.9, "기차가 달림")
	while r.t < TrainRideRegion.T_END - 0.3:
		r._tick(0.05)
	ok(r.is_alighted(), "도착역에서 내림")
	ok(r.avatar.get_parent() == r, "내린 아이는 승강장에")
	ok(r.avatar.position.z > TrainKit.PLATFORM_EDGE, "승강장 위에 섬")
	r._tick(0.5)
	await _settle()
	eq(main.regions.current_id(), SnowTownRegion.ID, "눈꽃 마을에 도착")
	ok(main.hud.visible, "마을 HUD 다시 보임")
	ok(main.minimap.visible, "눈꽃 마을 작은 지도")
	var snow: SnowTownRegion = main.regions.current
	var lp: Vector3 = snow.to_local(snow.player.global_position)
	ok(lp.distance_to(SnowTownRegion.SPAWN) < 0.6, "역 앞에 섬")
	eq(String(snow.minimap_info()["title"]), "눈꽃 마을")
	eq(Game.state.world.region(), SnowTownRegion.ID, "지금 지역 저장")


func test_03_skip_back_to_town() -> void:
	await _settle()
	if main.regions.current_id() != SnowTownRegion.ID:
		main.regions.switch_to(SnowTownRegion.ID, TownTravel.ARRIVE_GATE, true)
		await _settle()
	var snow: SnowTownRegion = main.regions.current
	snow.station.interact()
	await _frames(2)
	var p: TravelPanel = main.top_modal()
	ok(p != null and p.from_town == "snow_town", "눈꽃 마을 역 창")
	ok(_find(p, "Town_snow_town") == null, "지금 마을 카드는 없음(3.12.1)")
	ok(_find(p, "Town_cloud_town") == null, "눈꽃 마을 역에는 구름 마을이 없음(열기구는 마인드 타운에서만)")
	(_find(_find(p, "Town_town"), "Ride") as Button).pressed.emit()
	await _settle()
	eq(main.regions.current_id(), TrainRideRegion.ID)
	var r: TrainRideRegion = main.regions.current
	eq(r.from_theme, "snow")
	eq(r.to_theme, "meadow")
	var skip := _find(r, "SkipButton") as Button
	ok(skip != null and skip.visible, "건너뛰기 버튼")
	skip.pressed.emit()
	await _settle()
	eq(main.regions.current_id(), "town", "건너뛰면 바로 마인드 타운")
	var pos: Vector3 = main.world.player.global_position
	ok(pos.distance_to(TownWorld.STATION_POS) < 8.0, "마인드 타운 역 앞에 섬")


func test_04_reduce_motion_goes_direct() -> void:
	await _settle()
	Settings.reduce_motion = true
	main.world.station.interact()
	await _frames(2)
	var p: TravelPanel = main.top_modal()
	(_find(_find(p, "Town_snow_town"), "Ride") as Button).pressed.emit()
	await _settle()
	eq(main.regions.current_id(), SnowTownRegion.ID, "움직임 줄이기면 장면 없이 바로")
	main.regions.switch_to("town", TownTravel.ARRIVE_GATE, true)
	await _settle()
	Settings.reduce_motion = false


func test_05_bad_route_returns_home() -> void:
	await _settle()
	main.regions.switch_to(TrainRideRegion.ID, "엉뚱한>길", true)
	await _settle()
	await _frames(3)
	await _settle()
	eq(main.regions.current_id(), "town", "모르는 길이면 마인드 타운으로")


func test_06_restart_starts_in_town() -> void:
	await _settle()
	main.regions.switch_to(SnowTownRegion.ID, TownTravel.ARRIVE_GATE, true)
	await _settle()
	main.show_title()
	await _frames(2)
	main.enter_town()
	await _settle()
	eq(main.regions.current_id(), "town", "다시 들어오면 늘 마인드 타운에서 시작(OD-S06)")
