extends "res://tests/test_case.gd"
## 모험 모드 A4: 첫 세계 "셈셈 들판"을 실제 main.tscn에서 이어 본다(T-A4-02~05).
## 마을 모험 문(닫힘 → 배움터 1단계에 열림, OD-A03 A) → 모험 지도(스테이지 버튼·잠금·도움 모드) →
## 들판 입구 깨기(처음 코인 10, 다시 0, OD-A10 A) → 보스 방 열림 → 뭉게셈(처음 보상: 구름 장화·도감 카드·업적) →
## 구름 장화로 도감 카드 줍기 → 도감 "모험 기록" 탭 → 마을로(모험 문 앞) → 저장 왕복.
## 테스트는 차례로 이어진다(앞 테스트의 진행을 다음 테스트가 쓴다).

const Oracle := preload("res://tests/fixtures/answer_oracle.gd")

var tree: SceneTree
var main
var _old_repo
var _old_cfg := ""
var _opened: Array = []
var _toasts: Array = []


func before_all() -> void:
	tree = Engine.get_main_loop()
	_old_repo = Game.repository
	Game.repository = JsonFileRepository.new("user://test_adventure_a4")
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)
	_old_cfg = Settings.config_path
	Settings.config_path = "user://test_adventure_a4_settings.cfg"
	main = load("res://scenes/main.tscn").instantiate()
	tree.root.add_child(main)
	await _frames(3)
	Game.new_profile(1, "모험셋", 2, {})
	Game.complete_tutorial()
	main.enter_town()
	await _frames(3)
	EventBus.adventure_world_opened.connect(func(w): _opened.append(w))
	EventBus.toast.connect(func(t, _k): _toasts.append(String(t)))


func after_all() -> void:
	var host: RegionHost = main.regions
	if host.current_id() != "town":
		host.switch_to("town", "", true)
	main.queue_free()
	await _frames(2)
	Game.unload()
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)
	Game.repository = _old_repo
	Settings.config_path = _old_cfg


func _frames(n: int = 1) -> void:
	for i in n:
		await tree.process_frame


func _wait_idle() -> void:
	for i in 240:
		if not main.regions.busy:
			return
		await tree.process_frame


func _go(region: String, gate: String = "") -> void:
	await _wait_idle()
	main.close_all_modals()
	await _frames(1)
	main.regions.switch_to(region, gate, true)
	await _frames(3)
	await _wait_idle()


func _find(root: Node, name: String) -> Node:
	return root.find_child(name, true, false) if root else null


func test_01_door_closed_on_new_profile() -> void:
	ok(Adventure.enabled(), "디버그 빌드에서 모험 모드가 보임")
	ok(Adventure.PUBLIC, "배포판 공개 스위치가 켜짐(A6, 2.1.0)")
	ok(not Adventure.any_world_open(), "새 캐릭터는 모험 문이 닫혀 있음")
	ok(Adventure.door_lock_reason().contains("1단계"), "닫힌 까닭: 배움터 1단계")
	var town: TownWorld = main.world
	ok(town.adv_gate != null, "마을에 모험 문")
	var info: Dictionary = town.adv_gate.interact_info()
	ok(bool(info.get("locked", false)), "문 안내가 닫힘")
	eq(String(info["label"]), "모험 문 (닫힘)")
	ok(town._adv_closed.visible, "줄과 '배움터 1단계에 열려요' 팻말 보임")
	_toasts.clear()
	town.adv_gate.interact()
	eq(main.regions.current_id(), "town", "닫힌 문으로는 안 들어감")
	ok(_toasts.size() > 0 and _toasts[-1].contains("1단계"), "누르면 까닭 알림")
	ok(main.regions.region_ids().has(AdventureMapRegion.ID), "모험 지도 지역 등록")
	ok(main.regions.region_ids().has("w1_s1") and main.regions.region_ids().has("w1_boss"), "첫 세계 스테이지 등록")
	ok(not Game.state.doc.has("adventure") or Game.state.adventure.worlds().is_empty(), "열린 세계 없음")
	for a in Content.achievements():
		if String(a.get("stat", "")).begins_with("adv_"):
			ok(Achievements.visible(a), "디버그 빌드에서는 모험 업적 %s 보임" % a["id"])


