extends "res://tests/test_case.gd"
## 모험 모드 A2: 숨은 시험 스테이지 `adv_a2` (T-A2-03~08). 실제 main.tscn에서 마을 → 스테이지로 가서
## 하트·등불 기둥·가시덤불·낭떠러지, 빛 조각·열매·깃털·통통 꽃·책 발판, 흐림이 문제 카드, 문지기 벽,
## 큰 등불과 별 결과 창, 중간에 나가기를 본다. 마지막 두 테스트는 봇이 처음부터 끝까지 논다
## (다 맞히기 / 틀리고 지나가기·문지기 도움).
## 걸음은 player.step_once로 직접 진행한다(같은 입력이면 같은 결과).

const Oracle := preload("res://tests/fixtures/answer_oracle.gd")

var tree: SceneTree
var main
var _old_repo
var _old_cfg := ""


func before_all() -> void:
	tree = Engine.get_main_loop()
	_old_repo = Game.repository
	Game.repository = JsonFileRepository.new("user://test_adventure_a2")
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)
	_old_cfg = Settings.config_path
	Settings.config_path = "user://test_adventure_a2_settings.cfg"
	main = load("res://scenes/main.tscn").instantiate()
	tree.root.add_child(main)
	await _frames(3)
	Game.new_profile(1, "모험둘", 2, {})
	main.enter_town()
	await _frames(3)


func after_all() -> void:
	if main.regions.current is StageRegion:
		main.regions.switch_to("town", "", true)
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


## 스테이지에 (다시) 들어가서 새 판을 연다
func _wait_idle() -> void:
	for i in 180:
		if not main.regions.busy:
			return
		await tree.process_frame


func _enter() -> StageRegion:
	var host: RegionHost = main.regions
	await _wait_idle()
	if host.current is StageRegion:
		host.switch_to("town", "", true)
		await _frames(2)
	host.switch_to(AdvA2Stage.ID, "", true)
	await _frames(3)
	var st := host.current as StageRegion
	if st:
		st.player.input_enabled = false   # 걸음은 테스트가 직접
	return st


func _place(st: StageRegion, feet: Vector2) -> void:
	st.player.respawn(feet)
	st.player.motor.last_safe = feet


func _steps(st: StageRegion, bits: int, n: int) -> void:
	for i in n:
		st.player.step_once(bits)
		if st.encounter != null or st.result_panel != null:
			return


func _enemy_at(st: StageRegion, col: int) -> AdvEnemy:
	for id in st.enemies:
		if int(st.enemies[id].get_meta("col")) == col:
			return st.enemies[id]
	return null


func _item(st: StageRegion, kind: String) -> Dictionary:
	for it in st._item_defs:
		if String(it["kind"]) == kind:
			return it
	return {}


# ------------------------------------------------------------ 기본

func test_01_registration_and_enter() -> void:
	var host: RegionHost = main.regions
	ok(host.has_region(AdvA2Stage.ID), "디버그 빌드에서 A2 시험 스테이지 등록")
	ok(not (AdvA2Stage.ID in host.region_ids()), "지도에는 안 보임")
	var st := await _enter()
	ok(st != null and st.play, "지금 지역이 놀이 스테이지")
	if st == null:
		return
	ok(st.grid.is_valid() and st.base_grid != null, "지도·기본 지도")
	ok(Adventure.has_run(), "판 시작(Adventure.run)")
	eq(st._shard_defs.size(), 32, "놓인 빛 조각 32개")
	eq(st.enemies.size(), 4, "흐림이 3 + 문지기 1")
	eq(Adventure.run.shards_total(), 44, "빛 조각 전체 32 + 4×3")
	eq(st.hud_text(), "♥♥♥  빛 조각 0/44   흐림이 0/4", "HUD 처음")
	ok(st.hud.visible and st.ui.visible, "스테이지 HUD 보임")
	ok(not main.hud.visible, "마을 HUD 숨김")
	ok(st.status_text().begins_with("흐림이 시험 스테이지"), "윗줄에 스테이지 이름")
	var parts := st.terrain_parts()
	ok(parts >= 4 and parts <= 8, "지형 MultiMesh %d개" % parts)
	var shards_mm := st.props.get_node_or_null("Shards")
	ok(shards_mm is MultiMeshInstance3D, "빛 조각은 MultiMesh 한 개")
	# 문지기 열은 발부터 지도 꼭대기까지 막힘
	var gate := _enemy_at(st, 54)
	ok(gate != null and gate.role == EncounterRules.GATE, "54열 문지기")
	var blocked := true
	for cy in range(st.grid.height - 1 - int(gate.get_meta("row")), st.grid.height):
		if st.grid.tile_at(54, cy) != StageGrid.SOLID:
			blocked = false
	ok(blocked, "문지기 벽이 서 있음")
	eq(st.base_grid.tile_at(54, 2), StageGrid.EMPTY, "기본 지도에는 벽 없음")


