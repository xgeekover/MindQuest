extends "res://tests/test_case.gd"
## O3·O4: 바닷속 마을 꾸미기 창(사기·색·돌리기·놓기·치우기), 처음 온 날 느릿이 이야기, 다온 퀘스트 둘, 업적, 진주 축제(꾸물이·축제 곡).
## 구름 마을 꾸미기와 같은 창을 쓰되 소품·색·무대·저장 칸은 바닷속 마을 것이다.

var tree: SceneTree
var main
var _old_repo
var _old_cfg := ""
var _old_reduce := false
const CORE := ["math", "digital", "science", "library", "museum", "workshop"]
const SNOW := ["snow_science", "snow_math", "snow_customs", "snow_story"]
const DESERT := ["desert_science", "desert_math", "desert_trade", "desert_story"]
const CLOUD := ["cloud_science", "cloud_math", "cloud_post", "cloud_story"]
const SEA := ["sea_science", "sea_math", "sea_port", "sea_story"]


func before_all() -> void:
	tree = Engine.get_main_loop()
	_old_repo = Game.repository
	Game.repository = JsonFileRepository.new("user://test_sea_o4")
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)
	_old_cfg = Settings.config_path
	Settings.config_path = "user://test_sea_o4_settings.cfg"
	_old_reduce = Settings.reduce_motion
	Settings.reduce_motion = true
	main = load("res://scenes/main.tscn").instantiate()
	tree.root.add_child(main)
	await _frames(3)
	Game.new_profile(1, "느릿", 2, {})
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


func _find(root: Node, node_name: String) -> Node:
	if root.name == node_name:
		return root
	for ch in root.get_children():
		var r := _find(ch, node_name)
		if r:
			return r
	return null


func test_01_quest_offered_after_cloud_town() -> void:
	for f in CORE + SNOW + DESERT:
		_set_stage(f, 1)
	await _frames(1)
	ok(not Quests.available_ids("npc_daon").has("q_daon_sea1"), "잠수함이 열리기 전에는 없음")
	for f in CLOUD:
		_set_stage(f, 1)
	await _frames(1)
	ok(TownTravel.is_open("sea_town"), "바닷속 마을 잠수함 열림")
	ok(Quests.available_ids("npc_daon").has("q_daon_sea1"), "다온이 병 편지 퀘스트를 줌")
	ok(Quests.accept("q_daon_sea1"), "퀘스트 받기")


func test_02_first_arrival_story() -> void:
	eq(Game.stat("sea_visits"), 0)
	main.regions.switch_to(SeaTownRegion.ID, TownTravel.ARRIVE_GATE, true)
	await _frames(30)
	eq(Game.stat("sea_visits"), 1, "방문 수")
	var p = main.top_modal()
	ok(p is ResidentPanel and p.story_key == "arrive", "느릿이가 처음 온 날 이야기를 들려줌")
	ok(String(p.current_line()).contains("느릿이"), "첫 줄: %s" % p.current_line())
	ok(Game.state.quests.flag("sea_town_arrived"), "퀘스트 깃발")
	eq(Quests.summary("q_daon_sea1")["step_index"], 1, "첫 단계(바닷속 마을 가기) 끝")
	for i in 4:
		var next := []
		for b in p.find_children("*", "Button", true, false):
			if String((b as Button).text) in ["다음 이야기", "좋아!"]:
				next.append(b)
		ok(not next.is_empty(), "다음 단추")
		(next[0] as Button).pressed.emit()
		await _frames(1)
	ok(main.top_modal() == null, "이야기를 다 들으면 닫힘")
	ok(Game.has_achievement("ach_sea_trip"), "업적: 바닷속 마을 손님")


