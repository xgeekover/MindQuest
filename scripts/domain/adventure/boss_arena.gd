class_name BossArena
extends RefCounted
## 보스 방 피하기 구간의 안개 공 계산 (T-A3-03, docs/adventure/01 §7.4). 걸음(1/60초) 단위로 정해진 대로 움직인다.
## 무작위가 없어서 같은 입력이면 늘 같은 결과다(녹화 재생·봇 테스트).
## 안개 공 두 가지를 번갈아 던진다:
##  - 굴러오는 공(roll): 보스 쪽에서 바닥을 따라 천천히 굴러온다 → 뛰어넘는다.
##  - 떨어지는 공(drop): 던질 때 주인공이 있던 자리 위에서 천천히 떨어진다. 바닥에 그림자가 먼저 보인다 → 옆으로 비킨다.
## 두 공이 한꺼번에 주인공에게 오지 않게 한다: 굴러오는 공이 주인공을 아직 지나가지 않았으면 떨어지는 공을 미루고,
## 떨어지는 공이 아직 있으면 굴러오는 공을 미룬다(뛰어넘다가 머리 위 공에 맞는 일을 막는다).
## 맞으면 이벤트 "hit"(하트 1개는 부르는 쪽이 AdventureRun.hurt("boss_puff")로 뺀다). 맞은 뒤 잠깐(INVULN_STEPS) 다시 맞지 않는다.
## 순수 계산이라 노드·자동 로드·파일을 쓰지 않는다.

const HZ := 60
const DT := 1.0 / 60.0
const FIRST_THROW := 50            # 피하기 구간 시작 뒤 첫 공까지 걸음
const THROW_EVERY := {1: 110, 2: 100, 3: 90}
const ROLL_SPEED := {1: 3.0, 2: 3.3, 3: 3.6}   # 칸/초
const DROP_SPEED := 3.0            # 칸/초(느림)
const DROP_HEIGHT := 7.0           # 떨어지는 공이 나타나는 높이(바닥에서)
const ROLL_R := 0.45
const DROP_R := 0.5
const HIT_SHRINK := 0.08           # 아이에게 너그럽게: 맞음 판정을 조금 줄인다
const INVULN_STEPS := 90           # 맞은 뒤 1.5초
const MAX_BALLS := 6
## A6: 보스마다 던지는 차례가 다르다(r 굴러오는 공, d 떨어지는 공). 피하기 길이·공 사이 간격은 학년군만 따른다(공정함).
##  - mungesem(뭉게셈): 번갈아 → 뛰기·비키기를 고르게 연습
##  - eolkimi(얽힘이): 엉킨 줄 공이 두 번 굴러오고 한 번 떨어짐 → 뛰기 위주
##  - owl(졸음 안개 부엉이): 한 번 굴러오고 졸음 방울이 두 번 떨어짐 → 비키기 위주
const PATTERNS := {"mungesem": "rd", "eolkimi": "rrd", "owl": "rdd"}

var band := 1
var floor_y := 1.0                 # 바닥 윗면(발 높이)
var left_x := 1.0                  # 왼쪽 벽 안쪽
var right_x := 23.0                # 오른쪽 벽 안쪽
var boss_x := 19.0
var frame := 0                     # 이번 피하기 구간에서 지난 걸음
var throws := 0
var next_throw := FIRST_THROW      # 다음 공을 던질 걸음(미뤄지면 그대로 기다린다)
var invuln := 0
var hits := 0
var balls: Array = []              # [{kind, x, y, vx, vy, r}] y는 공 가운데
var pattern := "rd"                # 던지는 차례(PATTERNS)


func _init(band_: int = 1, floor_y_: float = 1.0, left: float = 1.0, right: float = 23.0, boss: float = 19.0, look: String = "mungesem") -> void:
	band = clampi(band_, 1, 3)
	pattern = String(PATTERNS.get(look, "rd"))
	floor_y = floor_y_
	left_x = left
	right_x = right
	boss_x = boss


## 피하기 구간을 처음부터(공을 모두 치운다)
func reset() -> void:
	frame = 0
	throws = 0
	next_throw = FIRST_THROW
	invuln = 0
	balls.clear()


func clear_balls() -> void:
	balls.clear()


func throw_every() -> int:
	return int(THROW_EVERY[band])


## 다음에 던질 공이 굴러오는 공인가
func roll_next() -> bool:
	return pattern[throws % pattern.length()] == "r"


## 한 걸음. player_feet는 주인공 발 위치. 돌려주는 이벤트: "throw_roll", "throw_drop", "hit", "pop"
func step(player_feet: Vector2, half_w: float = 0.35, body_h: float = 1.4) -> Array:
	var ev: Array = []
	frame += 1
	if invuln > 0:
		invuln -= 1
	# 던지기
	var roll := roll_next()
	if frame >= next_throw and balls.size() < MAX_BALLS and _clear_for(roll, player_feet):
		next_throw = frame + throw_every()
		if roll:
			balls.append({"kind": "roll", "x": boss_x - 1.0, "y": floor_y + ROLL_R, "vx": -float(ROLL_SPEED[band]), "vy": 0.0, "r": ROLL_R})
			ev.append("throw_roll")
		else:
			var tx := clampf(player_feet.x, left_x + 0.6, right_x - 0.6)
			balls.append({"kind": "drop", "x": tx, "y": floor_y + DROP_HEIGHT, "vx": 0.0, "vy": -DROP_SPEED, "r": DROP_R})
			ev.append("throw_drop")
		throws += 1
	# 움직이기·치우기
	var kept: Array = []
	for b in balls:
		b["x"] = float(b["x"]) + float(b["vx"]) * DT
		b["y"] = float(b["y"]) + float(b["vy"]) * DT
		var gone := false
		if String(b["kind"]) == "roll" and float(b["x"]) - float(b["r"]) <= left_x:
			gone = true
		elif String(b["kind"]) == "drop" and float(b["y"]) - float(b["r"]) <= floor_y:
			gone = true
		if gone:
			ev.append("pop")
			continue
		if invuln <= 0 and _hits(b, player_feet, half_w, body_h):
			hits += 1
			invuln = INVULN_STEPS
			ev.append("hit")
			continue   # 맞은 공은 터진다
		kept.append(b)
	balls = kept
	return ev


## 다음 공을 지금 던져도 되는가(두 가지 공이 함께 주인공에게 오지 않게, 떨어지는 공은 한 번에 하나만)
func _clear_for(roll: bool, feet: Vector2) -> bool:
	for b in balls:
		if String(b["kind"]) == "drop":
			return false
		if not roll and String(b["kind"]) == "roll" and float(b["x"]) + float(b["r"]) > feet.x - 1.0:
			return false
	return true


## 원과 주인공 상자가 겹치는가
func _hits(b: Dictionary, feet: Vector2, half_w: float, body_h: float) -> bool:
	var r := float(b["r"]) - HIT_SHRINK
	var cx := clampf(float(b["x"]), feet.x - half_w, feet.x + half_w)
	var cy := clampf(float(b["y"]), feet.y, feet.y + body_h)
	var dx := float(b["x"]) - cx
	var dy := float(b["y"]) - cy
	return dx * dx + dy * dy < r * r


## 떨어지는 공의 그림자 자리(바닥 x들)
func drop_targets() -> Array:
	var out: Array = []
	for b in balls:
		if String(b["kind"]) == "drop":
			out.append(float(b["x"]))
	return out
