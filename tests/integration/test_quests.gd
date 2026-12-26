extends "res://tests/test_case.gd"
## E3 퀘스트 세계: 받기·진행·완료·보상 행동·신호·추적·저장·1장 깃발 연결·학년군 변경·사라진 정의 보존,
## 그리고 학년군 1~3마다 19개 퀘스트를 실제 공개 함수로 끝까지 진행해 막다른 길이 없는지 본다.
##
## 자동 진행에서 줄여 쓴 길(문서화): 마을 발전도 단계는 TownLife.add_td_points로, 친밀도 하트는
## TownLife.add_heart_points로 채운다. 둘 다 퀘스트 보상 행동이 쓰는 공개 함수다. 공부·놀이·만들기·대화·방문은
## 실제 세션(Learning)과 실제 신호(EventBus)로 진행한다.

const FIX := "res://tests/fixtures/saves"
const DIR := "user://test_quests"
var _old_repo
var _old_cfg := ""
var _started: Array = []
var _steps: Array = []
var _completed: Array = []
var _stories := 0


func before_all() -> void:
	_old_repo = Game.repository
	Game.repository = JsonFileRepository.new(DIR)
	_old_cfg = Settings.config_path
	Settings.config_path = "user://test_quests_settings.cfg"
	Missions.day_override = "2026-12-17"
	EventBus.quest_started.connect(_on_started)
	EventBus.quest_step_done.connect(_on_step)
	EventBus.quest_completed.connect(_on_completed)
	EventBus.quest_story_ready.connect(_on_story)


func after_all() -> void:
	EventBus.quest_started.disconnect(_on_started)
	EventBus.quest_step_done.disconnect(_on_step)
	EventBus.quest_completed.disconnect(_on_completed)
	EventBus.quest_story_ready.disconnect(_on_story)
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
	_stories = 0
	Missions.day_override = "2026-12-17"


func _on_started(id: String) -> void:
	_started.append(id)


func _on_step(id: String, step: String) -> void:
	_steps.append("%s/%s" % [id, step])


func _on_completed(id: String) -> void:
	_completed.append(id)


func _on_story() -> void:
	_stories += 1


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


func _band_topics(fid: String) -> Array:
	var out: Array = []
	for f in Content.facilities():
		if String(f["id"]) != fid:
			continue
		for t in f["topics"]:
			if int(t.get("band", 0)) == Game.band():
				out.append(String(t["id"]))
	return out


## 시설의 이 학년군 주제를 돌아가며 공부해 복구 단계를 올린다(실제 세션).
func _raise_stage(fid: String, stage: int) -> bool:
	var topics := _band_topics(fid)
	if topics.is_empty():
		return false
	var guard := 0
	while Progression.facility_stage(fid) < stage and guard < 60:
		_play_session(fid, topics[guard % topics.size()])
		guard += 1
	return Progression.facility_stage(fid) >= stage


func _raise_td(level: int) -> void:
	if TownLife.td_level() < level:
		TownLife.add_td_points(TownDevRules.LEVEL_POINTS[level - 1] - TownLife.td_points())


func _raise_hearts(npc: String, n: int) -> void:
	if TownLife.hearts(npc) < n:
		TownLife.add_heart_points(npc, BondRules.HEART_POINTS[n] - TownLife.heart_points(npc))


func _current_cond(id: String) -> Dictionary:
	var q := Quests.definition(id)
	var p := Game.state.quests.progress(id)
	var idx := QuestRules.step_index(q, String(p.get("step", "")))
	if idx < 0 or idx >= q["steps"].size():
		return {}
	return QuestRules.resolve_step(q["steps"][idx], Game.band()).get("cond", {})


