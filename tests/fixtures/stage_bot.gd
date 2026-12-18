extends RefCounted
## 모험 스테이지 봇(A5). A2 봇(test_adventure_a2_stage.gd)과 같은 방법을 어느 콘텐츠 스테이지에나 쓰도록 묶었다.
## 도달 검사로 길을 찾고(길을 벗어날 때만 다시 찾음), 다음 칸에 닿는 입력 묶음을 스테이지와 똑같이 미리 해 보고 고른다.
## 흐림이를 만나면 plan대로 풀고(answer_oracle), 흐림이를 열 차례로 모두 만난 뒤 큰 등불로 간다.

const Oracle := preload("res://tests/fixtures/answer_oracle.gd")

var st: StageRegion
var plan := {}          # enemy_id → {"wrong": n, "pass": bool}
var tries := {}
var log: Array = []
var walk := 0
var replans := 0
var double_jump := false   # 길 찾기에 두 번 뛰기 묶음을 쓸지(도감 카드 길)
var climb := false         # 덩굴 오르기를 길로 칠지(도감 카드 길)
var _path: Array = []
var _steer_x := -1.0       # 통통 꽃에 내려앉은 뒤 공중에서 갈 쪽(열 가운데). 내려앉으면 지운다.
var _path_target := Vector2i(-999, -999)


func _init(stage: StageRegion) -> void:
	st = stage


func cell(col: int, row: int) -> Vector2i:
	var f := st.grid.cell_to_feet(col, row)
	return Vector2i(floori(f.x), roundi(f.y))


## 입력 묶음을 미리 해 보고 nxt 칸에 내려앉는 걸음 수를 돌려준다(없으면 -1). 통통 꽃처럼 내려앉자마자
## 다시 튀어 오르는 칸은 끝 모습으로 볼 수 없으므로, 처음 내려앉은 걸음에서 끊는다.
func landing_frames(bits_list: Array, nxt: Vector2i) -> int:
	var n := bits_list.size()
	for k in range(1, n + 1):
		var t := sim(bits_list.slice(0, k), false)
		if t.on_ground:
			var c := Reachability.landing_cell(t)
			if c == nxt:
				return k
	return -1


## 스테이지와 똑같이(책 발판·통통 꽃) 걸음을 미리 해 본다. 저울 접시는 그 자리에 있다고 본다.
func sim(bits_list: Array, flowers: bool = true) -> PlatformerMotor:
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
		if t.on_ground and flowers:
			for it in st._item_defs:
				if String(it["kind"]) == "flower" and absf(t.pos.x - it["feet"].x) < 0.5 and absf(t.pos.y - it["feet"].y) < 0.01:
					t.launch()
	return t


func macro_bits(m: Dictionary, frames: int) -> Array:
	var out := []
	for k in frames:
		out.append(Reachability.macro_input(m, k))
	return out


## 문제 카드를 계획대로 끝낸다
func resolve() -> void:
	var guard := 0
	while st.encounter != null and guard < 30:
		guard += 1
		var card := st.encounter
		var id := card.enemy_id
		var p: Dictionary = plan.get(id, {"wrong": 0, "pass": false})
		if card.phase == "question":
			var n := int(tries.get(id, 0))
			tries[id] = n + 1
			var right := n >= int(p["wrong"])
			card.answer_with(Oracle.right(card._p["q"]) if right else Oracle.wrong(card._p["q"]))
			log.append([id, right, String(card.last.get("outcome", ""))])
		elif card.phase == "result":
			var outc := String(card.last.get("outcome", ""))
			if outc in ["friend", "helped_open"]:
				card.confirm()
			elif bool(p["pass"]) and "pass" in card.last.get("choices", []):
				card.choose_pass()
			else:
				card.choose_retry()


func live(bits: int) -> bool:
	walk += 1
	st.player.step_once(bits)
	if st.encounter != null:
		resolve()
		return false
	return st.result_panel == null


## 다음에 갈 칸. 지금 칸이 찾아 둔 길 위에 있으면 그 다음 칸, 아니면 길을 다시 찾는다.
func _next_cell(cur: Vector2i, target: Vector2i) -> Vector2i:
	var i := _path.find(cur)
	if _path_target != target or i < 0 or i + 1 >= _path.size():
		replans += 1
		var r := Reachability.check(st.base_grid, cur, target, st.assist, 0, double_jump, climb)
		_path = r["path"] if r["ok"] else []
		_path_target = target
		i = _path.find(cur)
	if i >= 0 and i + 1 < _path.size():
		return _path[i + 1]
	return target


