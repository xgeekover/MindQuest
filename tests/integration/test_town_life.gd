extends "res://tests/test_case.gd"
## E2 살아있는 마을: 마을 발전도(TD)·친밀도·주민 부탁·시설 발전·기존 기록 첫 계산·30일 건너뛰기(감소 없음)·마을 모습.

const FIX := "res://tests/fixtures/saves"
const DIR := "user://test_town"
var _old_repo
var _old_cfg := ""
var _levels: Array = []
var _toasts: Array = []


func before_all() -> void:
	_old_repo = Game.repository
	Game.repository = JsonFileRepository.new(DIR)
	_old_cfg = Settings.config_path
	Settings.config_path = "user://test_town_settings.cfg"
	Missions.day_override = "2026-12-16"
	EventBus.td_level_up.connect(_on_level)
	EventBus.toast.connect(_on_toast)


func after_all() -> void:
	EventBus.td_level_up.disconnect(_on_level)
	EventBus.toast.disconnect(_on_toast)
	Game.unload()
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)
	Game.repository = _old_repo
	Settings.config_path = _old_cfg
	Missions.day_override = ""


func before_each() -> void:
	_levels.clear()
	_toasts.clear()
	Missions.day_override = "2026-12-16"


func _on_level(lv: int) -> void:
	_levels.append(lv)


func _on_toast(text: String, _kind: String) -> void:
	_toasts.append(text)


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


func _req(kind: String) -> Dictionary:
	for e in TownLife.request_list():
		if e["kind"] == kind:
			return e
	return {}


func test_01_new_profile_starts_at_zero() -> void:
	ok(Game.new_profile(1, "마을", 2, {}), "새 프로필")
	eq(TownLife.td_points(), 0, "새 아이는 0점")
	eq(TownLife.td_level(), 1)
	ok(Game.state.town.td_seeded(), "첫 계산은 끝난 것으로 표시")
	ok(not Game.take_notices().has(Game.NOTICE_TEXTS["town_seeded"]), "0점이면 안내 없음")
	var list := TownLife.request_list()
	eq(list.size(), 3, "오늘의 부탁 3개")
	var kinds: Array = list.map(func(e): return e["kind"])
	kinds.sort()
	eq(kinds, ["minigame", "study", "talk"], "학습·미니게임·전달 하나씩")
	for e in list:
		ok(e["npc"] != "npc_saebom", "아직 이사 오지 않은 새봄의 부탁은 없음")
		ok(not String(e["text"]).contains("{topic}"), "주제 이름이 채워짐: " + e["text"])
		ok(not e["done"] and not e["claimed"])
	ok(not TownLife.npc_present("npc_saebom"), "새봄은 4단계에 이사")
	ok(TownLife.npc_present("npc_bori"))
	var again := TownLife.request_list().map(func(e): return e["id"])
	TownLife.ensure_requests()
	eq(TownLife.request_list().map(func(e): return e["id"]), again, "같은 날 다시 불러도 같은 목록")


func test_02_session_adds_td_and_finishes_study_request() -> void:
	var study := _req("study")
	ok(not study.is_empty(), "학습 부탁 있음")
	var topic := String(RequestRules.condition(study["template"], Game.band())["topic"])
	var before := TownLife.td_points()
	var sum := _play_session(_facility_of(topic), topic)
	eq(int(sum["correct"]), int(sum["total"]), "모두 정답")
	ok(TownLife.td_points() >= before + TownDevRules.points_for("session"), "세션 TD +3 이상(도감·복구 점수 포함 가능)")
	var e := _req("study")
	ok(e["done"], "학습 부탁 해결")
	var coins := Game.coins()
	var hp := TownLife.heart_points(String(e["npc"]))
	var td := TownLife.td_points()
	ok(TownLife.claim_request(String(e["id"])), "보상 받기")
	ok(Game.coins() >= coins + 12, "부탁 코인 12(레벨업 코인이 더해질 수 있음)")
	eq(TownLife.heart_points(String(e["npc"])), hp + BondRules.REQUEST_POINTS, "부탁한 주민 친밀도 +2")
	ok(TownLife.td_points() >= td + TownDevRules.points_for("request"), "부탁 TD +3")
	eq(Game.stat("requests"), 1, "부탁 통계")
	ok(_req("study")["claimed"], "받음 표시")
	ok(not TownLife.claim_request(String(e["id"])), "두 번 받을 수 없음")
	ok(not TownLife.claim_request("nope"), "없는 부탁")
	var mg := _req("minigame")
	ok(not TownLife.claim_request(String(mg["id"])), "해결 전에는 받을 수 없음")


