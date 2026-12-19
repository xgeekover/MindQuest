class_name BossYardArena
extends RefCounted
## 3D 보스 마당 피하기 구간의 안개 공 계산(W5, docs/world3d/03 §10). 옆 시점 BossArena와 같은 규칙을 땅 위(x·z)로 옮겼다.
## 걸음(1/60초) 단위로 정해진 대로 움직이고 무작위가 없다(같은 입력이면 늘 같은 결과).
##  - 굴러오는 공(roll): 보스 앞에서 던질 때 주인공이 있던 쪽으로 땅을 따라 천천히 굴러온다 → 뛰어넘거나 옆으로 비킨다.
##  - 떨어지는 공(drop): 던질 때 주인공이 있던 자리 위에서 천천히 떨어진다. 바닥에 그림자가 먼저 보인다 → 옆으로 비킨다.
##  - 던지는 차례·피하기 길이·공 빠르기는 옆 시점과 같다(BossArena.PATTERNS·THROW_EVERY·ROLL_SPEED, BossRules.DODGE_STEPS).
##  - 두 공이 한꺼번에 주인공에게 오지 않게: 떨어지는 공은 한 번에 하나, 굴러오는 공이 아직 주인공을 지나지 않았으면 떨어지는 공을 미룬다.
##  - 맞으면 "hit"(하트는 부르는 쪽이 뺀다), 맞은 뒤 1.5초는 다시 맞지 않는다.
## 순수 계산이라 노드·자동 로드·파일을 쓰지 않는다.

const DT := 1.0 / 60.0
const MAX_BALLS := 6

var band := 1
var floor_y := 2.0            # 바닥 윗면(발 높이)
var center := Vector2.ZERO    # 마당 가운데(x, z)
var radius := 8.0             # 공이 사라지는 둘레
var boss_xz := Vector2.ZERO   # 보스 자리(x, z)
var pattern := "rd"
var frame := 0
var throws := 0
var next_throw := BossArena.FIRST_THROW
var invuln := 0
var hits := 0
var balls: Array = []         # [{kind, p: Vector3(가운데), v: Vector3, r}]


func _init(band_: int = 1, floor_y_: float = 2.0, center_: Vector2 = Vector2.ZERO, radius_: float = 8.0,
		boss_: Vector2 = Vector2.ZERO, look: String = "mungesem") -> void:
	band = clampi(band_, 1, 3)
	floor_y = floor_y_
	center = center_
	radius = radius_
	boss_xz = boss_
	pattern = String(BossArena.PATTERNS.get(look, "rd"))


func reset() -> void:
	frame = 0
	throws = 0
	next_throw = BossArena.FIRST_THROW
	invuln = 0
	balls.clear()


func clear_balls() -> void:
	balls.clear()


func roll_next() -> bool:
	return pattern[throws % pattern.length()] == "r"


## 한 걸음. feet = 주인공 발 가운데(땅 좌표). 돌려주는 이벤트: "throw_roll", "throw_drop", "hit", "pop"
func step(feet: Vector3, half: float = VoxelMotor.HALF, body_h: float = VoxelMotor.HEIGHT) -> Array:
	var ev: Array = []
	frame += 1
	if invuln > 0:
		invuln -= 1
	var roll := roll_next()
	var pxz := Vector2(feet.x, feet.z)
	if frame >= next_throw and balls.size() < MAX_BALLS and _clear_for(roll, pxz):
		next_throw = frame + int(BossArena.THROW_EVERY[band])
		if roll:
			var dir := pxz - boss_xz
			dir = dir.normalized() if dir.length() > 0.01 else Vector2(0, 1)
			var start := boss_xz + dir * 1.6
			var sp := float(BossArena.ROLL_SPEED[band])
			balls.append({"kind": "roll", "p": Vector3(start.x, floor_y + BossArena.ROLL_R, start.y),
				"v": Vector3(dir.x * sp, 0, dir.y * sp), "r": BossArena.ROLL_R, "dir": dir})
			ev.append("throw_roll")
		else:
			var t := _inside(pxz, radius - 0.8)
			balls.append({"kind": "drop", "p": Vector3(t.x, floor_y + BossArena.DROP_HEIGHT, t.y),
				"v": Vector3(0, -BossArena.DROP_SPEED, 0), "r": BossArena.DROP_R})
			ev.append("throw_drop")
		throws += 1
	var kept: Array = []
	for b in balls:
		var p: Vector3 = b["p"] + (b["v"] as Vector3) * DT
		b["p"] = p
		var gone := false
		if String(b["kind"]) == "roll" and Vector2(p.x, p.z).distance_to(center) > radius:
			gone = true
		elif String(b["kind"]) == "drop" and p.y - float(b["r"]) <= floor_y:
			gone = true
		if gone:
			ev.append("pop")
			continue
		if invuln <= 0 and _hits(b, feet, half, body_h):
			hits += 1
			invuln = BossArena.INVULN_STEPS
			ev.append("hit")
			continue
		kept.append(b)
	balls = kept
	return ev


func _inside(p: Vector2, r: float) -> Vector2:
	var d := p - center
	return center + d.limit_length(r)


## 다음 공을 지금 던져도 되는가(떨어지는 공은 하나씩, 굴러오는 공이 주인공을 지나기 전에는 떨어지는 공을 미룸)
func _clear_for(roll: bool, pxz: Vector2) -> bool:
	for b in balls:
		if String(b["kind"]) == "drop":
			return false
		if not roll and String(b["kind"]) == "roll":
			var dir: Vector2 = b["dir"]
			var bp := Vector2((b["p"] as Vector3).x, (b["p"] as Vector3).z)
			# 공이 주인공보다 아직 앞(보스 쪽)에 있거나 가까우면 미룬다
			if (pxz - bp).dot(dir) > -1.0:
				return false
	return true


## 공(구)과 주인공 상자가 겹치는가(아이에게 너그럽게 조금 줄인다)
func _hits(b: Dictionary, feet: Vector3, half: float, body_h: float) -> bool:
	var r := float(b["r"]) - BossArena.HIT_SHRINK
	var p: Vector3 = b["p"]
	var c := Vector3(clampf(p.x, feet.x - half, feet.x + half), clampf(p.y, feet.y, feet.y + body_h),
		clampf(p.z, feet.z - half, feet.z + half))
	return p.distance_squared_to(c) < r * r


## 떨어지는 공의 그림자 자리(x, z)
func drop_targets() -> Array:
	var out: Array = []
	for b in balls:
		if String(b["kind"]) == "drop":
			out.append(Vector2((b["p"] as Vector3).x, (b["p"] as Vector3).z))
	return out
