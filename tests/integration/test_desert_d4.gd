extends "res://tests/test_case.gd"
## D4: 사막 마을 처음 온 날 낙타 도담이 이야기, 다온 퀘스트 둘, 업적, 오아시스 축제(바람이·축제 곡).

var tree: SceneTree
var main
var _old_repo
var _old_cfg := ""
var _old_reduce := false
const CORE := ["math", "digital", "science", "library", "museum", "workshop"]
const SNOW := ["snow_science", "snow_math", "snow_customs", "snow_story"]
const DESERT := ["desert_science", "desert_math", "desert_trade", "desert_story"]


func before_all() -> void:
	tree = Engine.get_main_loop()
	_old_repo = Game.repository
	Game.repository = JsonFileRepository.new("user://test_desert_d4")
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)
	_old_cfg = Settings.config_path
	Settings.config_path = "user://test_desert_d4_settings.cfg"
	_old_reduce = Settings.reduce_motion
	Settings.reduce_motion = true
	main = load("res://scenes/main.tscn").instantiate()
	tree.root.add_child(main)
	await _frames(3)
	Game.new_profile(1, "도담", 2, {})
	Game.complete_tutorial()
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


func _set_stage(fid: String, n: int) -> void:
	Game.state.learning.set_facility_stage(fid, n)
	EventBus.facility_stage_changed.emit(fid, n)


func test_01_quest_offered_after_snow_town() -> void:
	for f in CORE:
		_set_stage(f, 1)
	await _frames(1)
	ok(not Quests.available_ids("npc_daon").has("q_daon_desert1"), "사막 기차가 열리기 전에는 없음")
	for f in SNOW:
		_set_stage(f, 1)
	await _frames(1)
	ok(TownTravel.is_open("desert_town"), "사막 마을 기차 열림")
	ok(Quests.available_ids("npc_daon").has("q_daon_desert1"), "다온이 사막 마을 편지 퀘스트를 줌")
	ok(Quests.accept("q_daon_desert1"), "퀘스트 받기")


func test_02_first_arrival_story() -> void:
	eq(Game.stat("desert_visits"), 0)
	main.regions.switch_to(DesertTownRegion.ID, TownTravel.ARRIVE_GATE, true)
	await _frames(30)
	eq(Game.stat("desert_visits"), 1, "방문 수")
	var p = main.top_modal()
	ok(p is ResidentPanel and p.story_key == "arrive", "도담이가 처음 온 날 이야기를 들려줌")
	ok(String(p.current_line()).contains("도담이"), "첫 줄")
	ok(Game.state.quests.flag("desert_town_arrived"), "퀘스트 깃발")
	eq(Quests.summary("q_daon_desert1")["step_index"], 1, "첫 단계(사막 마을 가기) 끝")
	for i in 4:
		var next := []
		for b in p.find_children("*", "Button", true, false):
			if String((b as Button).text) in ["다음 이야기", "좋아!"]:
				next.append(b)
		ok(not next.is_empty(), "다음 단추")
		(next[0] as Button).pressed.emit()
		await _frames(1)
	ok(main.top_modal() == null, "이야기를 다 들으면 닫힘")
	ok(Game.has_achievement("ach_desert_trip"), "업적: 사막 마을 손님")
	main.regions.switch_to("town", "", true)
	await _frames(3)
	main.regions.switch_to(DesertTownRegion.ID, TownTravel.ARRIVE_GATE, true)
	await _frames(30)
	ok(main.top_modal() == null, "두 번째에는 안내 이야기 없음")
	eq(Game.stat("desert_visits"), 2)


func test_03_bottle_achievement_and_quest_step() -> void:
	_set_stage("desert_math", 1)
	await _frames(2)
	var r: DesertTownRegion = main.regions.current
	(r.plays["bottle"] as DesertPlaySpot).interact()
	await _frames(3)
	var p = main.top_modal()
	for c in 8:
		p.pour(c)
	p.place()
	await _frames(3)
	ok(Game.has_achievement("ach_sand_bottle"), "업적: 색모래 장인")
	eq(Quests.summary("q_daon_desert1")["step_index"], 3, "병 놓기까지 끝, 다온에게 말하기 남음")


func test_04_festival() -> void:
	var r: DesertTownRegion = main.regions.current
	ok(r.festival == null, "축제 전")
	eq(Audio.scene_for_region("desert_town"), "desert")
	for f in DESERT:
		_set_stage(f, 1)
	await _frames(2)
	ok(r.festival == null, "모두 1단계(합 4)는 아직 축제 아님")
	_set_stage("desert_science", 3)
	_set_stage("desert_trade", 3)
	await _frames(4)
	eq(TownTravel.warmth("desert_town")["index"], 3, "합 8")
	eq(TownTravel.warmth("desert_town")["name"], "오아시스 축제 마을")
	ok(r.festival != null, "축제 장식")
	ok(r.festival.get_node("Baram") != null, "친구가 된 바람이")
	eq(r.well.level, 3, "샘물이 높이 솟음")
	eq(Game.stat("desert_festivals"), 1)
	ok(Game.has_achievement("ach_desert_festival"), "업적: 오아시스 축제")
	ok(Game.state.quests.flag("desert_town_festival"))
	eq(Audio.scene_for_region("desert_town"), "desert_festival", "축제 곡")
	var p = main.top_modal()
	ok(p is ResidentPanel and p.story_key == "festival", "축제 이야기")
	main.close_all_modals()
	await _frames(2)
	main.regions.switch_to("town", "", true)
	await _frames(3)
	main.regions.switch_to(DesertTownRegion.ID, TownTravel.ARRIVE_GATE, true)
	await _frames(6)
	ok((main.regions.current as DesertTownRegion).festival != null, "다시 와도 축제")
	eq(Game.stat("desert_festivals"), 1, "축제 통계는 한 번")
	ok(main.top_modal() == null, "축제 이야기는 한 번")
	ok(Game.state.towns.seen("snow_town", "festival") == false, "눈꽃 마을 축제와 따로")


func test_05_second_quest() -> void:
	main.close_all_modals()
	main.regions.switch_to("town", "", true)
	await _frames(3)
	EventBus.talk_to_npc.emit("npc_daon")
	await _frames(2)
	ok(Quests.is_done("q_daon_desert1"), "다온에게 말해 첫 퀘스트 끝")
	ok(Game.state.quests.flag("done_q_daon_desert1"))
	ok(Quests.available_ids("npc_daon").has("q_daon_desert2"), "축제 초대장 퀘스트")
	ok(Quests.accept("q_daon_desert2"))
	# 물길과 축제는 이미 했으므로(물길 깃발만 켬) 다온에게 말하면 끝난다
	Game.state.quests.set_flag("desert_town_waterway")
	Quests.refresh()
	EventBus.talk_to_npc.emit("npc_daon")
	await _frames(2)
	ok(Quests.is_done("q_daon_desert2"), "축제 초대장 퀘스트 끝")
	main.close_all_modals()
	await _frames(2)
