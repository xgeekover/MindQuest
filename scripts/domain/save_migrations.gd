class_name SaveMigrations
extends RefCounted
## 저장 문서 버전 체인 (ADR-007, docs/expansion/04_SAVE_MIGRATION.md).
## 단계 함수는 순수 함수다: 입력을 깊은 복사한 뒤 바꾼 결과를 돌려주고, 입력은 건드리지 않는다.
## 파일 입출력·시각 읽기는 하지 않는다(시각은 호출하는 쪽이 넘긴다).

const CURRENT := 2

## 1.1.0 missions.json의 main 순서를 고정한 상수. 콘텐츠가 바뀌어도 변환 결과가 같아야 하므로
## 실행 중 콘텐츠에서 계산하지 않는다.
const V1_MAIN_ORDER := ["main_tutorial", "main_math", "main_digital", "main_science", "main_library",
	"main_museum", "main_workshop", "main_all2", "main_shining", "main_city"]

## v1에서 값을 바꾸지 않고 옮기는 최상위 키(§4.1).
const V1_KEPT_KEYS := ["profile", "avatar", "topics", "answer_log", "inventory", "achievements", "codex",
	"decor", "minigames", "stats", "facility_stage"]

## v2에서 새로 생기는 통계 키(§4.3).
const V2_NEW_STATS := ["quests", "requests", "projects", "creations_saved", "spots"]


## v2에서 새로 생기는 키와 기본값. 늘 새 사본을 돌려준다.
static func v2_new_keys() -> Dictionary:
	return {
		"quests": {"active": {}, "done": {}, "tracked": ""},
		"town": {"td_points": 0, "td_seeded": false, "facility_upgrades": {}, "hearts": {},
			"requests": {"day": "", "list": {}}},
		"world": {"region": "town", "unlocked": ["town"], "visited_spots": {}},
		"studio": {"home": {"cells": {}}, "creations": []},
		"pets": {},
		"projects": {"active": {}, "done": {}},
		"wardrobe": {"sets": []},
		# A4(ADR-018): 모험 기록. worlds 열린 세계, stages {스테이지 id: 최고 기록}, bosses 친구가 된 보스의 세계,
		# assist 도움 모드(null이면 학년군 기본값). 2.0.0은 이 키를 모르지만 fill_missing_v2가 모르는 키를 지우지 않는다.
		"adventure": {"worlds": [], "stages": {}, "bosses": [], "assist": null},
	}


## doc을 from 버전에서 to 버전으로 올린다. {ok, doc, error}
## from > to이거나 단계가 없으면 실패. 각 단계 뒤에 그 버전의 검증을 통과해야 한다.
static func run(doc: Dictionary, from: int, to: int, app_version: String, now: String) -> Dictionary:
	if from > to:
		return {"ok": false, "doc": {}, "error": "cannot downgrade %d -> %d" % [from, to]}
	var cur := doc.duplicate(true)
	for v in range(from, to):
		match v:
			1:
				cur = v1_to_v2(cur, app_version, now)
			_:
				return {"ok": false, "doc": {}, "error": "no migration step from %d" % v}
		var errors := validate_version(cur, v + 1)
		if not errors.is_empty():
			return {"ok": false, "doc": {}, "error": "v%d: %s" % [v + 1, ", ".join(PackedStringArray(errors))]}
	return {"ok": true, "doc": cur, "error": ""}


