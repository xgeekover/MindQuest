extends "res://tests/test_case.gd"
## Q5: 모험 지도 → 복습 숲(공방 섬 형식으로 그 자리에서 만든 섬) → 끝내면 모험 지도로. 섬은 공방 목록에 저장되지 않는다.

const Oracle := preload("res://tests/fixtures/answer_oracle.gd")

var tree: SceneTree
var main
var _old_repo
var _old_cfg := ""
var _old_reduce := false


func before_all() -> void:
	tree = Engine.get_main_loop()
	_old_repo = Game.repository
	Game.repository = JsonFileRepository.new("user://test_review_forest_flow")
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)
	_old_cfg = Settings.config_path
	Settings.config_path = "user://test_review_forest_flow_settings.cfg"
	_old_reduce = Settings.reduce_motion
	Settings.reduce_motion = true
	main = load("res://scenes/main.tscn").instantiate()
	tree.root.add_child(main)
	await _frames(3)
	Game.new_profile(1, "숲길", 1, {}, 1)
	Game.complete_tutorial()
	Game.state.adventure.open_world("w1")
	main.enter_town()
	await _frames(3)


func after_all() -> void:
	Learning.today_override = ""
	var host: RegionHost = main.regions
	main.close_all_modals()
	if host.current_id() != "town":
		host.switch_to("town", "", true)
	main.queue_free()
	await _frames(2)
	Game.unload()
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)
	Game.repository = _old_repo
	Settings.config_path = _old_cfg
	Settings.reduce_motion = _old_reduce


func _frames(n: int = 1) -> void:
	for i in n:
		await tree.process_frame


func _wait_idle() -> void:
	for i in 240:
		if not main.regions.busy:
			return
		await tree.process_frame


func test_map_to_forest_and_back() -> void:
	var host: RegionHost = main.regions
	host.switch_to(AdventureMapRegion.ID, "", true)
	await _wait_idle()
	await _frames(2)
	var amap := host.current as AdventureMapRegion
	var sign := amap.find_child("StageSign0", true, false)
	ok(sign != null and sign.get_node_or_null("Pill") != null, "Q6: 모험 지도 이름표는 알약 모양")
	ok(amap != null, "모험 지도")
	var fb := amap.ui.find_child("ReviewForestButton", true, false) as Button
	ok(fb != null and fb.text.begins_with("오늘의 복습 숲"), "복습 숲 단추")
	var maps_before: int = Maker.list().size() if Maker.has_method("list") else -1
	ok(amap.enter_review_forest(), "복습 숲으로")
	await _wait_idle()
	await _frames(4)
	var mk := host.current as MakerRegion
	ok(mk != null and mk.review_mode and mk.play != null, "공방 지역에서 복습 숲 놀이")
	if mk == null or mk.play == null:
		return
	eq(mk.play.enemies.size(), ReviewForest.MIN, "복습이 없으면 흐림이 3마리")
	var pt := mk.play.find_child("PlayTitle", true, false) as Label
	ok(pt != null and pt.text == "오늘의 복습 숲", "Q6: 복습 숲 제목")
	eq(Adventure.run.stage_id, ReviewForest.RUN_ID)
	ok(not Adventure.run.topics.is_empty(), "채우기 주제")
	# 한 마리와 문제를 풀어 반짝이로
	var id: String = mk.play.enemies.keys()[0]
	var card := mk.play.start_encounter(id)
	await _frames(2)
	if card != null and not card._p.is_empty():
		card.answer_with(Oracle.right(card._p["q"]))
		await _frames(1)
		card.confirm()
		await _frames(2)
	mk.play.finish()
	await _frames(2)
	eq(Game.state.review.forest_day(), Learning.today(), "오늘 숲을 다 돌았다고 기록")
	if Maker.has_method("list"):
		eq(Maker.list().size(), maps_before, "복습 숲은 공방 목록에 저장하지 않음")
	mk.stop_play()
	ok(not mk.review_mode and mk.map == null, "복습 숲 표시를 내리고 섬을 닫음")
	await _wait_idle()
	await _frames(3)
	ok(host.current is AdventureMapRegion, "끝내면 모험 지도로")
