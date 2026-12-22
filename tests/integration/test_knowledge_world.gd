extends "res://tests/test_case.gd"
## 지식 세계 (E7): 초록 숲·바닷가 지역, 지역 학습소, 단계 해금, 돋보기 표식, 마을 등급 불변, 세이브 호환.
## 실제 main.tscn에서 마을 → 지역 → 마을을 오간다.

var tree: SceneTree
var main
var _old_repo
var _old_cfg := ""
var _old_reduce := false
var _toasts: Array = []


func before_all() -> void:
	tree = Engine.get_main_loop()
	_old_repo = Game.repository
	Game.repository = JsonFileRepository.new("user://test_knowledge")
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)
	_old_cfg = Settings.config_path
	Settings.config_path = "user://test_knowledge_settings.cfg"
	_old_reduce = Settings.reduce_motion
	Settings.reduce_motion = true   # 페이드 없이 바로 전환
	main = load("res://scenes/main.tscn").instantiate()
	tree.root.add_child(main)
	await _frames(3)
	Game.new_profile(1, "탐험시험", 2, {})
	main.enter_town()
	await _frames(3)
	EventBus.toast.connect(_on_toast)


func after_all() -> void:
	EventBus.toast.disconnect(_on_toast)
	Settings.reduce_motion = _old_reduce
	main.queue_free()
	await _frames(2)
	Game.unload()
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)
	Game.repository = _old_repo
	Settings.config_path = _old_cfg


func _on_toast(text: String, _kind: String) -> void:
	_toasts.append(text)


func _frames(n: int = 1) -> void:
	for i in n:
		await tree.process_frame


func _wait_idle(want: String) -> void:
	var host: RegionHost = main.regions
	for i in 300:
		if not host.busy and host.current_id() == want:
			return
		await _frames(1)
	fail("전환이 끝나지 않음 current=%s" % host.current_id())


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


func _set_td_level(lv: int) -> void:
	var need := int(TownDevRules.LEVEL_POINTS[lv - 1]) - TownLife.td_points()
	if need > 0:
		TownLife.add_td_points(need)
	await _frames(2)   # 지역 열기는 단계 알림 뒤로 한 박자 늦게 온다


func test_01_content() -> void:
	eq(Content.regions().size(), 2)
	for rid in ["forest", "seashore"]:
		var r := Content.region(rid)
		ok(not r.is_empty(), "%s 지역 정의" % rid)
		var f := Content.facility(String(r["facility"]))
		ok(not f.is_empty(), "%s 학습소" % rid)
		ok(not bool(f.get("core", false)), "%s 학습소는 core 아님(마을 등급 불변)" % rid)
		eq(String(f.get("region", "")), rid)
		var n_q := 0
		for t in f["topics"]:
			var qs := Content.questions_for(String(t["id"]))
			n_q += qs.size()
			ok(not Content.source(String(t.get("source", ""))).is_empty(), "%s 주제 출처" % t["id"])
			for q in qs:
				if Content.source(String(q.get("source", ""))).is_empty():
					fail("%s 문항 출처 없음" % q["id"])
			ok(not Content.codex_for_topic(String(t["id"])).is_empty(), "%s 도감 카드" % t["id"])
		eq(n_q, 80, "%s 문항 80개" % rid)
		var ms: Array = r.get("markers", [])
		ok(ms.size() >= 10 and ms.size() <= 20, "%s 표식 10~20개" % rid)
		eq(Content.pack_review(String(f.get("_pack", ""))), "ai_reviewed", "AI 2인 검수 상태(OD-09 바꿈)")
		eq(Content.review_label(Content.pack_review(String(f.get("_pack", "")))), "AI 검수 완료", "검수 상태 화면 글자")
	# 학년군마다 지역 주제가 하나 이상
	for b in [1, 2, 3]:
		ok(not Content.topics_for("forest_lab", b).is_empty(), "숲 학년군 %d 주제" % b)
		ok(not Content.topics_for("sea_lab", b).is_empty(), "바닷가 학년군 %d 주제" % b)


