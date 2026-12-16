class_name SaveSchema
extends RefCounted
## 저장 문서 스키마 v1 기본값·검증·마이그레이션 (docs/04_ERD.md).

const VERSION := 1
const ANSWER_LOG_MAX := 500
const DEFAULT_AVATAR := {
	"skin": "#f2c8a0", "hair": "#4a3020", "outfit": "#4f8ef7", "hat": "none", "pet": "none",
}


static func default_save(nickname: String, band: int, avatar: Dictionary) -> Dictionary:
	var now := Time.get_datetime_string_from_system()
	var av: Dictionary = DEFAULT_AVATAR.duplicate()
	for k in avatar.keys():
		av[k] = avatar[k]
	return {
		"schema_version": VERSION,
		"profile": {
			"nickname": nickname, "band": clampi(band, 1, 3), "level": 1, "exp": 0, "coins": 50,
			"created_at": now, "updated_at": now, "play_seconds": 0, "tutorial_done": false,
		},
		"avatar": av,
		"topics": {},
		"answer_log": [],
		"inventory": {},
		"achievements": {},
		"codex": {},
		"missions": {"main_index": 0, "daily_day": "", "daily": {}},
		"decor": {},
		"minigames": {},
		"stats": {"answers": 0, "correct": 0, "sessions": 0, "minigames": 0, "hints": 0, "creations": 0,
			"purchases": 0, "perfect_sessions": 0},
		"facility_stage": {},
	}


static func new_topic_progress() -> Dictionary:
	return {"level": 1, "attempts": 0, "correct": 0, "correct_d2": 0, "correct_d3": 0,
		"stars": 0, "recent": [], "wrong_streak": 0, "last_played": ""}


## 문제가 있으면 오류 문자열 배열을 돌려준다(비어 있으면 정상).
static func validate(data) -> Array:
	var errors: Array = []
	if typeof(data) != TYPE_DICTIONARY:
		return ["root is not a dictionary"]
	if int(data.get("schema_version", 0)) < 1:
		errors.append("missing schema_version")
	for key in ["profile", "avatar", "topics", "inventory", "achievements", "codex", "missions", "decor", "minigames", "stats"]:
		if not data.has(key) or typeof(data[key]) != TYPE_DICTIONARY:
			errors.append("missing or invalid '%s'" % key)
	if data.has("answer_log") and typeof(data["answer_log"]) != TYPE_ARRAY:
		errors.append("answer_log is not an array")
	if data.has("profile") and typeof(data["profile"]) == TYPE_DICTIONARY:
		var p: Dictionary = data["profile"]
		for key in ["nickname", "band", "level", "exp", "coins"]:
			if not p.has(key):
				errors.append("profile.%s missing" % key)
		if p.has("coins") and int(p["coins"]) < 0:
			errors.append("profile.coins negative")
		if p.has("band") and not int(p["band"]) in [1, 2, 3]:
			errors.append("profile.band out of range")
	return errors


## 이전 버전 문서를 현재 버전으로 올린다. 누락 키는 기본값으로 채운다(앞으로의 호환성).
static func migrate(data: Dictionary) -> Dictionary:
	var d := data.duplicate(true)
	var base := default_save(String(d.get("profile", {}).get("nickname", "탐험가")), int(d.get("profile", {}).get("band", 1)), {})
	for key in base.keys():
		if not d.has(key):
			d[key] = base[key]
		elif typeof(base[key]) == TYPE_DICTIONARY and typeof(d[key]) == TYPE_DICTIONARY:
			for sub in base[key].keys():
				if not d[key].has(sub) and key in ["profile", "avatar", "stats", "missions"]:
					d[key][sub] = base[key][sub]
	d["schema_version"] = VERSION
	return d


static func trim_answer_log(data: Dictionary) -> void:
	var log: Array = data.get("answer_log", [])
	while log.size() > ANSWER_LOG_MAX:
		log.pop_front()