## 조건 하나를 실제 행동으로 채운다. 채울 수 없는 조건이면 false.
func _drive(cond: Dictionary) -> bool:
	match String(cond.get("type", "")):
		"talk":
			EventBus.talk_to_npc.emit(String(cond["npc"]))
		"study":
			var topic := String(cond["topic"])
			for i in maxi(int(cond.get("n", 1)), 1):
				_play_session(_facility_of(topic), topic)
		"stars":
			var topic := String(cond["topic"])
			var guard := 0
			while int(Game.topic_progress_or_empty(topic).get("stars", 0)) < int(cond.get("n", 1)) and guard < 20:
				_play_session(_facility_of(topic), topic)
				guard += 1
		"minigame":
			Learning.record_minigame(String(cond["id"]), 10, 10)
		"creation":
			for i in maxi(int(cond.get("n", 1)), 1):
				Learning.record_creation(String(cond["activity"]))
		"visit":
			if String(cond.get("spot", "")) != "":
				EventBus.facility_entered.emit(String(cond["spot"]))
			else:
				EventBus.region_changed.emit(String(cond["region"]))
		"facility_stage":
			return _raise_stage(String(cond.get("id", cond.get("facility", ""))), int(cond.get("n", cond.get("stage", 1))))
		"flag":
			# S5·D4·C4·O4·J4·U4: 다른 마을에서 한 일 깃발(<마을>_<열쇠>)은 TownTravel.mark가 켠다
			var fname := String(cond["name"])
			for tw in ["snow_town", "desert_town", "cloud_town", "sea_town", "dino_town", "cave_town"]:
				if fname.begins_with(tw + "_"):
					TownTravel.mark(tw, fname.trim_prefix(tw + "_"))
					return Game.state.quests.flag(fname)
			return false
		"td_level":
			_raise_td(int(cond["n"]))
		"hearts":
			_raise_hearts(String(cond["npc"]), int(cond["n"]))
		"has_item":
			Game.add_item(String(cond["id"]), maxi(int(cond.get("n", 1)), 1))
		"adv_stage":
			# A4: 모험 스테이지 한 판을 서비스로 시작해 큰 등불까지(기록·보상·신호는 실제 길 그대로)
			Adventure.start_stage({"id": String(cond["id"]), "spawn": Vector2.ZERO, "enemies": []})
			Adventure.finish_stage()
			Adventure.end_stage()
		"all":
			for sub in cond["of"]:
				if not _drive(sub):
					return false
		"any":
			return _drive(cond["of"][0])
		_:
			return false
	return true


## 퀘스트 하나를 단계마다 실제 행동으로 끝까지 진행한다.
func _finish(id: String) -> bool:
	var guard := 0
	while Quests.is_active(id) and guard < 30:
		guard += 1
		var cond := _current_cond(id)
		if cond.is_empty() or not _drive(cond):
			fail("%s 단계를 채울 수 없음 %s" % [id, str(cond)])
			return false
	return Quests.is_done(id)


func _all_q(kind: String = "") -> Array:
	var out: Array = []
	for q in Content.quests():
		if kind == "" or String(q.get("kind", "")) == kind:
			out.append(String(q["id"]))
	return out


# ---------------------------------------------------------------- 테스트

func test_01_new_profile_has_no_quests() -> void:
	ok(Game.new_profile(1, "퀘스트", 1, {}), "새 프로필")
	eq(Quests.active_ids(), [], "진행 중 없음")
	eq(Quests.done_count(), 0)
	eq(Quests.available_ids(), [], "복구 전에는 받을 퀘스트 없음")
	eq(Quests.tracked_id(), "")
	eq(Game.state.quests.flag("ch1_done"), false)
	eq(Content.quests().size(), 35, "퀘스트 35개 실림(E3 19 + E6 도구 3 + A4 모험 1 + S5 눈꽃 마을 2 + D4 사막 마을 2 + C4 구름 마을 2 + O4 바닷속 마을 2 + J4 쥐라기 마을 2 + U4 땅속 마을 2)")
	eq(Quests.npc_mark("npc_math"), "")


