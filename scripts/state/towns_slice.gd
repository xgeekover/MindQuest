class_name TownsSlice
extends StateSlice
## towns: 다른 마을에서 한 일(S4~, PLAN_S §8). {"snow_town": {"snowman": {…}, "seen": {열쇠: true}}}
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
