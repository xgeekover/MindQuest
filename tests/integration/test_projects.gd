extends "res://tests/test_case.gd"
## E4 통합 프로젝트: 게시판 → 시작 → 준비(대화) → 조사(실제 공부 세션) → 만들기(활동 결과) → 발표(대화창 버튼)
## → 완성 보상(TD·건물·도감 "프로젝트 기록" 카드) → 자기 평가(기록만) 흐름을 공개 함수로 끝까지 진행한다.
## 학년군 1·2·3마다 한 개씩, 저장·불러오기, 학년군 변경, 교사 검수 표시, 주제 실재 여부도 본다.
##
## 줄여 쓴 길(문서화): 시작 조건의 시설 복구는 실제 공부 세션으로 올린다. 만들기는 활동 화면 대신
## Projects.record_make(MinigameHost가 부르는 같은 함수)로 결과를 넘긴다. 화면 쪽은 test_ui_smoke와
## test_minigames가 따로 본다.

const DIR := "user://test_projects"
const IDS := {1: "p_garden", 2: "p_newspaper", 3: "p_festival"}
var _old_repo
var _old_cfg := ""
var _started: Array = []
var _steps: Array = []
var _completed: Array = []


func before_all() -> void:
	_old_repo = Game.repository
	Game.repository = JsonFileRepository.new(DIR)
	_old_cfg = Settings.config_path
	Settings.config_path = "user://test_projects_settings.cfg"
	Missions.day_override = "2026-12-17"
	EventBus.project_started.connect(_on_started)
	EventBus.project_step_done.connect(_on_step)
	EventBus.project_completed.connect(_on_completed)


func after_all() -> void:
	EventBus.project_started.disconnect(_on_started)
	EventBus.project_step_done.disconnect(_on_step)
	EventBus.project_completed.disconnect(_on_completed)
	Game.unload()
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)
	Game.repository = _old_repo
	Settings.config_path = _old_cfg
	Missions.day_override = ""


func before_each() -> void:
	_started.clear()
	_steps.clear()
	_completed.clear()
	Missions.day_override = "2026-12-17"
	while Projects.has_result():
		Projects.take_result()


func _on_started(id: String) -> void:
	_started.append(id)


func _on_step(id: String, step: String) -> void:
	_steps.append("%s/%s" % [id, step])


func _on_completed(id: String) -> void:
	_completed.append(id)


# ---------------------------------------------------------------- 도우미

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


func _play_session(fid: String, topic: String) -> Dictionary:
	Learning.start_session(fid, topic)
	while not Learning.is_finished():
		Learning.submit(_answer_for(Learning.current_question()), 0, 1000)
	return Learning.finish_session()


func _facility_of(topic: String) -> String:
	for f in Content.facilities():
		for t in f["topics"]:
			if String(t["id"]) == topic:
				return String(f["id"])
	return ""


func _raise_stage(fid: String, stage: int) -> bool:
	var topics: Array = []
	for f in Content.facilities():
		if String(f["id"]) == fid:
			for t in f["topics"]:
				if int(t.get("band", 0)) == Game.band():
					topics.append(String(t["id"]))
	if topics.is_empty():
		return false
	var guard := 0
	while Progression.facility_stage(fid) < stage and guard < 60:
		_play_session(fid, topics[guard % topics.size()])
		guard += 1
	return Progression.facility_stage(fid) >= stage


func _open_requires(pid: String) -> void:
	for c in Projects.definition(pid).get("requires", []):
		if String(c.get("type", "")) == "facility_stage":
			ok(_raise_stage(String(c["id"]), int(c.get("n", 1))), "%s 시작 조건: %s 복구" % [pid, c["id"]])


func _research_topics(pid: String) -> Array:
	var out: Array = []
	for s in Projects.summary(pid)["research"]:
		out.append(String(s["topic"]))
	return out


func _new(slot: int, band: int) -> void:
	Game.unload()
	Game.repository.delete_slot(slot)
	ok(Game.new_profile(slot, "프로젝트%d" % band, band, {}), "학년군 %d 새 프로필" % band)
	Game.complete_tutorial()


