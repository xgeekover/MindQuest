class_name MakerReach
extends RefCounted
## 공방 섬 도달 검사(M3, docs/maker/PLAN_MAKER.md §5.4). 손으로 만든 섬이라 완성 전에 길이 막히지 않았는지 본다.
## - 시작 자리에서 걷기·보통 점프(두 칸)로 갈 수 있는 설 자리를 넓게 찾는다(IslandReach 그대로).
## - 큰 흐림이 칸은 막힌 칸으로 시작하고, 다가갈 수 있는 큰 흐림이는 문제를 맞혀 비켜선 것으로 보고 다시 찾는다(되풀이).
## - 섬 둘레 밖으로는 못 나간다(놀이 판의 보이지 않는 벽과 같음). 1층 아래(안개 바다)에는 서지 못한다(물은 됨).
## - M4: 사라지는 구름 발판은 다시 나타나므로 단단한 칸으로 본다. 순간이동 문은 한쪽 문에 닿으면 다른 쪽 문에서 다시 찾는다.
##   가시 덤불·안개 공은 지나갈 수 있는 칸으로 본다(하트를 잃을 뿐 길을 막지 않음). 진짜로 깰 수 있는지는 "완성하기"에서 직접 깨서 본다.
## 결과 {"ok", "problems": [아이에게 보일 글], "unreach": [못 가는 거리 칸]}

const MAX_UP := 2
const MIN_Y := 1
## 한 번 검사에서 찾는 설 자리 수 한도(큰 흐림이·순간이동 문마다 다시 찾으므로 합친 수). 넘으면 "너무 복잡한 섬"으로
## 거절한다(받은 섬 파일을 조작해 검사를 오래 끌지 못하게, M5 보안 리뷰). 64×64 섬을 여러 층으로 꽉 채워도 한 번 찾기는 약 5만 칸.
const NODE_BUDGET := 400000


## 놀이 판과 같은 보이지 않는 벽(섬 둘레 바로 밖 줄, 1층부터 꼭대기까지)
static func add_edge_walls(land: LandData, size: int) -> void:
	for y in range(MIN_Y, MakerCatalog.HEIGHT + 2):
		for i in range(-1, size + 1):
			land.blockers[Vector3i(i, y, -1)] = true
			land.blockers[Vector3i(i, y, size)] = true
			land.blockers[Vector3i(-1, y, i)] = true
			land.blockers[Vector3i(size, y, i)] = true


## 큰 흐림이가 막는 칸(두 칸 × 네 칸 높이, 섬의 큰 흐림이와 같이 뛰어넘지 못하게)
static func gate_cells(p: Dictionary) -> Array:
	var out: Array = []
	for c in MakerRules.cells_of(p):
		for dy in IslandMap.GATE_H:
			out.append(c + Vector3i(0, dy, 0))
	return out


static func box(size: int) -> Array:
	return [Vector3i(-1, -2, -1), Vector3i(size, MakerCatalog.HEIGHT, size)]


## 시작에서 닿는 설 자리. 순간이동 문 한쪽에 닿으면 다른 쪽에서도 찾는다(되풀이).
static func reach_all(land: LandData, start: Vector3i, portals: Array, size: int, spent: Dictionary = {}) -> Dictionary:
	var seen := IslandReach.reach(land, start, MAX_UP, MIN_Y, box(size))
	spent["n"] = int(spent.get("n", 0)) + seen.size()
	var tried := {}
	var more := true
	while more:
		more = false
		for pr in portals:
			for i in 2:
				var from: Vector3i = pr[i]
				var to: Vector3i = pr[1 - i]
				if seen.has(from) and not seen.has(to) and not tried.has(to):
					tried[to] = true
					var more_seen := IslandReach.reach(land, to, MAX_UP, MIN_Y, box(size))
					spent["n"] = int(spent.get("n", 0)) + more_seen.size()
					seen.merge(more_seen)
					seen[to] = true
					more = true
	return seen


static func analyze(m: MakerMap, types: BlockTypes) -> Dictionary:
	var problems: Array = []
	var start = MakerRules.start_cell(m)
	var goal = null
	var lamps: Array = []
	var chests: Array = []
	var gates: Array = []
	var portals: Array = []
	var clouds: Array = []
	for p in m.pieces:
		var k := int(p.get("k", 0))
		var a := MakerRules.v3(p.get("a"))
		match k:
			MakerCatalog.P_GOAL, MakerCatalog.P_BOSS_DOOR:
				goal = a
			MakerCatalog.P_LAMP:
				lamps.append(a)
			MakerCatalog.P_CHEST:
				chests.append(a)
			MakerCatalog.P_GATE:
				gates.append(p)
			MakerCatalog.P_PORTAL:
				portals.append([a, MakerRules.v3(p.get("b"))])
			MakerCatalog.P_CLOUD:
				clouds.append(a)
	if start == null:
		problems.append("시작 자리를 놓아 주세요.")
	if goal == null:
		problems.append("도착 깃발을 놓아 주세요.")
	for why in MakerRules.check_all(m, types):
		problems.append("놓은 거리 가운데 규칙에 맞지 않는 것이 있어요. (%s)" % String(why).get_slice(": ", 1))
	if start == null or goal == null:
		return {"ok": false, "problems": problems, "unreach": []}
	var land := m.to_land(types)
	add_edge_walls(land, m.size)
	for c in clouds:
		land.blockers[c] = true
	var closed := {}
	for i in gates.size():
		closed[i] = true
		for c in gate_cells(gates[i]):
			land.blockers[c] = true
	var spent := {"n": 0}
	var seen := reach_all(land, start, portals, m.size, spent)
	var changed := true
	while changed:
		changed = false
		for i in gates.size():
			if not closed[i]:
				continue
			var near := false
			for c in MakerRules.cells_of(gates[i]):
				for d in [Vector3i(1, 0, 0), Vector3i(-1, 0, 0), Vector3i(0, 0, 1), Vector3i(0, 0, -1)]:
					if seen.has(c + d):
						near = true
			if near:
				closed[i] = false
				for c in gate_cells(gates[i]):
					land.blockers.erase(c)
				changed = true
		if changed:
			if int(spent["n"]) > NODE_BUDGET:
				problems.append("섬이 너무 복잡해서 끝까지 살펴보지 못했어요. 큰 흐림이나 순간이동 문을 줄여 보세요.")
				return {"ok": false, "problems": problems, "unreach": []}
			seen = reach_all(land, start, portals, m.size, spent)
	var unreach: Array = []
	if not seen.has(goal):
		unreach.append(goal)
		problems.append("시작 자리에서 도착 깃발까지 갈 수 없어요. 길을 이어 주세요.")
	for c in lamps + chests:
		if not seen.has(c):
			unreach.append(c)
	if unreach.size() > (0 if seen.has(goal) else 1):
		problems.append("갈 수 없는 등불이나 상자가 있어요. 빨간 표시를 보세요.")
	return {"ok": problems.is_empty(), "problems": problems, "unreach": unreach}
