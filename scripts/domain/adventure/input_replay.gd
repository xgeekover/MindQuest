class_name InputReplay
extends RefCounted
## 입력 녹화·재생 (T-A1-06, docs/adventure/05 §1 L2).
## 녹화 형식: 같은 입력 비트가 이어지는 걸음을 묶은 [[비트, 걸음 수], ...] (사람이 읽고 비교하기 쉽게).
## 같은 지도·시작점·입력이면 PlatformerMotor는 늘 같은 결과를 낸다. 재생 테스트가 이를 지킨다.

const FORMAT := 1


static func encode(frames: PackedInt32Array) -> Array:
	var runs: Array = []
	for b in frames:
		if not runs.is_empty() and int(runs[-1][0]) == b:
			runs[-1][1] = int(runs[-1][1]) + 1
		else:
			runs.append([b, 1])
	return runs


static func decode(runs: Array) -> PackedInt32Array:
	var out := PackedInt32Array()
	for r in runs:
		var b := int(r[0])
		for i in int(r[1]):
			out.append(b)
	return out


## 녹화 문서(저장용 사전)
static func to_doc(stage_id: String, assist: bool, frames: PackedInt32Array) -> Dictionary:
	return {"format": FORMAT, "stage": stage_id, "assist": assist, "hz": PlatformerMotor.HZ, "inputs": encode(frames)}


## 입력을 처음부터 끝까지 돌린다. 걸음마다 상태를 이어 붙인 지문(trace)도 만든다.
## 돌려주는 값: {final: 마지막 상태, trace: 지문 숫자, events: {이름: 횟수}, reached: 목표 도착 걸음(-1=못 감)}
static func run(grid: StageGrid, start: Vector2, frames: PackedInt32Array, assist: bool = false,
		goal: Vector2 = Vector2(-1000, -1000)) -> Dictionary:
	var motor := PlatformerMotor.new(grid, start)
	motor.assist = assist
	var trace := 0
	var counts := {}
	var reached := -1
	for b in frames:
		motor.step(b)
		var s := motor.snapshot()
		trace = ("%d|%s|%s|%s|%s" % [trace, s["x"], s["y"], s["vx"], s["vy"]]).hash()
		for ev in motor.events:
			counts[ev] = int(counts.get(ev, 0)) + 1
		if reached < 0 and is_at_goal(motor.pos, goal):
			reached = motor.frame
	return {"final": motor.snapshot(), "trace": trace, "events": counts, "reached": reached}


## 큰 등불(목표)에 닿았는지: 발이 목표와 같은 높이 근처이고 가로로 0.8칸 안
static func is_at_goal(feet: Vector2, goal: Vector2) -> bool:
	return absf(feet.x - goal.x) < 0.8 and absf(feet.y - goal.y) < 1.0