## 프로젝트 하나를 시작부터 발표까지 공개 함수로 진행한다.
func _run(pid: String) -> void:
	var p := Projects.definition(pid)
	_open_requires(pid)
	ok(Projects.available_ids().has(pid), pid + " 게시판에 시작 가능으로 보임")
	ok(Projects.accept(pid), pid + " 시작")
	ok(not Projects.accept(pid), pid + " 두 번 시작할 수 없음")
	ok(_started.has(pid), "project_started 신호")
	eq(Projects.phase(pid), "prepare", "처음은 준비 단계")
	var prep_npc := String(p["steps"][0]["cond"]["npc"])
	eq(Projects.npc_mark(prep_npc), "?", "준비 단계 주민 머리 위 표시")
	EventBus.talk_to_npc.emit(prep_npc)
	eq(Projects.phase(pid), "research", "대화하면 조사 단계")
	eq(Projects.take_prepared(prep_npc), pid, "대화창이 계획 카드를 보여 줄 수 있음")
	var topics := _research_topics(pid)
	ok(topics.size() >= 2, "조사 주제 2개 이상")
	for i in topics.size():
		var t := String(topics[i])
		ok(not bool(Projects.summary(pid)["research"][i]["done"]), t + " 아직 안 함")
		var r := _play_session(_facility_of(t), t)
		ok(int(r.get("correct", 0)) >= 1, t + " 세션 끝")
		ok(bool(Projects.summary(pid)["research"][i]["done"]), t + " 조사 완료 표시")
	eq(Projects.phase(pid), "make", "조사가 끝나면 만들기 단계")
	var info := Projects.activity_info(pid)
	eq(String(info.get("script", "")), "res://scripts/ui/activities/project_builder.gd")
	var coins := Game.coins()
	var res := Projects.record_make(pid, 0, int(info["rounds"].size()))
	eq(int(res["coins"]), 0, "만들기 자체는 보상 없음")
	eq(Game.coins(), coins, "만들기 점수와 상관없이 코인 그대로")
	eq(Projects.phase(pid), "present", "만들기를 끝까지 하면(점수 0이어도) 발표 단계")
	var who := Projects.present_target(pid)
	ok(who != "", "발표 들을 주민")
	ok(Projects.presentable_for(who).has(pid), "그 주민 대화창에 발표 버튼")
	eq(Projects.npc_mark(who), "?", "발표 주민 머리 위 표시")
	ok(not Projects.present("p_none"), "없는 프로젝트는 발표 안 됨")
	var td := TownLife.td_points()
	var exp_before := Game.exp_points() + Game.level() * 100000
	ok(Projects.present(pid), pid + " 발표하면 완성")
	ok(_completed.has(pid), "project_completed 신호")
	ok(Projects.is_done(pid) and not Projects.is_active(pid))
	ok(Game.coins() >= coins + 100, "완성 코인 100(레벨업 코인은 따로)")
	ok(TownLife.td_points() >= td + 30 or TownLife.td_level() >= TownDevRules.LEVEL_POINTS.size(), "완성 TD +30")
	ok(Game.exp_points() + Game.level() * 100000 > exp_before, "완성 경험치")
	var b := ""
	var cx := ""
	for a in p["rewards"]:
		if String(a["type"]) == "unlock_building":
			b = String(a["id"])
		elif String(a["type"]) == "unlock_codex":
			cx = String(a["id"])
	ok(Game.state.world.building_unlocked(b), "건물 " + b)
	ok(Game.has_codex(cx), "도감 프로젝트 기록 " + cx)
	eq(String(Content.project_codex(pid).get("id", "")), cx, "도감 카드가 이 프로젝트의 기록")
	ok(Game.state.quests.flag("done_" + pid), "완성 깃발")
	ok(Game.state.quest_context()["projects"].has(pid), "퀘스트 조건(project_done)에서 보임")
	ok(Projects.has_result(), "자기 평가 창 띄울 결과")
	eq(Projects.take_result(), pid)
	eq(int(Game.state.projects.record(pid)["self"]), 0, "자기 평가 전에는 0")
	ok(not Projects.present(pid), "끝난 프로젝트는 다시 발표 안 됨")
	ok(not Projects.accept(pid), "끝난 프로젝트는 다시 시작 안 됨")
	eq(Projects.npc_mark(who), "", "끝나면 표시 사라짐")


# ---------------------------------------------------------------- 테스트

func test_01_content_and_review_label() -> void:
	eq(Content.projects().size(), 3, "프로젝트 3개")
	for band in IDS:
		var p := Content.project(IDS[band])
		ok(not p.is_empty(), IDS[band])
		ok(Array(p.get("band", [])).has(band), "%s 학년군 %d" % [IDS[band], band])
	var m = JSON.parse_string(FileAccess.get_file_as_string("res://content/packs/projects/manifest.json"))
	var review := String(m.get("review", ""))
	for id in IDS.values():
		eq(Content.project_review(id), review, id + " 검수 상태 = 매니페스트")
		eq(Content.review_label(Content.project_review(id)),
			"교사 검수 완료" if review == "reviewed" else "교사 검수 전", id + " 화면 표시")