func test_03_minigame_request_needs_ratio() -> void:
	var mg := _req("minigame")
	var id := String(RequestRules.condition(mg["template"], Game.band())["id"])
	var td := TownLife.td_points()
	Learning.record_minigame(id, 1, 10)
	eq(TownLife.td_points(), td + TownDevRules.points_for("minigame"), "미니게임 TD +1")
	ok(not _req("minigame")["done"], "점수 10%는 기준(50%) 미달")
	Learning.record_minigame(id, 6, 10)
	ok(_req("minigame")["done"], "60%면 해결")


func test_04_talk_hearts_once_per_day_and_delivery() -> void:
	var bori := TownLife.heart_points("npc_bori")
	TownLife.on_talk("npc_bori")
	eq(TownLife.heart_points("npc_bori"), bori + 1, "하루 첫 대화 +1")
	TownLife.on_talk("npc_bori")
	TownLife.on_talk("npc_bori")
	eq(TownLife.heart_points("npc_bori"), bori + 1, "같은 날 반복 대화는 0")
	ok(TownLife.talked_today("npc_bori"))
	var talk := _req("talk")
	var target := String(RequestRules.condition(talk["template"], Game.band())["npc"])
	TownLife.on_talk(target)
	ok(_req("talk")["done"], "받는 주민과 이야기하면 전달 부탁 해결")
	Missions.day_override = "2026-12-17"
	TownLife.on_talk("npc_bori")
	eq(TownLife.heart_points("npc_bori"), bori + 2, "다음 날 다시 +1")
	TownLife.on_talk("npc_mimi")
	eq(TownLife.heart_points("npc_mimi"), 0, "친밀도가 없는 주민(안내 로봇)은 0")


func test_05_no_decay_after_30_days() -> void:
	ok(Game.save_now())
	var td := TownLife.td_points()
	var hearts := {}
	for id in Content.bond_npcs():
		hearts[id] = TownLife.heart_points(id)
	var coins := Game.coins()
	var old_ids: Array = TownLife.request_list().map(func(e): return e["id"])
	Game.unload()
	Missions.day_override = "2027-01-15"
	ok(Game.load_profile(1), "30일 뒤 다시 열기")
	eq(TownLife.td_points(), td, "TD 그대로")
	for id in hearts:
		eq(TownLife.heart_points(id), hearts[id], "친밀도 그대로: " + id)
	eq(Game.coins(), coins, "코인 그대로")
	eq(Game.state.town.requests_day(), "2027-01-15", "새 날의 부탁")
	eq(TownLife.request_list().size(), 3)
	for e in TownLife.request_list():
		ok(not e["done"] and not e["claimed"], "새 부탁은 처음 상태")
	ok(old_ids.size() == 3, "지난 부탁은 사라질 뿐(불이익 없음)")
	ok(not JSON.stringify(Game.state.town._town()).contains("streak"), "연속 일수를 저장하지 않음")


