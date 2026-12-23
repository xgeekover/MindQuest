extends "res://tests/test_case.gd"
## C3·C4: 구름 마을 꾸미기 창(사기·색·돌리기·놓기·치우기), 처음 온 날 몽실이 이야기, 다온 퀘스트 둘, 업적, 무지개 축제(우르릉이·축제 곡).

var tree: SceneTree
var main
var _old_repo
var _old_cfg := ""
var _old_reduce := false
const CORE := ["math", "digital", "science", "library", "museum", "workshop"]
const SNOW := ["snow_science", "snow_math", "snow_customs", "snow_story"]
const DESERT := ["desert_science", "desert_math", "desert_trade", "desert_story"]
const CLOUD := ["cloud_science", "cloud_math", "cloud_post", "cloud_story"]


func before_all() -> void:
	tree = Engine.get_main_loop()
	_old_repo = Game.repository
	Game.repository = JsonFileRepository.new("user://test_cloud_c4")
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)
	_old_cfg = Settings.config_path
	Settings.config_path = "user://test_cloud_c4_settings.cfg"
	_old_reduce = Settings.reduce_motion
	Settings.reduce_motion = true
	main = load("res://scenes/main.tscn").instantiate()
	tree.root.add_child(main)
	await _frames(3)
	Game.new_profile(1, "몽실", 2, {})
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


func test_01_quest_offered_after_desert_town() -> void:
	for f in CORE + SNOW:
		_set_stage(f, 1)
	await _frames(1)
	ok(not Quests.available_ids("npc_daon").has("q_daon_cloud1"), "열기구가 열리기 전에는 없음")
	for f in DESERT:
		_set_stage(f, 1)
	await _frames(1)
	ok(TownTravel.is_open("cloud_town"), "구름 마을 열기구 열림")
	ok(Quests.available_ids("npc_daon").has("q_daon_cloud1"), "다온이 풍선 편지 퀘스트를 줌")
	ok(Quests.accept("q_daon_cloud1"), "퀘스트 받기")


func test_02_first_arrival_story() -> void:
	eq(Game.stat("cloud_visits"), 0)
	main.regions.switch_to(CloudTownRegion.ID, TownTravel.ARRIVE_GATE, true)
	await _frames(30)
	eq(Game.stat("cloud_visits"), 1, "방문 수")
	var p = main.top_modal()
	ok(p is ResidentPanel and p.story_key == "arrive", "몽실이가 처음 온 날 이야기를 들려줌")
	ok(p.is_in_group(ToastLayer.TALK_GROUP), "3.10.1: 이야기하는 동안 알림을 모아 둠")
	ok(String(p.current_line()).contains("몽실이"), "첫 줄: %s" % p.current_line())
	ok(Game.state.quests.flag("cloud_town_arrived"), "퀘스트 깃발")
	eq(Quests.summary("q_daon_cloud1")["step_index"], 1, "첫 단계(구름 마을 가기) 끝")
	for i in 4:
		var next := []
		for b in p.find_children("*", "Button", true, false):
			if String((b as Button).text) in ["다음 이야기", "좋아!"]:
				next.append(b)
		ok(not next.is_empty(), "다음 단추")
		(next[0] as Button).pressed.emit()
		await _frames(1)
	ok(main.top_modal() == null, "이야기를 다 들으면 닫힘")
	ok(Game.has_achievement("ach_cloud_trip"), "업적: 구름 마을 손님")


