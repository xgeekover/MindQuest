extends "res://tests/test_case.gd"
## 모험 모드 A5: 세 세계(셈셈 들판·반짝 회로 동굴·새싹 탐구 숲)를 실제 main.tscn에서 봇이 끝까지 해 본다.
## 세계마다: 모험 지도에서 스테이지 3개를 차례로(앞을 깨야 다음이 열림) 봇이 걸어서 깨고 →
## 보스 방에서 피하기 봇과 정답으로 보스와 친구가 되고 → 세계 도구(장화·랜턴·장갑)를 받고 → 다음 세계가 열린다.
## 끝으로 도구마다 도감 카드 길, 저울 접시·무너지는 구름의 실제 움직임, 도움 모드 다시 하기, 마을 친구 장식, 저장 왕복.
## 테스트는 차례로 이어진다(앞 테스트의 진행을 다음 테스트가 쓴다).

const Oracle := preload("res://tests/fixtures/answer_oracle.gd")
const DodgeBot := preload("res://tests/fixtures/dodge_bot.gd")
const StageBot := preload("res://tests/fixtures/stage_bot.gd")

const WORLDS := [
	{"id": "w1", "stages": ["w1_s1", "w1_s2", "w1_s3"], "boss": "w1_boss", "look": "mungesem", "enemy_look": "number", "tool": "tool_cloud_boots", "next": "w2"},
	{"id": "w2", "stages": ["w2_s1", "w2_s2", "w2_s3"], "boss": "w2_boss", "look": "eolkimi", "enemy_look": "dots", "tool": "tool_lantern", "next": "w3"},
	{"id": "w3", "stages": ["w3_s1", "w3_s2", "w3_s3"], "boss": "w3_boss", "look": "owl", "enemy_look": "leaf", "tool": "tool_vine_gloves", "next": ""},
]

var tree: SceneTree
var main
var _old_repo
var _old_cfg := ""
var _opened: Array = []
var _toasts: Array = []
var _report: Array = []


func before_all() -> void:
	tree = Engine.get_main_loop()
	_old_repo = Game.repository
	Game.repository = JsonFileRepository.new("user://test_adventure_a5")
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)
	_old_cfg = Settings.config_path
	Settings.config_path = "user://test_adventure_a5_settings.cfg"
	main = load("res://scenes/main.tscn").instantiate()
	tree.root.add_child(main)
	await _frames(3)
	Game.new_profile(1, "세세계", 2, {})
	Game.complete_tutorial()
	main.enter_town()
	await _frames(3)
	Game.state.adventure.open_world("w1")   # 배움터 1단계 열림은 A4 시험이 본다
	EventBus.adventure_world_opened.connect(func(w): _opened.append(String(w)))
	EventBus.toast.connect(func(t, _k): _toasts.append(String(t)))


func after_all() -> void:
	for line in _report:
		print("  [A5 봇] " + line)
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


## 모험 지도에서 버튼과 같은 길(enter_stage)로 들어간다.
## W5부터 섬이 있는 세계의 보스 버튼은 3D 보스 마당으로 간다. 이 시험은 옆 시점 보스 방(지역은 그대로 남음)을 계속 보므로
## 보스는 지도와 같은 잠금 검사(stage_lock_reason)를 거친 뒤 그 지역으로 바로 간다.
func _from_map(world: String, sid: String) -> Node:
	if not (main.regions.current is AdventureMapRegion):
		await _go(AdventureMapRegion.ID)
	var map := main.regions.current as AdventureMapRegion
	if map == null or not map.show_world(world):
		return null
	if String(Content.adv_stage(sid).get("kind", "stage")) == "boss":
		if Adventure.stage_lock_reason(sid) != "" or not main.regions.switch_to(sid, "from_map"):
			return null
	elif not map.enter_stage(sid):
		return null
	await _frames(3)
	await _wait_idle()
	var r = main.regions.current
	if r is StageRegion or r is BossRegion:
		r.player.input_enabled = false   # 걸음은 테스트가 직접
	return r


func _codex_item(st: StageRegion) -> Dictionary:
	for it in st._item_defs:
		if String(it["kind"]) == "codex":
			return it
	return {}


