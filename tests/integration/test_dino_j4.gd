extends "res://tests/test_case.gd"
## J3·J4(Joon 2026-12-24 "공룡마을 테마에 맞춰 마을을 꾸밀 수 있게 해줘"): 쥐라기 마을 꾸미기 창(사기·색·돌리기·놓기·치우기),
## 처음 온 날 콩이 이야기, 다온 퀘스트 둘, 업적, 공룡 알 축제(깨어난 아기 공룡·축제 곡).
## 구름·바닷속 마을 꾸미기와 같은 창을 쓰되 소품·색·무대·저장 칸은 쥐라기 마을 것이다.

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
const DINO := ["jr_science", "jr_math", "jr_history", "jr_story"]


func before_all() -> void:
	tree = Engine.get_main_loop()
	_old_repo = Game.repository
	Game.repository = JsonFileRepository.new("user://test_dino_j4")
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)
	_old_cfg = Settings.config_path
	Settings.config_path = "user://test_dino_j4_settings.cfg"
	_old_reduce = Settings.reduce_motion
	Settings.reduce_motion = true
	main = load("res://scenes/main.tscn").instantiate()
	tree.root.add_child(main)
	await _frames(3)
	Game.new_profile(1, "콩이", 2, {})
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


func test_01_quest_offered_after_sea_town() -> void:
	for f in CORE + SNOW + DESERT + CLOUD:
		_set_stage(f, 1)
	await _frames(1)
	ok(not Quests.available_ids("npc_daon").has("q_daon_dino1"), "타임머신이 열리기 전에는 없음")
	for f in SEA:
		_set_stage(f, 1)
	await _frames(1)
	ok(TownTravel.is_open("dino_town"), "쥐라기 마을 타임머신 열림")
	ok(Quests.available_ids("npc_daon").has("q_daon_dino1"), "다온이 타임머신 퀘스트를 줌")
	ok(Quests.accept("q_daon_dino1"), "퀘스트 받기")


func test_02_first_arrival_story() -> void:
	eq(Game.stat("dino_visits"), 0)
	main.regions.switch_to(DinoTownRegion.ID, TownTravel.ARRIVE_GATE, true)
	await _frames(30)
	eq(Game.stat("dino_visits"), 1, "방문 수")
	var p = main.top_modal()
	ok(p is ResidentPanel and p.story_key == "arrive", "콩이가 처음 온 날 이야기를 들려줌")
	ok(String(p.current_line()).contains("콩이"), "첫 줄: %s" % p.current_line())
	ok(Game.state.quests.flag("dino_town_arrived"), "퀘스트 깃발")
	eq(Quests.summary("q_daon_dino1")["step_index"], 1, "첫 단계(쥐라기 마을 가기) 끝")
	for i in 4:
		var next := []
		for b in p.find_children("*", "Button", true, false):
			if String((b as Button).text) in ["다음 이야기", "좋아!"]:
				next.append(b)
		ok(not next.is_empty(), "다음 단추")
		(next[0] as Button).pressed.emit()
		await _frames(1)
	ok(main.top_modal() == null, "이야기를 다 들으면 닫힘")
	ok(Game.has_achievement("ach_dino_trip"), "업적: 쥐라기 마을 손님")