func test_02_pickups_and_lantern() -> void:
	var st := await _enter()
	var run := Adventure.run
	# 빛 조각: 3열(줄 9) 바로 옆에 내려놓고 한 걸음
	var sd: Dictionary = st._shard_defs[0]
	_place(st, sd["feet"] + Vector2(-0.6, 0))
	_steps(st, PlatformerMotor.IN_RIGHT, 6)
	ok(run.shards.has(sd["id"]), "빛 조각 줍기")
	ok(not st.props.shard_visible(int(sd["index"])), "주운 빛 조각은 사라짐")
	ok(st.hud_text().contains("빛 조각 1/44") or st.hud_text().contains("빛 조각 2/44"), "HUD 빛 조각 수: " + st.hud_text())
	# 등불 기둥
	var lt := _item(st, "lantern")
	_place(st, lt["feet"] + Vector2(-0.5, 0))
	_steps(st, PlatformerMotor.IN_RIGHT, 4)
	ok(run.lit.has(lt["id"]), "등불 기둥 켜짐")
	ok(run.checkpoint.distance_to(lt["feet"]) < 0.01, "다시 시작 자리 = 등불 기둥")
	ok(st.status_text().contains("등불 기둥"), "안내: " + st.status_text())
	# 힌트 깃털
	var fe := _item(st, "feather")
	_place(st, fe["feet"] + Vector2(-0.5, 0))
	_steps(st, PlatformerMotor.IN_RIGHT, 4)
	eq(run.feathers, 1, "힌트 깃털 1개")
	ok(not st.props.item_visible(fe["id"]), "깃털 사라짐")
	ok(st.hud_text().contains("힌트 깃털 1"), "HUD에 깃털")


func test_03_thorn_pit_restart() -> void:
	var st := await _enter()
	var run := Adventure.run
	var m := st.player.motor
	ok(not run.assist, "3~4학년은 도움 모드 꺼짐")
	# 가시덤불(44~45열): 43.0에서 떨어뜨림 → 하트 -1, 직전 발판으로
	var safe := Vector2(42.5, 2)
	_place(st, safe)
	st.player.respawn(Vector2(44.9, 3.0))
	m.last_safe = safe
	_steps(st, 0, 30)
	eq(run.hearts, 2, "가시덤불 하트 -1")
	ok(m.pos.distance_to(safe) < 0.01, "직전 발판으로 돌아옴 %s" % str(m.pos))
	ok(st.status_text().contains("가시덤불"), "안내: " + st.status_text())
	# 빛 조각 하나 주워 두기(다시 시작해도 남는지)
	run.take_shard("shard_test")
	# 낭떠러지(16~17열)
	_place(st, Vector2(15.4, 2))
	st.player.respawn(Vector2(16.9, 2.0))
	m.last_safe = Vector2(15.4, 2)
	_steps(st, 0, 90)
	eq(run.hearts, 1, "낭떠러지 하트 -1")
	ok(m.pos.distance_to(Vector2(15.4, 2)) < 0.01, "낭떠러지 → 직전 발판")
	# 마지막 하트
	st.player.respawn(Vector2(16.9, 2.0))
	_steps(st, 0, 90)
	eq(run.hearts, 3, "하트가 다 떨어지면 3개로 다시")
	eq(run.restarts, 1, "다시 시작 1번")
	ok(m.pos.distance_to(run.checkpoint) < 0.01, "등불 기둥(처음 자리)에서 다시")
	ok(run.shards.has("shard_test"), "빛 조각은 그대로")
	ok(st.status_text().contains("다시 해 볼까요"), "안내: " + st.status_text())
	# 등불 열매: 하트 2 → 3
	run.hearts = 2
	var fr := _item(st, "fruit")
	_place(st, fr["feet"] + Vector2(-0.5, 0))
	_steps(st, PlatformerMotor.IN_RIGHT, 4)
	eq(run.hearts, 3, "등불 열매 하트 +1")
	ok(st.status_text().contains("등불 열매"), "열매 안내")


