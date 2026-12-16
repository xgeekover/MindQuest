class_name DailyMissions
extends RefCounted
## 날짜 문자열로 오늘의 미션을 결정적으로 고른다(오프라인, 서버 없음).


static func pick(day: String, pool: Array, count: int) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(day)
	var copy := pool.duplicate()
	var out: Array = []
	while out.size() < count and not copy.is_empty():
		var i := rng.randi_range(0, copy.size() - 1)
		out.append(copy[i])
		copy.remove_at(i)
	return out


static func today() -> String:
	var d := Time.get_date_dict_from_system()
	return "%04d-%02d-%02d" % [d["year"], d["month"], d["day"]]
