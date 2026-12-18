class_name HomeRules
extends RefCounted
## 내 집 격자 배치 규칙 (T-E5-01, ADR-011, 03_FEATURE_MAPPING §4.6). 순수 계산만 한다.
##
## - 집은 12×12칸, 한 칸 1m. 칸 좌표 (x, z)는 0~11. 문은 남쪽(z = 11) 가운데에 있다.
## - 층이 둘이다: 바닥 층(f, 바닥 타일 1×1)과 물건 층(o, 가구·장식·벽). 바닥 위에 가구를 놓을 수 있다.
## - 저장: studio.home.cells = {"o:3,4": {"item": id, "rot": 0~3, "show": 작품 id(액자 등)}, "f:0,0": {"item": id}}
##   키의 x, z는 물건이 차지하는 칸 중 가장 작은 x, z(왼쪽 위 칸)다.
## - 돌리기(rot 1·3)는 가로·세로 크기를 바꾼다.
## - 같은 장식을 광장 자리와 집에 동시에 놓을 수 없다: 놓을 수 있는 개수 = 가진 개수 − 광장에 놓은 개수 − 집에 놓은 개수.

const GRID := 12
const CELL := 1.0
const MAX_OBJECTS := 40
## 문 앞 칸(막는 물건을 둘 수 없다). 집에 들어오고 나갈 길을 늘 남긴다.
const DOOR_CELLS := [Vector2i(5, 11), Vector2i(6, 11), Vector2i(5, 10), Vector2i(6, 10)]
const LAYERS := ["f", "o"]
const DISPLAY_KINDS := ["paint", "music", "flipbook"]
## 상점 종류(kind) 중 집에 놓을 수 있는 것
const PLACEABLE_KINDS := ["furniture", "floor", "decor"]

const ERR_UNKNOWN := "unknown"
const ERR_OUT := "out"
const ERR_OVERLAP := "overlap"
const ERR_DOOR := "door"
const ERR_MAX := "max"
const ERR_NONE_LEFT := "none_left"


## 아이템 정의에서 집 배치 규격을 읽는다. home 필드가 없는 광장 장식은 2×2·막힘으로 본다.
static func spec(item: Dictionary) -> Dictionary:
	var kind := String(item.get("kind", ""))
	if not kind in PLACEABLE_KINDS:
		return {}
	var h: Dictionary = item.get("home", {})
	var sz: Array = h.get("size", [1, 1] if kind == "floor" else [2, 2])
	return {
		"size": Vector2i(clampi(int(sz[0]), 1, 3), clampi(int(sz[1]), 1, 3)),
		"layer": "f" if kind == "floor" else "o",
		"solid": bool(h.get("solid", kind != "floor")),
		"display": String(h.get("display", "")),
		"wall": bool(h.get("wall", false)),
	}


static func rotated_size(size: Vector2i, rot: int) -> Vector2i:
	return Vector2i(size.y, size.x) if posmod(rot, 2) == 1 else size


static func footprint(sp: Dictionary, x: int, z: int, rot: int) -> Array:
	var s := rotated_size(sp["size"], rot)
	var out: Array = []
	for dx in s.x:
		for dz in s.y:
			out.append(Vector2i(x + dx, z + dz))
	return out


static func key(layer: String, x: int, z: int) -> String:
	return "%s:%d,%d" % [layer, x, z]


## "o:3,4" → {layer, x, z}. 형식이 틀리면 빈 사전.
static func parse_key(k: String) -> Dictionary:
	var parts := k.split(":")
	if parts.size() != 2 or not parts[0] in LAYERS:
		return {}
	var xz := parts[1].split(",")
	if xz.size() != 2 or not xz[0].is_valid_int() or not xz[1].is_valid_int():
		return {}
	return {"layer": parts[0], "x": int(xz[0]), "z": int(xz[1])}


static func in_bounds(c: Vector2i) -> bool:
	return c.x >= 0 and c.y >= 0 and c.x < GRID and c.y < GRID


## 층 하나의 칸 → 그 칸을 차지한 키. items는 {id: 아이템}.
static func occupancy(cells: Dictionary, items: Dictionary, layer: String) -> Dictionary:
	var occ := {}
	for k in cells.keys():
		var pk := parse_key(String(k))
		if pk.is_empty() or pk["layer"] != layer:
			continue
		var ent: Dictionary = cells[k]
		var sp := spec(items.get(String(ent.get("item", "")), {}))
		if sp.is_empty():
			continue
		for c in footprint(sp, pk["x"], pk["z"], int(ent.get("rot", 0))):
			occ[c] = String(k)
	return occ


static func object_count(cells: Dictionary) -> int:
	var n := 0
	for k in cells.keys():
		if String(k).begins_with("o:"):
			n += 1
	return n


