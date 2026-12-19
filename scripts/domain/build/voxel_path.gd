class_name VoxelPath
extends RefCounted
## 블록 땅 3D 칸 길찾기(W2, docs/world3d/02 §7). 누른 곳으로 걸어가기에 쓴다.
## 설 수 있는 칸 = 발 칸·머리 칸이 단단하지 않고, 아래가 단단하거나 발 칸이 물.
## 옆 4방향, 한 칸 오르기(출발 칸 머리 위 한 칸 더 비어야 함), 세 칸까지 내려가기.
## 찾는 칸 수 한도(max_nodes)를 넘으면 [](못 감). 결과는 출발부터 도착까지 발 칸 목록.

const DIRS := [Vector3i(1, 0, 0), Vector3i(-1, 0, 0), Vector3i(0, 0, 1), Vector3i(0, 0, -1)]
const MAX_DROP := 3


static func _solid(land: LandData, c: Vector3i) -> bool:
	if c.y < LandTerrain.MIN_Y:
		return true
	if not LandTerrain.in_bounds(c):
		return c.y <= LandTerrain.MAX_Y   # 땅 끝은 벽, 하늘 위는 빈 칸
	if land.blockers.has(c):
		return true
	var b := land.get_block(c)
	return b != 0 and land.types.solid[b] == 1


static func _liquid(land: LandData, c: Vector3i) -> bool:
	if not LandTerrain.in_bounds(c):
		return false
	var b := land.get_block(c)
	return b != 0 and land.types.liquid[b] == 1


static func standable(land: LandData, c: Vector3i) -> bool:
	if not LandTerrain.in_bounds(c):
		return false
	if _solid(land, c) or _solid(land, c + Vector3i.UP):
		return false
	return _solid(land, c + Vector3i.DOWN) or _liquid(land, c)


static func find(land: LandData, start: Vector3i, goal: Vector3i, max_nodes: int = 6000) -> Array:
	if not standable(land, goal) or not standable(land, start):
		return []
	if start == goal:
		return [start]
	var g := {start: 0.0}
	var came := {}
	var heap: Array = []   # [f, 순번, 칸]
	var seq := 0
	_push(heap, [_h(start, goal), seq, start])
	var closed := {}
	while not heap.is_empty():
		var top: Array = _pop(heap)
		var c: Vector3i = top[2]
		if closed.has(c):
			continue
		if c == goal:
			return _trace(came, c)
		closed[c] = true
		if closed.size() > max_nodes:
			return []
		for n in _next(land, c):
			var nc: Vector3i = n[0]
			if closed.has(nc):
				continue
			var ng: float = float(g[c]) + float(n[1])
			if ng < float(g.get(nc, INF)):
				g[nc] = ng
				came[nc] = c
				seq += 1
				_push(heap, [ng + _h(nc, goal), seq, nc])
	return []


static func _next(land: LandData, c: Vector3i) -> Array:
	var out: Array = []
	var head_up_free := not _solid(land, c + Vector3i(0, 2, 0))
	for d in DIRS:
		var n: Vector3i = c + d
		if standable(land, n):
			out.append([n, 1.0])
			continue
		var up := n + Vector3i.UP
		if head_up_free and standable(land, up):
			out.append([up, 1.5])
			continue
		if _solid(land, n) or _solid(land, up):
			continue
		for k in range(1, MAX_DROP + 1):
			var m := n - Vector3i(0, k, 0)
			if _solid(land, m):
				break
			if standable(land, m):
				out.append([m, 1.0 + 0.5 * k])
				break
	return out


static func _h(a: Vector3i, b: Vector3i) -> float:
	return float(absi(a.x - b.x) + absi(a.z - b.z)) + 1.2 * float(absi(a.y - b.y))


static func _trace(came: Dictionary, c: Vector3i) -> Array:
	var out: Array = [c]
	while came.has(c):
		c = came[c]
		out.push_front(c)
	return out


static func _less(a: Array, b: Array) -> bool:
	return a[0] < b[0] or (a[0] == b[0] and a[1] < b[1])


static func _push(h: Array, e: Array) -> void:
	h.append(e)
	var i := h.size() - 1
	while i > 0:
		var p := (i - 1) >> 1
		if _less(h[i], h[p]):
			var t = h[i]
			h[i] = h[p]
			h[p] = t
			i = p
		else:
			break


static func _pop(h: Array) -> Array:
	var top: Array = h[0]
	var last: Array = h.pop_back()
	if h.is_empty():
		return top
	h[0] = last
	var i := 0
	var n := h.size()
	while true:
		var l := i * 2 + 1
		var r := l + 1
		var m := i
		if l < n and _less(h[l], h[m]):
			m = l
		if r < n and _less(h[r], h[m]):
			m = r
		if m == i:
			break
		var t = h[i]
		h[i] = h[m]
		h[m] = t
		i = m
	return top