func test_02_door_opens_at_first_stage() -> void:
	var topics: Array = []
	for t in Content.topics_for("math", Game.band()):
		topics.append(String(t["id"]))
	var guard := 0
	while Progression.facility_stage("math") < 1 and guard < 40:
		Learning.start_session("math", topics[guard % topics.size()])
		while not Learning.is_finished():
			Learning.submit(Oracle.right(Learning.current_question()), 0, 1500)
		Learning.finish_session()
		guard += 1
	ok(Progression.facility_stage("math") >= 1, "수학 배움터 1단계")
	await _frames(2)   # 열기 검사는 한 박자 늦게 온다
	ok(Adventure.is_world_open("w1"), "셈셈 들판이 열림(OD-A03 A)")
	eq(_opened, ["w1"], "세계 열림 신호 한 번")
	ok(Game.state.quests.flag(Adventure.OPEN_FLAG), "퀘스트용 표시 adv_open")
	var msg := ""
	for t in _toasts:
		if t.begins_with("모험 문이 열렸어요"):
			msg = t
	ok(msg.contains("셈셈 들판"), "열림 알림: %s" % msg)
	eq(Adventure.door_lock_reason(), "")
	ok(not main.world._adv_closed.visible, "닫힘 팻말 사라짐")
	ok(not bool(main.world.adv_gate.interact_info().get("locked", false)), "문 안내가 '모험 문 들어가기'")
	eq(Adventure.check_unlocks(), [], "다시 검사해도 또 열지 않음")
	ok(Adventure.stage_open("w1_s1"), "첫 스테이지 열림")
	ok(not Adventure.stage_open("w1_boss"), "보스 방은 아직 닫힘")


func test_03_map_buttons_lock_and_assist() -> void:
	main.world.adv_gate.interact()   # 마을 문과 같은 길
	await _frames(3)
	await _wait_idle()
	var map := main.regions.current as AdventureMapRegion
	ok(map != null, "모험 지도로 들어옴 (%s)" % main.regions.current_id())
	if map == null:
		return
	eq(Game.state.world.region(), AdventureMapRegion.ID, "들어간 지역 기록(퀘스트 '모험 지도 가기'용)")
	# W4(OD-W02 B): 셈셈 들판은 옆 시점 스테이지 버튼 대신 섬 버튼 하나(보스 버튼은 W5까지 그대로)
	ok(map.button_text("isl_w1").begins_with("1. 셈셈 들판 섬"), "섬 버튼: %s" % map.button_text("isl_w1"))
	eq(map.button_text("w1_s1"), "", "옆 시점 스테이지 버튼은 숨김")
	ok(map.button_text("w1_boss").contains("(닫힘)"), "보스 버튼 닫힘: %s" % map.button_text("w1_boss"))
	ok(not map.enter_stage("w1_boss"), "닫힌 보스 방은 안 들어감")
	ok(map.status_text().contains("들판 입구"), "까닭: %s" % map.status_text())
	eq(main.regions.current_id(), AdventureMapRegion.ID)
	# 도움 모드: 3~4학년은 기본 꺼짐, 누르면 켜지고 저장 칸에 남음
	ok(not Adventure.assist_on(), "학년군 2 기본은 꺼짐")
	var btn := _find(map.ui, "AssistButton") as Button
	ok(btn != null and btn.text.contains("꺼짐"), "도움 모드 버튼")
	btn.pressed.emit()
	ok(Adventure.assist_on(), "켜짐")
	eq(Game.state.adventure.assist_setting(), true, "설정 저장")
	ok(btn.text.contains("켜짐"))
	btn.pressed.emit()
	ok(not Adventure.assist_on(), "다시 끔")
	eq(Game.state.adventure.assist_setting(), false)
	ok(_find(map.ui, "TownButton") != null, "마을로 버튼")
	ok(not main.hud.visible, "모험 지도에서는 마을 HUD를 숨김")


