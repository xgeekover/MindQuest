extends "res://tests/test_case.gd"
## D3: 사막 마을 놀이 3가지 — 놀이 자리 → 창 열기, 모래 병 여덟 칸 붓고 선반에 놓기(저장·깃발),
## 물길 판 깨기(저장·다음 판 열림), 물항아리 두드리기·곡 연주. 저장 형식 번호 그대로.

var tree: SceneTree
var main
var _old_repo
var _old_cfg := ""
var _old_reduce := false


func before_all() -> void:
	tree = Engine.get_main_loop()
	_old_repo = Game.repository
	Game.repository = JsonFileRepository.new("user://test_desert_d3")
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)
	_old_cfg = Settings.config_path
	Settings.config_path = "user://test_desert_d3_settings.cfg"
	_old_reduce = Settings.reduce_motion
	Settings.reduce_motion = true
	main = load("res://scenes/main.tscn").instantiate()
	tree.root.add_child(main)
	await _frames(3)
	Game.new_profile(1, "오아시스", 2, {})
	Game.complete_tutorial()
	Game.state.towns.set_seen("desert_town", "arrived")
	main.enter_town()
	await _frames(3)
	main.regions.switch_to(DesertTownRegion.ID, TownTravel.ARRIVE_GATE, true)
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


func test_01_spots() -> void:
	var r: DesertTownRegion = main.regions.current
	eq(r.plays.size(), 3, "놀이 자리 셋")
	var ids := []
	for pt in r.minimap_info()["points"]:
		ids.append(String(pt["id"]))
	for k in ["bottle", "waterway", "jars"]:
		ok(r.plays.has(k), "놀이 자리 %s" % k)
		ok(ids.has(k), "작은 지도에 %s" % k)
		ok(DesertTownRegion.clear_spot(r.plays[k].position, 0.0) == false, "%s 자리에는 나무를 두지 않음" % k)


func test_02_sand_bottle() -> void:
	var r: DesertTownRegion = main.regions.current
	ok(not (r.plays["bottle"] as DesertPlaySpot).has_bottle(), "처음엔 빈 선반")
	(r.plays["bottle"] as DesertPlaySpot).interact()
	await _frames(3)
	var p = main.top_modal()
	ok(p is SandBottlePanel, "모래 병 창")
	ok(p.stage != null and p.stage.stage_theme == "desert", "사막 3D 무대")
	ok((p.find_child("Place", true, false) as Button).disabled, "빈 병은 못 놓음")
	for c in [0, 0, 2, 2, 2, 4, 6, 7]:
		p.pour(c)
	await _frames(2)
	eq(p.layers.size(), 8, "여덟 칸")
	p.pour(1)
	eq(p.layers.size(), 8, "꽉 차면 더 못 부음")
	ok(String((p.find_child("Fill", true, false) as Label).text).contains("8분의 8"), "분수 표시: %s" % (p.find_child("Fill", true, false) as Label).text)
	ok(String((p.find_child("PerColor", true, false) as Label).text).contains("노랑 8분의 3"), "색마다 몫")
	ok((p.find_child("Color_0", true, false) as Button).disabled, "꽉 차면 색 단추 막힘")
	p.take_one()
	eq(p.layers.size(), 7, "한 칸 덜기")
	p.pour(7)
	ok(not (p.find_child("Place", true, false) as Button).disabled, "꽉 찬 병은 놓을 수 있음")
	p.place()
	await _frames(2)
	eq(Game.state.towns.bottle("desert_town"), [0, 0, 2, 2, 2, 4, 6, 7], "저장됨")
	ok(Game.state.quests.flag("desert_town_bottle"), "퀘스트 깃발")
	ok((r.plays["bottle"] as DesertPlaySpot).has_bottle(), "선반에 병")


func test_03_waterway() -> void:
	var r: DesertTownRegion = main.regions.current
	(r.plays["waterway"] as DesertPlaySpot).interact()
	await _frames(3)
	var p = main.top_modal()
	ok(p is WaterwayPanel, "물길 창")
	eq(p.level, 0, "첫 판부터")
	ok((p.find_child("Level_1", true, false) as Button).disabled, "다음 판은 닫힘")
	var lv := WaterwayRules.level(0)
	ok(not p.board.solved(), "처음엔 끊김")
	# 바위는 돌지 않는다
	for y in int(lv["h"]):
		for x in int(lv["w"]):
			if WaterwayRules.kind_at(lv, Vector2i(x, y)) == "rock":
				ok(not p.board.rotate_at(Vector2i(x, y)), "바위 안 돎")
	# 정답 회전이 될 때까지 돌린다(길만, 곧은 길은 두 가지 모두 정답)
	var ans := WaterwayRules.answer_rots(lv)
	for y in int(lv["h"]):
		for x in int(lv["w"]):
			var c := Vector2i(x, y)
			if not WaterwayRules.can_rotate(WaterwayRules.kind_at(lv, c)):
				continue
			var guard := 0
			while WaterwayRules.openings(WaterwayRules.kind_at(lv, c), int(p.board.rots[y][x])) != WaterwayRules.openings(WaterwayRules.kind_at(lv, c), int(ans[y][x])) and guard < 4 and not p._done:
				p.turn(c)
				guard += 1
	await _frames(2)
	ok(p._done, "물이 야자나무까지")
	eq(Game.state.towns.waterway("desert_town"), 1, "깬 판 1")
	ok(Game.state.quests.flag("desert_town_waterway"), "퀘스트 깃발")
	ok(p.find_child("Next", true, false) != null, "다음 판 단추")
	p.pick(1)
	await _frames(2)
	eq(p.level, 1, "둘째 판")
	ok(not p.board.solved())
	main.close_all_modals()
	await _frames(2)


func test_04_jars() -> void:
	var r: DesertTownRegion = main.regions.current
	(r.plays["jars"] as DesertPlaySpot).interact()
	await _frames(3)
	var p = main.top_modal()
	ok(p is JarPanel, "물항아리 창")
	eq(p.title_text, "물항아리 연주")
	ok(p.rig is JarRig, "물항아리 틀")
	p.strike(0)
	await _frames(1)
	ok(float(p.rig.lit[0]) > 0.0, "두드린 항아리가 빛남")
	var e: Array = MusicBox.examples()
	if not e.is_empty():
		p.play_example(String(e[0]["id"]))
		await _frames(2)
		ok(p.playing_name != "", "곡 연주")
	main.close_all_modals()
	await _frames(2)


func test_05_save_roundtrip() -> void:
	Game.save_now()
	var slot := Game.slot
	main.regions.switch_to("town", "", true)
	await _frames(3)
	Game.unload()
	ok(Game.load_profile(slot), "다시 열기")
	eq(Game.state.towns.bottle("desert_town").size(), 8, "다시 열어도 병")
	eq(Game.state.towns.waterway("desert_town"), 1, "다시 열어도 깬 판")
	eq(Game.state.towns.snowman("desert_town"), {}, "다른 칸은 그대로 비어 있음")
