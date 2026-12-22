extends "res://tests/test_case.gd"
## Q5(PLAN_Q): 복습 숲. 흐림이 수 = 오늘 복습 수(3~8), 지형 3종, 복습 열쇠를 먼저 내고 같은 상자 규칙, 미션.

const Oracle := preload("res://tests/fixtures/answer_oracle.gd")

var tree: SceneTree
var _old_repo


func before_all() -> void:
	tree = Engine.get_main_loop()
	_old_repo = Game.repository
	Game.repository = JsonFileRepository.new("user://test_review_forest_q5")
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)


func after_all() -> void:
	Learning.today_override = ""
	Missions.day_override = ""
	if Adventure.run != null:
		Adventure.end_stage()
	Game.unload()
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)
	Game.repository = _old_repo


func _fresh() -> void:
	Game.unload()
	Game.repository.delete_slot(1)
	Game.new_profile(1, "숲", 1, {}, 1)


func test_plan_counts() -> void:
	var p0 := ReviewForest.plan("2026-12-22", [], ["m1_addsub"])
	eq(int(p0["enemies"]), ReviewForest.MIN, "복습 0개면 최소 3마리")
	eq(Array(p0["review_keys"]).size(), 0)
	eq(p0["filler_topics"], ["m1_addsub"], "지난 주제로 채움")
	var many: Array = []
	for i in 12:
		many.append("k%d" % i)
	var p1 := ReviewForest.plan("2026-12-22", many, [])
	eq(int(p1["enemies"]), ReviewForest.MAX, "많아도 최대 8마리")
	eq(Array(p1["review_keys"]).size(), ReviewForest.MAX)
	eq(int(ReviewForest.plan("d", ["a", "b", "c", "d", "e"], [])["enemies"]), 5)


func test_templates_rotate_and_map_is_playable() -> void:
	var seen := {}
	var types: BlockTypes = Maker.types()
	for d in 20:
		var day := "2027-01-%02d" % (d + 1)
		seen[ReviewForest.template_of(day)] = true
		eq(ReviewForest.template_of(day), ReviewForest.template_of(day), "같은 날은 같은 섬")
	eq(seen.size(), 3, "지형 3종을 돌려 씀")
	for day in ["2027-01-01", "2027-01-02", "2027-01-03", "2027-01-05"]:
		for n in [3, 8]:
			var m := ReviewForest.build_map(day, n, types)
			var enemies := m.pieces.filter(func(p): return int(p["k"]) == MakerCatalog.P_ENEMY)
			eq(enemies.size(), n, "%s 흐림이 %d" % [day, n])
			var an := MakerReach.analyze(m, types)
			ok(bool(an["ok"]), "%s 지형 %d: 시작에서 도착·흐림이까지 갈 수 있음 %s" % [day, ReviewForest.template_of(day), str(an.get("problems", []))])


func test_review_keys_asked_first_and_recorded() -> void:
	_fresh()
	Learning.today_override = "2027-02-01"
	# 틀린 문항 셋을 상자에 넣는다(다음 날 복습)
	var qs: Array = Content.questions_for("s1_living").slice(0, 3)
	for q in qs:
		var pq := Learning.prepare_question(q)
		Learning.submit_one("s1_living", pq, Oracle.wrong(pq), 0, 1000)
	Learning.today_override = "2027-02-02"
	var plan := Learning.review_forest_plan()
	eq(Array(plan["review_keys"]).size(), 3, "오늘 복습 3개")
	eq(int(plan["enemies"]), 3)
	Adventure.start_stage({"id": ReviewForest.RUN_ID, "band": 1, "topics": plan["filler_topics"], "review_keys": plan["review_keys"],
		"enemies": [{"id": "e1", "role": EncounterRules.NORMAL}, {"id": "e2", "role": EncounterRules.NORMAL}]})
	var first := Adventure.next_question("e1")
	ok(not first.is_empty(), "문제가 나옴")
	var fq: Dictionary = first.get("q", {})
	var key := String(fq.get("review_key", fq.get("id", "")))
	ok(Array(plan["review_keys"]).has(key), "복습 항목부터 냄(%s)" % key)
	var before := int(Game.state.review.items()[key]["box"]) if Game.state.review.items().has(key) else -1
	var res := Adventure.answer("e1", Oracle.right(fq), 0, 1000)
	ok(bool(res.get("correct", false)), "맞힘")
	var after := int(Game.state.review.items().get(key, {"box": 99})["box"])
	ok(after > before, "같은 상자 규칙으로 올라감(%d → %d)" % [before, after])
	eq(Game.stat("forest_friends"), 1 if EncounterRules.is_friend(Adventure.run.enemies["e1"]) else 0, "반짝이가 되면 숲 미션 수")
	Adventure.end_stage()


func test_daily_mission_only_with_review() -> void:
	_fresh()
	Learning.today_override = "2027-03-01"
	Missions.day_override = "2027-03-01"
	Game.state.missions.reset_daily("", {})
	Missions.ensure_daily()
	ok(not Game.state.missions.daily().has("d_forest3"), "복습이 없으면 숲 미션 없음")
	var q: Dictionary = Content.questions_for("s1_living")[0]
	var pq := Learning.prepare_question(q)
	Learning.submit_one("s1_living", pq, Oracle.wrong(pq), 0, 1000)
	Learning.today_override = "2027-03-02"
	Missions.day_override = "2027-03-02"
	Missions.ensure_daily()
	ok(Game.state.missions.daily().has("d_forest3"), "복습이 있는 날에는 숲 미션")
