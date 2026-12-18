class_name Reachability
extends RefCounted
## 스테이지 도달 검사 (T-A1-06, docs/adventure/05 §3).
## 게임과 같은 PlatformerMotor로, 서 있는 칸마다 정해진 입력 묶음(걷기·제자리 점프·달리며 짧게/길게 점프)을
## 돌려 착지한 칸을 잇고, 시작 칸에서 목표 칸까지 길이 있는지 본다(너비 우선 탐색).
## 칸 가운데에서만 출발하므로 실제보다 보수적이다(칸 끝에서만 되는 점프는 길로 치지 않는다).
## 가시덤불에 닿거나 낭떠러지에 빠지는 착지는 길로 치지 않는다.

const MAX_FRAMES := 240
## 두 번째 점프를 누르는 걸음(구름 장화). 첫 점프 꼭대기 앞뒤.
const DOUBLE_PRESS := [12, 18, 24]


## 입력 묶음 목록: {name, dir(-1/0/1), jump(bool), hold(점프 버튼 누르는 걸음), move(방향키 누르는 걸음, -1=끝까지)}
## double_jump(A4, 구름 장화)이면 공중에서 한 번 더 누르는 묶음도 더한다: jump2(두 번째 누르는 걸음).
static func macros(assist: bool, double_jump: bool = false) -> Array:
	var walk := ceili(60.0 / (PlatformerMotor.RUN_SPEED * (PlatformerMotor.ASSIST_SPEED_RATE if assist else 1.0)))
	var out: Array = [
		{"name": "walk_l", "dir": -1, "jump": false, "hold": 0, "move": walk},
		{"name": "walk_r", "dir": 1, "jump": false, "hold": 0, "move": walk},
		{"name": "jump_up", "dir": 0, "jump": true, "hold": 30, "move": 0},
		{"name": "hop_up", "dir": 0, "jump": true, "hold": 3, "move": 0},
	]
	for d in [-1, 1]:
		for hold in [30, 6]:
			for move in [-1, 24, 10]:
				out.append({"name": "jump_%s_h%d_m%d" % ["l" if d < 0 else "r", hold, move],
					"dir": d, "jump": true, "hold": hold, "move": move})
	if double_jump:
		for d in [-1, 0, 1]:
			for j2 in DOUBLE_PRESS:
				for move in [-1, 24]:
					if d == 0 and move != -1:
						continue
					out.append({"name": "djump_%d_j%d_m%d" % [d, j2, move], "dir": d, "jump": true,
						"hold": j2 + 30, "move": move, "jump2": j2})
	return out


## 입력 묶음의 k번째 걸음 입력 비트
static func macro_input(m: Dictionary, k: int) -> int:
	var b := 0
	var move := int(m["move"])
	if move < 0 or k < move:
		if int(m["dir"]) < 0:
			b |= PlatformerMotor.IN_LEFT
		elif int(m["dir"]) > 0:
			b |= PlatformerMotor.IN_RIGHT
	if m["jump"]:
		if k < int(m["hold"]):
			b |= PlatformerMotor.IN_JUMP_HELD
		if k == 0 or k == int(m.get("jump2", -1)):
			b |= PlatformerMotor.IN_JUMP_PRESSED
		# 두 번째 누름 바로 앞 한 걸음은 손을 뗀다(새로 누른 것으로 보이게).
		if m.has("jump2") and k == int(m["jump2"]) - 1:
			b &= ~PlatformerMotor.IN_JUMP_HELD
	return b


## 서 있을 수 있는 칸(모터 좌표: 발이 y=cy에 닿는 칸). 아래가 밟을 수 있고, 몸 높이만큼 비어 있다.
static func standable_cells(grid: StageGrid) -> Array:
	var out: Array = []
	for cx in grid.width:
		for cy in range(1, grid.height + 1):
			if grid.is_standable_top(cx, cy - 1) and not _blocked(grid, cx, cy) and not _blocked(grid, cx, cy + 1):
				out.append(Vector2i(cx, cy))
	return out


