class_name PlatformerMotor
extends RefCounted
## 모험 모드 달리기·점프 모터 (T-A1-02, ADR-016, docs/adventure/02 §3).
## 칸 세계 위의 상자(폭 0.7칸, 높이 1.4칸)를 고정 60Hz로 움직인다. 같은 입력이면 늘 같은 결과다.
## 좌표: x 오른쪽 +, y 위 +, 단위 칸. pos는 발바닥 가운데.
## 노드는 이 결과를 그리기만 한다. 순수 규칙이라 장면 트리·자동 로드·파일을 쓰지 않는다.

const HZ := 60
const DT := 1.0 / 60.0
const RUN_SPEED := 5.0           # 칸/초
const ASSIST_SPEED_RATE := 0.8   # 도움 모드 이동 속도 80% (docs/adventure/01 §10)
const GRAVITY := 30.0            # 칸/초²
const JUMP_SPEED := 11.0         # 칸/초 → 최고 2.02칸
const JUMP_CUT := 0.5            # 점프 버튼을 일찍 떼면 위로 가는 속도를 반으로
const MAX_FALL := 15.0           # 칸/초
const DOUBLE_JUMP_SPEED := 9.0   # 구름 장화(A5 도구). 기본은 꺼짐
const BOUNCE_SPEED := 15.0       # 통통 꽃(A2) → 최고 3.75칸
const COYOTE_FRAMES := 6         # 0.10초: 발판 끝을 지나 6걸음 안에 누르면 점프
const BUFFER_FRAMES := 7         # 0.12초(7.2걸음): 땅에 닿기 7걸음 전까지 누른 것도 인정
const HALF_W := 0.35
const BODY_H := 1.4
const PIT_DEPTH := 2.0           # 지도 아래로 이만큼 떨어지면 낭떠러지
const EPS := 0.001
## A5 장치(docs/adventure/01 §6)
const BELT_SPEED := 2.0          # 데이터 벨트가 미는 빠르기(칸/초)
const ASSIST_BELT_RATE := 0.7    # 도움 모드에서는 70%
const WIND_LIFT := 30.0          # 바람 구멍 안: 중력 대신 위로 밀어 올림(칸/초²)
const WIND_MAX := 9.0            # 바람으로 오르는 가장 빠른 속도 → 바람 끝에서 1.35칸 더 오름
const CLIMB_SPEED := 4.0         # 덩굴 장갑으로 덩굴 벽을 오르는 빠르기(칸/초)

## 입력 비트(녹화 파일도 이 값을 쓴다)
const IN_LEFT := 1
const IN_RIGHT := 2
const IN_JUMP_HELD := 4
const IN_JUMP_PRESSED := 8

var grid: StageGrid
var pos := Vector2.ZERO
var vel := Vector2.ZERO
var on_ground := false
var facing := 1
## 도움 모드: 이동 80%, 낭떠러지에 빠지면 거품에 싸여 돌아옴(하트를 잃지 않음, 하트는 A2)
var assist := false
## 2단 점프 능력(구름 장화). A1에서는 시험에서만 켠다
var double_jump := false
## 덩굴 벽 오르기 능력(덩굴 장갑, A5)
var can_climb := false
## 지금 덩굴을 오르는 중(그리기용)
var climbing := false
## 마지막으로 안전하게 서 있던 자리(낭떠러지에서 돌아올 곳)
var last_safe := Vector2.ZERO
var frame := 0
## 이번 걸음에 일어난 일: "jump", "double_jump", "land", "bump", "pit", "bubble", "thorn", "bounce", "climb"(A5), "wind"(A5)
var events: Array = []
## 움직이는 발판(책 발판, A2). 위에서만 밟힌다. [{x: 왼쪽, y: 윗면, w: 폭, dx, dy: 이번 걸음에 움직인 양}]
## 발판을 옮기는 쪽(지역 노드)이 step 전에 x·y·dx·dy를 고친다. 비어 있으면 A1과 똑같이 움직인다.
var movers: Array = []
## 지금 올라탄 움직이는 발판 번호(-1이면 없음)
var riding := -1

var _air_frames := 0        # 땅에서 떨어진 채로 시작한 걸음 수(0이면 땅에서 시작)
var _press_age := 1000      # 점프를 누른 뒤 지난 걸음 수
var _jumped := false        # 이번 공중 상태가 점프로 시작했는지(코요테 점프 막기)
var _can_cut := false       # 짧은 점프로 줄일 수 있는 상승인지
var _air_jumps := 0


