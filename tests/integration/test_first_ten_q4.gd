extends "res://tests/test_case.gd"
## Q4(PLAN_Q, OD-Q02): 학년 1~6, 학년군과 맞추기, 학년별 거르기(자동 고르기만), 마을 길 안내 목표.

var tree: SceneTree
var _old_repo


func before_all() -> void:
	tree = Engine.get_main_loop()
	_old_repo = Game.repository
	Game.repository = JsonFileRepository.new("user://test_first_ten_q4")
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)


func after_all() -> void:
	if Adventure.run != null:
		Adventure.end_stage()
	Game.unload()
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)
	Game.repository = _old_repo


func _fresh(grade: int) -> void:
	Game.unload()
	Game.repository.delete_slot(1)
	Game.new_profile(1, "학년", ProfileSlice.band_of_grade(maxi(grade, 1)), {}, grade)


func test_band_of_grade() -> void:
	eq([1, 2, 3, 4, 5, 6].map(func(g): return ProfileSlice.band_of_grade(g)), [1, 1, 2, 2, 3, 3])
	eq(ProfileSlice.low_grade(2), 3)


func test_new_save_keeps_grade_and_band() -> void:
	_fresh(4)
	eq(Game.grade(), 4)
	eq(Game.band(), 2)
	ok(Game.state.profile.has_grade())
	Game.save_now()
	Game.unload()
	ok(Game.load_profile(1), "다시 읽기")
	eq(Game.grade(), 4, "저장 뒤에도 학년")


func test_old_save_and_band_only_change() -> void:
	# 3.3.0 세이브: grade 없음 → 학년군의 낮은 학년
	Game.unload()
	Game.repository.delete_slot(1)
	Game.new_profile(1, "예전", 3, {})
	ok(not Game.state.profile.has_grade(), "예전 세이브는 학년이 비어 있음")
	eq(Game.grade(), 5, "학년군 3이면 5학년으로 봄")
	# 학년이 있는데 예전 빌드가 set_band만 바꾼 경우(학년과 학년군이 어긋남) → 학년군 우선
	Game.state.profile.raw()["grade"] = 2
	Game.state.profile.raw()["band"] = 3
	eq(Game.grade(), 5, "어긋나면 학년군의 낮은 학년")
	# 이 빌드의 set_band는 학년도 맞춘다
	Game.set_grade(2)
	Game.set_band(3)
	eq(Game.grade(), 5)
	Game.set_band(3)
	eq(Game.grade(), 5, "같은 학년군이면 그대로")
	Game.set_grade(6)
	eq(Game.band(), 3)
	Game.set_grade(99)
	eq(Game.grade(), 6, "범위 밖은 6으로")
	# 깨진 학년 값(리뷰): 학년군의 낮은 학년으로 보고, set_band도 오류 없이 정리한다
	Game.set_band(2)
	for bad in ["4", null, -1, [], {}, 3.5]:
		Game.state.profile.raw()["grade"] = bad
		eq(Game.grade(), 3, "깨진 학년 %s → 3" % str(bad))
		Game.set_band(2)
		eq(Game.grade(), 3)
		ok(Game.state.profile.has_grade(), "set_band가 깨진 값을 정리")
	Game.state.profile.raw()["grade"] = 4.0
	eq(Game.grade(), 4, "JSON에서 읽은 4.0")


func test_grade_filter_only_on_auto_pick() -> void:
	ok(not Content.grade_ok("m1_multable", 1), "1학년에게 곱셈구구는 이름")
	ok(Content.grade_ok("m1_multable", 2))
	ok(Content.grade_ok("m1_multable", 0), "학년을 모르면 거르지 않음")
	eq(Content.filter_for_grade(["m1_addsub", "m1_multable"], 1), ["m1_addsub"])
	eq(Content.filter_for_grade(["m1_multable"], 1), ["m1_multable"], "다 빠지면 원래 목록")
	# 시설 별 최대값은 학년으로 바뀌지 않는다(주제를 숨기지 않음)
	_fresh(1)
	var max1 := Progression.stage_max_stars("math")
	_fresh(2)
	eq(Progression.stage_max_stars("math"), max1, "1·2학년 같은 학년군이면 별 최대값 같음")
	ok(Content.topics_for("math", 1).any(func(t): return String(t["id"]) == "m1_multable"), "시설 목록에는 그대로 있음")


func test_adventure_skips_too_early_topic() -> void:
	_fresh(1)
	Adventure.start_stage({"id": "q4_test", "band": 1, "topics": ["m1_addsub", "m1_multable"], "spawn": Vector2.ZERO, "enemies": []})
	ok(not Adventure.run.topics.has("m1_multable"), "1학년 탐험에는 곱셈구구 안 나옴")
	Adventure.end_stage()
	_fresh(2)
	Adventure.start_stage({"id": "q4_test", "band": 1, "topics": ["m1_addsub", "m1_multable"], "spawn": Vector2.ZERO, "enemies": []})
	ok(Adventure.run.topics.has("m1_multable"), "2학년은 나옴")
	Adventure.end_stage()


func test_town_guide_target() -> void:
	_fresh(1)
	var w := TownWorld.new()
	tree.root.add_child(w)
	await tree.process_frame
	eq(w.guide_target(), "npc_mimi", "안내 전에는 미미")
	Game.complete_tutorial()
	var t := w.guide_target()
	ok(t != "" and t != "npc_mimi", "안내 뒤에는 미션 주민(%s)" % t)
	ok(w.guide_arrow != null and w.guide_arrow.is_inside_tree(), "화살표 노드")
	for i in TownWorld.GUIDE_UNTIL_ANSWERS:
		Game.add_stat("answers")
	eq(w.guide_target(), "", "처음 몇 문제를 풀면 화살표 안 씀")
	w.queue_free()
	await tree.process_frame