func test_02_linked_topics_exist_in_question_bank() -> void:
	for id in IDS.values():
		var p := Content.project(id)
		var research: Dictionary = {}
		for s in p["steps"]:
			if String(s.get("phase", "")) == "research":
				research = s["cond"]
		ok(String(research.get("type", "")) == "all", id + " 조사 = 여러 공부")
		var facs := {}
		for c in research.get("of", []):
			var t := String(c["topic"])
			var fid := _facility_of(t)
			ok(fid != "", "%s 주제 %s가 문제 은행에 있음" % [id, t])
			facs[fid] = true
			var topic := Content.topic(t)
			var qs := Content.questions_for(t)
			ok(qs.size() > 0 or topic.get("generator") != null, "%s 문항 또는 생성기" % t)
			ok(Array(p["band"]).has(int(topic.get("band", 0))), "%s 학년군이 프로젝트와 같음" % t)
		ok(facs.size() >= 2, id + " 서로 다른 배움터 2곳 이상")


func test_03_full_flow_each_band() -> void:
	for band in [1, 2, 3]:
		_new(1, band)
		eq(Projects.active_ids(), [], "새 프로필은 진행 중 없음")
		eq(Projects.board_ids(), [IDS[band]], "학년군 %d 게시판에는 그 학년군 프로젝트만" % band)
		ok(not Projects.available_ids().has(IDS[band]), "복구 전에는 시작 불가")
		ok(not Projects.missing_requirements(IDS[band]).is_empty(), "부족한 조건 안내")
		ok(not Projects.accept(IDS[band]), "조건 전에는 시작 거절")
		for other in IDS.values():
			if other != IDS[band]:
				ok(not Projects.accept(other), "다른 학년군 프로젝트는 시작 거절: " + other)
		_run(IDS[band])
		eq(Projects.done_ids(), [IDS[band]])
		eq(Projects.board_ids(), [], "끝난 뒤 게시판 비어 있음")


func test_04_save_load_mid_project_and_done() -> void:
	_new(2, 1)
	_open_requires("p_garden")
	ok(Projects.accept("p_garden"))
	EventBus.talk_to_npc.emit("npc_science")
	var t := String(_research_topics("p_garden")[0])
	_play_session(_facility_of(t), t)
	var before := Projects.summary("p_garden")
	ok(Game.save_now())
	Game.unload()
	ok(Game.load_profile(2), "다시 불러오기")
	eq(Projects.phase("p_garden"), "research", "단계 그대로")
	eq(Projects.summary("p_garden")["research"], before["research"], "조사 진행 그대로")
	ok(not Projects.has_result(), "불러올 때 결과 창 띄우지 않음")
	for i in range(1, _research_topics("p_garden").size()):
		var tt := String(_research_topics("p_garden")[i])
		_play_session(_facility_of(tt), tt)
	Projects.record_make("p_garden", 3, 5)
	ok(Projects.present("p_garden"))
	ok(Projects.set_self_rating("p_garden", 2))
	ok(Game.save_now())
	Game.unload()
	ok(Game.load_profile(2))
	ok(Projects.is_done("p_garden"))
	eq(int(Game.state.projects.record("p_garden")["self"]), 2, "자기 평가 기록 유지")
	ok(Game.state.world.building_unlocked("b_garden"), "텃밭 유지")


func test_05_band_change_keeps_progress() -> void:
	_new(2, 1)
	_open_requires("p_garden")
	ok(Projects.accept("p_garden"))
	EventBus.talk_to_npc.emit("npc_science")
	Game.set_band(2)
	Projects.refresh()
	ok(Projects.is_active("p_garden"), "학년군을 바꿔도 진행 중 유지")
	eq(Projects.phase("p_garden"), "research")
	ok(not Projects.board_ids().has("p_garden"), "진행 중인 것은 게시판 목록에 다시 안 나옴")
	for t in _research_topics("p_garden"):
		_play_session(_facility_of(String(t)), String(t))
	eq(Projects.phase("p_garden"), "make", "바뀐 학년군에서도 끝낼 수 있음")


func test_06_old_record_format_and_missing_definition() -> void:
	_new(3, 2)
	Game.state.projects.set_progress("p_removed", {"step": "make", "counters": {}})
	Game.state.section("projects")["done"]["p_old"] = "2026-01-01T00:00:00"
	Projects.refresh()
	ok(Game.state.projects.is_active("p_removed"), "정의가 사라진 진행 기록은 지우지 않음")
	eq(Game.state.projects.record("p_old"), {"at": "2026-01-01T00:00:00", "self": 0}, "예전 문자열 기록 읽기")
	eq(Projects.active_ids(), [], "화면에는 정의 있는 것만")


func test_07_no_probability_or_shop_keys() -> void:
	var text := FileAccess.get_file_as_string("res://content/packs/projects/projects.json").to_lower()
	for word in ["random", "chance", "prob", "gacha", "weight", "loot", "price", "http"]:
		ok(not text.contains("\"" + word), "확률·결제·외부 연결 키 없음: " + word)