func _init(g: StageGrid = null, start: Vector2 = Vector2.ZERO) -> void:
	grid = g
	pos = start
	last_safe = start
	if grid != null:
		on_ground = _ground_below()
	if not on_ground:
		_air_frames = COYOTE_FRAMES + 1   # 공중에서 시작하면 코요테 점프 없음


func run_speed() -> float:
	return RUN_SPEED * (ASSIST_SPEED_RATE if assist else 1.0)


## 키 상태로 입력 비트를 만든다. jump_pressed는 이번 걸음에 새로 눌렀을 때만 참.
static func bits(left: bool, right: bool, jump_pressed: bool, jump_held: bool) -> int:
	var b := 0
	if left:
		b |= IN_LEFT
	if right:
		b |= IN_RIGHT
	if jump_held or jump_pressed:
		b |= IN_JUMP_HELD
	if jump_pressed:
		b |= IN_JUMP_PRESSED
	return b


## 한 걸음(1/60초) 진행한다.
func step(input: int) -> void:
	events.clear()
	frame += 1
	# 0) 올라탄 발판이 움직인 만큼 함께 움직인다
	if riding >= 0 and riding < movers.size() and on_ground:
		var mv: Dictionary = movers[riding]
		pos.y = float(mv["y"])
		_move_x(float(mv.get("dx", 0.0)))
	# 1) 시간 세기
	if on_ground:
		_air_frames = 0
		_jumped = false
		_air_jumps = 1 if double_jump else 0
	else:
		_air_frames += 1
	if input & IN_JUMP_PRESSED:
		_press_age = 0
	else:
		_press_age += 1
	# 2) 좌우
	var dir := 0
	if input & IN_LEFT:
		dir -= 1
	if input & IN_RIGHT:
		dir += 1
	vel.x = dir * run_speed()
	if dir != 0:
		facing = dir
	# 데이터 벨트(A5): 벨트 위에 서 있으면 걸음과 따로 민다
	var push := _belt_push() if on_ground else 0.0
	# 덩굴 벽(A5): 장갑이 있고 덩굴 쪽으로 밀면 오른다
	var was_climbing := climbing
	climbing = can_climb and dir != 0 and _vine_beside(dir)
	if climbing and not was_climbing:
		events.append("climb")
	# 3) 점프(땅·코요테·미리 누르기), 2단 점프
	var grounded_jump := on_ground or (not _jumped and _air_frames <= COYOTE_FRAMES)
	if _press_age <= BUFFER_FRAMES and grounded_jump:
		vel.y = JUMP_SPEED
		_after_jump("jump")
	elif (input & IN_JUMP_PRESSED) and not on_ground and _air_jumps > 0:
		_air_jumps -= 1
		vel.y = DOUBLE_JUMP_SPEED
		_after_jump("double_jump")
	# 4) 짧은 점프: 오르는 중에 버튼을 떼면 한 번만 반으로
	if _can_cut and vel.y > 0.0 and not (input & IN_JUMP_HELD):
		vel.y *= JUMP_CUT
		_can_cut = false
	# 5) 움직이기(가로 먼저, 세로 다음). 세로는 등가속도 공식으로 정확히(걸음 수와 무관한 궤적)
	_move_x(vel.x * DT + push * DT)
	var dy := 0.0
	if climbing:
		vel.y = CLIMB_SPEED
		_can_cut = false
		dy = vel.y * DT
	elif _in_wind():
		# 바람 구멍: 중력 대신 위로. 너무 빨라지지 않게 막는다.
		events.append("wind")
		_can_cut = false
		dy = vel.y * DT + 0.5 * WIND_LIFT * DT * DT
		vel.y += WIND_LIFT * DT
		if vel.y > WIND_MAX:
			vel.y = WIND_MAX
			dy = minf(dy, WIND_MAX * DT)
	else:
		dy = vel.y * DT - 0.5 * GRAVITY * DT * DT
		vel.y -= GRAVITY * DT
		if vel.y < -MAX_FALL:
			vel.y = -MAX_FALL
			dy = maxf(dy, -MAX_FALL * DT)
	var was_ground := on_ground
	_move_y(dy)
	on_ground = _ground_below() and vel.y <= 0.0
	if on_ground:
		vel.y = 0.0
		_can_cut = false
		if not was_ground:
			events.append("land")
		_remember_safe()
	if _touching_thorn():
		events.append("thorn")
	# 6) 낭떠러지
	if pos.y < -PIT_DEPTH:
		events.append("bubble" if assist else "pit")
		respawn(last_safe)