func test_04_assist_pit_keeps_hearts() -> void:
	var st := await _enter()
	var run := Adventure.run
	run.assist = true
	_place(st, Vector2(15.4, 2))
	st.player.respawn(Vector2(16.9, 2.0))
	st.player.motor.last_safe = Vector2(15.4, 2)
	_steps(st, 0, 90)
	eq(run.hearts, 3, "도움 모드 낭떠러지는 하트 그대로")
	ok(st.player.motor.pos.distance_to(Vector2(15.4, 2)) < 0.01, "직전 발판으로는 옮김")


func test_05_flower_and_book() -> void:
	var st := await _enter()
	var m := st.player.motor
	# 통통 꽃: 꽃 칸에 서면 높이 튐
	var fl := _item(st, "flower")
	_place(st, fl["feet"] + Vector2(-0.2, 0))
	st.player.step_once(0)
	ok(absf(m.vel.y - PlatformerMotor.BOUNCE_SPEED) < 1.0 or m.pos.y > fl["feet"].y + 0.1, "꽃이 튀어 올림 vel=%s" % str(m.vel))
	var top := m.pos.y
	for i in 40:
		st.player.step_once(0)
		top = maxf(top, m.pos.y)
	ok(top > fl["feet"].y + 3.4, "꽃 높이 %.2f칸" % (top - fl["feet"].y))
	# 책 발판: 오르내림(걸음 수로 정해짐)
	eq(m.movers.size(), 1, "책 발판 1개")
	_place(st, Vector2(20.5, 2))
	var lo := 99.0
	var hi := -99.0
	for i in 300:
		st.player.step_once(0)
		lo = minf(lo, float(m.movers[0]["y"]))
		hi = maxf(hi, float(m.movers[0]["y"]))
	ok(hi - lo > 2.9, "한 바퀴에 3칸 오르내림 %.2f~%.2f" % [lo, hi])
	var want := StageProps.mover_state(st._mover_defs[0], st._mover_frame)
	ok(absf(float(want["y"]) - float(m.movers[0]["y"])) < 0.0001, "발판 높이 = 걸음 수 계산")
	_steps(st, 0, 150 - (st._mover_frame % 300) if st._mover_frame % 300 < 150 else 300 - (st._mover_frame % 300) + 150)
	var y1 := float(m.movers[0]["y"])
	# 발판 위에 올려 두면 같이 움직임
	st.player.respawn(Vector2(float(m.movers[0]["x"]) + 1.0, y1 + 0.2))
	_steps(st, 0, 20)
	ok(m.riding == 0, "책 발판 위에 섬")
	var py := m.pos.y
	_steps(st, 0, 60)
	ok(m.riding == 0 and absf(m.pos.y - float(m.movers[0]["y"])) < 0.01, "책 발판과 같이 움직임")
	ok(absf(m.pos.y - py) > 0.3, "발판 따라 높이가 바뀜 %.2f → %.2f" % [py, m.pos.y])


