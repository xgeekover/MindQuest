class_name IslandMap
extends RefCounted
## 3D 탐험 섬 지도(W4, docs/world3d/03 §9). 콘텐츠의 상자 목록(ops)으로 블록 땅(LandData)을 메모리에 짓는다.
## 섬은 저장하지 않고 들어올 때마다 다시 짓는다(블록을 놓거나 부수지 않음, OD-W07 A). 켠 구역의 다리만 더 놓는다.
## 자동 로드에 기대지 않아 단위 시험에서 바로 쓴다.

## 섬 지도를 짓는다. lit = 등불을 켠(깬) 구역 번호 목록 → 그 구역의 다리를 놓는다.
## tools = 가진 모험 도구 id 목록(W5) → 그 도구의 숨은 칸(tool_cells: 등불 랜턴의 빛 발판, 덩굴 장갑의 잎 발판)을 놓는다.
static func build(def: Dictionary, types: BlockTypes, lit: Array = [], tools: Array = []) -> LandData:
	var land := LandData.new(types)
	for o in def.get("ops", []):
		var a := _v(o.get("a"))
		var b := _v(o.get("b"))
		var num := 0
		if String(o.get("op", "")) == "box":
			num = types.num_of(String(o.get("block", "")))
			if num == 0:
				continue
		_fill(land, a, b, num)
	set_tool_cells(land, def, tools)
	var zones: Array = def.get("zones", [])
	add_edge_walls(land, def)
	for i in zones.size():
		if lit.has(i):
			set_bridge(land, zones[i], true)
		else:
			set_gap_wall(land, def, i, true)
	return land


## 도구 칸(W5): 가진 도구의 칸은 블록을 놓고, 없는 도구의 칸은 비운다(도구를 새로 받으면 다시 부른다).
static func set_tool_cells(land: LandData, def: Dictionary, tools: Array) -> void:
	for tc in def.get("tool_cells", []):
		var on := tools.has(String(tc.get("tool", "")))
		var num := land.types.num_of(String(tc.get("block", ""))) if on else 0
		for c in tc.get("cells", []):
			land.set_block(_v(c), num)


## 도구 칸의 모든 자리(테스트·도움말용)
static func tool_cell_list(def: Dictionary, tool: String) -> Array:
	var out: Array = []
	for tc in def.get("tool_cells", []):
		if String(tc.get("tool", "")) == tool:
			for c in tc.get("cells", []):
				out.append(_v(c))
	return out


## 보이지 않는 벽 높이: 걷는 높이 아래 한 칸부터 위로 WALL_H칸(점프·구름 장화보다 높게)
const WALL_H := 8


static func _wall_y(def: Dictionary) -> Array:
	var wy := int(def.get("walk_y", 2))
	return [wy - 1, wy - 1 + WALL_H - 1]


static func _z_range(def: Dictionary) -> Array:
	var zr = def.get("z", [0, 31])
	return [int(zr[0]), int(zr[1])]


## 섬 둘레 보이지 않는 벽(W4 리뷰: 공중으로 울타리 끝을 돌아가지 못하게, 섬 밖으로 떨어지지 않게).
## 남북은 섬 z 범위 바로 바깥 줄, 동서는 첫·마지막 구역 바깥 줄. 구역 사이 틈 위(다리 둘레)도 남북 줄이 막는다.
static func add_edge_walls(land: LandData, def: Dictionary) -> void:
	var zones: Array = def.get("zones", [])
	if zones.is_empty():
		return
	var x0 := int(zones[0]["x"][0]) - 1
	var x1 := int(zones[zones.size() - 1]["x"][1]) + 1
	var zr := _z_range(def)
	var yr := _wall_y(def)
	for y in range(yr[0], yr[1] + 1):
		for x in range(x0, x1 + 1):
			land.blockers[Vector3i(x, y, zr[0] - 1)] = true
			land.blockers[Vector3i(x, y, zr[1] + 1)] = true
		for z in range(zr[0] - 1, zr[1] + 2):
			land.blockers[Vector3i(x0, y, z)] = true
			land.blockers[Vector3i(x1, y, z)] = true