func _after_jump(ev: String) -> void:
	on_ground = false
	_jumped = true
	_can_cut = true
	_press_age = 1000
	_air_frames = COYOTE_FRAMES + 1
	events.append(ev)


## 통통 꽃처럼 위로 튀어 오르게 한다(짧은 점프로 줄일 수 없음)
func launch(speed: float = BOUNCE_SPEED) -> void:
	vel.y = speed
	on_ground = false
	_jumped = true
	_can_cut = false
	_press_age = 1000
	_air_frames = COYOTE_FRAMES + 1
	riding = -1
	events.append("bounce")


func _over_mover(mv: Dictionary, x: float) -> bool:
	var left := float(mv["x"])
	return x + HALF_W - EPS > left and x - HALF_W + EPS < left + float(mv["w"])


## 자리를 옮기고 멈춘다(낭떠러지·다시 시작)
func respawn(p: Vector2) -> void:
	pos = p
	vel = Vector2.ZERO
	riding = -1
	_can_cut = false
	_jumped = false
	_press_age = 1000
	on_ground = _ground_below()
	_air_frames = 0 if on_ground else COYOTE_FRAMES + 1


func _cols(x: float) -> Vector2i:
	return Vector2i(floori(x - HALF_W + EPS), floori(x + HALF_W - EPS))


func _rows(y: float) -> Vector2i:
	return Vector2i(floori(y + EPS), floori(y + BODY_H - EPS))


func _move_x(dx: float) -> void:
	if dx == 0.0:
		return
	var nx := pos.x + dx
	var rows := _rows(pos.y)
	var c := floori(nx + HALF_W - EPS) if dx > 0.0 else floori(nx - HALF_W + EPS)
	for r in range(rows.x, rows.y + 1):
		if _blocks(c, r):
			nx = (c - HALF_W) if dx > 0.0 else (c + 1 + HALF_W)
			vel.x = 0.0
			events.append("bump")
			break
	pos.x = nx


func _move_y(dy: float) -> void:
	var ny := pos.y + dy
	var cols := _cols(pos.x)
	if dy < 0.0:
		var r := floori(ny)
		var top := float(r + 1)
		if ny < top and pos.y >= top - EPS:
			for c in range(cols.x, cols.y + 1):
				if StageGrid.is_top_kind(grid.tile_at(c, r)):
					ny = top
					vel.y = 0.0
					break
		for i in movers.size():
			var mv: Dictionary = movers[i]
			var mtop := float(mv["y"])
			# 걸음 전에 윗면 위(발판이 올라왔다면 그만큼 아래까지)에 있었고 이번에 윗면을 지나 내려가면 착지
			if ny <= mtop and pos.y >= mtop - EPS - maxf(0.0, float(mv.get("dy", 0.0))) and _over_mover(mv, pos.x):
				if mtop > ny:
					ny = mtop
				vel.y = 0.0
	elif dy > 0.0:
		var r := floori(ny + BODY_H - EPS)
		for c in range(cols.x, cols.y + 1):
			if _blocks(c, r):
				ny = r - BODY_H
				vel.y = 0.0
				_can_cut = false
				events.append("bump")
				break
	pos.y = ny


## 몸을 막는 칸(얇은 발판은 위에서만 밟히므로 막지 않는다). 가시덤불은 단단한 땅처럼 막고 닿으면 아프다.
func _blocks(c: int, r: int) -> bool:
	return StageGrid.is_block_kind(grid.tile_at(c, r))


## 발밑 가운데 칸이 데이터 벨트면 미는 빠르기(칸/초, 왼쪽 -)
func _belt_push() -> float:
	var t := grid.tile_at(floori(pos.x), int(roundf(pos.y)) - 1)
	var rate := ASSIST_BELT_RATE if assist else 1.0
	if t == StageGrid.BELT_L:
		return -BELT_SPEED * rate
	if t == StageGrid.BELT_R:
		return BELT_SPEED * rate
	return 0.0