# ------------------------------------------------------------ 흐림이

func _touch_enemy(st: StageRegion, col: int) -> EncounterCard:
	var e := _enemy_at(st, col)
	_place(st, Vector2(e.feet.x - 1.6, e.feet.y))
	_steps(st, PlatformerMotor.IN_RIGHT, 40)
	return st.encounter


func test_06_encounter_right() -> void:
	var st := await _enter()
	var run := Adventure.run
	var coins0 := Game.coins()
	var card := _touch_enemy(st, 7)
	ok(card != null, "흐림이에 닿으면 문제 카드")
	if card == null:
		return
	ok(main.top_modal() == card, "창으로 뜸")
	await _frames(2)
	ok(not st.player.input_enabled, "세상이 멈춤(입력 꺼짐)")
	ok(not st.ui.visible, "카드가 뜬 동안 스테이지 글자·HUD·화면 버튼 숨김(창 위에 겹치지 않게)")
	ok(not card.closable, "닫기 버튼 없음")
	ok(card.quiz != null, "문제 한 장(QuizCard)")
	var id := card.enemy_id
	card.answer_with(Oracle.right(card._p["q"]))
	eq(card.phase, "result", "결과 화면")
	eq(String(card.last.get("outcome", "")), "friend", "맞힘 → 반짝이")
	ok(Game.coins() > coins0, "코인 받음")
	await _frames(1)
	var foe := card.find_child("EncounterFoe", true, false) as EncounterFoe
	ok(foe != null, "Q5: 결과 카드에 흐림이 그림")
	if foe != null:
		await tree.create_timer(EncounterFoe.MORPH_SECS + 0.2).timeout
		eq(foe.t, 1.0, "Q5: 맞히면 카드 안에서 반짝이로 바뀜")
	card.confirm()
	ok(st.encounter == null, "카드 닫힘")
	eq(st.enemies[id].status, EncounterRules.FRIEND, "흐림이가 반짝이 모습으로")
	eq(run.shards_got(), 3, "빛 조각 +3")
	ok(st.hud_text().contains("흐림이 1/4"), "HUD: " + st.hud_text())
	ok(st.status_text().contains("반짝이"), "안내: " + st.status_text())
	await _frames(2)
	ok(st.player.input_enabled, "창이 닫히면 다시 움직임")
	ok(st.ui.visible and st.hud.visible, "스테이지 HUD 다시 보임")
	st.player.input_enabled = false
	# 반짝이는 다시 닿아도 문제를 내지 않음
	_steps(st, PlatformerMotor.IN_RIGHT, 30)
	ok(st.encounter == null, "반짝이는 문제 없음")


func test_07_encounter_wrong_retry_pass() -> void:
	var st := await _enter()
	var run := Adventure.run
	var coins0 := Game.coins()
	var card := _touch_enemy(st, 28)
	ok(card != null, "28열 흐림이 카드")
	if card == null:
		return
	var topic := String(card._p["topic"])
	card.answer_with(Oracle.wrong(card._p["q"]))
	eq(String(card.last.get("outcome", "")), "retry", "틀림 → 다시 도전")
	var ch: Array = card.last.get("choices", [])
	ok("retry" in ch and "pass" in ch, "다시 도전·지나가기 고름")
	eq(run.hearts, 3, "틀려도 하트 그대로")
	eq(Game.coins(), coins0, "틀려도 코인 그대로")
	card.choose_retry()
	eq(card.phase, "question", "새 문제")
	eq(String(card._p["topic"]), topic, "같은 주제")
	ok(int(card._p.get("hints_open", 0)) >= 1, "다시 도전은 힌트를 열어 둠")
	card.answer_with(Oracle.wrong(card._p["q"]))
	var id := card.enemy_id
	card.choose_pass()
	ok(st.encounter == null, "지나가기 → 카드 닫힘")
	eq(st.enemies[id].status, EncounterRules.PASSED, "흐림이가 졸면서 비킴")
	eq(run.shards_got(), 0, "지나가면 빛 조각 없음")
	ok(st.status_text().contains("비켜"), "안내: " + st.status_text())
	_steps(st, PlatformerMotor.IN_RIGHT, 40)
	ok(st.encounter == null, "지나간 흐림이는 다시 막지 않음")


