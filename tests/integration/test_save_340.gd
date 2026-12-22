extends "res://tests/test_case.gd"
## Q7(PLAN_Q): 3.4.0 세이브 호환. 고정 샘플은 실제 3.3.0 빌드(88717a4)와 지금 코드가 만들었다(tools/golden/gen_340_fixtures.gd).
## - v2_330_mid: 3.3.0이 만든 세이브를 지금 코드가 연다(학년·복습 상자·설계 과제·공방 주제가 없는 상태)
## - v2_340_after_330: 지금 코드가 새 키를 넣어 저장한 것을 3.3.0이 읽고 다시 저장한 결과. 새 키가 그대로 남아 있다

const FIX := "res://tests/fixtures/saves"
const DIR := "user://test_save_340"
var _old_repo


func before_all() -> void:
	_old_repo = Game.repository
	Game.repository = JsonFileRepository.new(DIR)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIR))


func after_all() -> void:
	Learning.today_override = ""
	if Game.has_profile():
		Game.unload()
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)
	Game.repository = _old_repo


func _put(name: String, slot: int) -> void:
	var repo: JsonFileRepository = Game.repository
	repo.delete_slot(slot)
	var f := FileAccess.open(repo.path_for(slot), FileAccess.WRITE)
	f.store_string(FileAccess.get_file_as_string(FIX + "/" + name))
	f.close()


func test_open_330_save() -> void:
	_put("v2_330_mid.json", 2)
	ok(Game.load_profile(2), "3.3.0 세이브를 엶")
	eq(Game.band(), 2)
	ok(not Game.state.profile.has_grade(), "학년 기록 없음")
	eq(Game.grade(), 3, "학년이 없으면 학년군의 낮은 학년(3학년)")
	eq(Game.state.review.count(), 0, "복습 상자 비어 있음")
	eq(Game.state.build.design_now(), "", "설계 과제 없음")
	eq(Game.state.build.design_done(), [])
	eq(Maker.topic_of("isle_001"), "", "공방 주제 없음 = 과목 전체")
	var plan: Dictionary = Learning.review_forest_plan()
	ok(int(plan.get("enemies", 0)) >= ReviewForest.MIN, "복습 숲을 만들 수 있음")
	Missions.ensure_daily()
	ok(Game.save_now(), "지금 코드로 저장")
	Game.unload()
	var after = JSON.parse_string(FileAccess.get_file_as_string((Game.repository as JsonFileRepository).path_for(2)))
	ok(typeof(after.get("maker")) == TYPE_DICTIONARY and (after["maker"]["maps"] as Array).size() == 1, "공방 섬 목록 그대로")
	ok(typeof(after.get("adventure")) == TYPE_DICTIONARY, "탐험 기록 그대로")


func test_330_keeps_340_keys() -> void:
	var made = JSON.parse_string(FileAccess.get_file_as_string(FIX + "/v2_340_new.json"))
	var back = JSON.parse_string(FileAccess.get_file_as_string(FIX + "/v2_340_after_330.json"))
	eq(String(back["app"]["written_by"]), "3.3.0", "3.3.0이 다시 저장한 파일")
	eq(int(back["profile"]["coins"]), int(made["profile"]["coins"]) + 5, "3.3.0이 실제로 읽고 코인 5를 더해 저장함")
	eq(JSON.stringify(back.get("review")), JSON.stringify(made.get("review")), "3.3.0이 복습 상자를 지우지 않음")
	eq(JSON.stringify(back["build"].get("design")), JSON.stringify(made["build"].get("design")), "설계 과제 그대로")
	eq(back["profile"].get("grade"), made["profile"].get("grade"), "학년 그대로")
	eq(back["maker"]["maps"][0].get("topic"), made["maker"]["maps"][0].get("topic"), "공방 주제 그대로")
	_put("v2_340_after_330.json", 3)
	ok(Game.load_profile(3), "다시 지금 코드로 엶")
	eq(Game.grade(), 4, "학년 4")
	eq(Game.state.review.count(), 3, "복습 항목 3개")
	eq(Game.state.build.design_now(), "fence16", "고른 설계 과제")
	eq(Game.state.build.design_done(), ["area12"], "끝낸 설계 과제")
	eq(Maker.topic_of("isle_001"), "m2_muldiv", "공방 연습 주제")
	Game.unload()