## 몸 옆(dir 쪽) 바로 붙은 열에 덩굴 벽이 있는지
func _vine_beside(dir: int) -> bool:
	var c := floori(pos.x + HALF_W + 0.02) if dir > 0 else floori(pos.x - HALF_W - 0.02)
	var rows := _rows(pos.y)
	for r in range(rows.x, rows.y + 1):
		if grid.tile_at(c, r) == StageGrid.VINE:
			return true
	return false


## 몸이 바람 구멍 칸에 걸쳐 있는지
func _in_wind() -> bool:
	var cols := _cols(pos.x)
	var rows := _rows(pos.y)
	for c in range(cols.x, cols.y + 1):
		for r in range(rows.x, rows.y + 1):
			if grid.is_wind(c, r):
				return true
	return false


## 발이 칸 윗면(또는 움직이는 발판 윗면)에 정확히 놓여 있는지
func _ground_below() -> bool:
	riding = -1
	for i in movers.size():
		var mv: Dictionary = movers[i]
		if absf(pos.y - float(mv["y"])) <= 0.0005 and _over_mover(mv, pos.x):
			pos.y = float(mv["y"])
			riding = i
			return true
	var fy := roundf(pos.y)
	if absf(pos.y - fy) > 0.0005:
		return false
	var r := int(fy) - 1
	var cols := _cols(pos.x)
	for c in range(cols.x, cols.y + 1):
		if StageGrid.is_top_kind(grid.tile_at(c, r)):
			pos.y = fy
			return true
	return false


## 발밑 가운데 칸이 안전한 땅이면 그 칸 가운데를 돌아올 자리로 기억한다.
func _remember_safe() -> void:
	var c := floori(pos.x)
	var r := int(roundf(pos.y)) - 1
	var t := grid.tile_at(c, r)
	# 무너지는 구름·가시덤불·바람 속은 돌아올 자리로 삼지 않는다
	var safe := StageGrid.is_top_kind(t) and t != StageGrid.THORN and t != StageGrid.CLOUD
	if safe and not grid.is_solid(c, r + 1) and not grid.is_solid(c, r + 2) and not grid.is_wind(c, r + 1):
		last_safe = Vector2(c + 0.5, r + 1)


func _touching_thorn() -> bool:
	var cols := Vector2i(floori(pos.x - HALF_W - EPS), floori(pos.x + HALF_W + EPS))
	var rows := Vector2i(floori(pos.y - EPS), floori(pos.y + BODY_H + EPS))
	for c in range(cols.x, cols.y + 1):
		for r in range(rows.x, rows.y + 1):
			if grid.is_hazard(c, r):
				# 대각선 모서리만 스친 것은 빼고, 면이 맞닿은 것만 센다
				var ox := minf(pos.x + HALF_W, c + 1.0) - maxf(pos.x - HALF_W, float(c))
				var oy := minf(pos.y + BODY_H, r + 1.0) - maxf(pos.y, float(r))
				if ox > -EPS * 2.0 and oy > -EPS * 2.0 and (ox > EPS or oy > EPS):
					return true
	return false


## 같은 상태의 복사본(도달 검사·봇이 "해 보기"에 쓴다)
func copy() -> PlatformerMotor:
	var m := PlatformerMotor.new()
	m.grid = grid
	m.pos = pos
	m.vel = vel
	m.on_ground = on_ground
	m.facing = facing
	m.assist = assist
	m.double_jump = double_jump
	m.can_climb = can_climb
	m.climbing = climbing
	m.last_safe = last_safe
	m.movers = movers.duplicate(true)
	m.riding = riding
	m.frame = frame
	m._air_frames = _air_frames
	m._press_age = _press_age
	m._jumped = _jumped
	m._can_cut = _can_cut
	m._air_jumps = _air_jumps
	return m


## 상태를 사전으로(재생 비교·디버그용). 소수는 1/10000칸으로 반올림해 비교가 안정되게 한다.
func snapshot() -> Dictionary:
	return {
		"frame": frame,
		"x": snappedf(pos.x, 0.0001), "y": snappedf(pos.y, 0.0001),
		"vx": snappedf(vel.x, 0.0001), "vy": snappedf(vel.y, 0.0001),
		"ground": on_ground, "facing": facing,
	}
