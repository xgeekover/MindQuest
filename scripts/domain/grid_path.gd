class_name GridPath
extends RefCounted
## 격자 A* 길찾기 + 길 다듬기 (OD-05 B, ADR-011 6항). 내 집처럼 장애물이 많은 지역에서 쓴다.
## - 큰 칸(집 1m) 하나를 작은 칸 sub×sub(기본 2×2, 0.5m)로 나눠 찾는다.
## - 8방향 A*(AStarGrid2D)로 찾은 뒤, 시야가 트인 점은 건너뛰어(줄 당기기) 꺾임을 줄인다.
## - 물리 엔진 없이 순수 계산이라 단위 테스트로 검증한다(E1 스파이크 권장안).
## 좌표: 지역 원점 기준 xz(미터). origin은 칸 (0, 0)의 모서리.

var cols := 0
var rows := 0
var cell := 0.5
var origin := Vector2.ZERO
var agent_radius := 0.3
var _g := AStarGrid2D.new()


func _init(p_cols: int = 24, p_rows: int = 24, p_cell: float = 0.5, p_origin: Vector2 = Vector2.ZERO) -> void:
	cols = p_cols
	rows = p_rows
	cell = p_cell
	origin = p_origin
	_g.region = Rect2i(0, 0, cols, rows)
	_g.cell_size = Vector2(cell, cell)
	_g.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_g.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	_g.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	_g.update()


## 큰 칸(크기 big) 목록을 막는다. 예: 집 칸 1m → big = 1.0, 작은 칸 0.5m면 2×2개씩 막힌다.
func set_blocked_big(cells: Array, big: float) -> void:
	_g.fill_solid_region(_g.region, false)
	var k := maxi(1, roundi(big / cell))
	for c in cells:
		for dx in k:
			for dz in k:
				var p := Vector2i(c.x * k + dx, c.y * k + dz)
				if _g.is_in_boundsv(p):
					_g.set_point_solid(p, true)


func set_solid(p: Vector2i, on: bool = true) -> void:
	if _g.is_in_boundsv(p):
		_g.set_point_solid(p, on)


func is_solid(p: Vector2i) -> bool:
	return not _g.is_in_boundsv(p) or _g.is_point_solid(p)


func to_cell(pos: Vector2) -> Vector2i:
	return Vector2i(floori((pos.x - origin.x) / cell), floori((pos.y - origin.y) / cell))


func cell_center(c: Vector2i) -> Vector2:
	return origin + Vector2((c.x + 0.5) * cell, (c.y + 0.5) * cell)


## 막히지 않은 가장 가까운 칸(최대 반지름 r칸). 없으면 (-1, -1).
func nearest_free(c: Vector2i, r: int = 6) -> Vector2i:
	if _g.is_in_boundsv(c) and not _g.is_point_solid(c):
		return c
	var best := Vector2i(-1, -1)
	var best_d := INF
	for dx in range(-r, r + 1):
		for dz in range(-r, r + 1):
			var p := c + Vector2i(dx, dz)
			if not _g.is_in_boundsv(p) or _g.is_point_solid(p):
				continue
			var d := Vector2(dx, dz).length()
			if d < best_d:
				best_d = d
				best = p
	return best


## from → to 길(지점 목록, 출발점 제외, 마지막은 도착 지점). 길이 없으면 빈 배열.
## 도착 칸이 막혀 있으면 가장 가까운 빈 칸으로 간다.
func find(from: Vector2, to: Vector2) -> PackedVector2Array:
	var a := nearest_free(to_cell(from))
	var b := nearest_free(to_cell(to))
	if a.x < 0 or b.x < 0:
		return PackedVector2Array()
	var goal := to if b == to_cell(to) else cell_center(b)
	if a == b:
		return PackedVector2Array([goal])
	var ids := _g.get_id_path(a, b)
	if ids.is_empty():
		return PackedVector2Array()
	var raw := PackedVector2Array([from])
	for i in range(1, ids.size()):
		raw.append(cell_center(ids[i]))
	raw[raw.size() - 1] = goal
	return smooth(raw)


## 줄 당기기: 앞 점에서 시야가 트인 가장 먼 점까지 바로 간다. 출발점은 빼고 돌려준다.
func smooth(raw: PackedVector2Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	if raw.size() <= 1:
		return out
	var i := 0
	while i < raw.size() - 1:
		var j := raw.size() - 1
		while j > i + 1 and not line_clear(raw[i], raw[j]):
			j -= 1
		out.append(raw[j])
		i = j
	return out


## 두 점 사이를 몸 반지름만큼 넓혀 훑어 막힌 칸이 없는지.
func line_clear(a: Vector2, b: Vector2) -> bool:
	var d := b - a
	var len := d.length()
	if len < 0.001:
		return true
	var n := Vector2(-d.y, d.x) / len * agent_radius
	var steps := int(ceil(len / (cell * 0.25)))
	for s in steps + 1:
		var p := a + d * (float(s) / steps)
		for off in [Vector2.ZERO, n, -n]:
			if is_solid(to_cell(p + off)):
				return false
	return true


static func path_length(from: Vector2, pts: PackedVector2Array) -> float:
	var total := 0.0
	var prev := from
	for p in pts:
		total += prev.distance_to(p)
		prev = p
	return total
