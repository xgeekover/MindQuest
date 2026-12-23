extends "res://tests/test_case.gd"
## S2: 눈꽃 마을에 들어가 사람과 이야기하고, 난로 탑·눈·발소리·작은 지도가 맞는지 본다.

var tree: SceneTree
var main
var _old_repo
var _old_cfg := ""
var _old_reduce := false


func before_all() -> void:
	tree = Engine.get_main_loop()
	_old_repo = Game.repository
	Game.repository = JsonFileRepository.new("user://test_snow_s2")
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)
	_old_cfg = Settings.config_path
	Settings.config_path = "user://test_snow_s2_settings.cfg"
	_old_reduce = Settings.reduce_motion
	Settings.reduce_motion = false
	main = load("res://scenes/main.tscn").instantiate()
	tree.root.add_child(main)
	await _frames(3)
	Game.new_profile(1, "눈송이", 3, {})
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


func test_01_town_parts() -> void:
	eq(main.regions.current_id(), SnowTownRegion.ID)
	var r: SnowTownRegion = main.regions.current
	eq(r.residents.size(), 6, "사람 여섯")
	ok(r.stove != null and r.stove.level == 0, "꺼진 난로 탑")
	ok(r._snow != null, "눈이 내림")
	eq(Audio.step_sound, "snow_step", "눈 밟는 소리")
	eq(Audio.base_scene(), "snow", "눈꽃 마을 곡")
	var ids := []
	for p in r.minimap_info()["points"]:
		ids.append(String(p["id"]))
	for id in ["plaza", "station", "pond"]:
		ok(ids.has(id), "작은 지도 %s" % id)


func test_02_talk_to_bear() -> void:
	var r: SnowTownRegion = main.regions.current
	var bear: SnowResident = r.residents["sn_pogeun"]
	ok(bear.is_in_group("interactable"))
	bear.interact()
	await _frames(2)
	var p: ModalPanel = main.top_modal()
	ok(p is ResidentPanel, "이야기 창")
	var rp := p as ResidentPanel
	var first := rp.current_line()
	ok(Content.town("snow_town")["people"][0]["lines"]["3"].has(first), "6학년(3학년군) 말: %s" % first)
	var lbl := rp.find_child("SpeechText", true, false) as Label
	ok(lbl != null and lbl.text == first, "말풍선 글")
	rp._i += 1
	rp.rebuild()
	ok(rp.current_line() != first, "다른 이야기")
	main.close_all_modals()
	await _frames(2)


func test_03_leave_resets_step() -> void:
	main.regions.switch_to("town", TownTravel.ARRIVE_GATE, true)
	await _frames(3)
	eq(Audio.step_sound, "step", "마인드 타운 걷기 소리로 돌아옴")