func test_08_gate_wall_opens() -> void:
	var st := await _enter()
	var run := Adventure.run
	var card := _touch_enemy(st, 54)
	var shards0 := run.shards_got()
	ok(card != null, "문지기 카드")
	if card == null:
		return
	ok(st.player.motor.pos.x < 54.0, "벽에 막혀 문지기 앞에 섬 x=%.2f" % st.player.motor.pos.x)
	eq(card.role, EncounterRules.GATE, "문지기")
	var outs := []
	for i in 4:
		card.answer_with(Oracle.wrong(card._p["q"]))
		outs.append(String(card.last.get("outcome", "")))
		ok(not ("pass" in card.last.get("choices", [])), "문지기는 지나가기 없음 (%d번째)" % (i + 1))
		if card.last.get("outcome", "") == "retry":
			card.choose_retry()
	eq(outs, ["retry", "retry", "retry", "helped_open"], "4번째 틀림에 미미가 도와 엶")
	card.confirm()
	ok(st.encounter == null, "카드 닫힘")
	var open := true
	for cy in range(2, st.grid.height):
		if st.grid.tile_at(54, cy) != st.base_grid.tile_at(54, cy):
			open = false
	ok(open, "문지기 벽 사라짐")
	eq(run.shards_got() - shards0, 3, "도와 연 문지기도 빛 조각 3")
	eq(run.hearts, 3, "하트 그대로")
	ok(st.status_text().contains("길을 열어"), "안내: " + st.status_text())
	_steps(st, PlatformerMotor.IN_RIGHT, 60)
	ok(st.player.motor.pos.x > 55.0, "이제 지나감 x=%.2f" % st.player.motor.pos.x)


func test_09_goal_result_and_again() -> void:
	var st := await _enter()
	var run := Adventure.run
	# 문지기 벽을 넘어 큰 등불 바로 앞에 둔다
	_place(st, st.goal_feet + Vector2(-1.5, 0))
	_steps(st, PlatformerMotor.IN_RIGHT, 30)
	ok(st.result_panel != null, "큰 등불 → 결과 창")
	if st.result_panel == null:
		return
	ok(run.goal_lit, "큰 등불 켜짐")
	var stars: Label = st.result_panel.find_child("Stars", true, false)
	ok(stars != null and stars.text == UiTheme.stars_text(1), "별 1개(등불만): " + (stars.text if stars else "없음"))
	ok(not st.result_panel.closable, "닫기 없음")
	await _frames(2)
	ok(not st.ui.visible, "결과 창 동안 스테이지 화면 버튼 숨김")
	st.result_panel._choose("again")
	await _frames(2)
	ok(st.result_panel == null, "결과 창 닫힘")
	ok(st.ui.visible, "한 번 더 → 스테이지 화면 버튼 다시 보임")
	ok(Adventure.run != run, "새 판")
	eq(Adventure.run.hearts, 3, "하트 3")
	ok(not st.goal_reached, "도착 표시 초기화")
	ok(st.player.motor.pos.distance_to(st.spawn_feet) < 0.01, "처음 자리")


func test_10_exit_mid_stage_keeps_answers() -> void:
	var st := await _enter()
	var log0: int = (Game.data["answer_log"] as Array).size()
	var card := _touch_enemy(st, 7)
	if card == null:
		fail("카드가 안 뜸")
		return
	card.answer_with(Oracle.right(card._p["q"]))
	card.confirm()
	ok(not Game.dirty, "답은 바로 저장")
	main.regions.switch_to("town", "", true)
	await _frames(2)
	ok(not Adventure.has_run(), "나가면 이번 판은 사라짐")
	ok(main.hud.visible, "마을 HUD 다시 보임")
	eq((Game.data["answer_log"] as Array).size(), log0 + 1, "푼 문제 기록은 남음")
	var p2: Dictionary = Game.repository.load_slot(1)
	ok(not p2.is_empty(), "저장 파일 있음")


