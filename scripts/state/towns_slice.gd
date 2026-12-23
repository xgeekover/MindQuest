class_name TownsSlice
extends StateSlice
## towns: 다른 마을에서 한 일(S4~, PLAN_S §8). {"snow_town": {"snowman": {…}, "seen": {열쇠: true}}}
## D3: {"desert_town": {"bottle": [색 번호…], "waterway": 깬 판 수, "seen": {…}}}
## 저장 형식 번호는 그대로(새 칸 더하기만). 읽기는 빈 키를 만들지 않고, 쓸 때만 만든다.


func _town(town_id: String) -> Dictionary:
	var d = _state().doc.get("towns")
	if typeof(d) != TYPE_DICTIONARY:
		return {}
	var t = d.get(town_id)
	return t if typeof(t) == TYPE_DICTIONARY else {}


func _town_w(town_id: String) -> Dictionary:
	var d := _sec("towns")
	if typeof(d.get(town_id)) != TYPE_DICTIONARY:
		d[town_id] = {}
	return d[town_id]


## 세워 둔 눈사람(없으면 {}).
func snowman(town_id: String) -> Dictionary:
	var s = _town(town_id).get("snowman")
	return SnowmanRules.sanitize(s) if typeof(s) == TYPE_DICTIONARY else {}


func set_snowman(town_id: String, design: Dictionary) -> void:
	_town_w(town_id)["snowman"] = SnowmanRules.sanitize(design)


func seen(town_id: String, key: String) -> bool:
	var s = _town(town_id).get("seen")
	return typeof(s) == TYPE_DICTIONARY and bool(s.get(key, false))


func set_seen(town_id: String, key: String) -> void:
	var t := _town_w(town_id)
	if typeof(t.get("seen")) != TYPE_DICTIONARY:
		t["seen"] = {}
	t["seen"][key] = true


## D3 사막 마을: 광장 선반에 놓은 모래 병(색 번호 배열, 없으면 []).
func bottle(town_id: String) -> Array:
	return SandBottleRules.sanitize(_town(town_id).get("bottle"))


func set_bottle(town_id: String, layers: Array) -> void:
	_town_w(town_id)["bottle"] = SandBottleRules.sanitize(layers)


## D3 오아시스 물길 잇기: 깬 판 수(앞에서부터 차례로, 0~판 수).
func waterway(town_id: String) -> int:
	var v = _town(town_id).get("waterway")
	return clampi(int(v), 0, WaterwayRules.level_count()) if typeof(v) in [TYPE_INT, TYPE_FLOAT] else 0


func set_waterway(town_id: String, n: int) -> void:
	_town_w(town_id)["waterway"] = clampi(n, 0, WaterwayRules.level_count())
