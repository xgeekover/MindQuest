extends "res://tests/test_case.gd"
## OD-08: 자기 평가(별 1~3)는 기록만 하고 어떤 보상·점수·마을 발전도 계산에도 쓰지 않는다.
## 1) 같은 프로젝트를 두 프로필에서 끝내고 서로 다른 별을 골라도 받은 것이 똑같다.
## 2) 별을 고르기 전과 뒤의 저장 문서가 별 칸(과 저장 시각)만 빼고 똑같다.
## 3) 보상 계산 코드와 콘텐츠 검사기에 자기 평가 키가 들어가지 않는다.

const DIR := "user://test_self_assess"
const PID := "p_garden"
var _old_repo
var _old_cfg := ""


func before_all() -> void:
	_old_repo = Game.repository
	Game.repository = JsonFileRepository.new(DIR)
	_old_cfg = Settings.config_path
	Settings.config_path = "user://test_self_assess_settings.cfg"
	Missions.day_override = "2026-12-17"


func after_all() -> void:
	Game.unload()
	for s in [1, 2]:
		Game.repository.delete_slot(s)
	Game.repository = _old_repo
	Settings.config_path = _old_cfg
	Missions.day_override = ""


func _answer_for(q: Dictionary):
	match String(q["type"]):
		"choice": return int(q["answer"])
		"number": return AnswerChecker.answer_text(q).trim_suffix(String(q.get("unit", "")))
		"match":
			var d := {}
			for p in q["answer"]:
				d[p[0]] = p[1]
			return d
		"text": return q["answer"][0]
		_: return q["answer"]


func _play(fid: String, topic: String) -> void:
	Learning.start_session(fid, topic)
	while not Learning.is_finished():
		Learning.submit(_answer_for(Learning.current_question()), 0, 1000)
	Learning.finish_session()


func _fac(topic: String) -> String:
	for f in Content.facilities():
		for t in f["topics"]:
			if String(t["id"]) == topic:
				return String(f["id"])
	return ""


func _band1_topic(fid: String) -> String:
	for f in Content.facilities():
		if String(f["id"]) == fid:
			for t in f["topics"]:
				if int(t.get("band", 0)) == 1:
					return String(t["id"])
	return ""


## 텃밭 프로젝트를 발표 직전까지 진행하고, 발표 전후의 보상 값을 돌려준다.
func _finish(slot: int) -> Dictionary:
	Game.unload()
	Game.repository.delete_slot(slot)
	ok(Game.new_profile(slot, "평가%d" % slot, 1, {}))
	Game.complete_tutorial()
	for c in Projects.definition(PID)["requires"]:
		var fid := String(c["id"])
		var guard := 0
		while Progression.facility_stage(fid) < int(c["n"]) and guard < 40:
			_play(fid, _band1_topic(fid))
			guard += 1
	ok(Projects.accept(PID))
	EventBus.talk_to_npc.emit("npc_science")
	for s in Projects.summary(PID)["research"]:
		_play(_fac(String(s["topic"])), String(s["topic"]))
	Projects.record_make(PID, 5, 5)
	var before := {"coins": Game.coins(), "exp": Game.exp_points(), "level": Game.level(),
		"td": TownLife.td_points(), "items": Game.state.snapshot().get("inventory", {}).duplicate(true)}
	ok(Projects.present(PID), "발표로 완성")
	while Projects.has_result():
		Projects.take_result()
	return {"coins": Game.coins() - int(before["coins"]), "exp": Game.exp_points(), "level": Game.level(),
		"exp_before": before["exp"], "level_before": before["level"],
		"td": TownLife.td_points() - int(before["td"]),
		"building": Game.state.world.building_unlocked("b_garden"), "codex": Game.has_codex("cx_p_garden")}


func _strip(d: Dictionary) -> Dictionary:
	var s := d.duplicate(true)
	if s.has("profile"):
		s["profile"].erase("updated_at")
	if s.has("projects") and s["projects"].has("done"):
		for k in s["projects"]["done"]:
			if typeof(s["projects"]["done"][k]) == TYPE_DICTIONARY:
				s["projects"]["done"][k].erase("self")
	return s


func test_rating_changes_nothing_else() -> void:
	var a := _finish(1)
	ok(Projects.set_self_rating(PID, 1), "별 1개")
	var snap1 := _strip(Game.state.snapshot())
	ok(Projects.set_self_rating(PID, 3), "별 3개로 바꿈")
	var snap3 := _strip(Game.state.snapshot())
	eq(snap1, snap3, "별 말고는 저장 문서가 그대로(코인·경험치·TD·물건·도감·깃발·건물)")
	eq(int(Game.state.projects.record(PID)["self"]), 3, "별은 기록됨")
	ok(Projects.set_self_rating(PID, 0), "다음에 고를래요 = 0")
	eq(int(Game.state.projects.record(PID)["self"]), 0)
	ok(Projects.set_self_rating(PID, 9))
	eq(int(Game.state.projects.record(PID)["self"]), 0, "범위 밖 값은 고르지 않음(0)으로 기록")
	ok(Projects.set_self_rating(PID, 1))
	eq(_strip(Game.state.snapshot()), snap1, "몇 번 바꿔도 다른 값은 그대로")
	var b := _finish(2)
	ok(Projects.set_self_rating(PID, 1), "다른 프로필은 별 1개")
	eq(a["coins"], b["coins"], "같은 코인")
	eq(a["td"], b["td"], "같은 TD")
	eq([a["exp"], a["level"]], [b["exp"], b["level"]], "같은 경험치·레벨")
	eq([a["building"], a["codex"]], [b["building"], b["codex"]], "같은 건물·도감")


func test_rating_before_done_refused() -> void:
	Game.unload()
	Game.repository.delete_slot(1)
	ok(Game.new_profile(1, "평가", 1, {}))
	ok(not Projects.set_self_rating(PID, 3), "끝내기 전에는 평가 못 함")
	eq(Game.state.projects.record(PID), {})


func test_reward_code_never_reads_self() -> void:
	# 보상을 주는 곳(Projects._complete, Quests.apply_action)과 퀘스트 판정에 자기 평가가 들어가지 않는다.
	for path in ["res://scripts/autoload/quests.gd", "res://scripts/domain/quest_rules.gd",
			"res://scripts/domain/condition_eval.gd", "res://scripts/autoload/town_life.gd",
			"res://scripts/autoload/progression.gd"]:
		var text := FileAccess.get_file_as_string(path)
		ok(text != "", "읽힘: " + path)
		ok(not text.contains("\"self\"") and not text.contains("set_self") and not text.contains("self_rating"),
			"자기 평가를 읽지 않음: " + path)
	var proj := FileAccess.get_file_as_string("res://scripts/autoload/projects.gd")
	var start := proj.find("func _complete(")
	var end := proj.find("\nfunc ", start + 5)
	var body := proj.substr(start, end - start)
	ok(start >= 0 and body.contains("apply_action"), "_complete 본문 찾음")
	ok(not body.contains("self"), "_complete가 자기 평가를 읽지 않음")
	# 콘텐츠에 자기 평가로 보상을 바꾸는 키가 있으면 검사기가 막는다.
	var p := Content.project(PID).duplicate(true)
	p["rewards"].append({"type": "give_coins", "amount": 10, "self_rating": 3})
	ok(not ProjectRules.validate_project(p).is_empty(), "보상에 자기 평가 키가 있으면 검사 실패")
