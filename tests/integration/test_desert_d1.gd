extends "res://tests/test_case.gd"
## D1·D2: 사막 마을로 가는 기차(눈꽃 마을 배움터 1단계에서 열림), 사막 마을 땅·역·오아시스 샘·배움터·사람·물길 등급.

var tree: SceneTree
var main
var _old_repo
var _old_cfg := ""
var _old_reduce := false


func before_all() -> void:
	tree = Engine.get_main_loop()
	_old_repo = Game.repository
	Game.repository = JsonFileRepository.new("user://test_desert_d1")
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)
	_old_cfg = Settings.config_path
	Settings.config_path = "user://test_desert_d1_settings.cfg"
	_old_reduce = Settings.reduce_motion
	Settings.reduce_motion = true
	main = load("res://scenes/main.tscn").instantiate()
	tree.root.add_child(main)
	await _frames(3)
	Game.new_profile(1, "모래", 2, {})
	Game.complete_tutorial()
	Game.state.towns.set_seen("desert_town", "arrived")   # 첫날 이야기는 D4 시험에서 본다
	main.enter_town()
	await _frames(3)


func after_all() -> void:
	main.close_all_modals()
	await _frames(2)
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


func _card_status(p, tid: String) -> String:
	var card: Node = p.find_child("Town_" + tid, true, false)
	return String((card.find_child("Status", true, false) as Label).text) if card else ""


func test_01_unlock_by_snow_town() -> void:
	ok(not TownTravel.is_open("desert_town"), "처음엔 닫힘")
	for f in Content.core_facilities():
		Game.state.learning.set_facility_stage(String(f["id"]), 1)
	ok(TownTravel.is_open("snow_town") and not TownTravel.is_open("desert_town"), "눈꽃 마을만 열림")
	EventBus.open_station.emit("town")
	await _frames(2)
	var p = main.top_modal()
	ok(p is TravelPanel, "기차역 창")
	ok(p.find_child("Town_desert_town", true, false) != null, "사막 마을 카드")
	ok(_card_status(p, "desert_town").contains("눈꽃 마을"), "여는 조건: %s" % _card_status(p, "desert_town"))
	ok((p.find_child("Town_desert_town", true, false).find_child("Ride", true, false) as Button).disabled, "아직 못 탐")
	main.close_all_modals()
	await _frames(2)
	for f in TownTravel.town_facilities("snow_town"):
		Game.state.learning.set_facility_stage(String(f["id"]), 1)
	ok(TownTravel.is_open("desert_town"), "눈꽃 마을 네 곳 1단계 → 열림")


func test_02_ride_and_arrive() -> void:
	# 움직임 줄이기라 기차 장면 없이 바로 도착한다(TravelPanel._go와 같은 길)
	main.regions.switch_to(DesertTownRegion.ID, TownTravel.ARRIVE_GATE, true)
	await _frames(4)
	var r = main.regions.current
	ok(r is DesertTownRegion, "사막 마을 도착")
	ok(r.station != null and r.station.theme == "desert", "사막 역")
	eq(r.sites.size(), 4, "배움터 넷")
	for fid in r.sites.keys():
		eq((r.sites[fid] as DesertSite).stage, 0, "%s 처음엔 모래에 덮임" % fid)
	eq(r.well.level, 0, "샘은 메마름")
	ok(not r._pool_water.visible, "못에 물 없음")
	eq(r.residents.size(), 6, "사람 여섯")
	ok(r.residents.has("ds_dodam"), "낙타 도담이")
	ok(String(main.hud._grade_label.text).contains("메마른 마을"), "HUD: %s" % main.hud._grade_label.text)
	var ids := []
	for pt in r.minimap_info()["points"]:
		ids.append(String(pt["id"]))
	for fid in r.sites.keys():
		ok(ids.has(fid), "작은 지도 %s" % fid)
	ok(ids.has("station") and ids.has("pool"), "작은 지도 역·못")
	eq(Audio.step_sound, "sand_step", "모래 발소리")
	eq(Audio.scene_for_region("desert_town"), "desert", "사막 마을 곡")


func test_03_water_grade() -> void:
	var r = main.regions.current
	var town_before: Dictionary = Progression.town_grade()
	for fid in ["desert_science", "desert_math"]:
		Game.state.learning.set_facility_stage(fid, 2)
		EventBus.facility_stage_changed.emit(fid, 2)
	await _frames(2)
	eq((r.sites["desert_science"] as DesertSite).stage, 2, "과학관 모래가 걷힘")
	eq(r.well.level, 2, "합 4 = 푸른 오아시스 마을")
	ok(r._pool_water.visible, "못에 물")
	ok(String(main.hud._grade_label.text).contains("푸른 오아시스 마을"), "HUD 바뀜")
	eq(Progression.town_grade()["index"], town_before["index"], "마인드 타운 등급은 그대로(ADR-008)")
	(r.sites["desert_trade"] as DesertSite).interact()
	await _frames(3)
	ok(main.top_modal() is FacilityPanel, "배움터 창")
	main.close_all_modals()
	await _frames(2)
	r.residents["ds_dodam"].interact()
	await _frames(3)
	ok(main.top_modal() is ResidentPanel, "도담이와 이야기")
	main.close_all_modals()
	await _frames(2)


func test_04_back_to_town() -> void:
	main.regions.switch_to("town", "", true)
	await _frames(3)
	eq(main.regions.current_id(), "town", "마인드 타운으로 돌아옴")
	eq(Audio.step_sound, "step")