func test_02_town_keeps_six_buildings_and_gates_are_locked() -> void:
	eq(main.world.sites.size(), 7, "마을 건물은 core 6곳 + 영어 회관(지역 학습소는 마을에 서지 않음)")
	ok(not main.world.sites.has("forest_lab"))
	eq(main.world.region_gates.size(), 2, "탐험 지역 입구 2곳")
	ok(TownLife.td_level() < 3, "새 기록은 발전 3단계 전")
	ok(not Explore.is_open("forest"), "초록 숲은 닫힘")
	var gate: RegionGate = main.world.region_gates["forest"]["gate"]
	ok((main.world.region_gates["forest"]["closed"] as Node3D).visible, "닫힌 밧줄 보임")
	ok(gate.interact_info().get("locked", false), "안내 버튼도 닫힘 표시")
	_toasts.clear()
	gate.interact()
	await _frames(2)
	eq(main.regions.current_id(), "town", "닫힌 길로는 가지 않음")
	ok(_toasts.size() >= 1 and String(_toasts[-1]).contains("발전 3단계"), "닫힌 이유 안내: %s" % str(_toasts))


func test_03_unlock_by_town_level() -> void:
	var grade_before: Dictionary = Progression.town_grade()
	_toasts.clear()
	# 2.0.0: 입구 앞에 서 있는 동안 길이 열리면 아래 안내 글도 바로 바뀐다.
	var targets: Array = []
	var on_target := func(info: Dictionary): targets.append(info)
	EventBus.interact_target_changed.connect(on_target)
	var player: PlayerController = main.world.player
	var keep_pos := player.global_position
	var gp: Vector3 = TownWorld.region_gate_pos("forest")
	player.global_position = gp - gp.normalized() * 1.0
	await _frames(4)
	ok(not targets.is_empty() and String(targets[-1].get("label", "")).contains("닫힘"), "입구 앞: 닫힘 안내 %s" % str(targets))
	await _set_td_level(3)
	ok(not targets.is_empty() and not String(targets[-1].get("label", "")).contains("닫힘") and not targets[-1].get("locked", false), "제자리에서 길이 열리면 안내 글도 바뀜 %s" % str(targets.back() if not targets.is_empty() else {}))
	EventBus.interact_target_changed.disconnect(on_target)
	player.global_position = keep_pos
	await _frames(3)
	ok(Explore.is_open("forest"), "발전 3단계에 초록 숲 열림")
	ok(not Explore.is_open("seashore"), "바닷가는 아직")
	ok(Game.state.world.is_unlocked("forest"), "열린 지역은 기록에 남음")
	ok(not (main.world.region_gates["forest"]["closed"] as Node3D).visible, "밧줄 치움")
	var idx_up := -1
	var idx_region := -1
	for i in _toasts.size():
		if String(_toasts[i]).contains("마을이 발전했어요") and idx_up < 0:
			idx_up = i
		if String(_toasts[i]).contains("새 탐험 지역"):
			idx_region = i
	ok(idx_region > idx_up and idx_up >= 0, "단계 알림 뒤에 지역 알림: %s" % str(_toasts))
	await _set_td_level(5)
	ok(Explore.is_open("seashore"), "발전 5단계에 바닷가 열림")
	eq(Progression.town_grade()["index"], grade_before["index"], "지역이 열려도 마을 등급은 그대로")


func test_04_travel_hut_and_back() -> void:
	var gate: RegionGate = main.world.region_gates["forest"]["gate"]
	gate.interact()
	await _wait_idle("forest")
	ok(main.regions.current is KnowledgeRegion, "초록 숲 지역")
	var reg: KnowledgeRegion = main.regions.current
	var p: PlayerController = reg.get_player()
	ok(p.global_position.distance_to(reg.origin + KnowledgeRegion.SPAWN) < 0.5, "문 앞에 섬")
	eq(tree.get_nodes_in_group("player").size(), 1, "플레이어 그룹에는 활성 지역 하나")
	# 학습소 오두막 → 시설 창(안내 인물은 guide)
	reg.hut.interact()
	await _frames(2)
	var top = main.top_modal()
	ok(top is FacilityPanel, "오두막 문에서 학습소 창")
	if top is FacilityPanel:
		eq((top as FacilityPanel).facility_id, "forest_lab")
		eq(String((top as FacilityPanel)._teacher().get("name", "")), "숲 해설사 초롱", "지역 안내 인물")
		ok(_texts(top).has("AI 검수 완료"), "지역 학습소 창에 검수 상태(OD-09 바꿈)")
	main.close_all_modals()
	await _frames(3)
	# 마을로 돌아가면 그 길 입구 안쪽에 선다
	reg.gate.interact()
	await _wait_idle("town")
	var tp: PlayerController = main.world.player
	ok(tp.global_position.distance_to(TownWorld.region_gate_pos("forest")) < 4.0, "초록 숲 입구 근처로 돌아옴 %s" % str(tp.global_position))
	eq(Game.state.world.region(), "town")


