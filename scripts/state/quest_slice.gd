class_name QuestSlice
extends StateSlice
## quests · flags (E1 골격, E3에서 본격 사용)
## quests = {"active": {<id>: {"step": "s1", "counters": {}}}, "done": {<id>: <완료 시각>}, "tracked": <id 또는 "">}


func flag(name: String) -> bool:
	return bool(_sec("flags").get(name, false))


func set_flag(name: String, value: bool = true) -> void:
	if value:
		_sec("flags")[name] = true
	else:
		_sec("flags").erase(name)


func _sub(key: String) -> Dictionary:
	var q := _sec("quests")
	if typeof(q.get(key)) != TYPE_DICTIONARY:
		q[key] = {}
	return q[key]


func is_done(quest_id: String) -> bool:
	return _sec("quests").get("done", {}).has(quest_id)


func is_active(quest_id: String) -> bool:
	return _sec("quests").get("active", {}).has(quest_id)


func active_ids() -> Array:
	return _sec("quests").get("active", {}).keys()


func done_ids() -> Array:
	return _sec("quests").get("done", {}).keys()


func done_count() -> int:
	return _sec("quests").get("done", {}).size()


## 진행 기록 복사본. 없으면 빈 사전.
func progress(quest_id: String) -> Dictionary:
	var p = _sec("quests").get("active", {}).get(quest_id)
	return p.duplicate(true) if typeof(p) == TYPE_DICTIONARY else {}


func set_progress(quest_id: String, p: Dictionary) -> void:
	_sub("active")[quest_id] = p.duplicate(true)


## 완료로 옮긴다. 진행 기록은 지운다. 추적 중이었으면 추적도 비운다.
func mark_done(quest_id: String, now: String) -> void:
	_sub("active").erase(quest_id)
	_sub("done")[quest_id] = now
	if tracked() == quest_id:
		set_tracked("")


func tracked() -> String:
	return String(_sec("quests").get("tracked", ""))


func set_tracked(quest_id: String) -> void:
	_sec("quests")["tracked"] = quest_id
