class_name SaveSchema
extends RefCounted
## 저장 문서 스키마 기본값·검증 (docs/04_ERD.md, docs/expansion/04_SAVE_MIGRATION.md).
## 2.0.0부터 새 문서는 v2로 만든다. v1 → v2 변환은 SaveMigrations가 맡는다.

const VERSION := SaveMigrations.CURRENT
const ANSWER_LOG_MAX := 500
const DEFAULT_AVATAR := {
	"skin": "#f2c8a0", "hair": "#4a3020", "outfit": "#4f8ef7", "hat": "none", "pet": "none",
	"accessory": "none", "shoes": "none",
}


## 새 캐릭터 문서(v2). app.written_by는 저장할 때 SaveMigrations.stamp가 채운다.
## grade(Q4, OD-Q02): 1~6학년. 0이면 학년군의 낮은 학년으로 본다(ProfileSlice.grade).
static func default_save(nickname: String, band: int, avatar: Dictionary, now: String = "", grade: int = 0) -> Dictionary:
	if now == "":
		now = Time.get_datetime_string_from_system()
	var av: Dictionary = DEFAULT_AVATAR.duplicate()
	for k in avatar.keys():
		av[k] = avatar[k]
	var d := {
		"schema_version": VERSION,
		"app": {"written_by": "", "min_reader": 2},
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
		"missions": {"main_done": [], "daily_day": "", "daily": {}},
		"decor": {},
		"minigames": {},
		"stats": {"answers": 0, "correct": 0, "sessions": 0, "minigames": 0, "hints": 0, "creations": 0,
			"purchases": 0, "perfect_sessions": 0},
		"facility_stage": {},
		"flags": {},
	}
	for k in SaveMigrations.V2_NEW_STATS:
		d["stats"][k] = 0
	var fresh := SaveMigrations.v2_new_keys()
	for k in fresh.keys():
		d[k] = fresh[k]
	if grade >= 1 and grade <= 6:
		d["profile"]["grade"] = grade
		d["profile"]["band"] = ProfileSlice.band_of_grade(grade)
	return d


static func new_topic_progress() -> Dictionary:
	return {"level": 1, "attempts": 0, "correct": 0, "correct_d2": 0, "correct_d3": 0,
		"stars": 0, "recent": [], "wrong_streak": 0, "last_played": ""}


## v1·v2 공통 검증. 문제가 있으면 오류 문자열 배열(비어 있으면 정상).
static func validate_common(data) -> Array:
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
		# Q7 fuzz: 숫자가 아닌 값은 int()가 엔진 오류를 내므로 먼저 형을 본다
		for key in ["coins", "band"]:
			if p.has(key) and not typeof(p[key]) in [TYPE_INT, TYPE_FLOAT]:
				errors.append("profile.%s not a number" % key)
		if p.has("coins") and typeof(p["coins"]) in [TYPE_INT, TYPE_FLOAT] and int(p["coins"]) < 0:
			errors.append("profile.coins negative")
		if p.has("band") and typeof(p["band"]) in [TYPE_INT, TYPE_FLOAT] and not int(p["band"]) in [1, 2, 3]:
			errors.append("profile.band out of range")
	return errors


## 문서 자체의 schema_version 기준 검증(v1 문서는 v1 규칙, v2 이상은 v2 규칙).
static func validate(data) -> Array:
	if typeof(data) != TYPE_DICTIONARY:
		return ["root is not a dictionary"]
	if int(data.get("schema_version", 0)) >= 2:
		return SaveMigrations.validate_version(data, 2)
	return validate_common(data)


## v1 문서의 빠진 키를 v1 기본값으로 채운다(1.1.0 migrate와 같은 규칙). v1 → v2 변환 직전에만 쓴다.
static func fill_missing_v1(data: Dictionary) -> Dictionary:
	var d := data.duplicate(true)
	var base := {
		"avatar": {"skin": "#f2c8a0", "hair": "#4a3020", "outfit": "#4f8ef7", "hat": "none", "pet": "none"},
		"topics": {}, "answer_log": [], "inventory": {}, "achievements": {}, "codex": {},
		"missions": {"main_index": 0, "daily_day": "", "daily": {}}, "decor": {}, "minigames": {},
		"stats": {"answers": 0, "correct": 0, "sessions": 0, "minigames": 0, "hints": 0, "creations": 0,
			"purchases": 0, "perfect_sessions": 0},
		"facility_stage": {},
	}
	for key in base.keys():
		if not d.has(key):
			d[key] = base[key]
		elif typeof(base[key]) == TYPE_DICTIONARY and typeof(d[key]) == TYPE_DICTIONARY and key in ["avatar", "stats", "missions"]:
			for sub in base[key].keys():
				if not d[key].has(sub):
					d[key][sub] = base[key][sub]
	if typeof(d.get("profile")) == TYPE_DICTIONARY:
		var p_base := {"level": 1, "exp": 0, "coins": 50, "play_seconds": 0, "tutorial_done": false,
			"created_at": "", "updated_at": ""}
		for sub in p_base.keys():
			if not d["profile"].has(sub):
				d["profile"][sub] = p_base[sub]
	return d


static func trim_answer_log(data: Dictionary) -> void:
	var log: Array = data.get("answer_log", [])
	while log.size() > ANSWER_LOG_MAX:
		log.pop_front()