func test_05_markers_need_magnifier() -> void:
	main.regions.switch_to("seashore", "from_town", true)
	await _wait_idle("seashore")
	var reg: KnowledgeRegion = main.regions.current
	ok(not Character.has_tool("tool_magnifier"), "아직 돋보기 없음")
	eq(reg.markers.size(), 12)
	var mk: Node3D = reg.markers["sm_shell"]
	ok(not mk.visible, "돋보기 없으면 표식이 숨음")
	ok(reg._hint.visible, "돋보기 안내 팻말 보임")
	ok(not Explore.find("seashore", "sm_shell"), "돋보기 없이 찾기 안 됨")
	var coins := Game.coins()
	var exp_before := Game.exp_points()
	Game.add_item("tool_magnifier")
	await _frames(2)
	ok(mk.visible, "돋보기를 받으면 표식이 보임")
	ok(not reg._hint.visible, "안내 팻말 숨김")
	ok(reg._spark_new != null, "반짝임 표시")
	mk.interact()
	await _frames(2)
	ok(Explore.is_found("seashore", "sm_shell"), "표식 찾음 기록")
	eq(Explore.found_count("seashore"), 1)
	var top = main.top_modal()
	ok(top is MarkerCardPanel, "탐험 카드 창")
	ok(_texts(top).has("바닷가 탐험 카드 1 / 12 · AI 검수 완료"), "탐험 카드에 수와 검수 상태")
	main.close_all_modals()
	await _frames(2)
	mk.interact()   # 다시 보기: 두 번 세지 않음
	await _frames(2)
	eq(Explore.found_count("seashore"), 1, "같은 표식은 한 번만")
	main.close_all_modals()
	await _frames(2)
	eq(Game.coins(), coins, "표식은 코인을 주지 않음(경제 변화 없음)")
	eq(Game.exp_points(), exp_before, "경험치도 주지 않음")
	ok(not Explore.find("seashore", "sm_nope"), "모르는 표식 거부")
	ok(not Explore.find("forest", "sm_shell"), "다른 지역 표식 id 거부")
	ok(reg._spark_found != null, "찾은 표식은 다른 표시")
	main.regions.switch_to("town", "seashore", true)
	await _wait_idle("town")


func test_06_region_study_does_not_change_town_grade() -> void:
	var stage_sum := Progression.stage_sum()
	var grade: Dictionary = Progression.town_grade()
	var td := TownLife.td_points()
	for t in Content.topics_for("forest_lab", 1) + Content.topics_for("forest_lab", 2):
		for k in 5:
			Learning.start_session("forest_lab", String(t["id"]))
			while not Learning.is_finished():
				Learning.submit(_answer_for(Learning.current_question()), 0, 1000)
			Learning.finish_session()
	await _frames(2)
	ok(Game.topic_progress_or_empty("fo1_forest").get("stars", 0) >= 1, "지역 주제도 별을 모음")
	ok(Game.has_codex("cx_fo1_forest"), "지역 주제 도감 카드")
	eq(Progression.stage_sum(), stage_sum, "core 단계 합 그대로")
	eq(Progression.town_grade()["index"], grade["index"], "마을 등급 그대로(ADR-008)")
	ok(Progression.facility_stage("forest_lab") >= 1, "학습소 탐구 단계는 오름")
	ok(TownLife.td_points() > td, "공부는 마을 발전 점수에 보탬")