func test_02_accept_progress_complete_and_rewards() -> void:
	ok(_raise_stage("math", 1), "수학 아카데미 1단계 복구(실제 세션)")
	var avail := Quests.available_ids()
	ok(avail.has("q_math_1"), "복구하면 배움터 퀘스트가 열림")
	ok(not avail.has("q_math_2"), "2단계 퀘스트는 아직")
	eq(Quests.npc_mark("npc_math"), "!", "줄 퀘스트가 있으면 느낌표")
	eq(Quests.available_ids("npc_digital").has("q_math_1"), false, "주는 사람별로 거름")
	ok(not Quests.accept("q_math_2"), "조건이 안 맞으면 받을 수 없음")
	ok(Quests.accept("q_math_1"), "받기")
	ok(not Quests.accept("q_math_1"), "두 번 받을 수 없음")
	ok(_started.has("q_math_1"), "quest_started 신호")
	eq(Quests.tracked_id(), "q_math_1", "처음 받은 퀘스트를 저절로 추적")
	ok(_stories >= 1 and Quests.has_story(), "시작 대사가 쌓임")
	var st := Quests.take_story()
	ok(not st.get("lines", []).is_empty(), "대사 줄이 있음")
	var s := Quests.summary("q_math_1")
	eq(int(s["step_index"]), 0)
	ok(String(s["goal"]).contains("덧셈과 뺄셈") or String(s["goal"]).contains("공부"), "1학년군 목표 문장: " + String(s["goal"]))
	ok(String(s["hint"]) != "", "단계 안내")
	eq(int(s["need"]), 1)
	var coins := Game.coins()
	var td := TownLife.td_points()
	ok(_finish("q_math_1"), "끝까지 진행")
	ok(_completed.has("q_math_1"), "quest_completed 신호")
	ok(_steps.size() >= 2, "quest_step_done 신호(단계마다)")
	ok(Quests.is_done("q_math_1") and not Quests.is_active("q_math_1"))
	ok(Game.state.quests.flag("done_q_math_1"), "set_flag 행동")
	ok(Game.coins() >= coins + 30, "give_coins 행동(세션 보상 별도)")
	ok(TownLife.td_points() >= td + 6, "add_td 행동")
	eq(Quests.tracked_id(), "", "끝난 퀘스트는 추적에서 빠짐")
	eq(Quests.done_count(), 1)
	ok(not Quests.accept("q_math_1"), "끝난 퀘스트는 다시 받을 수 없음")


func test_03_actions_through_public_api() -> void:
	ok(Quests.apply_action({"type": "give_item", "id": "decor_lamp"}), "give_item")
	ok(Game.item_qty("decor_lamp") >= 1)
	ok(not Quests.apply_action({"type": "give_item", "id": "no_such_item"}), "없는 물건은 건너뜀")
	var exp := Game.exp_points()
	var lv := Game.level()
	ok(Quests.apply_action({"type": "give_exp", "amount": 5}), "give_exp")
	ok(Game.exp_points() != exp or Game.level() != lv, "경험치 반영")
	ok(Quests.apply_action({"type": "unlock_building", "id": "b_test"}), "unlock_building")
	ok(Game.state.world.building_unlocked("b_test"), "건물 기록")
	ok(Quests.apply_action({"type": "unlock_region", "id": "town"}), "unlock_region")
	var hp := TownLife.heart_points("npc_bori")
	ok(Quests.apply_action({"type": "add_heart", "npc": "npc_bori", "amount": 2}), "add_heart")
	eq(TownLife.heart_points("npc_bori"), hp + 2)
	ok(Quests.apply_action({"type": "set_flag", "name": "test_flag"}))
	ok(Game.state.quests.flag("test_flag"))
	ok(Quests.apply_action({"type": "set_flag", "name": "test_flag", "value": false}), "깃발 끄기")
	ok(not Game.state.quests.flag("test_flag"))
	while Quests.has_story():
		Quests.take_story()
	var n := _stories
	ok(Quests.apply_action({"type": "show_dialogue", "speaker": "npc_mimi", "lines": ["안녕"]}), "show_dialogue")
	eq(_stories, n + 1, "이야기 준비 신호")
	eq(Quests.take_story()["lines"], ["안녕"])
	ok(not Quests.apply_action({"type": "gacha", "pool": "x"}), "모르는 행동은 반영하지 않음")
	ok(not Quests.apply_action({"type": "give_coins"}), "필수 값 없는 행동")
	var codex: Array = Content.codex_entries()
	if not codex.is_empty():
		var cid := String(codex[0]["id"])
		if not Game.has_codex(cid):
			ok(Quests.apply_action({"type": "unlock_codex", "id": cid}), "unlock_codex")
			ok(Game.has_codex(cid))


