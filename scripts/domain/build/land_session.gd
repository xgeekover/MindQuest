class_name LandSession
extends RefCounted
## 내 땅 짓기 한 번(W3, ADR-020, docs/world3d/02 §4·§6). 땅 데이터·가방·되돌리기·묘목·순간이동 문·날기 시간·저장을 묶는다.
## 화면(HomeRegion·LandUi)은 이 객체만 부르고, 이 객체는 자동 로드에 기대지 않는다(시험에서 바로 만든다).
## - 열기: 땅 폴더 주인 확인(남의 땅은 옆으로) → 처음이면 땅 id·처음 가방·처음 집(블록) → 기둥 파일을 필요할 때 읽음.
## - 놓기·파기·칠하기·끌어 채우기는 한 번이 되돌리기 한 칸(최근 100칸).
## - 묘목은 땅 시계로 GROW_SECONDS 뒤에 자란다. 순간이동 문·묘목 목록은 블록이 바뀔 때 저절로 고친다.
## - 저장: 바뀐 기둥 파일만. 세이브 문서(가방 등)는 부르는 쪽이 Game.save_now로 함께 저장한다.

signal changed

const UNDO_MAX := 100
const FILL_MAX := 256
const GROW_SECONDS := 120.0
const SAVE_SECONDS := 30.0
## 집 터(OD-W05 B): 옛 내 집 12×12 방이 땅 위 이 자리. 방 칸 (rx, rz) = 땅 칸 (rx − 6, rz − 6).
const PLOT_MIN := Vector2i(-6, -6)
const PLOT_SIZE := 12
const DOOR_X := [-1, 0]

var land: LandData
var store: LandStore
var build: BuildSlice
var slot := 0
var read_only := false
var fresh := false
var moved_stale := ""
var claim_error := ""
var history: Array = []   # [{"cells": [[p, old, new]], "bag": {id: 변화}}]
var _since_save := 0.0
var _record: Dictionary = {}   # 기록 중인 한 칸(되돌리기용)
var _quiet := false            # 되돌리기·나무 자라기 중에는 기록하지 않음
## Q5: 마지막에 놓은(칠한) 블록 자리(설계 과제 확인용, 저장 안 함). 없으면 null.
var last_placed = null


## 땅 열기. types = 블록 표, starter = 처음 가방 {id: 개수}.
func open(b: BuildSlice, s: LandStore, slot_no: int, types: BlockTypes, starter: Dictionary, ro: bool = false) -> void:
	build = b
	store = s
	slot = slot_no
	read_only = ro
	moved_stale = ""
	claim_error = ""
	if store != null and not read_only:
		var cl := store.claim(slot, build.land_id())
		moved_stale = String(cl.get("moved", ""))
		claim_error = String(cl.get("error", ""))
		if claim_error != "":
			read_only = true   # 남의 땅 폴더를 치우지 못함: 그 땅을 내 것으로 덮어쓰지 않게 보기만(W3 리뷰)
	land = LandData.new(types)
	if store != null:
		land.loader = store.loader_for(slot)
		land.set_index(store.index(slot))
	land.block_changed.connect(_on_changed)
	fresh = false
	if not build.has_land() and not read_only:
		fresh = true
		build.start_land(LandStore.new_land_id(), starter)
		_quiet = true
		build_starter_house()
		_quiet = false
	elif not read_only:
		_prune_lists()


## 묘목·순간이동 문 목록에서 그 칸에 그 블록이 이제 없는 것을 뺀다(옮겨진 옛 땅·망가진 기록, W3 리뷰).
## 바뀐 것이 있을 때만 쓴다(읽기만으로 세이브 키를 만들지 않음).
func _prune_lists() -> void:
	var t := land.types
	var sap := t.num_of("sapling")
	var s0 := build.saplings()
	var s1 := s0.filter(func(e): return land.get_block(Vector3i(int(e[0]), int(e[1]), int(e[2]))) == sap)
	if s1.size() != s0.size():
		build.set_saplings(s1)
	var p0 := build.portals()
	var p1 := p0.filter(func(e): return t.portal_num != 0 and land.get_block(Vector3i(int(e[0]), int(e[1]), int(e[2]))) == t.portal_num)
	if p1.size() != p0.size():
		build.set_portals(p1)


