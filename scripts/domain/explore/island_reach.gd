class_name IslandReach
extends RefCounted
## 섬 도달 검사(W4, docs/world3d/03 §2·§8). 무작위 지도가 아니라 손으로 만든 지도라서, 길이 막히지 않았는지
## 시험에서 미리 본다(옆 시점 Reachability와 같은 생각). 설 수 있는 칸을 넓게 찾는다(BFS).
## - 옆으로 한 칸, 위로 max_up칸까지(걷기 1 = 점프 없이, 2 = 보통 점프, 3 = 구름 장화), 아래로는 얼마든지(떨어지기).
## - 안개 바다 높이(min_y)보다 낮은 칸은 물이 아니면 못 선다(떨어지면 구역 처음 자리로).
## - land.blockers(큰 흐림이)는 단단한 칸으로 본다.

static func _solid(land: LandData, c: Vector3i) -> bool:
	if land.blockers.has(c):
		return true
	var b := land.get_block(c)
	return b != 0 and land.types.solid[b] == 1


static func _liquid(land: LandData, c: Vector3i) -> bool:
	var b := land.get_block(c)
	return b != 0 and land.types.liquid[b] == 1


static func standable(land: LandData, c: Vector3i, min_y: int) -> bool:
	if _solid(land, c) or _solid(land, c + Vector3i.UP):
		return false
	if c.y < min_y and not _liquid(land, c):
		return false
	return _solid(land, c + Vector3i.DOWN) or _liquid(land, c)


## start에서 갈 수 있는 설 자리 {Vector3i: true}. box = [최소 칸, 최대 칸](찾는 범위)
static func reach(land: LandData, start: Vector3i, max_up: int, min_y: int, box: Array, limit: int = 60000) -> Dictionary:
	var seen := {}
	if not standable(land, start, min_y):
		return seen
	var lo: Vector3i = box[0]
	var hi: Vector3i = box[1]
	var q: Array = [start]
	seen[start] = true
	var head := 0
	while head < q.size() and seen.size() < limit:
		var c: Vector3i = q[head]
		head += 1
		for d in [Vector3i(1, 0, 0), Vector3i(-1, 0, 0), Vector3i(0, 0, 1), Vector3i(0, 0, -1)]:
			var n: Vector3i = c + d
			if n.x < lo.x or n.x > hi.x or n.z < lo.z or n.z > hi.z:
				continue
			# 위로: 머리 위가 비어 있어야 뛰어오른다(설 자리 위 칸·지금 자리 위 칸)
			for k in range(0, max_up + 1):
				var m := n + Vector3i(0, k, 0)
				if k > 0 and _solid(land, c + Vector3i(0, k + 1, 0)):
					break
				if standable(land, m, min_y):
					if not seen.has(m):
						seen[m] = true
						q.append(m)
					break
				if _solid(land, m) or _solid(land, m + Vector3i.UP):
					continue
				# 그 칸이 비어 있고 설 수 없으면 아래로 떨어진다
				if k == 0:
					var f := m
					while f.y > lo.y and not standable(land, f, min_y) and not _solid(land, f + Vector3i.DOWN):
						f += Vector3i.DOWN
					if standable(land, f, min_y) and not seen.has(f):
						seen[f] = true
						q.append(f)
					break
	return seen


## 칸 c 둘레(수평 radius 안, 높이 ±dy)에 설 자리가 하나라도 있는가
static func near(seen: Dictionary, c: Vector3i, radius: int = 1, dy: int = 1) -> bool:
	for x in range(-radius, radius + 1):
		for z in range(-radius, radius + 1):
			for y in range(-dy, dy + 1):
				if seen.has(c + Vector3i(x, y, z)):
					return true
	return false
