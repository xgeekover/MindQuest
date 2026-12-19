class_name BuildRules
extends RefCounted
## 놓기·부수기(파기) 규칙(W2, docs/world3d/02 §2·§5). 땅(LandData)과 가방(BuildBag)을 함께 바꾼다.
## 결과 {"ok": bool, "reason": String, "got": {id: 개수}}. reason은 화면 문구 키(W3에서 한국어 문구로).
## - 놓기: 땅 안, 빈 칸이나 물 칸, 가방에 있음, 놓을 수 있는 종류, 십자 모양은 아래가 단단해야 함.
##   물 칸에 놓으면 그 물은 가방으로 돌아온다.
## - 부수기: 빈 칸이 아니고 부술 수 있는 종류. 그 블록(drops)을 가방에 넣는다. 가방이 꽉 차면 부수지 않는다.
##   위에 받침이 필요한 블록(묘목·모닥불)이 있으면 함께 가방으로.


static func place(land: LandData, bag: Dictionary, p: Vector3i, id: String) -> Dictionary:
	var t := land.types
	var num := t.num_of(id)
	if num == 0:
		return _no("unknown")
	if t.placeable[num] == 0:
		return _no("not_placeable")
	if not LandTerrain.in_bounds(p):
		return _no("edge")
	if land.is_broken_at(p):
		return _no("broken")
	# 가구 칸(단단한 가구 두 칸 높이) + 깔개처럼 밟을 수 있는 위층 가구 칸(W3 리뷰: 깔개 위 블록)
	if land.blockers.has(p) or land.no_place.has(p):
		return _no("furniture")
	var cur := land.get_block(p)
	if cur != 0 and t.liquid[cur] == 0:
		return _no("occupied")
	if cur == num:
		return _no("occupied")
	if t.needs_support[num] == 1:
		var below := land.get_block(p + Vector3i.DOWN)
		if below == 0 or t.solid[below] == 0:
			return _no("no_support")
	if not BuildBag.can_take(bag, id):
		return _no("empty_bag")
	var got := {}
	if cur != 0:
		var wid := t.id_of(cur)
		if BuildBag.add(bag, wid) == 0:
			return _no("bag_full")
		got[wid] = 1
	if not land.set_block(p, num):
		if cur != 0:
			BuildBag.take(bag, t.id_of(cur))
		return _no("limit")
	BuildBag.take(bag, id)
	return {"ok": true, "reason": "", "got": got}


static func dig(land: LandData, bag: Dictionary, p: Vector3i) -> Dictionary:
	var t := land.types
	if not LandTerrain.in_bounds(p):
		return _no("edge")
	if land.is_broken_at(p):
		return _no("broken")
	if land.no_dig.has(p):
		return _no("furniture_floor")
	var cur := land.get_block(p)
	if cur == 0:
		return _no("empty")
	if t.breakable[cur] == 0:
		return _no("unbreakable")
	var drop_id := t.id_of(t.drops[cur])
	var up := p + Vector3i.UP
	var above := land.get_block(up) if LandTerrain.in_bounds(up) else 0
	var pop_above: bool = above != 0 and t.needs_support[above] == 1 and t.solid[cur] == 1
	var above_id := t.id_of(t.drops[above]) if pop_above else ""
	# 가방 자리부터 확인(반만 들어가는 일 없게)
	var need := {drop_id: 1}
	if pop_above:
		need[above_id] = int(need.get(above_id, 0)) + 1
	for k in need.keys():
		if BuildBag.count(bag, k) + int(need[k]) > BuildBag.MAX_STACK:
			return _no("bag_full")
	if not land.set_block(p, 0):
		return _no("limit")
	var got := {}
	BuildBag.add(bag, drop_id)
	got[drop_id] = 1
	if pop_above and land.set_block(up, 0):
		BuildBag.add(bag, above_id)
		got[above_id] = int(got.get(above_id, 0)) + 1
	return {"ok": true, "reason": "", "got": got}


static func _no(reason: String) -> Dictionary:
	return {"ok": false, "reason": reason, "got": {}}