## 처음 집: 집 터 바닥은 나무판, 둘레는 흰 블록 한 칸 높이, 남쪽 가운데 문(두 칸)과 문틀. 가방에서 꺼내지 않는다.
func build_starter_house() -> void:
	var t := land.types
	var plank := t.num_of("plank")
	var white := t.num_of("white")
	var x0 := PLOT_MIN.x
	var z0 := PLOT_MIN.y
	var x1 := x0 + PLOT_SIZE - 1
	var z1 := z0 + PLOT_SIZE - 1
	for x in range(x0, x1 + 1):
		for z in range(z0, z1 + 1):
			land.set_block(Vector3i(x, -1, z), plank)
	for x in range(x0 - 1, x1 + 2):
		for z in range(z0 - 1, z1 + 2):
			if x >= x0 and x <= x1 and z >= z0 and z <= z1:
				continue
			if z == z1 + 1 and x in DOOR_X:
				continue
			land.set_block(Vector3i(x, 0, z), white)
	for x in [DOOR_X[0] - 1, DOOR_X[-1] + 1]:
		land.set_block(Vector3i(x, 1, z1 + 1), plank)
	for x in range(DOOR_X[0] - 1, DOOR_X[-1] + 2):
		land.set_block(Vector3i(x, 2, z1 + 1), plank)


static func plot_cell(room_x: int, room_z: int) -> Vector2i:
	return Vector2i(room_x, room_z) + PLOT_MIN


func bag() -> Dictionary:
	return build.bag_for_write()


# ---------------------------------------------------------------- 블록이 바뀔 때(묘목·순간이동 문 목록, 되돌리기 기록)

func _on_changed(p: Vector3i, old: int, now: int) -> void:
	var t := land.types
	if not _quiet and not _record.is_empty():
		_record["cells"].append([p, old, now])
	var sap := t.num_of("sapling")
	if old == sap or now == sap:
		var list := build.saplings().filter(func(e): return Vector3i(int(e[0]), int(e[1]), int(e[2])) != p)
		if now == sap:
			list.append([p.x, p.y, p.z, build.clock()])
		build.set_saplings(list)
	if t.portal_num != 0 and (old == t.portal_num or now == t.portal_num):
		var ps := build.portals().filter(func(e): return Vector3i(int(e[0]), int(e[1]), int(e[2])) != p)
		if now == t.portal_num:
			ps.append([p.x, p.y, p.z])
		build.set_portals(ps)


func _begin() -> void:
	_record = {"cells": [], "bag": {}}


func _bag_delta(id: String, n: int) -> void:
	if _record.is_empty() or n == 0:
		return
	_record["bag"][id] = int(_record["bag"].get(id, 0)) + n


func _end() -> void:
	if not _record.is_empty() and not Array(_record["cells"]).is_empty():
		history.append(_record)
		while history.size() > UNDO_MAX:
			history.pop_front()
	_record = {}
	changed.emit()


func _got(r: Dictionary) -> void:
	for k in r.get("got", {}).keys():
		_bag_delta(String(k), int(r["got"][k]))
	build.note_got(r.get("got", {}))


# ---------------------------------------------------------------- 놓기·파기·칠하기·끌어 채우기

func can_edit() -> bool:
	return not read_only


func place(p: Vector3i, id: String) -> Dictionary:
	if read_only:
		return {"ok": false, "reason": "read_only", "got": {}}
	_begin()
	var r := BuildRules.place(land, bag(), p, id)
	if r["ok"]:
		_bag_delta(id, -1)
		_got(r)
		last_placed = p
	_end()
	return r


func dig(p: Vector3i) -> Dictionary:
	if read_only:
		return {"ok": false, "reason": "read_only", "got": {}}
	_begin()
	var r := BuildRules.dig(land, bag(), p)
	if r["ok"]:
		_got(r)
	_end()
	return r


## 칠하기: 있는 블록을 고른 블록으로 바꾼다(옛 블록은 가방으로, 새 블록은 가방에서).
func paint(p: Vector3i, id: String) -> Dictionary:
	if read_only:
		return {"ok": false, "reason": "read_only", "got": {}}
	var t := land.types
	var num := t.num_of(id)
	if num == 0 or t.placeable[num] == 0 or t.shape[num] != BlockTypes.SHAPE_CUBE or t.liquid[num] == 1:
		return {"ok": false, "reason": "not_paintable", "got": {}}
	if land.is_broken_at(p):
		return {"ok": false, "reason": "broken", "got": {}}
	var cur := land.get_block(p)
	if cur == 0 or t.liquid[cur] == 1 or t.shape[cur] != BlockTypes.SHAPE_CUBE or t.breakable[cur] == 0:
		return {"ok": false, "reason": "not_paintable", "got": {}}
	if cur == num:
		return {"ok": false, "reason": "same", "got": {}}
	var b := bag()
	if not BuildBag.can_take(b, id):
		return {"ok": false, "reason": "empty_bag", "got": {}}
	var old_id := t.id_of(t.drops[cur])
	if BuildBag.count(b, old_id) >= BuildBag.MAX_STACK:
		return {"ok": false, "reason": "bag_full", "got": {}}
	_begin()
	if not land.set_block(p, num):
		_end()
		return {"ok": false, "reason": "limit", "got": {}}
	BuildBag.take(b, id)
	BuildBag.add(b, old_id)
	_bag_delta(id, -1)
	_bag_delta(old_id, 1)
	build.note_got({old_id: 1})
	last_placed = p
	_end()
	return {"ok": true, "reason": "", "got": {old_id: 1}}


