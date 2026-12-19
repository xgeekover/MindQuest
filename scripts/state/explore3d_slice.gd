class_name Explore3dSlice
extends StateSlice
## explore3d: 3D 탐험 섬 기록(W4, docs/world3d/03 §6·§9).
## {"islands": {섬 id: {"pieces": int, "opened": [조각으로 연 색 블록 id], "chests": [연 상자 id]}}}
## 구역(등불)·별·도감 카드·보스 기록은 옆 시점과 같은 adventure 칸을 그대로 쓴다(같은 스테이지 id, OD-W02 B).
## 섬 안 자리는 저장하지 않는다(들어오면 아직 켜지 않은 첫 구역의 시작 자리).
## 읽기는 빈 키를 만들지 않는다(2.2.0 세이브를 그대로 둔다). 모르는 하위 키는 지우지 않는다.


func _doc() -> Dictionary:
	var d = _state().doc.get("explore3d")
	return d if typeof(d) == TYPE_DICTIONARY else {}


func _island_r(iid: String) -> Dictionary:
	var isl = _doc().get("islands")
	if typeof(isl) != TYPE_DICTIONARY:
		return {}
	var r = isl.get(iid)
	return r if typeof(r) == TYPE_DICTIONARY else {}


func _island_w(iid: String) -> Dictionary:
	var e := _sec("explore3d")
	if typeof(e.get("islands")) != TYPE_DICTIONARY:
		e["islands"] = {}
	var isl: Dictionary = e["islands"]
	if typeof(isl.get(iid)) != TYPE_DICTIONARY:
		isl[iid] = {}
	var r: Dictionary = isl[iid]
	if not (typeof(r.get("pieces")) in [TYPE_INT, TYPE_FLOAT]):
		r["pieces"] = 0
	for k in ["opened", "chests"]:
		if typeof(r.get(k)) != TYPE_ARRAY:
			r[k] = []
	return r


static func _ids(raw) -> Array:
	var out: Array = []
	if typeof(raw) == TYPE_ARRAY:
		for v in raw:
			if typeof(v) == TYPE_STRING and not out.has(v):
				out.append(v)
	return out


## 모은 블록 조각(아직 블록으로 바꾸지 않은 것, 0 이상)
func pieces(iid: String) -> int:
	var v = _island_r(iid).get("pieces", 0)
	return maxi(0, int(v)) if typeof(v) in [TYPE_INT, TYPE_FLOAT] else 0


func set_pieces(iid: String, n: int) -> void:
	_island_w(iid)["pieces"] = clampi(n, 0, 9999)


func opened(iid: String) -> Array:
	return _ids(_island_r(iid).get("opened"))


func add_opened(iid: String, block_id: String) -> bool:
	var r := _island_w(iid)
	if (r["opened"] as Array).has(block_id):
		return false
	r["opened"].append(block_id)
	return true


func chests(iid: String) -> Array:
	return _ids(_island_r(iid).get("chests"))


func chest_open(iid: String, chest_id: String) -> bool:
	return chests(iid).has(chest_id)


## 상자를 처음 열면 true
func open_chest(iid: String, chest_id: String) -> bool:
	var r := _island_w(iid)
	if (r["chests"] as Array).has(chest_id):
		return false
	r["chests"].append(chest_id)
	return true
