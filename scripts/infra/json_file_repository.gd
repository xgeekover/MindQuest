class_name JsonFileRepository
extends SaveRepository
## JSON 파일 저장소: 원자적 쓰기 + 백업 복구 (ADR-003) + v1 → v2 옮기기 (ADR-007).
##
## 파일(슬롯 N):
##   slot_N.v2.json / .v2.bak.json / .v2.tmp.json   2.0.0부터 읽고 쓰는 파일
##   slot_N.json / slot_N.bak.json                  1.x 기록. **읽기만 한다**(이름 바꾸기·덮어쓰기 없음).
## 1.x 실행 파일은 v2 파일을 모르므로, 2.x를 써 본 뒤 1.x로 돌아가도 예전 기록이 그대로 열린다.

const LOG_PATH := "user://logs/migration.log"

var base_dir: String
var app_version: String


func _init(dir: String = "user://saves", version: String = "") -> void:
	base_dir = dir
	app_version = version if version != "" else String(ProjectSettings.get_setting("application/config/version", "0"))
	DirAccess.make_dir_recursive_absolute(base_dir)


func path_for(slot: int) -> String:
	return "%s/slot_%d.v2.json" % [base_dir, slot]


func backup_path_for(slot: int) -> String:
	return "%s/slot_%d.v2.bak.json" % [base_dir, slot]


func temp_path_for(slot: int) -> String:
	return "%s/slot_%d.v2.tmp.json" % [base_dir, slot]


func corrupt_path_for(slot: int) -> String:
	return "%s/slot_%d.v2.corrupt.json" % [base_dir, slot]


func v1_path_for(slot: int) -> String:
	return "%s/slot_%d.json" % [base_dir, slot]


func v1_backup_path_for(slot: int) -> String:
	return "%s/slot_%d.bak.json" % [base_dir, slot]


## 이 저장소와 같은 폴더를 쓰는 창작물 저장소(ADR-012).
func creation_store() -> CreationStore:
	return CreationStore.new(base_dir)


## 같은 폴더를 쓰는 내 땅 블록 저장소(W2, ADR-020).
func land_store() -> LandStore:
	return LandStore.new(base_dir)


## 같은 폴더를 쓰는 내 땅 사진 저장소(W6, docs/world3d/02 §6.4).
func photo_store() -> PhotoStore:
	return PhotoStore.new(base_dir)


## 같은 폴더를 쓰는 공방 섬 저장소(M1, ADR-023).
func maker_store() -> MakerStore:
	return MakerStore.new(base_dir)


func slot_exists(slot: int) -> bool:
	for p in [path_for(slot), backup_path_for(slot), v1_path_for(slot), v1_backup_path_for(slot)]:
		if FileAccess.file_exists(p):
			return true
	return false


func load_slot(slot: int) -> Dictionary:
	var res := _resolve(slot, true)
	res.erase("source")
	return res


## 실제로 쓰지 않고 어떤 기록이 열릴지만 본다(슬롯 목록용).
func peek_slot(slot: int) -> Dictionary:
	return _resolve(slot, false)


func _result(ok: bool, data: Dictionary, error: String = "") -> Dictionary:
	return {"ok": ok, "data": data, "recovered": false, "migrated": false, "read_only": false,
		"legacy_newer": false, "error": error, "source": ""}