## 끌어 채우기: a와 b를 모서리로 하는 상자 안 빈 칸에 블록을 놓는다(256칸까지, 가방이 비면 멈춤). 한 번에 되돌림.
func fill(a: Vector3i, b: Vector3i, id: String) -> Dictionary:
	if read_only:
		return {"ok": false, "reason": "read_only", "placed": 0}
	var lo := Vector3i(mini(a.x, b.x), mini(a.y, b.y), mini(a.z, b.z))
	var hi := Vector3i(maxi(a.x, b.x), maxi(a.y, b.y), maxi(a.z, b.z))
	var size := (hi - lo) + Vector3i.ONE
	if size.x * size.y * size.z > FILL_MAX:
		return {"ok": false, "reason": "too_big", "placed": 0}
	_begin()
	var n := 0
	var reason := ""
	for y in range(lo.y, hi.y + 1):
		for z in range(lo.z, hi.z + 1):
			for x in range(lo.x, hi.x + 1):
				var r := BuildRules.place(land, bag(), Vector3i(x, y, z), id)
				if r["ok"]:
					n += 1
					_bag_delta(id, -1)
					_got(r)
					last_placed = Vector3i(x, y, z)
				elif r["reason"] == "empty_bag":
					reason = "empty_bag"
					break
			if reason != "":
				break
		if reason != "":
			break
	_end()
	return {"ok": n > 0, "reason": reason if n > 0 or reason != "" else "nothing", "placed": n}


func can_undo() -> bool:
	return not history.is_empty() and not read_only


## 바로 전 한 칸을 되돌린다(블록과 가방 모두). 되돌렸으면 true, 아니면 undo_reason에 까닭.
## 안전 검사(W3 리뷰): 그 사이에 칸이 바뀌었으면(나무가 자람 등) 그 기록은 버린다. 가구 칸에 블록을 되살리거나
## 가구 아래 바닥을 없애는 되돌리기는 버린다. 캐릭터가 선 칸에 단단한 블록을 되살리는 것은 기록을 남겨 두고 멈춘다.
## keep_clear = 지금 캐릭터가 차지한 칸들.
var undo_reason := ""


func undo(keep_clear: Array = []) -> bool:
	undo_reason = ""
	if not can_undo():
		undo_reason = "nothing"
		return false
	last_placed = null   # Q5: 되돌린 뒤에는 설계 과제가 옛 모양을 세지 않게
	var rec: Dictionary = history.back()
	var cells: Array = rec["cells"]
	for e in cells:
		var p: Vector3i = e[0]
		var old_b := int(e[1])
		if land.get_block(p) != int(e[2]):
			history.pop_back()
			undo_reason = "undo_changed"
			return false
		if (old_b != 0 and (land.blockers.has(p) or land.no_place.has(p))) or (old_b == 0 and land.no_dig.has(p)):
			history.pop_back()
			undo_reason = "undo_furniture"
			return false
		if old_b != 0 and land.types.solid[old_b] == 1 and keep_clear.has(p):
			undo_reason = "player"
			return false
	history.pop_back()
	_quiet = true
	for i in range(cells.size() - 1, -1, -1):
		var e: Array = cells[i]
		land.set_block(e[0], int(e[1]))
	_quiet = false
	var b := bag()
	for k in rec["bag"].keys():
		var d := int(rec["bag"][k])
		if d > 0:
			BuildBag.take(b, String(k), mini(d, BuildBag.count(b, String(k))))
		elif d < 0:
			BuildBag.add(b, String(k), -d)
	changed.emit()
	return true


# ---------------------------------------------------------------- 시간: 묘목·날기·자동 저장

## 내 땅에 있는 동안 화면마다 부른다. 자란 나무 수.
func tick(dt: float) -> int:
	if read_only:
		return 0
	build.set_clock(build.clock() + dt)
	_since_save += dt
	var grown := 0
	var now := build.clock()
	for e in build.saplings():
		if now - float(e[3]) >= GROW_SECONDS:
			var p := Vector3i(int(e[0]), int(e[1]), int(e[2]))
			_quiet = true
			var ok := TreeGrowth.grow(land, p)
			_quiet = false
			if ok:
				grown += 1
	if grown > 0:
		build.note_got({"log": 1, "leaves": 1})   # 나무에서 나는 블록을 블록 줄에 보이게
		changed.emit()
	return grown