## 구역 zi 뒤 틈(다음 구역과 사이)을 막는 보이지 않는 벽. 등불을 켜기 전에는 막혀서 점프로 건너뛰지 못한다(W4 리뷰).
static func set_gap_wall(land: LandData, def: Dictionary, zi: int, on: bool) -> void:
	var zones: Array = def.get("zones", [])
	if zi < 0 or zi >= zones.size() - 1:
		return
	var x := int(zones[zi]["x"][1]) + 1   # 앞 구역 바로 동쪽 줄
	var zr := _z_range(def)
	var yr := _wall_y(def)
	for y in range(yr[0], yr[1] + 1):
		for z in range(zr[0] - 1, zr[1] + 2):
			if on:
				land.blockers[Vector3i(x, y, z)] = true
			else:
				land.blockers.erase(Vector3i(x, y, z))


## 등불을 켠 구역: 다리를 놓고 틈 벽을 거둔다.
static func open_zone(land: LandData, def: Dictionary, zi: int) -> void:
	var zones: Array = def.get("zones", [])
	if zi < 0 or zi >= zones.size():
		return
	set_bridge(land, zones[zi], true)
	set_gap_wall(land, def, zi, false)


static func _v(raw) -> Vector3i:
	if typeof(raw) == TYPE_ARRAY and raw.size() == 3:
		return Vector3i(int(raw[0]), int(raw[1]), int(raw[2]))
	return Vector3i.ZERO


static func v3(raw) -> Vector3i:
	return _v(raw)


static func _fill(land: LandData, a: Vector3i, b: Vector3i, num: int) -> void:
	for x in range(mini(a.x, b.x), maxi(a.x, b.x) + 1):
		for z in range(mini(a.z, b.z), maxi(a.z, b.z) + 1):
			for y in range(mini(a.y, b.y), maxi(a.y, b.y) + 1):
				land.set_block(Vector3i(x, y, z), num)


## 구역 다리를 놓거나 거둔다(없는 구역이면 아무것도 안 함).
static func set_bridge(land: LandData, zone: Dictionary, on: bool) -> void:
	var br = zone.get("bridge")
	if typeof(br) != TYPE_DICTIONARY:
		return
	var num := land.types.num_of(String(br.get("block", "plank"))) if on else 0
	_fill(land, _v(br.get("a")), _v(br.get("b")), num)


## 땅 칸 x가 몇 번째 구역인가. 구역 사이(다리)는 앞 구역. 섬 서쪽 밖이면 0.
static func zone_at(def: Dictionary, x: float) -> int:
	var zones: Array = def.get("zones", [])
	var out := 0
	for i in zones.size():
		var xr: Array = zones[i].get("x", [0, 0])
		if x >= float(xr[0]):
			out = i
	return out


## 깬 구역 번호(같은 id의 스테이지 기록이 clear). cleared = 깬 스테이지 id 목록.
static func lit_zones(def: Dictionary, cleared: Array) -> Array:
	var out: Array = []
	var zones: Array = def.get("zones", [])
	for i in zones.size():
		if cleared.has(String(zones[i].get("stage", ""))):
			out.append(i)
	return out


## 들어올 때 설 구역: 아직 켜지 않은 첫 구역(앞 구역들은 모두 켜져서 다리로 이어짐). 모두 켰으면 0.
static func entry_zone(def: Dictionary, cleared: Array) -> int:
	var zones: Array = def.get("zones", [])
	for i in zones.size():
		if not cleared.has(String(zones[i].get("stage", ""))):
			return i
	return 0


## 큰 흐림이가 막는 칸(그 칸과 z+1, 울타리와 같은 네 칸 높이: 흐림이 위로 뛰어넘지 못하게)
const GATE_H := 4


static func gate_cells(at: Vector3i) -> Array:
	var out: Array = []
	for dz in 2:
		for dy in GATE_H:
			out.append(at + Vector3i(0, dy, dz))
	return out
