class_name JsonFileRepository
extends SaveRepository
## JSON 파일 저장소: 원자적 쓰기 + 백업 복구 (ADR-003).

var base_dir: String


func _init(dir: String = "user://saves") -> void:
	base_dir = dir
	DirAccess.make_dir_recursive_absolute(base_dir)


func path_for(slot: int) -> String:
	return "%s/slot_%d.json" % [base_dir, slot]


func backup_path_for(slot: int) -> String:
	return "%s/slot_%d.bak.json" % [base_dir, slot]


func temp_path_for(slot: int) -> String:
	return "%s/slot_%d.tmp.json" % [base_dir, slot]


func slot_exists(slot: int) -> bool:
	return FileAccess.file_exists(path_for(slot)) or FileAccess.file_exists(backup_path_for(slot))


func load_slot(slot: int) -> Dictionary:
	var main := _read_valid(path_for(slot))
	if main["ok"]:
		return {"ok": true, "data": SaveSchema.migrate(main["data"]), "recovered": false, "error": ""}
	var bak := _read_valid(backup_path_for(slot))
	if bak["ok"]:
		# 본 파일이 손상되었으므로 백업으로 복구하고, 손상본은 분석용으로 남긴다.
		if FileAccess.file_exists(path_for(slot)):
			var dir := DirAccess.open(base_dir)
			if dir:
				dir.rename(path_for(slot).get_file(), "slot_%d.corrupt.json" % slot)
		return {"ok": true, "data": SaveSchema.migrate(bak["data"]), "recovered": true, "error": String(main["error"])}
	return {"ok": false, "data": {}, "recovered": false, "error": String(main["error"])}


func save_slot(slot: int, data: Dictionary) -> bool:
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
	var check := _read_valid(tmp)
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
			var res := load_slot(i)
			if res["ok"]:
				var p: Dictionary = res["data"]["profile"]
				info = {"slot": i, "exists": true, "nickname": p.get("nickname", "?"), "level": p.get("level", 1),
					"band": p.get("band", 1), "updated_at": p.get("updated_at", ""), "recovered": res["recovered"]}
			else:
				info = {"slot": i, "exists": true, "broken": true, "nickname": "(손상된 저장)", "level": 0, "band": 1}
		out.append(info)
	return out


func delete_slot(slot: int) -> bool:
	var dir := DirAccess.open(base_dir)
	if dir == null:
		return false
	for p in [path_for(slot), backup_path_for(slot), temp_path_for(slot)]:
		if dir.file_exists(p.get_file()):
			dir.remove(p.get_file())
	return not slot_exists(slot)


func _read_valid(path: String) -> Dictionary:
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
