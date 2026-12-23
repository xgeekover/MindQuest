class_name ContentRegistry
extends RefCounted
## 콘텐츠 팩 읽기 (ADR-009). content/manifest.json의 load_order대로 팩을 읽어 종류별로 합친다.
## - id가 겹치면 덮어쓰지 않고 오류로 남긴다(뒤 팩의 항목은 버린다).
## - core 팩은 1.x 파일을 옮기지 않고 그대로 가리킨다.
## - tools/validate_content.py가 같은 규칙으로 검사한다.

const KINDS := ["facilities", "questions", "codex", "items", "achievements", "missions", "npcs", "minigames",
	"bonds", "requests", "upgrades", "town_props", "quests", "projects", "pets", "regions", "sources",
	"adv_worlds", "adv_stages", "adv_enemies", "build_blocks", "build_shop", "adv_islands", "towns"]

var base: String
var errors: Array = []
var packs: Array = []   # 읽은 팩 id 순서
## manifest optional에 있는데 폴더가 없어 건너뛴 팩(2.0.0: 검수 전 지역 팩을 빼고 내보낸 빌드).
var skipped: Array = []
## 팩마다 교사 검수 상태(manifest의 review). 없으면 "". E4부터 projects 팩이 쓴다(OD-09).
var reviews := {}
## 종류별 결과. missions는 {"main": [], "daily_pool": []}, questions는 문항 배열.
var data := {}


func _init(base_dir: String = "res://content") -> void:
	base = base_dir


func load_all() -> ContentRegistry:
	errors.clear()
	packs.clear()
	skipped.clear()
	reviews.clear()
	data = {"facilities": [], "questions": [], "codex": [], "items": [], "achievements": [],
		"missions": {"main": [], "daily_pool": []}, "npcs": [], "minigames": [],
		"bonds": [], "requests": [], "upgrades": [], "town_props": [], "quests": [], "projects": [], "pets": [], "regions": [], "sources": [],
		"adv_worlds": [], "adv_stages": [], "adv_enemies": [], "build_blocks": [], "build_shop": [], "adv_islands": [], "towns": []}
	var manifest = _read_json("manifest.json")
	if typeof(manifest) != TYPE_DICTIONARY:
		errors.append("manifest.json missing or invalid")
		return self
	var seen := {}   # "kind:id" -> pack
	var defs: Dictionary = manifest.get("packs", {})
	var optional: Array = manifest.get("optional", [])
	for pack_id in manifest.get("load_order", []):
		var pid := String(pack_id)
		var def = defs.get(pid)
		var dir := ""
		if def == null:
			dir = "packs/%s" % pid
			if optional.has(pid) and not FileAccess.file_exists("%s/%s/manifest.json" % [base, dir]):
				skipped.append(pid)
				continue
			def = _read_json(dir + "/manifest.json")
		if typeof(def) != TYPE_DICTIONARY:
			errors.append("pack %s: manifest missing" % pid)
			continue
		for req in def.get("requires", []):
			if not packs.has(String(req)):
				errors.append("pack %s: requires %s which is not loaded before it" % [pid, req])
		packs.append(pid)
		reviews[pid] = String(def.get("review", ""))
		var files: Dictionary = def.get("files", {})
		for kind in files.keys():
			if not kind in KINDS:
				errors.append("pack %s: unknown kind %s" % [pid, kind])
				continue
			for rel in files[kind]:
				var path := String(rel) if dir == "" else "%s/%s" % [dir, rel]
				_merge(pid, String(kind), _read_json(path), seen)
	return self


func _merge(pid: String, kind: String, doc, seen: Dictionary) -> void:
	if doc == null:
		return
	match kind:
		"missions":
			if typeof(doc) != TYPE_DICTIONARY:
				errors.append("%s: missions must be an object" % pid)
				return
			for list_name in ["main", "daily_pool"]:
				for m in doc.get(list_name, []):
					if _claim(seen, "mission", m, pid):
						data["missions"][list_name].append(m)
		"questions":
			var arr: Array = doc.get("questions", []) if typeof(doc) == TYPE_DICTIONARY else []
			for q in arr:
				if _claim(seen, "question", q, pid):
					data["questions"].append(q)
		_:
			if typeof(doc) != TYPE_ARRAY:
				errors.append("%s: %s must be an array" % [pid, kind])
				return
			for entry in doc:
				if _claim(seen, kind, entry, pid):
					if kind == "projects":
						entry["_pack"] = pid
					if kind == "facilities":
						for t in entry.get("topics", []).duplicate():
							if not _claim(seen, "topic", t, pid):
								entry["topics"].erase(t)
					data[kind].append(entry)


func _claim(seen: Dictionary, kind: String, entry, pid: String) -> bool:
	if typeof(entry) != TYPE_DICTIONARY or not entry.has("id"):
		errors.append("%s: %s entry without id" % [pid, kind])
		return false
	var key := "%s:%s" % [kind, entry["id"]]
	if seen.has(key):
		errors.append("%s id %s in pack %s already defined by pack %s" % [kind, entry["id"], pid, seen[key]])
		return false
	seen[key] = pid
	entry["_pack"] = pid
	return true


func _read_json(rel: String):
	var path := "%s/%s" % [base, rel]
	if not FileAccess.file_exists(path):
		errors.append("missing " + path)
		return null
	var f := FileAccess.open(path, FileAccess.READ)
	var json := JSON.new()
	if json.parse(f.get_as_text()) != OK:
		errors.append("%s parse error line %d: %s" % [path, json.get_error_line(), json.get_error_message()])
		return null
	return JsonUtil.normalize(json.data)