static func _blocked(grid: StageGrid, cx: int, cy: int) -> bool:
	return StageGrid.is_block_kind(grid.tile_at(cx, cy))


## 한 칸 가운데에서 입력 묶음 하나를 돌린다. 착지한 칸(Vector2i), 실패면 null.
static func simulate(grid: StageGrid, cell: Vector2i, m: Dictionary, assist: bool, double_jump: bool = false, climb: bool = false):
	var motor := PlatformerMotor.new(grid, Vector2(cell.x + 0.5, cell.y))
	motor.assist = assist
	motor.double_jump = double_jump
	motor.can_climb = climb
	if not motor.on_ground:
		return null
	return run_macro(motor, m)["cell"]


## 지금 모터 상태에서 입력 묶음 하나를 돌린다(모터를 바꾼다).
## 돌려주는 값: {cell: 착지 칸(Vector2i) 또는 null, frames: 쓴 걸음 수}
static func run_macro(motor: PlatformerMotor, m: Dictionary) -> Dictionary:
	var had_air := false
	var move := int(m["move"])
	for k in MAX_FRAMES:
		motor.step(macro_input(m, k))
		for ev in motor.events:
			if ev == "pit" or ev == "bubble" or ev == "thorn":
				return {"cell": null, "frames": k + 1}
		if not motor.on_ground:
			had_air = true
			continue
		var input_done := move >= 0 and k + 1 >= move and k + 1 >= int(m["hold"])
		if had_air or (not m["jump"] and input_done) or (m["jump"] and k >= 2 and input_done):
			return {"cell": landing_cell(motor), "frames": k + 1}
	return {"cell": null, "frames": MAX_FRAMES}


## 서 있는 모터의 칸. 몸이 두 칸에 걸쳐 있으면 실제로 밟고 있는 칸(가운데 칸을 먼저)으로 본다.
static func landing_cell(motor: PlatformerMotor) -> Vector2i:
	var y := roundi(motor.pos.y)
	var g := motor.grid
	for x in [motor.pos.x, motor.pos.x + PlatformerMotor.HALF_W - PlatformerMotor.EPS,
			motor.pos.x - PlatformerMotor.HALF_W + PlatformerMotor.EPS]:
		var c := floori(x)
		if g.is_standable_top(c, y - 1):
			return Vector2i(c, y)
	return Vector2i(floori(motor.pos.x), y)


## 시작 칸에서 목표 칸까지 길이 있는지. goal_reach: 목표 칸에서 가로로 이만큼 떨어진 칸까지 도착으로 본다.
## 돌려주는 값: {ok, visited, path:[Vector2i...], edges}
## double_jump: 구름 장화를 신었을 때(A4). climb: 덩굴 장갑을 꼈을 때(A5).
## 숨은 발판(등불 랜턴)은 지도에서 켜 두고(StageGrid.reveal_hidden) 부른다.
## 무너지는 구름 발판은 늘 있는 것으로 본다(1초 안에 지나가면 된다). 데이터 벨트·바람 구멍은 모터가 그대로 계산한다.
static func check(grid: StageGrid, start: Vector2i, goal: Vector2i, assist: bool = false, goal_reach: int = 1, double_jump: bool = false, climb: bool = false) -> Dictionary:
	var ms := macros(assist, double_jump)
	var parent := {start: start}
	var queue: Array = [start]
	var edges := 0
	var found = null
	while not queue.is_empty():
		var cur: Vector2i = queue.pop_front()
		if cur.y == goal.y and absi(cur.x - goal.x) <= goal_reach:
			found = cur
			break
		for m in ms:
			var land = simulate(grid, cur, m, assist, double_jump, climb)
			if land == null or parent.has(land):
				continue
			edges += 1
			parent[land] = cur
			queue.append(land)
	var path: Array = []
	if found != null:
		var c: Vector2i = found
		path.append(c)
		while c != start:
			c = parent[c]
			path.push_front(c)
	return {"ok": found != null, "visited": parent.size(), "path": path, "edges": edges}
