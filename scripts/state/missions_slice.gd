class_name MissionsSlice
extends StateSlice
## missions(main_done · daily) · achievements


func main_done() -> Array:
	var m := _sec("missions")
	if typeof(m.get("main_done")) != TYPE_ARRAY:
		m["main_done"] = []
	return m["main_done"]


func is_main_done(mission_id: String) -> bool:
	return main_done().has(mission_id)


func mark_main_done(mission_id: String) -> void:
	if not is_main_done(mission_id):
		main_done().append(mission_id)


func daily_day() -> String:
	return String(_sec("missions").get("daily_day", ""))


func daily() -> Dictionary:
	var m := _sec("missions")
	if typeof(m.get("daily")) != TYPE_DICTIONARY:
		m["daily"] = {}
	return m["daily"]


func reset_daily(day: String, entries: Dictionary) -> void:
	_sec("missions")["daily_day"] = day
	_sec("missions")["daily"] = entries


func mark_daily_claimed(mission_id: String) -> void:
	if daily().has(mission_id):
		daily()[mission_id]["claimed"] = true


func has_achievement(id: String) -> bool:
	return _sec("achievements").has(id)


func record_achievement(id: String, now: String) -> void:
	_sec("achievements")[id] = now


func achievement_count() -> int:
	return _sec("achievements").size()
