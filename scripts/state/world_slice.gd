class_name WorldSlice
extends StateSlice
## world: 지금 있는 지역, 열린 지역 (E1 골격)


func region() -> String:
	return String(_sec("world").get("region", "town"))


func set_region(region_id: String) -> void:
	_sec("world")["region"] = region_id


func is_unlocked(region_id: String) -> bool:
	return region_id == "town" or Array(_sec("world").get("unlocked", ["town"])).has(region_id)


func unlock(region_id: String) -> void:
	var w := _sec("world")
	if typeof(w.get("unlocked")) != TYPE_ARRAY:
		w["unlocked"] = ["town"]
	if not w["unlocked"].has(region_id):
		w["unlocked"].append(region_id)


## 건물 열림(E3 행동 unlock_building). 건물 배치는 E5에서 쓴다. 지금은 기록만 한다.
func building_unlocked(building_id: String) -> bool:
	return Array(_sec("world").get("buildings", [])).has(building_id)


func unlock_building(building_id: String) -> void:
	var w := _sec("world")
	if typeof(w.get("buildings")) != TYPE_ARRAY:
		w["buildings"] = []
	if not w["buildings"].has(building_id):
		w["buildings"].append(building_id)


## 지역 탐험 표식(E7). visited_spots = {지역 id: [찾은 표식 id]}. 1.x·E6 세이브에는 빈 {}로 이미 있다.
func spots_found(region_id: String) -> Array:
	var vs = _sec("world").get("visited_spots", {})
	if typeof(vs) != TYPE_DICTIONARY or typeof(vs.get(region_id)) != TYPE_ARRAY:
		return []
	return vs[region_id]


## 처음 찾은 표식이면 기록하고 true.
func mark_spot(region_id: String, marker_id: String) -> bool:
	var w := _sec("world")
	if typeof(w.get("visited_spots")) != TYPE_DICTIONARY:
		w["visited_spots"] = {}
	var vs: Dictionary = w["visited_spots"]
	if typeof(vs.get(region_id)) != TYPE_ARRAY:
		vs[region_id] = []
	if vs[region_id].has(marker_id):
		return false
	vs[region_id].append(marker_id)
	return true