func save_due() -> bool:
	return _since_save >= SAVE_SECONDS and not land.dirty_cols.is_empty()


## 바뀐 기둥 파일을 쓴다. {"written", "removed", "errors"}
func save() -> Dictionary:
	_since_save = 0.0
	if read_only or store == null:
		return {"written": 0, "removed": 0, "errors": []}
	return store.save_dirty(slot, land, build.land_id())


func use_fly(dt: float) -> bool:
	var left := build.fly_left()
	if left <= 0.0:
		return false
	build.set_fly_left(left - dt)
	return build.fly_left() > 0.0


# ---------------------------------------------------------------- 블록 가게(OD-W13 A)

## 가게 물건 사기. spend = func(값) -> bool (코인을 쓰면 true). 결과 {"ok", "reason"}
func buy(entry: Dictionary, spend: Callable) -> Dictionary:
	if read_only:
		return {"ok": false, "reason": "read_only"}
	var price := int(entry.get("price", 0))
	var kind := String(entry.get("kind", ""))
	if price <= 0:
		return {"ok": false, "reason": "bad"}
	if kind == "blocks":
		var id := String(entry.get("block", ""))
		var n := int(entry.get("count", 0))
		if land.types.num_of(id) == 0 or n <= 0:
			return {"ok": false, "reason": "bad"}
		if BuildBag.count(bag(), id) + n > BuildBag.MAX_STACK:
			return {"ok": false, "reason": "bag_full"}
		if not spend.call(price):
			return {"ok": false, "reason": "coins"}
		BuildBag.add(bag(), id, n)
		build.note_got({id: n})
	elif kind == "fly":
		if build.fly_left() + float(entry.get("seconds", 0)) > 3600.0:
			return {"ok": false, "reason": "fly_full"}
		if not spend.call(price):
			return {"ok": false, "reason": "coins"}
		build.set_fly_left(build.fly_left() + float(entry.get("seconds", 0)))
	else:
		return {"ok": false, "reason": "bad"}
	changed.emit()
	return {"ok": true, "reason": ""}


# ---------------------------------------------------------------- 순간이동 문

## 다른 순간이동 문 위 설 자리 목록(가까운 순서 아님, 놓은 순서). from 문은 뺀다.
func portal_targets(from: Vector3i = Vector3i(0, -999, 0)) -> Array:
	var out: Array = []
	for e in build.portals():
		var p := Vector3i(int(e[0]), int(e[1]), int(e[2]))
		if p != from and land.get_block(p) == land.types.portal_num:
			out.append(p)
	return out


## 화면 문구(까닭 키 → 한국어). W3 짓기 화면이 쓴다.
static func reason_text(reason: String) -> String:
	match reason:
		"empty_bag": return "가방에 그 블록이 없어요. 땅을 파거나 블록 가게에서 구해 보세요."
		"occupied": return "이미 블록이 있어요."
		"furniture": return "가구가 있는 칸이에요."
		"furniture_floor": return "가구 아래 바닥은 팔 수 없어요."
		"no_support": return "아래에 블록이 있어야 놓을 수 있어요."
		"not_placeable": return "이 블록은 놓을 수 없어요."
		"unbreakable": return "단단한 바닥은 팔 수 없어요."
		"bag_full": return "가방이 꽉 찼어요(한 종류 9,999개)."
		"edge": return "여기가 내 땅 끝이에요."
		"broken": return "이 구역은 파일이 망가져서 열 수 없어요. 다른 곳에서 지어 주세요."
		"limit": return "블록을 더 놓을 수 없어요(200만 개)."
		"too_big": return "한 번에 256칸까지 채울 수 있어요."
		"not_paintable": return "이 블록은 칠할 수 없어요."
		"same": return "같은 블록이에요."
		"coins": return "코인이 모자라요. 배움터에서 문제를 풀면 코인을 받아요."
		"fly_full": return "날기 시간은 1시간까지 모을 수 있어요."
		"read_only": return "새 버전에서 만든 기록이라 고칠 수 없어요."
		"player": return "캐릭터가 서 있는 칸이에요."
		"empty": return "빈 칸이에요."
		"nothing": return "되돌릴 것이 없어요."
		"undo_changed": return "그 사이에 칸이 바뀌어서(나무가 자람 등) 그건 되돌리지 않았어요."
		"undo_furniture": return "가구가 있는 칸이라 그건 되돌리지 않았어요."
	return "할 수 없어요."