func test_04_tracking_and_save_round_trip() -> void:
	ok(_raise_stage("digital", 1))
	ok(Quests.accept("q_digital_1"))
	ok(_raise_stage("science", 1))
	ok(Quests.accept("q_science_1"))
	eq(Quests.tracked_id(), "q_digital_1", "먼저 받은 것을 추적")
	Quests.set_tracked("q_science_1")
	eq(Quests.tracked_id(), "q_science_1", "추적 바꾸기")
	Quests.set_tracked("q_math_1")
	eq(Quests.tracked_id(), "q_science_1", "끝난 퀘스트는 추적할 수 없음")
	# 첫 단계를 진행해 두고 저장·다시 열기
	ok(_drive(_current_cond("q_digital_1")))
	var p := Game.state.quests.progress("q_digital_1")
	ok(String(p["step"]) != "s1", "한 단계 넘어감")
	ok(Game.save_now())
	Game.unload()
	ok(Game.load_profile(1), "다시 열기")
	eq(Game.state.quests.progress("q_digital_1"), p, "진행 그대로")
	ok(Quests.is_active("q_science_1"))
	eq(Quests.tracked_id(), "q_science_1", "추적 그대로")
	ok(Quests.is_done("q_math_1"), "끝낸 기록 그대로")
	eq(Quests.take_story(), {}, "불러올 때 대사를 다시 띄우지 않음")


func test_05_missing_definition_keeps_progress() -> void:
	Game.state.quests.set_progress("q_removed_later", {"step": "s2", "counters": {"x": 1}})
	ok(not Quests.active_ids().has("q_removed_later"), "정의가 없으면 목록에서 뺌")
	Quests.refresh()
	EventBus.talk_to_npc.emit("npc_mimi")
	ok(Game.state.quests.is_active("q_removed_later"), "기록은 지우지 않음")
	eq(Game.state.quests.progress("q_removed_later")["step"], "s2")
	ok(Game.save_now())
	Game.unload()
	ok(Game.load_profile(1))
	ok(Game.state.quests.is_active("q_removed_later"), "저장 후에도 남음")
	eq(Quests.summary("q_removed_later"), {}, "요약은 비어 있음(화면에 안 보임)")


func test_06_band_change_mid_quest() -> void:
	ok(Game.new_profile(2, "학년", 1, {}))
	ok(_raise_stage("library", 1))
	ok(Quests.accept("q_library_1"))
	var g1 := String(Quests.summary("q_library_1")["goal"])
	Game.set_band(3)
	Quests.refresh()
	var g3 := String(Quests.summary("q_library_1")["goal"])
	ok(g1 != g3, "학년군을 바꾸면 목표 문장도 바뀜: %s → %s" % [g1, g3])
	var cond := _current_cond("q_library_1")
	var topic := String(cond.get("topic", ""))
	ok(topic != "" and _band_topics(_facility_of(topic)).has(topic), "바뀐 학년군의 주제: " + topic)
	ok(_finish("q_library_1"), "학년군을 바꿔도 끝낼 수 있음")


func test_07_chapter1_bridge_on_load() -> void:
	Game.unload()
	DirAccess.make_dir_recursive_absolute(DIR)
	var f := FileAccess.open("%s/slot_3.json" % DIR, FileAccess.WRITE)
	f.store_string(FileAccess.get_file_as_string("%s/v1_complete.json" % FIX))
	f.close()
	var main_done_before: Array = []
	ok(Game.load_profile(3), "1.x 완전 복구 기록")
	main_done_before = Game.state.missions.main_done().duplicate()
	ok(Game.state.quests.flag("ch1_done"), "1장 끝 깃발")
	for m in Content.main_missions():
		ok(Game.state.quests.flag("mission_done:" + String(m["id"])), "미션 깃발 " + String(m["id"]))
	eq(Game.state.missions.main_done(), main_done_before, "1장 기록은 그대로")
	ok(Quests.is_active("q_ch2_1") or Quests.is_done("q_ch2_1"), "2장이 저절로 시작")
	ok(Quests.tracked_id() != "", "추적 칸에 보일 퀘스트")
	eq(Quests.take_story(), {}, "불러올 때 대사 띄우지 않음")
	ok(Game.save_now())
	Game.unload()
	ok(Game.load_profile(3))
	eq(Game.state.quests.flag("ch1_done"), true, "다시 열어도 그대로")