static func count_item(cells: Dictionary, item_id: String) -> int:
	var n := 0
	for k in cells.keys():
		if typeof(cells[k]) == TYPE_DICTIONARY and String(cells[k].get("item", "")) == item_id:
			n += 1
	return n


## 놓을 수 있으면 "", 아니면 까닭 코드(ERR_*). ignore_key는 옮기거나 돌리는 중인 자기 자신.
## owned는 가진 개수, placed_elsewhere는 광장 장식 자리에 놓은 개수.
static func check_place(cells: Dictionary, items: Dictionary, item_id: String, x: int, z: int, rot: int,
		owned: int, placed_elsewhere: int = 0, ignore_key: String = "") -> String:
	var item: Dictionary = items.get(item_id, {})
	var sp := spec(item)
	if sp.is_empty():
		return ERR_UNKNOWN
	var fp := footprint(sp, x, z, rot)
	for c in fp:
		if not in_bounds(c):
			return ERR_OUT
	var occ := occupancy(cells, items, sp["layer"])
	for c in fp:
		if occ.has(c) and occ[c] != ignore_key:
			return ERR_OVERLAP
	if sp["solid"]:
		for c in fp:
			if c in DOOR_CELLS:
				return ERR_DOOR
	if ignore_key == "":
		if sp["layer"] == "o" and object_count(cells) >= MAX_OBJECTS:
			return ERR_MAX
		if count_item(cells, item_id) + placed_elsewhere >= owned:
			return ERR_NONE_LEFT
	return ""


## 지나갈 수 없는 칸(막힌 물건이 차지한 칸).
static func blocked_cells(cells: Dictionary, items: Dictionary) -> Array:
	var out: Array = []
	for k in cells.keys():
		var pk := parse_key(String(k))
		if pk.is_empty() or pk["layer"] != "o":
			continue
		var ent: Dictionary = cells[k]
		var sp := spec(items.get(String(ent.get("item", "")), {}))
		if sp.is_empty() or not sp["solid"]:
			continue
		for c in footprint(sp, pk["x"], pk["z"], int(ent.get("rot", 0))):
			if not c in out:
				out.append(c)
	return out


## 칸 (x, z)와 크기로 물건 가운데 위치(집 원점 기준, 미터).
static func center_of(sp: Dictionary, x: int, z: int, rot: int) -> Vector2:
	var s := rotated_size(sp["size"], rot)
	return Vector2((x + s.x * 0.5) * CELL, (z + s.y * 0.5) * CELL)


## 집 원점 기준 위치(미터) → 칸. 집 밖이면 (-1, -1).
static func cell_at(local: Vector2) -> Vector2i:
	var c := Vector2i(floori(local.x / CELL), floori(local.y / CELL))
	return c if in_bounds(c) else Vector2i(-1, -1)


## 잘못된 기록(모르는 아이템, 집 밖, 겹침)을 걸러낸 사본. 불러올 때 지우지 않고 화면에만 쓰지 않는다.
static func valid_entries(cells: Dictionary, items: Dictionary) -> Dictionary:
	var out := {}
	var occ := {"f": {}, "o": {}}
	var keys: Array = cells.keys()
	keys.sort()
	for k in keys:
		var pk := parse_key(String(k))
		if pk.is_empty() or typeof(cells[k]) != TYPE_DICTIONARY:
			continue
		var ent: Dictionary = cells[k]
		var sp := spec(items.get(String(ent.get("item", "")), {}))
		if sp.is_empty() or sp["layer"] != pk["layer"]:
			continue
		var fp := footprint(sp, pk["x"], pk["z"], int(ent.get("rot", 0)))
		var okay := true
		for c in fp:
			if not in_bounds(c) or occ[pk["layer"]].has(c):
				okay = false
				break
		if not okay:
			continue
		for c in fp:
			occ[pk["layer"]][c] = k
		out[k] = ent
	return out


## 아이에게 보여 줄 까닭 문구
static func reason_text(code: String) -> String:
	match code:
		ERR_OUT:
			return "집 밖으로 나가요. 다른 칸을 골라 보세요."
		ERR_OVERLAP:
			return "다른 물건이 있어요. 빈 칸을 골라 보세요."
		ERR_DOOR:
			return "문 앞은 비워 둬야 드나들 수 있어요."
		ERR_MAX:
			return "물건은 %d개까지 놓을 수 있어요. 하나를 치우고 놓아 보세요." % MAX_OBJECTS
		ERR_NONE_LEFT:
			return "남은 것이 없어요. 상점에서 더 사거나 다른 곳에 놓은 것을 치워 보세요."
		ERR_UNKNOWN:
			return "놓을 수 없는 물건이에요."
	return ""