func test_07_codex_and_bag_show_markers() -> void:
	var cp := CodexPanel.new()
	cp.facility_id = "sea_lab"
	cp.selected = "marker:sm_shell"
	main.open_modal(cp)
	await _frames(2)
	var texts := _texts(cp)
	ok(texts.has("탐험 카드 1 / 12"), "도감 바닷가 칸에 탐험 카드 수")
	ok(texts.has("조개껍데기"), "찾은 카드 내용")
	main.close_all_modals()
	await _frames(2)
	var bp := BagPanel.new()
	bp.host = main
	bp.tab = "tools"
	main.open_modal(bp)
	await _frames(2)
	ok(_texts(bp).has("바닷가: 탐험 카드 1 / 12"), "가방 돋보기에 지역별 수: %s" % str(_texts(bp).filter(func(s): return String(s).contains("탐험"))))
	main.close_all_modals()
	await _frames(2)


func test_09_map_shows_region_paths() -> void:
	var mp := MapPanel.new()
	main.open_modal(mp)
	await _frames(3)
	var t := _texts(mp)
	ok(t.any(func(x): return String(x).begins_with("초록 숲 길")), "지도에 초록 숲 길: %s" % str(t))
	ok(t.any(func(x): return String(x).begins_with("바닷가 길")), "지도에 바닷가 길")
	ok(not t.any(func(x): return String(x).contains("발전 3단계에 열려요")), "열린 숲 길에는 단계 안내 없음")
	mp.close()
	await _frames(2)


func test_10_mimi_lines_after_restore() -> void:
	var before: Array = TownLife.dialogue_lines("npc_mimi", 2)
	var keep := {}
	for f in Content.core_facilities():
		keep[f["id"]] = Progression.facility_stage(f["id"])
	ok(str(before).contains("꺼져서") or TownLife.all_core_restored(), "처음엔 불이 꺼진 대사")
	for f in Content.core_facilities():
		if Progression.facility_stage(f["id"]) < 1:
			Game.state.learning.set_facility_stage(f["id"], 1)
	ok(TownLife.all_core_restored(), "여섯 시설 모두 복구")
	var after: Array = TownLife.dialogue_lines("npc_mimi", 2)
	ok(not str(after).contains("꺼") and not str(after).contains("멈췄"), "복구 뒤에는 꺼졌다는 대사가 없음: %s" % str(after))
	for b in [1, 2, 3]:
		eq(TownLife.dialogue_lines("npc_mimi", b).size(), 3, "학년군 %d 대사 3줄" % b)
	for id in keep.keys():
		Game.state.learning.set_facility_stage(id, int(keep[id]))


func _texts(n: Node) -> Array:
	var out: Array = []
	if n is Label:
		out.append((n as Label).text)
	elif n is Button:
		out.append((n as Button).text)
	for c in n.get_children():
		out += _texts(c)
	return out


func test_08_save_roundtrip_and_old_saves() -> void:
	ok(Game.save_now(), "저장 성공")
	var w = Game.data.get("world", {})
	ok(typeof(w.get("visited_spots")) == TYPE_DICTIONARY, "visited_spots에 기록")
	ok(Array(w["visited_spots"].get("seashore", [])).has("sm_shell"))
	# 망가진 값이어도 빈 목록으로 읽는다(세이브 호환)
	var keep = w["visited_spots"]
	w["visited_spots"] = "broken"
	eq(Game.state.world.spots_found("seashore"), [], "이상한 값은 빈 목록")
	ok(Game.state.world.mark_spot("seashore", "sm_gull"), "다시 기록 가능")
	w["visited_spots"] = keep
	# 1.x 기본 세이브에는 visited_spots가 이미 빈 {}로 있다(마이그레이션 변경 없음)
	var fresh: Dictionary = SaveMigrations.v2_new_keys()
	ok(typeof(fresh.get("world", {}).get("visited_spots")) == TYPE_DICTIONARY, "옛 기록을 옮길 때도 visited_spots {}(마이그레이션 변경 없음)")