func test_06_level_up_brings_resident_and_props() -> void:
	var before := TownLife.td_level()
	TownLife.add_td_points(TownDevRules.LEVEL_POINTS[3] - TownLife.td_points())
	eq(TownLife.td_level(), 4, "4단계")
	ok(_levels.has(4), "단계 오름 신호")
	ok(_toasts.any(func(t): return String(t).contains("마을 발전도 4단계")), "단계 오름 토스트")
	ok(before < 4)
	ok(TownLife.npc_present("npc_saebom"), "새봄 이사")
	eq(TownLife.level_features(5), ["분수"], "5단계에 생기는 것")
	ok(TownLife.level_features(7).has("새 상점"))
	ok(TownLife.level_features(4).has("새 주민 새봄"))
	ok(TownLife.level_features(4).has("배움터 발전 4단계"))
	var w := TownWorld.new()
	Engine.get_main_loop().root.add_child(w)
	await Engine.get_main_loop().process_frame
	ok(w.board != null and w.board.is_in_group("interactable"), "마을 게시판")
	for lv in w.prop_levels.keys():
		eq((w.prop_levels[lv] as Node3D).visible, int(lv) <= 4, "소품 %d단계 보임 여부" % int(lv))
	ok(w.npcs["npc_saebom"].visible, "새봄이 마을에 보임")
	TownLife.add_td_points(TownDevRules.LEVEL_POINTS[4] - TownLife.td_points())
	await Engine.get_main_loop().process_frame
	ok((w.prop_levels[5] as Node3D).visible, "5단계가 되면 분수가 보임")
	ok(not (w.prop_levels[7] as Node3D).visible, "7단계 소품은 아직")
	w.queue_free()
	await Engine.get_main_loop().process_frame


func test_07_facility_upgrades_need_full_restore() -> void:
	eq(TownLife.upgrade_level("math"), 0, "완전 복구 전에는 발전 없음")
	eq(TownLife.check_upgrades(), 0)
	Game.state.learning.set_facility_stage("math", 3)
	var td := TownLife.td_points()
	eq(TownLife.check_upgrades(), 1, "완전 복구 + 4단계 → 4단계 발전")
	eq(TownLife.upgrade_level("math"), 4)
	eq(TownLife.facility_level("math"), 4)
	ok(TownLife.td_points() >= td + TownDevRules.points_for("upgrade"), "발전 TD +20")
	ok(Game.has_achievement("upgrade_1"), "첫 발전 업적")
	eq(TownLife.check_upgrades(), 0, "5단계는 마을 발전도 7단계가 필요")
	TownLife.add_td_points(TownDevRules.LEVEL_POINTS[6] - TownLife.td_points())
	eq(TownLife.upgrade_level("math"), 5, "7단계가 되면 바로 5단계 발전")
	eq(TownLife.next_upgrade("math"), {}, "더 없음")
	Game.state.learning.set_facility_stage("math", 1)
	eq(TownLife.upgrade_level("math"), 5, "한 번 연 발전은 닫히지 않음")
	ok(Game.save_now())


func test_08_existing_save_seeded_once() -> void:
	Game.unload()
	DirAccess.make_dir_recursive_absolute(DIR)
	var f := FileAccess.open("%s/slot_3.json" % DIR, FileAccess.WRITE)
	f.store_string(FileAccess.get_file_as_string("%s/v1_complete.json" % FIX))
	f.close()
	ok(Game.load_profile(3), "1.x 완전 복구 기록")
	var expect := TownDevRules.initial_points(Progression.stage_sum(), Game.state.learning.codex_count(),
		Game.state.missions.achievement_count())
	ok(expect > 0)
	ok(TownLife.td_points() >= expect, "첫 계산 + 바로 열린 발전 점수")
	var notices := Game.take_notices()
	ok(notices.has(Game.NOTICE_TEXTS["town_seeded"]), "마을 발전도 안내")
	var ups := 0
	for fac in Content.core_facilities():
		if TownLife.upgrade_level(String(fac["id"])) >= 4:
			ups += 1
	if TownLife.td_level() >= 4:
		ok(ups > 0 and notices.has(Game.NOTICE_TEXTS["town_upgrades"]), "완전 복구 시설 발전 안내")
	ok(not _toasts.any(func(t): return String(t).contains("생겼어요") or String(t).contains("발전했어요")), "불러올 때는 토스트 없음")
	var pts := TownLife.td_points()
	ok(Game.save_now())
	Game.unload()
	ok(Game.load_profile(3), "다시 열기")
	eq(TownLife.td_points(), pts, "첫 계산은 한 번만")
	eq(Game.take_notices().filter(func(t): return t == Game.NOTICE_TEXTS["town_seeded"]).size(), 0, "안내도 한 번만")
	# 1.1.0 마을 등급은 그대로(ADR-008)
	eq(String(Progression.town_grade()["name"]), StarRules.town_grade(Progression.stage_sum())["name"])