func test_08_no_probability_or_shop_keys() -> void:
	var text := FileAccess.get_file_as_string("res://content/packs/quest_world/quests.json").to_lower()
	for word in ["random", "chance", "prob", "gacha", "weight", "loot", "price", "http"]:
		ok(not text.contains("\"" + word), "확률·결제·외부 연결 키 없음: " + word)


func test_09_autoplay_all_bands() -> void:
	for band in [1, 2, 3]:
		_autoplay(band)


func _autoplay(band: int) -> void:
	Game.unload()
	Game.repository.delete_slot(2)
	ok(Game.new_profile(2, "완주%d" % band, band, {}), "학년군 %d 새 프로필" % band)
	Game.complete_tutorial()
	var all := _all_q()
	var guard := 0
	while Quests.done_count() < all.size() and guard < 60:
		guard += 1
		var progressed := false
		# 1) 진행 중인 것부터 끝낸다(이야기 퀘스트는 저절로 시작한다).
		for id in Quests.active_ids():
			if _finish(String(id)):
				progressed = true
		# 2) 받을 수 있는 것을 받는다.
		for id in Quests.available_ids():
			if Quests.accept(String(id)):
				progressed = true
		if progressed:
			continue
		# 3) 아무것도 없으면 받을 수 있게 길을 연다: 시설 복구 → 주민 하트 → 2장(모든 시설 2단계).
		var opened := false
		for q in Content.quests():
			var id := String(q["id"])
			if Quests.is_done(id) or Quests.is_active(id):
				continue
			for c in q.get("requires", []):
				if _open_requires(c):
					opened = true
			if opened:
				break
		if not opened:
			break
	for id in all:
		ok(Quests.is_done(String(id)), "학년군 %d: %s 완료" % [band, id])
	ok(Game.state.quests.flag("ch2_done"), "학년군 %d: 2장 끝 깃발" % band)
	eq(Quests.active_ids(), [], "학년군 %d: 남은 퀘스트 없음" % band)
	ok(Game.coins() >= 0)


## 시작 조건 중 행동으로 채울 수 있는 것을 채운다(깃발은 다른 퀘스트·1장 진행이 켠다).
func _open_requires(cond: Dictionary) -> bool:
	match String(cond.get("type", "")):
		"facility_stage":
			var fid := String(cond.get("id", cond.get("facility", "")))
			var need := int(cond.get("n", cond.get("stage", 1)))
			if Progression.facility_stage(fid) < need:
				return _raise_stage(fid, need)
		"hearts":
			if TownLife.hearts(String(cond["npc"])) < int(cond["n"]):
				var npc := Content.npc(String(cond["npc"]))
				_raise_td(int(npc.get("min_td", 1)))
				_raise_hearts(String(cond["npc"]), int(cond["n"]))
				return true
		"td_level":
			if TownLife.td_level() < int(cond["n"]):
				_raise_td(int(cond["n"]))
				return true
		"flag":
			if String(cond["name"]) == "adv_open" and not Game.state.quests.flag("adv_open"):
				# A4: 모험 문은 배움터 하나가 1단계면 열린다(OD-A03 A). 열기 검사는 한 박자 늦게 오므로 직접 부른다.
				if Progression.facility_stage("math") < 1:
					_raise_stage("math", 1)
				Adventure.check_unlocks()
				return Game.state.quests.flag("adv_open")
			if String(cond["name"]) == "mission_done:main_all2" and not Game.state.quests.flag(String(cond["name"])):
				var raised := false
				for f in Content.core_facilities():
					if Progression.facility_stage(String(f["id"])) < 2:
						raised = _raise_stage(String(f["id"]), 2) or raised
				return raised
		"all":
			var any := false
			for sub in cond["of"]:
				any = _open_requires(sub) or any
			return any
	return false