func test_03_decor_panel() -> void:
	_set_stage("jr_history", 1)
	await _frames(2)
	var r: DinoTownRegion = main.regions.current
	var spot: CloudDecorSpot = r.decor_spots[3]
	ok(spot.slot().is_empty() and spot.find_child("EmptyMark", true, false) != null, "처음엔 빈 꾸미기 자리")
	spot.interact()
	await _frames(3)
	var p = main.top_modal()
	ok(p is CloudDecorPanel and p.index == 3 and p.town_id == "dino_town", "쥐라기 꾸미기 창(4번 자리)")
	ok(p.title_text.begins_with("쥐라기 마을 꾸미기"), "제목: %s" % p.title_text)
	ok(p.stage != null and p.stage.stage_theme == "dino", "쥐라기 3D 무대")
	ok(_find(p, "Item_jd_egg_lamp") != null and _find(p, "Item_sd_kelp") == null and _find(p, "Item_cd_bench") == null, "쥐라기 소품만 보임")
	ok(String((_find(p, "Color_0") as Button).text).contains("주황"), "색 이름: %s" % (_find(p, "Color_0") as Button).text)
	ok((_find(p, "Place") as Button).disabled, "가진 소품이 없으면 못 놓음")
	Game.state.profile.set_coins(100)
	p._buy("jd_egg_lamp")
	await _frames(2)
	ok(Game.has_item("jd_egg_lamp"), "알 가로등을 삼")
	eq(Game.coins(), 80, "코인 20 씀")
	eq(String(p.choice["item"]), "jd_egg_lamp", "산 소품을 고름")
	ok(p.stage.model().get_child_count() > 0, "미리 보기에 소품")
	p._color(1)
	p._turn()
	await _frames(2)
	(_find(p, "Place") as Button).pressed.emit()
	await _frames(3)
	ok(main.top_modal() == null, "놓으면 창이 닫힘")
	eq(Game.state.towns.decor("dino_town")["3"], {"item": "jd_egg_lamp", "rot": 1, "color": 1}, "towns.dino_town.decor에 저장")
	eq(Game.state.towns.decor("sea_town"), {}, "바닷속 마을 꾸미기와 따로")
	eq(spot.model_name(), "egg_lamp", "자리에 알 가로등이 섬")
	eq(Game.stat("dino_decor"), 1)
	ok(Game.state.quests.flag("dino_town_decor"), "퀘스트 깃발")
	eq(Quests.summary("q_daon_dino1")["step_index"], 3, "소품 놓기까지 끝, 다온에게 말하기 남음")
	r.decor_spots[5].interact()
	await _frames(3)
	main.top_modal()._place()
	await _frames(2)
	eq(Game.coins(), 80, "한 번 산 소품은 다시 사지 않음")
	r.decor_spots[6].interact()
	await _frames(3)
	main.top_modal()._place()
	await _frames(2)
	ok(Game.has_achievement("ach_dino_decor"), "업적: 쥐라기 꾸미기 달인(세 곳)")
	r.decor_spots[6].interact()
	await _frames(3)
	(_find(main.top_modal(), "Remove") as Button).pressed.emit()
	await _frames(3)
	ok(not Game.state.towns.decor("dino_town").has("6"), "치우면 저장에서 빠짐")
	Game.save_now()
	main.regions.switch_to("town", "", true)
	await _frames(3)
	main.regions.switch_to(DinoTownRegion.ID, TownTravel.ARRIVE_GATE, true)
	await _frames(8)
	var r2: DinoTownRegion = main.regions.current
	eq((r2.decor_spots[3] as CloudDecorSpot).model_name(), "egg_lamp", "다시 와도 그대로")
	ok(main.top_modal() == null, "두 번째에는 안내 이야기 없음")


func test_04_watch_achievement() -> void:
	var r: DinoTownRegion = main.regions.current
	var seen := []
	for c in r.dinos:
		var d := c as DinoCreature
		if d.interactive and not d.species in seen:
			d.interact()
			seen.append(d.species)
	for lk in r.lookouts:
		(lk as DinoLookout).interact()
	await _frames(2)
	ok(Game.stat("dino_watch") >= 5, "공룡 %d종류를 살펴봄" % Game.stat("dino_watch"))
	ok(Game.has_achievement("ach_dino_watch"), "업적: 꼬마 공룡 박사")


func test_05_festival() -> void:
	var r: DinoTownRegion = main.regions.current
	ok(r.festival == null, "축제 전")
	eq(Audio.scene_for_region("dino_town"), "dino")
	for f in DINO:
		_set_stage(f, 1)
	await _frames(2)
	ok(r.festival == null, "모두 1단계(합 4)는 아직 축제 아님")
	_set_stage("jr_science", 3)
	_set_stage("jr_story", 3)
	await _frames(4)
	eq(TownTravel.warmth("dino_town")["index"], 3, "합 8")
	eq(TownTravel.warmth("dino_town")["name"], "알 깨는 축제 마을")
	ok(r.festival != null, "축제 장식")
	eq(r.festival.find_children("Hatchling_*", "", false, false).size(), 3, "알에서 깨어난 아기 공룡 셋")
	eq(r.nest.lit_count(), 7, "알 일곱 모두 깨어남")
	eq(Game.stat("dino_festivals"), 1)
	ok(Game.has_achievement("ach_dino_festival"), "업적: 공룡 알 축제")
	ok(Game.state.quests.flag("dino_town_festival"))
	eq(Audio.scene_for_region("dino_town"), "dino_festival", "축제 곡")
	var p = main.top_modal()
	ok(p is ResidentPanel and p.story_key == "festival", "축제 이야기")
	main.close_all_modals()
	await _frames(2)
	ok(not Game.state.towns.seen("sea_town", "festival"), "바닷속 마을 축제와 따로")


func test_06_quests_done() -> void:
	main.close_all_modals()
	main.regions.switch_to("town", "", true)
	await _frames(3)
	EventBus.talk_to_npc.emit("npc_daon")
	await _frames(2)
	ok(Quests.is_done("q_daon_dino1"), "다온에게 말해 첫 퀘스트 끝")
	ok(Quests.available_ids("npc_daon").has("q_daon_dino2"), "공룡 알 축제 초대장 퀘스트")
	ok(Quests.accept("q_daon_dino2"))
	Quests.refresh()
	EventBus.talk_to_npc.emit("npc_daon")
	await _frames(2)
	ok(Quests.is_done("q_daon_dino2"), "축제 초대장 퀘스트 끝")
	main.close_all_modals()
	await _frames(2)
