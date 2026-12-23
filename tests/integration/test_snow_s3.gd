extends "res://tests/test_case.gd"
## S3: 눈꽃 마을 배움터가 서고, 단계가 오르면 건물이 녹고 난로 탑·온기 등급이 바뀐다. 마인드 타운 등급은 그대로.

var tree: SceneTree
var main
var _old_repo
var _old_cfg := ""
var _old_reduce := false


func before_all() -> void:
	tree = Engine.get_main_loop()
	_old_repo = Game.repository
	Game.repository = JsonFileRepository.new("user://test_snow_s3")
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)
	_old_cfg = Settings.config_path
	Settings.config_path = "user://test_snow_s3_settings.cfg"
	_old_reduce = Settings.reduce_motion
	Settings.reduce_motion = true
	main = load("res://scenes/main.tscn").instantiate()
	tree.root.add_child(main)
	await _frames(3)
	Game.new_profile(1, "난로", 2, {})
	Game.complete_tutorial()
	Game.state.towns.set_seen("snow_town", "arrived")   # S5 첫날 안내 이야기는 test_snow_s5에서 본다
	main.enter_town()
	await _frames(3)
	main.regions.switch_to(SnowTownRegion.ID, TownTravel.ARRIVE_GATE, true)
	await _frames(4)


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


func test_01_sites_and_panel() -> void:
	var r: SnowTownRegion = main.regions.current
	eq(r.sites.size(), 4, "배움터 넷")
	for fid in r.sites.keys():
		eq((r.sites[fid] as SnowSite).stage, 0, "%s 처음엔 꽁꽁" % fid)
	ok(String(main.hud._grade_label.text).contains("꽁꽁 언 마을"), "HUD: 눈꽃 마을 온기 등급 %s" % main.hud._grade_label.text)
	var ids := []
	for p in r.minimap_info()["points"]:
		ids.append(String(p["id"]))
	for fid in r.sites.keys():
		ok(ids.has(fid), "작은 지도 %s" % fid)
	(r.sites["snow_science"] as SnowSite).interact()
	await _frames(3)
	ok(main.top_modal() is FacilityPanel, "배움터 창")
	main.close_all_modals()
	await _frames(2)
	# 선생님 이야기 창의 "들어가기"
	r.residents["sn_t_math"].interact()
	await _frames(2)
	var found := false
	for b in main.top_modal().find_children("*", "Button", true, false):
		if String((b as Button).text).contains("얼음 수학 공방 들어가기"):
			found = true
	ok(found, "선생님 창에 배움터 들어가기 버튼")
	main.close_all_modals()
	await _frames(2)


func test_02_thaw_and_warmth() -> void:
	var r: SnowTownRegion = main.regions.current
	var town_before: Dictionary = Progression.town_grade()
	Game.state.learning.set_facility_stage("snow_science", 2)
	EventBus.facility_stage_changed.emit("snow_science", 2)
	Game.state.learning.set_facility_stage("snow_math", 2)
	EventBus.facility_stage_changed.emit("snow_math", 2)
	await _frames(2)
	eq((r.sites["snow_science"] as SnowSite).stage, 2, "과학관이 녹음")
	eq(r.stove.level, 2, "합 4 = 따뜻한 마을, 난로 탑 2단계")
	ok(String(main.hud._grade_label.text).contains("따뜻한 마을"), "HUD 바뀜")
	eq(Progression.town_grade()["index"], town_before["index"], "마인드 타운 등급은 그대로(ADR-008)")
	for fid in ["snow_customs", "snow_story"]:
		Game.state.learning.set_facility_stage(fid, 2)
		EventBus.facility_stage_changed.emit(fid, 2)
	await _frames(2)
	eq(r.stove.level, 3, "모두 밝히면 눈꽃 축제")
	eq(TownTravel.warmth("snow_town")["name"], "눈꽃 축제 마을")
