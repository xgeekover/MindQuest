extends Node
## 교육 콘텐츠·게임 데이터 로더 (res://content/*.json). 읽기 전용.

const BASE := "res://content"
const FACILITY_FILES := ["math", "science", "library", "museum", "digital", "workshop"]

var _facilities: Array = []
var _facility_by_id := {}
var _topic_by_id := {}
var _questions_by_topic := {}
var _codex_by_id := {}
var _codex_by_topic := {}
var _items: Array = []
var _item_by_id := {}
var _achievements: Array = []
var _missions := {}
var _npcs: Array = []
var _minigames: Array = []
var _minigame_by_id := {}
var load_errors: Array = []


func _ready() -> void:
	reload()


func reload() -> void:
	load_errors.clear()
	_facilities = _read_array("facilities.json")
	_facility_by_id.clear()
	_topic_by_id.clear()
	for f in _facilities:
		_facility_by_id[f["id"]] = f
		for t in f.get("topics", []):
			t["facility"] = f["id"]
			_topic_by_id[t["id"]] = t
	_questions_by_topic.clear()
	for name in FACILITY_FILES:
		var doc = _read_json("questions/%s.json" % name)
		if typeof(doc) != TYPE_DICTIONARY:
			continue
		for q in doc.get("questions", []):
			var tid := String(q.get("topic", ""))
			if not _topic_by_id.has(tid):
				load_errors.append("question %s has unknown topic %s" % [q.get("id", "?"), tid])
				continue
			q["band"] = int(_topic_by_id[tid]["band"])
			q["facility"] = name
			if not _questions_by_topic.has(tid):
				_questions_by_topic[tid] = []
			_questions_by_topic[tid].append(q)
	_codex_by_id.clear()
	_codex_by_topic.clear()
	for c in _read_array("codex.json"):
		_codex_by_id[c["id"]] = c
		if c.has("topic"):
			_codex_by_topic[c["topic"]] = c
	_items = _read_array("items.json")
	_item_by_id.clear()
	for it in _items:
		_item_by_id[it["id"]] = it
	_achievements = _read_array("achievements.json")
	var m = _read_json("missions.json")
	_missions = m if typeof(m) == TYPE_DICTIONARY else {}
	_npcs = _read_array("npcs.json")
	_minigames = _read_array("minigames.json")
	_minigame_by_id.clear()
	for mg in _minigames:
		_minigame_by_id[mg["id"]] = mg
	if not load_errors.is_empty():
		for e in load_errors:
			push_warning("Content: " + String(e))


func facilities() -> Array:
	return _facilities


func facility(id: String) -> Dictionary:
	return _facility_by_id.get(id, {})


func topic(id: String) -> Dictionary:
	return _topic_by_id.get(id, {})


func all_topics() -> Array:
	return _topic_by_id.values()


func topics_for(facility_id: String, band: int) -> Array:
	var out: Array = []
	for t in facility(facility_id).get("topics", []):
		if int(t["band"]) == band:
			out.append(t)
	return out


func questions_for(topic_id: String) -> Array:
	return _questions_by_topic.get(topic_id, [])


func question_count() -> int:
	var n := 0
	for k in _questions_by_topic.keys():
		n += _questions_by_topic[k].size()
	return n


func codex_entry(id: String) -> Dictionary:
	return _codex_by_id.get(id, {})


func codex_for_topic(topic_id: String) -> Dictionary:
	return _codex_by_topic.get(topic_id, {})


func codex_entries() -> Array:
	return _codex_by_id.values()


func items() -> Array:
	return _items


func item(id: String) -> Dictionary:
	return _item_by_id.get(id, {})


func achievements() -> Array:
	return _achievements


func main_missions() -> Array:
	return _missions.get("main", [])


func daily_pool() -> Array:
	return _missions.get("daily_pool", [])


func npcs() -> Array:
	return _npcs


func minigames_for(facility_id: String, band: int) -> Array:
	var out: Array = []
	for mg in _minigames:
		if mg.get("facility", "") == facility_id and int(band) in mg.get("bands", [1, 2, 3]):
			out.append(mg)
	return out


func minigame(id: String) -> Dictionary:
	return _minigame_by_id.get(id, {})


func minigames() -> Array:
	return _minigames


func _read_array(rel: String) -> Array:
	var v = _read_json(rel)
	if typeof(v) == TYPE_ARRAY:
		return v
	return []


func _read_json(rel: String):
	var path := "%s/%s" % [BASE, rel]
	if not FileAccess.file_exists(path):
		load_errors.append("missing " + path)
		return null
	var f := FileAccess.open(path, FileAccess.READ)
	var json := JSON.new()
	var err := json.parse(f.get_as_text())
	if err != OK:
		load_errors.append("%s parse error line %d: %s" % [path, json.get_error_line(), json.get_error_message()])
		return null
	return JsonUtil.normalize(json.data)
