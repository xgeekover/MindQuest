class_name TownSlice
extends StateSlice
## town (E2). 1.1.0 마을 등급(facility_stage 합)과는 따로 센다(ADR-008).
## {td_points, td_seeded, facility_upgrades{fid: 4|5}, hearts{npc: {pts, talk_day}},
##  requests{day, list{req_id: {counters{}, done, claimed}}}}
## 값은 더하거나 켜기만 한다. 줄이는 함수는 두지 않는다(ADR-013).


func _town() -> Dictionary:
	return _sec("town")


func td_points() -> int:
	return int(_town().get("td_points", 0))


func td_seeded() -> bool:
	return bool(_town().get("td_seeded", false))


func add_td_points(n: int) -> void:
	if n > 0:
		_town()["td_points"] = td_points() + n


## 첫 TD를 한 번만 넣는다. 이미 넣었으면 아무것도 하지 않고 false.
func seed_td(points: int) -> bool:
	if td_seeded():
		return false
	_town()["td_points"] = td_points() + maxi(points, 0)
	_town()["td_seeded"] = true
	return true


func _sub(key: String) -> Dictionary:
	if typeof(_town().get(key)) != TYPE_DICTIONARY:
		_town()[key] = {}
	return _town()[key]


# ---------------------------------------------------------------- 시설 발전(4·5)

func upgrade_level(facility_id: String) -> int:
	return int(_sub("facility_upgrades").get(facility_id, 0))


func upgrades() -> Dictionary:
	return _sub("facility_upgrades")


## 단계는 올라가기만 한다.
func set_upgrade_level(facility_id: String, level: int) -> void:
	if level > upgrade_level(facility_id):
		_sub("facility_upgrades")[facility_id] = level


# ---------------------------------------------------------------- 친밀도

func _bond(npc_id: String) -> Dictionary:
	var h := _sub("hearts")
	if typeof(h.get(npc_id)) != TYPE_DICTIONARY:
		h[npc_id] = {"pts": 0, "talk_day": ""}
	return h[npc_id]


func heart_points(npc_id: String) -> int:
	var h := _sub("hearts")
	if typeof(h.get(npc_id)) != TYPE_DICTIONARY:
		return 0
	return int(h[npc_id].get("pts", 0))


func add_heart_points(npc_id: String, n: int) -> void:
	if n > 0:
		var b := _bond(npc_id)
		b["pts"] = int(b.get("pts", 0)) + n


func talk_day(npc_id: String) -> String:
	var h := _sub("hearts")
	if typeof(h.get(npc_id)) != TYPE_DICTIONARY:
		return ""
	return String(h[npc_id].get("talk_day", ""))


func set_talk_day(npc_id: String, day: String) -> void:
	_bond(npc_id)["talk_day"] = day


# ---------------------------------------------------------------- 부탁

func _requests() -> Dictionary:
	var r := _sub("requests")
	if typeof(r.get("list")) != TYPE_DICTIONARY:
		r["list"] = {}
	return r


func requests_day() -> String:
	return String(_requests().get("day", ""))


## 오늘의 부탁 상태 {req_id: {counters, done, claimed}}.
func request_states() -> Dictionary:
	return _requests()["list"]


## 날짜가 바뀌면 목록을 새로 둔다. 지난 부탁은 사라질 뿐 다른 값은 건드리지 않는다.
func reset_requests(day: String, ids: Array) -> void:
	var list := {}
	for id in ids:
		list[String(id)] = {"counters": {}, "done": false, "claimed": false}
	var r := _requests()
	r["day"] = day
	r["list"] = list


func set_request_counters(req_id: String, counters: Dictionary) -> void:
	if request_states().has(req_id):
		request_states()[req_id]["counters"] = counters


func mark_request_done(req_id: String) -> void:
	if request_states().has(req_id):
		request_states()[req_id]["done"] = true


func mark_request_claimed(req_id: String) -> void:
	if request_states().has(req_id):
		request_states()[req_id]["claimed"] = true