# ------------------------------------------------------------ 봇

var _bot_plan := {}        # enemy_id → {"wrong": n, "pass": bool}
var _tries := {}
var _log: Array = []
var _walk := 0         # 봇이 진행한 걸음 수


## 스테이지와 똑같이(책 발판·통통 꽃) 걸음을 미리 해 본다
func _sim(st: StageRegion, bits_list: Array) -> PlatformerMotor:
	var t := st.player.motor.copy()
	var f := st._mover_frame
	for b in bits_list:
		f += 1
		for i in st._mover_defs.size():
			var s := StageProps.mover_state(st._mover_defs[i], f)
			var mv: Dictionary = t.movers[i]
			mv["dx"] = float(s["x"]) - float(mv["x"])
			mv["dy"] = float(s["y"]) - float(mv["y"])
			mv["x"] = s["x"]
			mv["y"] = s["y"]
		t.step(b)
		if t.on_ground:
			for it in st._item_defs:
				if String(it["kind"]) == "flower" and absf(t.pos.x - it["feet"].x) < 0.5 and absf(t.pos.y - it["feet"].y) < 0.01:
					t.launch()
	return t


func _macro_bits(m: Dictionary, frames: int) -> Array:
	var out := []
	for k in frames:
		out.append(Reachability.macro_input(m, k))
	return out


## 문제 카드를 계획대로 끝낸다
func _resolve(st: StageRegion) -> void:
	var guard := 0
	while st.encounter != null and guard < 30:
		guard += 1
		var card := st.encounter
		var id := card.enemy_id
		var plan: Dictionary = _bot_plan.get(id, {"wrong": 0, "pass": false})
		if card.phase == "question":
			var n := int(_tries.get(id, 0))
			_tries[id] = n + 1
			var right := n >= int(plan["wrong"])
			card.answer_with(Oracle.right(card._p["q"]) if right else Oracle.wrong(card._p["q"]))
			_log.append([id, right, String(card.last.get("outcome", ""))])
		elif card.phase == "result":
			var outc := String(card.last.get("outcome", ""))
			if outc in ["friend", "helped_open"]:
				card.confirm()
			elif bool(plan["pass"]) and "pass" in card.last.get("choices", []):
				card.choose_pass()
			else:
				card.choose_retry()


func _live(st: StageRegion, bits: int) -> bool:
	_walk += 1
	st.player.step_once(bits)
	if st.encounter != null:
		_resolve(st)
		return false
	return st.result_panel == null


## 도달 검사로 길을 찾고, 다음 칸에 닿는 입력 묶음을 미리 해 보고 고른다. 흐림이를 만나면 풀고 다시 찾는다.
func _drive_to(st: StageRegion, target: Vector2i, budget: int) -> bool:
	var m := st.player.motor
	var macros := Reachability.macros(st.assist)
	var used := 0
	while used < budget:
		if st.result_panel != null:
			return true
		if not m.on_ground:
			used += 1
			if not _live(st, 0):
				continue
			continue
		var cur := Reachability.landing_cell(m)
		if cur == target:
			return true
		var r := Reachability.check(st.base_grid, cur, target, st.assist, 0)
		var nxt: Vector2i = target
		if r["ok"] and (r["path"] as Array).size() > 1:
			nxt = r["path"][1]
		var chosen: Array = []
		for mac in macros:
			var trial := m.copy()
			var res := Reachability.run_macro(trial, mac)
			if res["cell"] == null:
				continue
			var bl := _macro_bits(mac, int(res["frames"]))
			var t := _sim(st, bl)
			if t.on_ground and Reachability.landing_cell(t) == nxt:
				chosen = bl
				break
		if chosen.is_empty():
			# 칸 가운데 또는 다음 칸 쪽으로 한 걸음(문지기 벽이면 닿아서 만남)
			var tx := float(nxt.x) + 0.5
			if absf(m.pos.x - (float(cur.x) + 0.5)) > 0.15 and nxt.y != cur.y:
				tx = float(cur.x) + 0.5
			used += 1
			_live(st, PlatformerMotor.IN_RIGHT if m.pos.x < tx else PlatformerMotor.IN_LEFT)
			continue
		for b in chosen:
			used += 1
			if not _live(st, b):
				break
	return false


