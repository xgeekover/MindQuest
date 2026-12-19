class_name VoxelRay
extends RefCounted
## 블록 땅 광선 찾기(W3): 화면에서 누른 곳이 어느 칸 어느 면인지. 칸 격자를 차례로 지나는 방식(DDA).
## 결과 {"hit": bool, "cell": 맞은 칸, "normal": 맞은 면 방향(바깥), "block": 블록 번호}.
## 빈 칸만 지나고 처음 만난 블록(물 포함)에서 멈춘다. 땅 아래(−32층 아래)·max_dist를 넘으면 맞지 않음.
## max_y: 그보다 높은 칸은 빈 칸으로 본다(위층 가리기로 숨긴 블록은 누를 수 없다, W3 리뷰).
## skip_start: 시작 칸이 블록 안이면(뒤에서 보기 카메라가 벽·땅 속) 그 덩어리를 빠져나온 뒤부터 맞는다(W3 리뷰).


static func cast(land: LandData, origin: Vector3, dir: Vector3, max_dist: float = 220.0, max_y: int = LandTerrain.MAX_Y, skip_start: bool = false) -> Dictionary:
	var miss := {"hit": false, "cell": Vector3i.ZERO, "normal": Vector3i.ZERO, "block": 0}
	if dir.length() < 0.0001:
		return miss
	dir = dir.normalized()
	# 하늘 위에서 시작하면 땅 높이 범위 바로 위까지 건너뛴다(비스듬한 위 시점 카메라는 멀리 있다)
	var top := float(LandTerrain.MAX_Y + 1)
	if origin.y > top and dir.y < 0.0:
		var t0 := (origin.y - top) / -dir.y
		origin += dir * t0
		max_dist -= t0
	var c := Vector3i(floori(origin.x), floori(origin.y), floori(origin.z))
	var step := Vector3i(1 if dir.x > 0 else -1, 1 if dir.y > 0 else -1, 1 if dir.z > 0 else -1)
	var tmax := Vector3(_first(origin.x, dir.x), _first(origin.y, dir.y), _first(origin.z, dir.z))
	var tdelta := Vector3(_delta(dir.x), _delta(dir.y), _delta(dir.z))
	var normal := Vector3i.ZERO
	var t := 0.0
	var top_y := mini(max_y, LandTerrain.MAX_Y)
	var inside := skip_start
	while t <= max_dist:
		if c.y < LandTerrain.MIN_Y:
			return miss
		var b := land.get_block(c) if c.y <= top_y else 0
		if b == 0:
			inside = false
		elif not inside:
			return {"hit": true, "cell": c, "normal": normal, "block": b}
		if tmax.x < tmax.y and tmax.x < tmax.z:
			t = tmax.x
			tmax.x += tdelta.x
			c.x += step.x
			normal = Vector3i(-step.x, 0, 0)
		elif tmax.y < tmax.z:
			t = tmax.y
			tmax.y += tdelta.y
			c.y += step.y
			normal = Vector3i(0, -step.y, 0)
		else:
			t = tmax.z
			tmax.z += tdelta.z
			c.z += step.z
			normal = Vector3i(0, 0, -step.z)
	return miss


static func _first(o: float, d: float) -> float:
	if d > 0.0:
		return (floorf(o) + 1.0 - o) / d
	if d < 0.0:
		return (o - floorf(o)) / -d
	return INF


static func _delta(d: float) -> float:
	return absf(1.0 / d) if d != 0.0 else INF