func test_03_decor_panel() -> void:
	_set_stage("cloud_post", 1)
	await _frames(2)
	var r: CloudTownRegion = main.regions.current
	var spot: CloudDecorSpot = r.decor_spots[3]
	ok(spot.slot().is_empty() and spot.find_child("EmptyMark", true, false) != null, "처음엔 빈 꾸미기 자리")
	eq(String(spot.interact_info()["label"]), "꾸미기 자리: 소품 놓기")
	spot.interact()
	await _frames(3)
	var p = main.top_modal()
	ok(p is CloudDecorPanel and p.index == 3, "꾸미기 창(4번 자리)")
	ok(p.stage != null and p.stage.stage_theme == "cloud", "구름 3D 무대")
	ok((_find(p, "Place") as Button).disabled, "가진 소품이 없으면 못 놓음")
	ok(_find(p, "Remove") == null, "빈 자리에는 치우기 없음")
	Game.state.profile.set_coins(10)
	p._buy("cd_bench")
	await _frames(2)
	ok(not Game.has_item("cd_bench"), "코인이 모자라면 못 삼")
	ok(String(p._msg).contains("코인"), "까닭: %s" % p._msg)
	Game.state.profile.set_coins(100)
	p._buy("cd_balloons")
	await _frames(2)
	ok(Game.has_item("cd_balloons"), "풍선 다발을 삼")
	eq(Game.coins(), 80, "코인 20 씀")
	eq(String(p.choice["item"]), "cd_balloons", "산 소품을 고름")
	ok(p.stage.model().get_child_count() > 0, "미리 보기에 소품")
	p._color(2)
	p._turn()
	p._turn()
	await _frames(2)
	eq(int(p.choice["rot"]), 2, "두 번 돌림 = 180°")
	for i in 3:
		p._turn()
	eq(int(p.choice["rot"]), 1, "네 번 더 돌리면 한 바퀴 돌아 제자리 다음")
	ok(not (_find(p, "Place") as Button).disabled, "놓을 수 있음")
	(_find(p, "Place") as Button).pressed.emit()
	await _frames(3)
	ok(main.top_modal() == null, "놓으면 창이 닫힘")
	eq(Game.state.towns.decor("cloud_town")["3"], {"item": "cd_balloons", "rot": 1, "color": 2}, "저장됨")
	eq(spot.model_name(), "balloons", "자리에 풍선 다발이 섬")
	ok(spot.find_child("EmptyMark", true, false) == null, "빈 자리 표지가 사라짐")
	eq(Game.stat("cloud_decor"), 1)
	ok(Game.state.quests.flag("cloud_town_decor"), "퀘스트 깃발")
	eq(Quests.summary("q_daon_cloud1")["step_index"], 3, "소품 놓기까지 끝, 다온에게 말하기 남음")
	# 같은 자리를 바꿔도 통계는 늘지 않고, 치우기가 있다
	spot.interact()
	await _frames(3)
	p = main.top_modal()
	eq(String(p.choice["item"]), "cd_balloons", "놓인 소품을 불러옴")
	ok(_find(p, "Remove") != null, "치우기 단추")
	p._place()
	await _frames(2)
	eq(Game.stat("cloud_decor"), 1, "바꾸기는 새로 놓기가 아님")
	# 한 번 산 소품은 다른 자리에도 놓는다(다시 사지 않음)
	r.decor_spots[5].interact()
	await _frames(3)
	p = main.top_modal()
	eq(String(p.choice["item"]), "cd_balloons", "가진 소품을 먼저 고름")
	p._place()
	await _frames(2)
	eq(Game.coins(), 80, "다시 사지 않음")
	eq(Game.stat("cloud_decor"), 2)
	r.decor_spots[6].interact()
	await _frames(3)
	main.top_modal()._place()
	await _frames(2)
	ok(Game.has_achievement("ach_cloud_decor"), "업적: 꾸미기 달인(세 곳)")
	r.decor_spots[6].interact()
	await _frames(3)
	(_find(main.top_modal(), "Remove") as Button).pressed.emit()
	await _frames(3)
	ok(not Game.state.towns.decor("cloud_town").has("6"), "치우면 저장에서 빠짐")
	ok((r.decor_spots[6] as CloudDecorSpot).slot().is_empty(), "자리가 다시 비었음")
	# 저장 파일에 남고 다시 와도 그대로
	Game.save_now()
	main.regions.switch_to("town", "", true)
	await _frames(3)
	main.regions.switch_to(CloudTownRegion.ID, TownTravel.ARRIVE_GATE, true)
	await _frames(8)
	var r2: CloudTownRegion = main.regions.current
	eq((r2.decor_spots[3] as CloudDecorSpot).model_name(), "balloons", "다시 와도 그대로")
	ok(main.top_modal() == null, "두 번째에는 안내 이야기 없음")


func test_04_festival() -> void:
	var r: CloudTownRegion = main.regions.current
	ok(r.festival == null, "축제 전")
	eq(Audio.scene_for_region("cloud_town"), "cloud")
	for f in CLOUD:
		_set_stage(f, 1)
	await _frames(2)
	ok(r.festival == null, "모두 1단계(합 4)는 아직 축제 아님")
	_set_stage("cloud_science", 3)
	_set_stage("cloud_story", 3)
	await _frames(4)
	eq(TownTravel.warmth("cloud_town")["index"], 3, "합 8")
	eq(TownTravel.warmth("cloud_town")["name"], "무지개 축제 마을")
	ok(r.festival != null, "축제 장식")
	ok(r.festival.get_node("Urureung") != null, "친구가 된 우르릉이")
	eq(r.arch.lit_count(), 7, "무지개 일곱 색")
	eq(Game.stat("cloud_festivals"), 1)
	ok(Game.has_achievement("ach_cloud_festival"), "업적: 무지개 축제")
	ok(Game.state.quests.flag("cloud_town_festival"))
	eq(Audio.scene_for_region("cloud_town"), "cloud_festival", "축제 곡")
	var p = main.top_modal()
	ok(p is ResidentPanel and p.story_key == "festival", "축제 이야기")
	main.close_all_modals()
	await _frames(2)
	main.regions.switch_to("town", "", true)
	await _frames(3)
	main.regions.switch_to(CloudTownRegion.ID, TownTravel.ARRIVE_GATE, true)
	await _frames(6)
	ok((main.regions.current as CloudTownRegion).festival != null, "다시 와도 축제")
	eq(Game.stat("cloud_festivals"), 1, "축제 통계는 한 번")
	ok(main.top_modal() == null, "축제 이야기는 한 번")
	ok(not Game.state.towns.seen("desert_town", "festival"), "사막 마을 축제와 따로")


func test_05_quests_done() -> void:
	main.close_all_modals()
	main.regions.switch_to("town", "", true)
	await _frames(3)
	EventBus.talk_to_npc.emit("npc_daon")
	await _frames(2)
	ok(Quests.is_done("q_daon_cloud1"), "다온에게 말해 첫 퀘스트 끝")
	ok(Quests.available_ids("npc_daon").has("q_daon_cloud2"), "무지개 축제 초대장 퀘스트")
	ok(Quests.accept("q_daon_cloud2"))
	Quests.refresh()
	EventBus.talk_to_npc.emit("npc_daon")
	await _frames(2)
	ok(Quests.is_done("q_daon_cloud2"), "축제 초대장 퀘스트 끝")
	main.close_all_modals()
	await _frames(2)