## 책 발판을 타고 왼쪽 위 선반(26~30열, 높이 6)에 오른다
func _ride_book(st: StageRegion) -> bool:
	var m := st.player.motor
	if not _drive_to(st, Vector2i(22, 2), 1500):
		return false
	for wait in 400:
		# 지금 뛰면 발판 위에 내려앉는지 미리 본다
		for k in range(4, 26):
			var bl := []
			for i in 70:
				bl.append(PlatformerMotor.IN_RIGHT | PlatformerMotor.IN_JUMP_HELD | (PlatformerMotor.IN_JUMP_PRESSED if i == 0 else 0) if i < k else 0)
			var t := _sim(st, bl)
			if t.riding == 0:
				for b in bl:
					_live(st, b)
				# 꼭대기까지 타고 올라가 오른쪽 선반으로
				for i in 300:
					if float(m.movers[0]["y"]) > 5.9:
						break
					_live(st, 0)
				for i in 200:
					if m.on_ground and m.pos.y > 5.9 and m.pos.x > 30.4:
						return true
					_live(st, PlatformerMotor.IN_RIGHT if m.pos.y > 5.9 or m.riding == 0 else 0)
				return m.pos.y > 5.9
		_live(st, 0)
	return false


## 흐림이를 일부러 만난다(뛰어넘을 수도 있으므로). 옆 칸까지 간 뒤 그쪽으로 걷는다.
func _meet(st: StageRegion, col: int) -> void:
	var e := _enemy_at(st, col)
	if e == null:
		return
	var m := st.player.motor
	var side := 2 if m.pos.x > e.feet.x else -2
	_drive_to(st, Vector2i(col + side, roundi(e.feet.y)), 2000)
	var dir := PlatformerMotor.IN_LEFT if side > 0 else PlatformerMotor.IN_RIGHT
	for i in 120:
		if String(Adventure.run.enemies[e.enemy_id]["status"]) != EncounterRules.ACTIVE:
			return
		_live(st, dir)


func _play_through(detour: bool) -> Dictionary:
	_tries.clear()
	_log.clear()
	_walk = 0
	var st := await _enter()
	var goal := Vector2i(floori(st.goal_feet.x), roundi(st.goal_feet.y))
	var rode := false
	_meet(st, 7)
	if detour:
		rode = _ride_book(st)
	_meet(st, 28)
	_meet(st, 65)
	var reached := _drive_to(st, goal, 6000)
	if st.result_panel == null:
		# 마지막 몇 걸음
		for i in 120:
			if not _live(st, PlatformerMotor.IN_RIGHT if st.player.motor.pos.x < st.goal_feet.x else PlatformerMotor.IN_LEFT):
				break
	return {"st": st, "rode": rode, "reached": reached, "run": Adventure.run}