func test_04_stage_clear_first_and_repeat() -> void:
	var map := main.regions.current as AdventureMapRegion
	ok(map != null and map.enter_stage("w1_s1"), "들판 입구로 들어감")
	await _frames(3)
	await _wait_idle()
	var st := main.regions.current as StageRegion
	ok(st != null and st.is_content(), "콘텐츠 스테이지")
	if st == null:
		return
	ok(not Adventure.has_boots(), "아직 구름 장화 없음")
	ok(not st.player.motor.double_jump, "두 번 뛰기 꺼짐")
	eq(st.exit_region(), AdventureMapRegion.ID, "나가면 모험 지도")
	var coins := Game.coins()
	var exp0 := Game.exp_points()
	var lvl0 := Game.level()
	st._finish_stage()
	await _frames(2)
	ok(st.result_panel != null, "결과 창")
	var rl := _find(st.result_panel, "Reward") as Label
	var rw_txt := _reward_text(st.result_panel)
	ok(rl != null and rl.text.contains("처음") and rw_txt.contains("코인 10"), "처음 보상 줄(X4: 보상은 칩): %s" % rw_txt)
	eq(Game.coins(), coins + 10, "처음 깨면 코인 10(OD-A10 A)")
	ok(Game.exp_points() != exp0 or Game.level() != lvl0, "경험치 받음")
	ok(Game.state.adventure.is_cleared("w1_s1"), "깬 기록")
	ok(Adventure.stage_open("w1_s2"), "다음 스테이지 열림")
	ok(not Adventure.stage_open("w1_boss"), "보스 방은 세계의 스테이지 3개를 깬 뒤(A5)")
	ok(_find(st.result_panel, "Reward") != null)
	# 한 번 더 → 다시 깨기: 코인 없음 (결과 창의 버튼과 같은 길)
	st.result_panel._choose("again")
	await _frames(2)
	ok(st.result_panel == null, "한 번 더: 결과 창 닫힘")
	var c2 := Game.coins()
	st._finish_stage()
	await _frames(2)
	rl = _find(st.result_panel, "Reward") as Label
	rw_txt = _reward_text(st.result_panel)
	ok(rl != null and rl.text.contains("다시") and not rw_txt.contains("코인"), "다시 깬 보상 줄: %s" % rw_txt)
	eq(Game.coins(), c2, "다시 깨면 코인 0")
	eq(int(Game.state.adventure.stage("w1_s1")["clears"]), 2, "깬 횟수 2")
	# 결과 창 "모험 지도로"
	st.result_panel._choose("town")
	await _frames(3)
	await _wait_idle()
	ok(main.regions.current is AdventureMapRegion, "모험 지도로 돌아옴")
	ok(main.modal_holder.get_child_count() == 0, "결과 창이 남지 않음")
	var map2 := main.regions.current as AdventureMapRegion
	if map2:
		ok(map2.button_text("isl_w1").contains("등불 1/3") and map2.button_text("isl_w1").contains("별"), "섬 버튼에 켠 등불·별(같은 기록): %s" % map2.button_text("isl_w1"))
		eq(map2.button_text("w1_s2"), "", "옆 시점 스테이지 버튼은 숨김")
		ok(map2.button_text("w1_boss").contains("(닫힘)"), "보스 버튼은 아직 닫힘(A5): %s" % map2.button_text("w1_boss"))


var _ach: Array = []


## 싸움 중 보스 보상 말고 들어온 코인: 문제마다 받는 코인, 레벨 오름 코인, 그사이 받은 업적 코인.
func _other_coins(answer_coins: int, lvl0: int) -> int:
	var n := answer_coins
	for lv in range(lvl0 + 1, Game.level() + 1):
		n += RewardRules.levelup_coins(lv)
	for id in _ach:
		for a in Content.achievements():
			if String(a["id"]) == id:
				n += int(a.get("coins", 20))
	return n


var _answer_coins := 0


func _beat_boss() -> Dictionary:
	# 보스 방(BossRegion)이 넘기는 것과 같은 모양: 콘텐츠 사본 + 시작 발 위치
	var d := Adventure.region_data("w1_boss")
	d["spawn"] = Vector2.ZERO
	Adventure.start_boss(d, false)
	var guard := 0
	while not BossRules.is_won(Adventure.boss) and guard < 60:
		guard += 1
		if String(Adventure.boss["phase"]) == BossRules.DODGE:
			Adventure.boss_dodge_done()
		var p := Adventure.boss_question()
		if p.is_empty():
			continue
		var res := Adventure.boss_answer(Oracle.right(p["q"]))
		_answer_coins += int(res.get("coins", 0))
	var r := Adventure.last_boss_reward.duplicate(true)
	Adventure.end_stage()
	return r