## 스테이지 하나를 봇으로 끝까지. 돌려주는 값: 봇
func _play_stage(world: String, sid: String, enemy_look: String) -> StageBot:
	var st := await _from_map(world, sid) as StageRegion
	ok(st != null and st.is_content(), "%s 들어감" % sid)
	if st == null:
		return null
	var looks_ok := true
	for e in st.enemies.values():
		if (e as AdvEnemy).look != enemy_look:
			looks_ok = false
	ok(looks_ok, "%s 흐림이 무늬 %s" % [sid, enemy_look])
	var bot := StageBot.new(st)
	var reached := bot.play()
	ok(reached, "%s 큰 등불까지 (걸음 %d, 길 찾기 %d번)" % [sid, bot.walk, bot.replans])
	var all_met := true
	for id in st.enemies:
		if String(Adventure.run.enemies[id]["status"]) == EncounterRules.ACTIVE:
			all_met = false
	ok(all_met, "%s 흐림이 %d마리 모두 만남" % [sid, st.enemies.size()])
	_report.append("%s: 걸음 %d(%.1f초), 문제 %d개, 길 찾기 %d번" % [sid, bot.walk, bot.walk / 60.0, bot.log.size(), bot.replans])
	await _frames(2)
	ok(st.result_panel != null, "%s 결과 창" % sid)
	ok(Game.state.adventure.is_cleared(sid), "%s 깬 기록" % sid)
	if st.result_panel:
		st.result_panel._choose("town")
		await _frames(3)
		await _wait_idle()
	ok(main.regions.current is AdventureMapRegion, "%s 뒤 모험 지도로" % sid)
	return bot


## 보스 방 하나를 피하기 봇과 정답으로 끝까지. 돌려주는 값: {won, steps, answers, reward}
func _fight(world: String, sid: String) -> Dictionary:
	var st := await _from_map(world, sid) as BossRegion
	ok(st != null, "%s 들어감" % sid)
	if st == null:
		return {"won": false}
	var look := st.boss_node.look if st.boss_node else ""
	var steps := 0
	var answers := 0
	for guard in 40000:
		if st.win_panel != null:
			break
		if st.card == null and BossRules.is_won(Adventure.boss):
			break
		if st.card != null:
			var card := st.card
			if card.phase == "question":
				card.answer_with(Oracle.right(card._p["q"]))
				answers += 1
			elif card.phase == "result":
				card.confirm()
			continue
		st.player.step_once(DodgeBot.bits(st.arena, st.player.motor))
		steps += 1
	for i in 10:
		if st.win_panel != null:
			break
		await _frames(1)
	var reward := Adventure.last_boss_reward.duplicate(true)
	_report.append("%s: 피하기 걸음 %d(%.1f초), 문제 %d개" % [sid, steps, steps / 60.0, answers])
	var won := st.win_panel != null
	if won:
		st.win_panel._choose("town")
		await _frames(3)
		await _wait_idle()
	await _frames(2)   # 세계 열기 검사는 한 박자 늦게 온다
	return {"won": won, "look": look, "reward": reward, "answers": answers}


func _play_world(w: Dictionary) -> void:
	var wid := String(w["id"])
	ok(Adventure.is_world_open(wid), "%s 열림" % wid)
	var stages: Array = w["stages"]
	ok(not Adventure.stage_open(String(w["boss"])), "%s 보스 방은 스테이지 3개 뒤" % wid)
	for i in stages.size():
		var sid := String(stages[i])
		ok(Adventure.stage_open(sid), "%s 열림" % sid)
		if i + 1 < stages.size():
			ok(not Adventure.stage_open(String(stages[i + 1])), "%s 는 아직 닫힘" % stages[i + 1])
		await _play_stage(wid, sid, String(w["enemy_look"]))
	ok(Adventure.stage_open(String(w["boss"])), "%s 보스 방 열림" % wid)
	_toasts.clear()
	_opened.clear()
	var f := await _fight(wid, String(w["boss"]))
	ok(bool(f["won"]), "%s 보스와 친구가 됨" % wid)
	eq(String(f.get("look", "")), String(w["look"]), "%s 보스 모양" % wid)
	ok(Adventure.boss_done(wid), "%s 보스 기록" % wid)
	var r: Dictionary = f.get("reward", {})
	eq(String(r.get("tool", "")), String(w["tool"]), "%s 세계 도구" % wid)
	ok(Character.has_tool(String(w["tool"])), "%s 도구가 가방에" % wid)
	var nxt := String(w["next"])
	if nxt != "":
		ok(Adventure.is_world_open(nxt), "%s 열림" % nxt)
		eq(_opened, [nxt], "세계 열림 신호 한 번")
		var title := String(Content.adv_world(nxt).get("title", ""))
		var hit := false
		for t in _toasts:
			if t.contains(title):
				hit = true
		ok(hit, "새 세계 알림(%s): %s" % [title, _toasts])
		var map := main.regions.current as AdventureMapRegion
		ok(map != null and map.world_id == nxt, "지도는 새 세계를 먼저 보여 줌")
	else:
		eq(Adventure.check_unlocks(), [], "마지막 세계 뒤에는 더 열 것 없음")