func _resolve(slot: int, write: bool) -> Dictionary:
	# 1~2. v2 본 파일, 안 되면 v2 백업
	var main := _read_json(path_for(slot))
	var from_bak := false
	if not main["ok"]:
		var bak := _read_json(backup_path_for(slot))
		if bak["ok"]:
			if write and FileAccess.file_exists(path_for(slot)):
				_rename(path_for(slot), corrupt_path_for(slot))
			main = bak
			from_bak = true
	if main["ok"]:
		var doc: Dictionary = main["data"]
		var res := _result(true, doc)
		res["source"] = "v2"
		res["recovered"] = from_bak
		if not SaveMigrations.is_writable(doc):
			res["read_only"] = true
			return res
		if int(doc.get("schema_version", 0)) < SaveMigrations.CURRENT:
			var up := SaveMigrations.run(doc, int(doc["schema_version"]), SaveMigrations.CURRENT, app_version, _now())
			if not up["ok"]:
				_log("slot %d: v2 chain failed: %s" % [slot, up["error"]])
				return _result(false, {}, String(up["error"]))
			res["data"] = up["doc"]
		SaveMigrations.fill_missing_v2(res["data"])
		res["legacy_newer"] = _legacy_newer(slot, res["data"])
		return res
	# 3. v1 기록(본 파일, 안 되면 백업)을 복사해 옮긴다. v1 파일은 건드리지 않는다.
	var v1 := _read_json(v1_path_for(slot))
	var v1_from_bak := false
	if not v1["ok"]:
		var v1b := _read_json(v1_backup_path_for(slot))
		if v1b["ok"]:
			v1 = v1b
			v1_from_bak = true
	if not v1["ok"]:
		return _result(false, {}, String(main["error"]) if main["error"] != "missing" else String(v1["error"]))
	var src: Dictionary = v1["data"]
	if int(src.get("schema_version", 0)) >= 2:
		# 옛 파일 이름에 v2 이상 문서가 들어 있으면 손대지 않고 읽기 전용으로만 연다.
		var ro := _result(true, src)
		ro["read_only"] = true
		ro["source"] = "v1"
		return ro
	var conv := SaveMigrations.run(SaveSchema.fill_missing_v1(src), 1, SaveMigrations.CURRENT, app_version, _now())
	if not conv["ok"]:
		_log("slot %d: v1 -> v2 failed: %s" % [slot, conv["error"]])
		return _result(false, {}, "migration: " + String(conv["error"]))
	var out := _result(true, conv["doc"])
	out["source"] = "v1"
	out["recovered"] = v1_from_bak
	out["migrated"] = true
	if write:
		if not save_slot(slot, out["data"]):
			_log("slot %d: could not write v2 file after migration" % slot)
			return _result(false, {}, "write failed")
	return out


## v1 파일이 v2를 만든 시각보다 나중에 저장되었는가(1.x로 돌아가서 더 플레이함). 두 값 모두
## Time.get_datetime_string_from_system() 형식이라 문자열 비교로 순서를 안다.
func _legacy_newer(slot: int, doc: Dictionary) -> bool:
	var migrated_at := String(doc.get("app", {}).get("migrated_at", ""))
	if migrated_at == "":
		return false
	var v1 := _read_json(v1_path_for(slot))
	if not v1["ok"]:
		return false
	var upd := String(v1["data"].get("profile", {}).get("updated_at", ""))
	return upd != "" and upd > migrated_at


func save_slot(slot: int, data: Dictionary) -> bool:
	if not SaveMigrations.is_writable(data):
		push_warning("save: refusing to write a document from a newer version")
		return false
	var errors := SaveSchema.validate(data)
	if int(data.get("schema_version", 0)) < 2 or not errors.is_empty():
		push_error("save: invalid v2 document: %s" % ", ".join(PackedStringArray(errors)))
		return false
	var text := JSON.stringify(data, "\t")
	var tmp := temp_path_for(slot)
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		push_error("save: cannot open temp file %s (%s)" % [tmp, FileAccess.get_open_error()])
		return false
	f.store_string(text)
	f.flush()
	f.close()
	# 다시 읽어 검증한 뒤에만 교체한다.
	var check := _read_json(tmp)
	if not check["ok"]:
		push_error("save: verification failed: %s" % check["error"])
		return false
	var dir := DirAccess.open(base_dir)
	if dir == null:
		return false
	var main_name := path_for(slot).get_file()
	var bak_name := backup_path_for(slot).get_file()
	if dir.file_exists(main_name):
		if dir.file_exists(bak_name):
			dir.remove(bak_name)
		if dir.rename(main_name, bak_name) != OK:
			push_error("save: cannot rotate backup")
			return false
	if dir.rename(tmp.get_file(), main_name) != OK:
		push_error("save: cannot move temp to main")
		# 본 파일을 잃지 않도록 백업을 되돌린다.
		if dir.file_exists(bak_name) and not dir.file_exists(main_name):
			dir.copy(bak_name, main_name)
		return false
	return true