func test_05_boss_first_reward_then_repeat() -> void:
	await _go(AdventureMapRegion.ID)
	var coins := Game.coins()
	var lvl0 := Game.level()
	var bosses0 := Game.stat("adv_bosses")
	_ach.clear()
	_answer_coins = 0
	var cb := func(id): _ach.append(String(id))
	EventBus.achievement_unlocked.connect(cb)
	var r := _beat_boss()
	ok(bool(r.get("first", false)), "처음 친구가 됨")
	eq(int(r["coins"]), 20, "보스 처음 코인 20")
	eq(String(r["tool"]), Adventure.BOOTS, "세계 보상 도구: 구름 장화")
	eq(String(r["codex"]), "cx_adv_w1_boss", "보스 도감 카드")
	ok(Adventure.has_boots(), "가방에 구름 장화")
	ok(Game.has_codex("cx_adv_w1_boss"))
	ok(Adventure.boss_done("w1"))
	eq(Game.stat("adv_bosses"), bosses0 + 1, "보스 통계")
	await _frames(2)
	ok(Game.has_achievement("adv_w1_boss"), "업적 '첫 보스 친구'")
	ok(_ach.has("adv_w1_boss"), "업적 신호")
	eq(Game.coins() - coins - _other_coins(_answer_coins, lvl0), 20, "보스 보상 코인은 20(문제·레벨·업적 코인 %d 따로)" % _other_coins(_answer_coins, lvl0))
	ok(Game.state.quest_context()["adv_bosses"].has("w1"), "퀘스트 조건 adv_boss 참")
	# 이긴 창의 보상 줄
	var panel := BossWinPanel.new({"total": 6, "right": 6, "helped": 0, "reward": r, "back": "모험 지도로"})
	main.open_modal(panel)
	await _frames(2)
	var rl := _find(panel, "Reward") as Label
	ok(rl != null and rl.text.contains("구름 장화") and rl.text.contains("도감 카드") and rl.text.contains("코인 20"), "받은 것 줄: %s" % (rl.text if rl else ""))
	main.close_all_modals()
	await _frames(1)
	# 다시 이기기: 경험치만
	var c2 := Game.coins()
	var lvl2 := Game.level()
	_ach.clear()
	_answer_coins = 0
	var r2 := _beat_boss()
	ok(not bool(r2.get("first", true)), "두 번째는 처음이 아님")
	eq(int(r2["coins"]), 0)
	eq(String(r2["tool"]), "", "장화를 또 주지 않음")
	eq(Game.coins() - c2 - _other_coins(_answer_coins, lvl2), 0, "다시 이기면 보스 보상 코인 0(문제 코인만)")
	EventBus.achievement_unlocked.disconnect(cb)
	var n := 0
	for id in Game.state.inventory.item_ids():
		if String(id) == Adventure.BOOTS:
			n += 1
	eq(n, 1, "장화는 하나")
	# 보스 방 화면: 스테이지 글자(빛 조각·흐림이)는 숨고 보스 HUD만 보인다
	await _go("w1_boss", "from_map")
	var bs := main.regions.current as BossRegion
	ok(bs != null, "보스 방 들어감")
	if bs:
		ok(bs.hud == null or not bs.hud.visible, "스테이지 글자 숨김")
		ok(bs.boss_hud.visible, "보스 HUD 보임")


func test_06_codex_card_with_boots() -> void:
	await _go("w1_s1", "from_map")
	var st := main.regions.current as StageRegion
	ok(st != null, "들판 입구 다시")
	if st == null:
		return
	ok(st.player.motor.double_jump, "구름 장화: 두 번 뛰기 켜짐")
	var card := {}
	for it in st._item_defs:
		if String(it["kind"]) == "codex":
			card = it
	ok(not card.is_empty(), "카드 자리")
	ok(st.props.item_visible(String(card["id"])), "카드 보임")
	ok(not Game.has_codex("cx_adv_w1_s1"))
	_toasts.clear()
	st.player.respawn(card["feet"])
	st.player.step_once(0)
	ok(Game.has_codex("cx_adv_w1_s1"), "카드를 주우면 도감에")
	await _frames(1)
	# 알림은 main의 "새 도감 카드" 하나뿐(모험 쪽에서 따로 띄우지 않음). 전체 실행에서는 다른 시험의
	# main이 같은 신호를 받아 같은 알림을 더 띄울 수 있으므로 문구 종류로 본다.
	var adv_toast := 0
	var new_toast := 0
	for t in _toasts:
		if t.begins_with("모험 도감 카드"):
			adv_toast += 1
		if t.begins_with("새 도감 카드") and t.contains("들판 입구 바위 카드"):
			new_toast += 1
	eq(adv_toast, 0, "모험 쪽 중복 알림 없음")
	ok(new_toast >= 1, "새 도감 카드 알림")
	ok(Adventure.codex_taken("w1_s1"), "주운 기록")
	ok(not st.props.item_visible(String(card["id"])), "카드 사라짐")
	ok(st.status_text().contains("도감 카드"), "말풍선: %s" % st.status_text())
	st.start_run()
	ok(not st.props.item_visible(String(card["id"])), "다시 해도 주운 카드는 안 나옴")
	st.player.respawn(card["feet"])
	st.player.step_once(0)
	eq(Game.state.adventure.stage("w1_s1")["codex"], true)