func test_01_w1_fields_and_boss() -> void:
	await _go(AdventureMapRegion.ID)
	await _play_world(WORLDS[0])
	ok(Adventure.has_boots(), "구름 장화")


func test_02_w2_cave_and_boss() -> void:
	var st := await _from_map("w2", "w2_s1") as StageRegion
	ok(st != null and st.player.motor.double_jump, "W2에서 장화 두 번 뛰기 켜짐")
	ok(st != null and st.cloud_count() > 0, "구름 발판 있음")
	await _go(AdventureMapRegion.ID)
	await _play_world(WORLDS[1])
	ok(Adventure.has_lantern(), "등불 랜턴")


func test_03_w3_forest_and_boss() -> void:
	await _play_world(WORLDS[2])
	ok(Adventure.has_gloves(), "덩굴 장갑")
	eq(Game.stat("adv_bosses"), 3, "보스 친구 셋")
	await _frames(2)
	ok(Game.has_achievement("adv_w2_boss") and Game.has_achievement("adv_w3_boss"), "동굴·숲 보스 업적")


## 도구마다 도감 카드 하나씩: 장화(들판 바위), 랜턴(숨은 발판), 장갑(덩굴 벽)
func test_04_codex_cards_with_tools() -> void:
	for pair in [["w1", "w1_s2"], ["w2", "w2_s1"], ["w3", "w3_s1"]]:
		var sid := String(pair[1])
		var st := await _from_map(String(pair[0]), sid) as StageRegion
		ok(st != null, "%s 다시" % sid)
		if st == null:
			continue
		var it := _codex_item(st)
		var cx := String(Content.adv_stage(sid).get("codex", ""))
		ok(not it.is_empty() and cx != "", "%s 카드 자리" % sid)
		ok(not Game.has_codex(cx), "%s 아직 안 주움" % cx)
		var bot := StageBot.new(st)
		bot.double_jump = st.player.motor.double_jump
		bot.climb = st.player.motor.can_climb
		var target := Vector2i(floori(it["feet"].x), roundi(it["feet"].y))
		bot.drive_to(target, 6000)
		for i in 30:
			if Game.has_codex(cx):
				break
			bot.live(0)
		ok(Game.has_codex(cx), "%s 도구로 카드 주움 (걸음 %d)" % [cx, bot.walk])
		_report.append("%s 카드: 걸음 %d" % [sid, bot.walk])
	await _go(AdventureMapRegion.ID)


## 저울 접시(셈셈 들판 저울 연못): 올라선 A 접시는 내려가고 B는 올라가며, 내리면 제자리로
func test_05_scale_pans_live() -> void:
	var st := await _from_map("w1", "w1_s3") as StageRegion
	ok(st != null and st._scale_defs.size() == 1, "저울 하나")
	if st == null or st._scale_defs.is_empty():
		return
	var d: Dictionary = st._scale_defs[0]
	var ia := st._mover_defs.size()
	var m := st.player.motor
	var a_y0 := float(m.movers[ia]["y"])
	var b_y0 := float(m.movers[ia + 1]["y"])
	st.player.respawn(Vector2(float(d["ax"]) + float(d["w"]) * 0.5, float(d["ay"]) + 0.05))
	for i in 30:
		st.player.step_once(0)
	eq(m.riding, ia, "A 접시 위에 섬")
	ok(st.scale_offset(0) > 0.3, "접시가 움직임 (%.2f)" % st.scale_offset(0))
	ok(float(m.movers[ia]["y"]) < a_y0 - 0.3, "A 접시는 내려감 (%.2f → %.2f)" % [a_y0, float(m.movers[ia]["y"])])
	ok(float(m.movers[ia + 1]["y"]) > b_y0 + 0.3, "B 접시는 올라감 (%.2f → %.2f)" % [b_y0, float(m.movers[ia + 1]["y"])])
	ok(absf(m.pos.y - float(m.movers[ia]["y"])) < 0.05, "몸이 접시와 같이 내려감")
	for i in 120:
		st.player.step_once(0)
	ok(st.scale_offset(0) <= float(d["drop"]) + 0.001, "drop 칸까지만")
	# 내려서 기다리면 제자리
	st.player.respawn(st.spawn_feet)
	for i in 240:
		st.player.step_once(0)
	ok(absf(st.scale_offset(0)) < 0.01, "내리면 제자리로 (%.2f)" % st.scale_offset(0))
	ok(absf(float(m.movers[ia]["y"]) - a_y0) < 0.01 and absf(float(m.movers[ia + 1]["y"]) - b_y0) < 0.01, "두 접시 모두 처음 높이")
	# B 접시에 서면 반대로
	st.player.respawn(Vector2(float(d["bx"]) + float(d["w"]) * 0.5, float(d["by"]) + 0.05))
	for i in 30:
		st.player.step_once(0)
	ok(st.scale_offset(0) < -0.3 and float(m.movers[ia + 1]["y"]) < b_y0 - 0.3, "B에 서면 B가 내려감")
	await _go(AdventureMapRegion.ID)