func test_11_bot_all_right() -> void:
	_bot_plan = {}
	var r: Dictionary = await _play_through(true)
	var st: StageRegion = r["st"]
	var run: AdventureRun = r["run"]
	ok(bool(r["rode"]), "봇이 책 발판으로 선반에 오름")
	ok(st.result_panel != null, "봇이 큰 등불까지 감")
	if st.result_panel == null:
		fail("멈춘 곳 %s, 기록 %s" % [str(st.player.motor.pos), str(_log)])
		return
	var sc := run.score()
	eq(run.friends(), 4, "흐림이 4 모두 반짝이")
	eq(_log.size(), 4, "문제 4개 풀이(모두 맞힘)")
	ok(run.shards_got() >= StageScore.need(run.shards_total()), "빛 조각 %d/%d (필요 %d)" % [run.shards_got(), run.shards_total(), StageScore.need(run.shards_total())])
	eq(int(sc["stars"]), 3, "별 3개")
	eq(run.hearts, 3, "다치지 않음")
	print("    봇(다 맞힘): 걸음 %d(%.1f초), 빛 조각 %d/%d, 반짝이 %d, 별 %d" % [_walk, _walk / 60.0, run.shards_got(), run.shards_total(), run.friends(), int(sc["stars"])])
	var stars: Label = st.result_panel.find_child("Stars", true, false)
	ok(stars != null and stars.text == UiTheme.stars_text(3), "결과 창 별 3개")
	st.result_panel._choose("town")
	await _frames(2)
	await _wait_idle()
	ok(main.regions.current is not StageRegion, "마을로")
	ok(not Adventure.has_run(), "판 끝")


func test_12_bot_wrong_pass_and_gate_help() -> void:
	var st0 := await _enter()
	var first := _enemy_at(st0, 7).enemy_id
	var gate := _enemy_at(st0, 54).enemy_id
	_bot_plan = {first: {"wrong": 1, "pass": true}, gate: {"wrong": 4, "pass": false}}
	var coins0 := Game.coins()
	var r: Dictionary = await _play_through(false)
	var st: StageRegion = r["st"]
	var run: AdventureRun = r["run"]
	ok(st.result_panel != null, "틀려도 큰 등불까지 감")
	if st.result_panel == null:
		fail("멈춘 곳 %s, 기록 %s" % [str(st.player.motor.pos), str(_log)])
		return
	eq(String(run.enemies[first]["status"]), EncounterRules.PASSED, "첫 흐림이는 지나감")
	ok(EncounterRules.is_friend(run.enemies[gate]), "문지기는 미미 도움으로 열림")
	eq(run.friends(), 3, "반짝이 3")
	eq(run.hearts, 3, "틀려도 하트 그대로")
	var sc := run.score()
	ok(bool(sc["goal"]) and not bool(sc["friends"]), "별 ① 있고 ③ 없음")
	print("    봇(틀리고 지나감): 걸음 %d, 풀이 %d번, 빛 조각 %d/%d, 반짝이 %d, 별 %d" % [_walk, _log.size(), run.shards_got(), run.shards_total(), run.friends(), int(sc["stars"])])
	ok(Game.coins() > coins0, "맞힌 문제만큼 코인")
	var helped := 0
	for e in _log:
		if e[2] == "helped_open":
			helped += 1
	eq(helped, 1, "문지기 도움 1번")
	st.result_panel._choose("town")
	await _frames(2)
	await _wait_idle()


func test_13_debug_launch_option() -> void:
	await _wait_idle()
	if main.regions.current is StageRegion:
		main.regions.switch_to("town", "", true)
		await _frames(2)
	ok(not main.adv_a2_on_enter, "시험 실행에서는 꺼져 있음")
	main.adv_a2_on_enter = true
	Settings.reduce_motion = true
	main.enter_town()
	for i in 60:
		if not main.regions.busy and main.regions.current_id() == AdvA2Stage.ID:
			break
		await _frames(1)
	eq(main.regions.current_id(), AdvA2Stage.ID, "켜면 마을에 들어오자마자 A2 스테이지로")
	ok(not main.adv_a2_on_enter, "한 번만")
	ok(Adventure.has_run(), "새 판이 열림")
	main.regions.switch_to("town", "", true)
	await _frames(3)
	Settings.reduce_motion = false
	eq(main.regions.current_id(), "town", "마을로 돌아옴")
	ok(main.hud.visible, "HUD 보임")
