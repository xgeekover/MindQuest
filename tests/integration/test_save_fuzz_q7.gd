extends "res://tests/test_case.gd"
## Q7(PLAN_Q): 3.4.0에서 더한 세이브 칸(복습 상자·설계 과제·공방 주제·학년)과 새 문항 필드(why_wrong·choice_art·audio)를
## 정해진 씨앗으로 망가뜨려도 열기·고르기·저장이 엔진 오류 없이 지나가는지 본다(fuzz). 실패는 엔진 오류로 잡힌다.

const FIX := "res://tests/fixtures/saves/v2_340_new.json"
const DIR := "user://test_save_fuzz_q7"
const ROUNDS := 60
const PATHS := [
	["review"], ["review", "items"], ["review", "mastered"], ["review", "forest_day"],
	["build", "design"], ["build", "design", "now"], ["build", "design", "done"],
	["maker", "maps"], ["profile", "grade"], ["profile", "band"],
]

var _old_repo
var _rng := RandomNumberGenerator.new()


func before_all() -> void:
	_old_repo = Game.repository
	Game.repository = JsonFileRepository.new(DIR)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIR))
	_rng.seed = 340


func after_all() -> void:
	if Game.has_profile():
		Game.unload()
	Game.repository.delete_slot(1)
	Game.repository = _old_repo


func _junk():
	var pool := [null, -1, 0, 3.7, 99999999, "", "x", "m2_muldiv", true, [], [1, "a", null], {}, {"a": 1}, {"t": 5, "q": []}]
	return pool[_rng.randi() % pool.size()]


func _set_path(doc: Dictionary, path: Array, v) -> void:
	var cur = doc
	for i in path.size() - 1:
		var k = path[i]
		if typeof(cur) != TYPE_DICTIONARY:
			return
		if typeof(cur.get(k)) != TYPE_DICTIONARY:
			cur[k] = {}
		cur = cur[k]
	if typeof(cur) == TYPE_DICTIONARY:
		cur[path[-1]] = v


func test_corrupted_new_sections() -> void:
	var base = JSON.parse_string(FileAccess.get_file_as_string(FIX))
	var repo: JsonFileRepository = Game.repository
	var opened := 0
	for r in ROUNDS:
		var doc: Dictionary = (base as Dictionary).duplicate(true)
		for k in 1 + _rng.randi() % 3:
			_set_path(doc, PATHS[_rng.randi() % PATHS.size()], _junk())
		# 복습 항목 하나만 망가뜨리기도
		var rv = doc.get("review")
		if typeof(rv) == TYPE_DICTIONARY and typeof(rv.get("items")) == TYPE_DICTIONARY and not (rv["items"] as Dictionary).is_empty() and _rng.randf() < 0.5:
			var key = (rv["items"] as Dictionary).keys()[0]
			rv["items"][key] = _junk()
		repo.delete_slot(1)
		var f := FileAccess.open(repo.path_for(1), FileAccess.WRITE)
		f.store_string(JSON.stringify(doc))
		f.close()
		if not Game.load_profile(1):
			continue
		opened += 1
		var g := Game.grade()
		ok(g >= 1 and g <= 6, "학년 1~6: %d (판 %d)" % [g, r])
		Game.state.review.items()
		Game.state.review.count()
		Game.state.review.forest_day()
		Learning.review_forest_plan()
		Game.state.build.design_now()
		Game.state.build.design_done()
		for e in Game.state.maker.maps():
			Maker.topic_of(String(e["id"]))
		Game.state.build.mark_design_done("box24")
		Game.state.build.set_design_now("mirror")
		Missions.ensure_daily()
		ok(Game.save_now(), "망가진 값 위에서도 저장 (판 %d)" % r)
		Game.unload()
		ok(Game.load_profile(1), "저장한 것을 다시 엶 (판 %d)" % r)
		ok(Game.state.build.design_done().has("box24"), "새로 적은 값 남음 (판 %d)" % r)
		Game.unload()
	ok(opened >= ROUNDS / 2, "대부분 열림: %d/%d" % [opened, ROUNDS])


func test_corrupted_question_fields() -> void:
	var qs: Array = Content.questions_for("s2_states")
	for r in 40:
		var q: Dictionary = (qs[r % qs.size()] as Dictionary).duplicate(true)
		q["why_wrong"] = _junk()
		q["choice_art"] = _junk()
		q["audio"] = _junk()
		q["visual"] = _junk()
		var p := Learning.prepare_question(q)
		AnswerCompare.why_wrong_text(p, _junk(), false)
		AnswerCompare.why_wrong_text(p, 1, false)
		var c := QuizCard.new()
		c.setup(p, Color("#3B6FE0"))
		var tree := Engine.get_main_loop() as SceneTree
		tree.root.add_child(c)
		for i in Array(p.get("choices", [])).size():
			c.choice_art_name(i)
		c.queue_free()
	SongSynth.clip([{"notes": [["도", "x", null], 5, "없는음"], "step": "빠름"}, {"notes": null}, 7])
	ok(true, "망가진 문항 필드로도 오류 없음")