## 무너지는 구름(반짝 회로 동굴 구름 다리): 밟고 1초 뒤 꺼지고, 3초 뒤 돌아온다
func test_06_cloud_collapse_live() -> void:
	var st := await _from_map("w2", "w2_s1") as StageRegion
	if st == null:
		fail("구름 다리 못 들어감")
		return
	var key := Vector2i(12, st.grid.height - 1 - 10)
	var ci := int(st._cloud_index.get(key, -1))
	ok(ci >= 0, "12열 구름 칸")
	if ci < 0:
		return
	st.player.respawn(st.grid.cell_to_feet(12, 9))
	st.player.step_once(0)
	ok(st.player.motor.on_ground, "구름 위에 섬")
	for i in StageRegion.CLOUD_STEPS - 2:
		st.player.step_once(0)
	ok(st.cloud_present(ci), "1초 전에는 그대로")
	for i in 4:
		st.player.step_once(0)
	ok(not st.cloud_present(ci), "1초 뒤 꺼짐")
	st.player.respawn(st.spawn_feet)
	for i in StageRegion.CLOUD_RETURN_STEPS + 4:
		st.player.step_once(0)
	ok(st.cloud_present(ci), "3초 뒤 돌아옴")
	await _go(AdventureMapRegion.ID)


## 도움 모드로 가장 긴 숲길을 다시: 흐림이는 한 번씩 틀리고, 문지기는 끝까지 틀려도 4번째에 열린다
func test_07_assist_replay_with_wrong_answers() -> void:
	Adventure.set_assist(true)
	var st := await _from_map("w3", "w3_s3") as StageRegion
	ok(st != null and st.assist, "도움 모드로 들어감")
	if st == null:
		Adventure.set_assist(false)
		return
	var bot := StageBot.new(st)
	for id in st.enemies:
		var e: AdvEnemy = st.enemies[id]
		bot.plan[id] = {"wrong": 9 if e.role == EncounterRules.GATE else 1, "pass": false}
	var reached := bot.play()
	ok(reached, "도움 모드로 큰 등불까지 (걸음 %d)" % bot.walk)
	var helped := false
	for row in bot.log:
		if String(row[2]) == "helped_open":
			helped = true
	ok(helped, "문지기는 도움으로 열림")
	_report.append("w3_s3 도움 모드·틀리기: 걸음 %d(%.1f초), 문제 %d개" % [bot.walk, bot.walk / 60.0, bot.log.size()])
	await _frames(2)
	if st.result_panel:
		st.result_panel._choose("town")
		await _frames(3)
		await _wait_idle()
	Adventure.set_assist(false)


func test_08_map_tabs_and_town_friends() -> void:
	await _go(AdventureMapRegion.ID)
	var map := main.regions.current as AdventureMapRegion
	ok(map != null, "모험 지도")
	if map:
		for w in WORLDS:
			ok(not map.world_button_text(String(w["id"])).contains("닫힘"), "세계 탭 열림: %s" % map.world_button_text(String(w["id"])))
			ok(map.show_world(String(w["id"])), "%s 탭" % w["id"])
			ok(map.button_text(String(w["boss"])).contains("친구가 됐어요"), "보스 버튼: %s" % map.button_text(String(w["boss"])))
		ok(map.status_text().contains("덩굴 장갑"), "도구 안내: %s" % map.status_text())
		map.go_town()
		await _frames(3)
		await _wait_idle()
	eq(main.regions.current_id(), "town", "마을로")
	eq(main.world.adv_friend_count(), 3, "마을에 보스 친구 셋")


func test_09_save_roundtrip() -> void:
	ok(Game.save_now(), "저장")
	var before: Dictionary = Game.state.doc["adventure"].duplicate(true)
	Game.unload()
	ok(Game.load_profile(1), "다시 불러옴")
	await _frames(2)
	eq(JsonUtil.normalize(Game.state.doc["adventure"]), JsonUtil.normalize(before), "모험 기록 그대로")
	for w in WORLDS:
		ok(Adventure.is_world_open(String(w["id"])) and Adventure.boss_done(String(w["id"])), "%s 열림·보스 기록" % w["id"])
	ok(Adventure.has_boots() and Adventure.has_lantern() and Adventure.has_gloves(), "도구 셋")
	for cx in ["cx_adv_w1_s2", "cx_adv_w2_s1", "cx_adv_w3_s1", "cx_adv_w3_boss"]:
		ok(Game.has_codex(cx), "도감 %s" % cx)