func test_07_codex_and_achievement_panels() -> void:
	await _go(AdventureMapRegion.ID)
	var map := main.regions.current as AdventureMapRegion
	if map:
		# A5: 보스와 친구가 되면 다음 세계가 열리고 지도는 새 세계를 먼저 보여 준다
		eq(map.world_id, "w2", "새로 열린 반짝 회로 동굴을 먼저 보여 줌")
		ok(map.show_world("w1"), "셈셈 들판 탭")
		ok(map.button_text("isl_w1").contains("카드"), "섬 버튼에 카드 표시: %s" % map.button_text("isl_w1"))
		ok(map.button_text("w1_boss").contains("친구가 됐어요"), "보스 버튼: %s" % map.button_text("w1_boss"))
		ok(map.status_text().contains("구름 장화"), "장화 안내: %s" % map.status_text())
	var cp := CodexPanel.new()
	cp.facility_id = CodexPanel.ADV_TAB
	main.open_modal(cp)
	await _frames(2)
	var texts: Array = []
	for b in cp.find_children("*", "Button", true, false):
		texts.append((b as Button).text)
	ok(texts.has("모험 기록"), "도감에 '모험 기록' 탭")
	ok(texts.has("들판 입구 바위 카드") and texts.has("뭉게셈과 친구가 되다"), "모은 모험 카드 두 장: %s" % [texts])
	main.close_all_modals()
	await _frames(1)
	ok(CodexPanel.adventure_how("cx_adv_w1_s1").contains("구름 장화"), "잠긴 카드 안내: %s" % CodexPanel.adventure_how("cx_adv_w1_s1"))
	ok(CodexPanel.adventure_how("cx_adv_w1_boss").contains("보스와 친구"), "잠긴 보스 카드 안내: %s" % CodexPanel.adventure_how("cx_adv_w1_boss"))
	var ap := AchievementsPanel.new()
	main.open_modal(ap)
	await _frames(2)
	var labels: Array = []
	for l in ap.find_children("*", "Label", true, false):
		labels.append((l as Label).text)
	var joined := " ".join(labels)
	ok(joined.contains("들판 보스와 친구") and joined.contains("첫 반짝이"), "업적 창에 모험 업적 두 개")
	main.close_all_modals()
	await _frames(1)


func test_08_back_to_town_near_door() -> void:
	var map := main.regions.current as AdventureMapRegion
	ok(map != null, "모험 지도")
	if map == null:
		return
	map.go_town()
	await _frames(3)
	await _wait_idle()
	eq(main.regions.current_id(), "town", "마을로")
	var p: Vector3 = main.world.player.global_position
	var d := Vector2(p.x, p.z).distance_to(Vector2(TownWorld.ADV_GATE_POS.x, TownWorld.ADV_GATE_POS.z))
	ok(d < 4.0, "모험 문 앞에 섬 (거리 %.1f)" % d)
	ok(main.hud.visible, "마을 HUD 다시 보임")


func test_09_save_roundtrip() -> void:
	Adventure.set_assist(true)
	ok(Game.save_now(), "저장")
	var before: Dictionary = Game.state.doc["adventure"].duplicate(true)
	Game.unload()
	ok(Game.load_profile(1), "다시 불러옴")
	await _frames(2)
	eq(JsonUtil.normalize(Game.state.doc["adventure"]), JsonUtil.normalize(before), "모험 기록 그대로")
	ok(Adventure.assist_on(), "도움 모드 설정 남음")
	ok(Adventure.has_boots(), "장화 남음")
	ok(Adventure.is_world_open("w1"))
	eq(Adventure.stars_of("w1_s1").size(), 3)
	Adventure.set_assist(false)



## 결과 창의 보상 글: "Reward" 줄 + 보상 칩(X4)
func _reward_text(panel: Node) -> String:
	var out := ""
	var r := panel.find_child("Reward", true, false)
	if r is Label:
		out += (r as Label).text
	var chips := panel.find_child("Rewards", true, false)
	if chips:
		for l in chips.find_children("*", "Label", true, false):
			out += " " + (l as Label).text
	return out