func drive_to(target: Vector2i, budget: int) -> bool:
	var m := st.player.motor
	var macros := Reachability.macros(st.assist, double_jump)
	var used := 0
	while used < budget:
		if st.result_panel != null:
			return true
		if not m.on_ground:
			used += 1
			if _steer_x >= 0.0 and absf(m.pos.x - _steer_x) > 0.2:
				live(PlatformerMotor.IN_RIGHT if m.pos.x < _steer_x else PlatformerMotor.IN_LEFT)
			else:
				live(0)
			continue
		var cur := Reachability.landing_cell(m)
		if not _has_flower(cur):
			_steer_x = -1.0
		if cur == target:
			return true
		var nxt := _next_cell(cur, target)
		var chosen: Array = []
		for mac in macros:
			var trial := m.copy()
			var res := Reachability.run_macro(trial, mac)
			if res["cell"] == null:
				continue
			var bl := macro_bits(mac, int(res["frames"]))
			var t := sim(bl)
			if t.on_ground and Reachability.landing_cell(t) == nxt:
				chosen = bl
				break
		if chosen.is_empty() and _has_flower(nxt):
			for mac in macros:
				var trial := m.copy()
				var res := Reachability.run_macro(trial, mac)
				if res["cell"] == null:
					continue
				var bl := macro_bits(mac, int(res["frames"]))
				var k := landing_frames(bl, nxt)
				if k > 0:
					chosen = bl.slice(0, k)
					var i := _path.find(nxt)
					var after: Vector2i = _path[i + 1] if i >= 0 and i + 1 < _path.size() else target
					_steer_x = float(after.x) + 0.5
					break
		if chosen.is_empty():
			# 칸 가운데 또는 다음 칸 쪽으로 한 걸음(문지기 벽이면 닿아서 만남)
			var tx := float(nxt.x) + 0.5
			# 위로 뛸 때만 칸 가운데에 먼저 선다(내려가거나 같은 높이면 그대로 걸어간다: 저울 접시처럼
			# 도달 검사에 없는 발판이 뛰는 길을 막으면 걸어서 내려가야 한다)
			if absf(m.pos.x - (float(cur.x) + 0.5)) > 0.15 and nxt.y > cur.y:
				tx = float(cur.x) + 0.5
			used += 1
			live(PlatformerMotor.IN_RIGHT if m.pos.x < tx else PlatformerMotor.IN_LEFT)
			continue
		for b in chosen:
			used += 1
			if not live(b):
				break
	return false


func _has_flower(c: Vector2i) -> bool:
	for it in st._item_defs:
		if String(it["kind"]) == "flower" and floori(it["feet"].x) == c.x and roundi(it["feet"].y) == c.y:
			return true
	return false


func enemies_by_col() -> Array:
	var es: Array = st.enemies.values()
	es.sort_custom(func(a, b): return int(a.get_meta("col")) < int(b.get_meta("col")))
	return es


## 흐림이를 일부러 만난다(뛰어넘을 수도 있으므로). 옆 땅 칸까지 간 뒤 그쪽으로 걷는다.
func meet(e: AdvEnemy) -> bool:
	if String(Adventure.run.enemies[e.enemy_id]["status"]) != EncounterRules.ACTIVE:
		return true
	var m := st.player.motor
	var col := int(e.get_meta("col"))
	var row := int(e.get_meta("row"))
	var dirs := [-2, -1] if m.pos.x <= e.feet.x else [2, 1]
	var side: int = dirs[0]
	for d in dirs:
		var gy := st.grid.height - 1 - (row + 1)
		if st.base_grid.tile_at(col + d, gy) == StageGrid.SOLID:
			side = d
			break
	drive_to(cell(col + side, row), 3000)
	var dir := PlatformerMotor.IN_RIGHT if side < 0 else PlatformerMotor.IN_LEFT
	for i in 160:
		if String(Adventure.run.enemies[e.enemy_id]["status"]) != EncounterRules.ACTIVE:
			return true
		live(dir)
	return String(Adventure.run.enemies[e.enemy_id]["status"]) != EncounterRules.ACTIVE


## 흐림이를 열 차례로 모두 만나고 큰 등불까지. 돌려주는 값: 큰 등불에 닿았는지
func play() -> bool:
	for e in enemies_by_col():
		meet(e)
		if st.result_panel != null:
			return true
	var goal := Vector2i(floori(st.goal_feet.x), roundi(st.goal_feet.y))
	drive_to(goal, 8000)
	if st.result_panel == null:
		for i in 160:
			if not live(PlatformerMotor.IN_RIGHT if st.player.motor.pos.x < st.goal_feet.x else PlatformerMotor.IN_LEFT):
				break
	return st.result_panel != null
