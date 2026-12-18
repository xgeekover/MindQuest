class_name LearningSlice
extends StateSlice
## topics · answer_log · minigames · codex · facility_stage


func topic(topic_id: String) -> Dictionary:
	var topics := _sec("topics")
	if not topics.has(topic_id):
		topics[topic_id] = SaveSchema.new_topic_progress()
	return topics[topic_id]


func has_topic(topic_id: String) -> bool:
	return _sec("topics").has(topic_id)


## 읽기 전용으로 쓴다. 진행이 없으면 빈 사전.
func topic_or_empty(topic_id: String) -> Dictionary:
	return _sec("topics").get(topic_id, {})


func topic_ids() -> Array:
	return _sec("topics").keys()


func topics_with_stars(min_stars: int) -> int:
	var n := 0
	for k in _sec("topics").keys():
		if int(_sec("topics")[k].get("stars", 0)) >= min_stars:
			n += 1
	return n


func _log() -> Array:
	var d := _state().doc
	if typeof(d.get("answer_log")) != TYPE_ARRAY:
		d["answer_log"] = []
	return d["answer_log"]


func log_answer(entry: Dictionary) -> void:
	_log().append(entry)


func answer_log_size() -> int:
	return _log().size()


func trim_log() -> void:
	SaveSchema.trim_answer_log(_state().doc)


func recent_question_ids(topic_id: String, n: int = 30) -> Array:
	var out: Array = []
	var log := _log()
	for i in range(log.size() - 1, -1, -1):
		if log[i].get("topic", "") == topic_id:
			out.append(String(log[i].get("q", "")))
			if out.size() >= n:
				break
	return out


func minigame_record(mg_id: String) -> Dictionary:
	return _sec("minigames").get(mg_id, {"best": 0, "plays": 0}).duplicate()


func set_minigame_record(mg_id: String, rec: Dictionary) -> void:
	_sec("minigames")[mg_id] = rec


func minigame_count() -> int:
	return _sec("minigames").size()


func has_codex(codex_id: String) -> bool:
	return _sec("codex").has(codex_id)


func unlock_codex(codex_id: String, now: String) -> bool:
	if codex_id == "" or has_codex(codex_id):
		return false
	_sec("codex")[codex_id] = now
	return true


func codex_count() -> int:
	return _sec("codex").size()


func facility_stage(facility_id: String) -> int:
	return int(_sec("facility_stage").get(facility_id, 0))


func set_facility_stage(facility_id: String, stage: int) -> void:
	_sec("facility_stage")[facility_id] = stage