## v1 → v2 (§4.2~4.5). 멱등: v1_to_v2(v1_to_v2(x)) == v1_to_v2(x) (app.migrated_at 제외 없음, 같은 now면 같음).
static func v1_to_v2(src: Dictionary, app_version: String, now: String) -> Dictionary:
	var d := src.duplicate(true)
	# 미션: main_index → main_done(id 배열). 원래 값은 legacy_main_index로 보존.
	var m: Dictionary = d.get("missions", {}) if typeof(d.get("missions")) == TYPE_DICTIONARY else {}
	var done: Array = []
	if typeof(m.get("main_done")) == TYPE_ARRAY:
		done = m["main_done"].duplicate()
	if m.has("main_index"):
		var idx := clampi(int(m.get("main_index", 0)), 0, V1_MAIN_ORDER.size())
		for i in idx:
			if not done.has(V1_MAIN_ORDER[i]):
				done.append(V1_MAIN_ORDER[i])
		if not m.has("legacy_main_index"):
			m["legacy_main_index"] = int(m["main_index"])
		m.erase("main_index")
	m["main_done"] = done
	if not m.has("daily_day"):
		m["daily_day"] = ""
	if not m.has("daily") or typeof(m["daily"]) != TYPE_DICTIONARY:
		m["daily"] = {}
	d["missions"] = m
	# 새 키는 없을 때만 만든다.
	var fresh := v2_new_keys()
	for k in fresh.keys():
		if not d.has(k):
			d[k] = fresh[k]
	if typeof(d.get("avatar")) == TYPE_DICTIONARY:
		for k in ["accessory", "shoes"]:
			if not d["avatar"].has(k):
				d["avatar"][k] = "none"
	if typeof(d.get("stats")) == TYPE_DICTIONARY:
		for k in V2_NEW_STATS:
			if not d["stats"].has(k):
				d["stats"][k] = 0
	if not d.has("flags") or typeof(d["flags"]) != TYPE_DICTIONARY:
		d["flags"] = {}
	if done.size() >= V1_MAIN_ORDER.size() and _all_in(done, V1_MAIN_ORDER):
		d["flags"]["ch1_done"] = true
	if not d.has("app") or typeof(d["app"]) != TYPE_DICTIONARY:
		d["app"] = {}
	var app: Dictionary = d["app"]
	if not app.has("migrated_from"):
		app["migrated_from"] = int(src.get("schema_version", 1))
	if not app.has("migrated_at"):
		app["migrated_at"] = now
	app["written_by"] = app_version
	app["min_reader"] = 2
	d["schema_version"] = 2
	return d


## 버전별 검증. 빈 배열이면 정상.
static func validate_version(d: Dictionary, version: int) -> Array:
	var errors := SaveSchema.validate_common(d)
	if version >= 2:
		if int(d.get("schema_version", 0)) < 2:
			errors.append("schema_version below 2")
		var m = d.get("missions")
		if typeof(m) != TYPE_DICTIONARY or typeof(m.get("main_done")) != TYPE_ARRAY:
			errors.append("missions.main_done missing")
		elif m.has("main_index"):
			errors.append("missions.main_index must not remain in v2")
		for k in ["app", "flags", "quests", "town", "world", "studio", "pets", "projects", "wardrobe"]:
			if typeof(d.get(k)) != TYPE_DICTIONARY:
				errors.append("missing or invalid '%s'" % k)
		if typeof(d.get("app")) == TYPE_DICTIONARY and int(d["app"].get("min_reader", 0)) < 1:
			errors.append("app.min_reader missing")
	return errors


## 이 실행 파일(CURRENT)이 안전하게 쓸 수 있는 문서인가. 아니면 읽기 전용으로만 연다.
static func is_writable(d: Dictionary) -> bool:
	var app = d.get("app", {})
	var min_reader := int(app.get("min_reader", 1)) if typeof(app) == TYPE_DICTIONARY else 1
	return int(d.get("schema_version", 0)) <= CURRENT and min_reader <= CURRENT


## 같은 v2 안에서 새로 더해진 키를 채운다(빠진 키 보충, §5). 있는 값과 모르는 키는 그대로 둔다.
static func fill_missing_v2(d: Dictionary) -> void:
	var fresh := v2_new_keys()
	for k in fresh.keys():
		if not d.has(k):
			d[k] = fresh[k]
		elif typeof(d[k]) == TYPE_DICTIONARY and typeof(fresh[k]) == TYPE_DICTIONARY:
			for sub in fresh[k].keys():
				if not d[k].has(sub):
					d[k][sub] = fresh[k][sub]
	if not d.has("flags"):
		d["flags"] = {}


## 저장 직전 도장: 이 문서를 쓴 버전과 읽는 데 필요한 최소 스키마.
static func stamp(d: Dictionary, app_version: String) -> void:
	if not d.has("app") or typeof(d["app"]) != TYPE_DICTIONARY:
		d["app"] = {}
	d["app"]["written_by"] = app_version
	d["app"]["min_reader"] = max(2, int(d["app"].get("min_reader", 2)))


static func _all_in(have: Array, need: Array) -> bool:
	for x in need:
		if not have.has(x):
			return false
	return true