func test_03_decor_panel() -> void:
	_set_stage("sea_port", 1)
	await _frames(2)
	var r: SeaTownRegion = main.regions.current
	var spot: CloudDecorSpot = r.decor_spots[3]
	ok(spot.slot().is_empty() and spot.find_child("EmptyMark", true, false) != null, "처음엔 빈 꾸미기 자리")
	spot.interact()
	await _frames(3)
	var p = main.top_modal()
	ok(p is CloudDecorPanel and p.index == 3 and p.town_id == "sea_town", "바닷속 꾸미기 창(4번 자리)")
	ok(p.title_text.begins_with("바닷속 마을 꾸미기"), "제목: %s" % p.title_text)
	ok(p.stage != null and p.stage.stage_theme == "sea", "바닷속 3D 무대")
	ok(_find(p, "Item_sd_coral_tree") != null and _find(p, "Item_cd_bench") == null, "바닷속 소품만 보임")
	ok(String((_find(p, "Color_0") as Button).text).contains("산호"), "색 이름: %s" % (_find(p, "Color_0") as Button).text)
	ok((_find(p, "Place") as Button).disabled, "가진 소품이 없으면 못 놓음")
	Game.state.profile.set_coins(100)
	p._buy("sd_bubble_pillar")
	await _frames(2)
	ok(Game.has_item("sd_bubble_pillar"), "거품 기둥을 삼")
	eq(Game.coins(), 80, "코인 20 씀")
	eq(String(p.choice["item"]), "sd_bubble_pillar", "산 소품을 고름")
	ok(p.stage.model().get_child_count() > 0, "미리 보기에 소품")
	p._color(1)
	p._turn()
	await _frames(2)
	(_find(p, "Place") as Button).pressed.emit()
	await _frames(3)
	ok(main.top_modal() == null, "놓으면 창이 닫힘")
	eq(Game.state.towns.decor("sea_town")["3"], {"item": "sd_bubble_pillar", "rot": 1, "color": 1}, "towns.sea_town.decor에 저장")
	eq(Game.state.towns.decor("cloud_town"), {}, "구름 마을 꾸미기와 따로")
	eq(spot.model_name(), "bubble_pillar", "자리에 거품 기둥이 섬")
	eq(Game.stat("sea_decor"), 1)
	ok(Game.state.quests.flag("sea_town_decor"), "퀘스트 깃발")
	eq(Quests.summary("q_daon_sea1")["step_index"], 3, "소품 놓기까지 끝, 다온에게 말하기 남음")
	r.decor_spots[5].interact()
	await _frames(3)
	main.top_modal()._place()
	await _frames(2)
	eq(Game.coins(), 80, "한 번 산 소품은 다시 사지 않음")
	r.decor_spots[6].interact()
	await _frames(3)
	main.top_modal()._place()
	await _frames(2)
	ok(Game.has_achievement("ach_sea_decor"), "업적: 바닷속 꾸미기 달인(세 곳)")
	r.decor_spots[6].interact()
	await _frames(3)
	(_find(main.top_modal(), "Remove") as Button).pressed.emit()
	await _frames(3)
	ok(not Game.state.towns.decor("sea_town").has("6"), "치우면 저장에서 빠짐")
	Game.save_now()
	main.regions.switch_to("town", "", true)
	await _frames(3)
	main.regions.switch_to(SeaTownRegion.ID, TownTravel.ARRIVE_GATE, true)
	await _frames(8)
	var r2: SeaTownRegion = main.regions.current
	eq((r2.decor_spots[3] as CloudDecorSpot).model_name(), "bubble_pillar", "다시 와도 그대로")
	ok(main.top_modal() == null, "두 번째에는 안내 이야기 없음")


func test_04_festival() -> void:
	var r: SeaTownRegion = main.regions.current
	ok(r.festival == null, "축제 전")
	eq(Audio.scene_for_region("sea_town"), "sea")
	for f in SEA:
		_set_stage(f, 1)
	await _frames(2)
	ok(r.festival == null, "모두 1단계(합 4)는 아직 축제 아님")
	_set_stage("sea_science", 3)
	_set_stage("sea_story", 3)
	await _frames(4)
	eq(TownTravel.warmth("sea_town")["index"], 3, "합 8")
	eq(TownTravel.warmth("sea_town")["name"], "진주 축제 마을")
	ok(r.festival != null, "축제 장식")
	ok(r.festival.get_node("Kkumul") != null, "친구가 된 꾸물이")
	eq(r.coral.lit_count(), 7, "산호 등 일곱")
	eq(Game.stat("sea_festivals"), 1)
	ok(Game.has_achievement("ach_sea_festival"), "업적: 진주 축제")
	ok(Game.state.quests.flag("sea_town_festival"))
	eq(Audio.scene_for_region("sea_town"), "sea_festival", "축제 곡")
	var p = main.top_modal()
	ok(p is ResidentPanel and p.story_key == "festival", "축제 이야기")
	main.close_all_modals()
	await _frames(2)
	ok(not Game.state.towns.seen("cloud_town", "festival"), "구름 마을 축제와 따로")


func test_05_quests_done() -> void:
	main.close_all_modals()
	main.regions.switch_to("town", "", true)
	await _frames(3)
	EventBus.talk_to_npc.emit("npc_daon")
	await _frames(2)
	ok(Quests.is_done("q_daon_sea1"), "다온에게 말해 첫 퀘스트 끝")
	ok(Quests.available_ids("npc_daon").has("q_daon_sea2"), "진주 축제 초대장 퀘스트")
	ok(Quests.accept("q_daon_sea2"))
	Quests.refresh()
	EventBus.talk_to_npc.emit("npc_daon")
	await _frames(2)
	ok(Quests.is_done("q_daon_sea2"), "축제 초대장 퀘스트 끝")
	main.close_all_modals()
	await _frames(2)