func list_slots() -> Array:
	var out: Array = []
	for i in range(1, SLOT_COUNT + 1):
		var info := {"slot": i, "exists": false}
		if slot_exists(i):
			var res := peek_slot(i)
			# 예전 버전(v1) 파일이 남아 있는지. 지우기 확인 문구에 쓴다.
			var has_v1 := FileAccess.file_exists(v1_path_for(i)) or FileAccess.file_exists(v1_backup_path_for(i))
			if res["ok"]:
				var p: Dictionary = res["data"].get("profile", {})
				info = {"slot": i, "exists": true, "nickname": p.get("nickname", "?"), "level": p.get("level", 1),
					"band": p.get("band", 1), "updated_at": p.get("updated_at", ""), "recovered": res["recovered"],
					"pending_migration": res["source"] == "v1" and res["migrated"],
					"read_only": res["read_only"], "legacy_newer": res["legacy_newer"], "has_v1": has_v1,
					"creations": creation_store().list_ids(i).size()}
			else:
				info = {"slot": i, "exists": true, "broken": true, "nickname": "(손상된 저장)", "level": 0, "band": 1,
					"migration_failed": String(res["error"]).begins_with("migration"), "has_v1": has_v1,
					"creations": creation_store().list_ids(i).size()}
		out.append(info)
	return out


## v1·v2 파일과 창작물 폴더(E5, ADR-012 7항), 내 땅 폴더(W2, ADR-020 3항), 사진 폴더(W6)를 모두 지운다(지우기 전 화면에서 두 번 확인).
## 손상본(.corrupt)은 분석용으로 남긴다.
func delete_slot(slot: int) -> bool:
	var dir := DirAccess.open(base_dir)
	if dir == null:
		return false
	land_store().remove_all(slot)
	photo_store().remove_all(slot)
	maker_store().remove_all(slot)
	creation_store().remove_all(slot)   # 마지막: 빈 slot_N 폴더도 여기서 지운다
	for p in [path_for(slot), backup_path_for(slot), temp_path_for(slot),
			v1_path_for(slot), v1_backup_path_for(slot), "%s/slot_%d.tmp.json" % [base_dir, slot]]:
		if dir.file_exists(p.get_file()):
			dir.remove(p.get_file())
	return not slot_exists(slot)


func _read_json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {"ok": false, "data": {}, "error": "missing"}
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {"ok": false, "data": {}, "error": "cannot open"}
	var text := f.get_as_text()
	f.close()
	var json := JSON.new()
	if json.parse(text) != OK:
		return {"ok": false, "data": {}, "error": "parse error line %d" % json.get_error_line()}
	var data = JsonUtil.normalize(json.data)
	var errors := SaveSchema.validate(data)
	if not errors.is_empty():
		return {"ok": false, "data": {}, "error": ", ".join(PackedStringArray(errors))}
	return {"ok": true, "data": data, "error": ""}


func _rename(from_path: String, to_path: String) -> void:
	var dir := DirAccess.open(base_dir)
	if dir:
		if dir.file_exists(to_path.get_file()):
			dir.remove(to_path.get_file())
		dir.rename(from_path.get_file(), to_path.get_file())


func _now() -> String:
	return Time.get_datetime_string_from_system()


func _log(line: String) -> void:
	DirAccess.make_dir_recursive_absolute(LOG_PATH.get_base_dir())
	var f := FileAccess.open(LOG_PATH, FileAccess.READ_WRITE) if FileAccess.file_exists(LOG_PATH) else FileAccess.open(LOG_PATH, FileAccess.WRITE)
	if f:
		f.seek_end()
		f.store_line("%s %s" % [_now(), line])
		f.close()
