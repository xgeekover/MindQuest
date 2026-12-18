class_name CreationStore
extends RefCounted
## 창작물 파일 저장소 (ADR-012, T-E5-03).
## - 작품 하나 = 파일 하나: <saves>/slot_N/creations/<id>.json
## - 쓰기는 세이브와 같이 원자적으로: 임시 파일에 쓰고 → 다시 읽어 검사 → 이름 바꾸기.
## - 파일 하나는 64KB까지. 넘으면 쓰지 않는다.
## - 한 파일이 망가져도 그 작품만 "열 수 없는 작품"이 되고 다른 작품에는 영향이 없다.
## - 슬롯을 지우면 creations 폴더도 함께 지운다(JsonFileRepository.delete_slot).
## PC의 다른 곳으로 내보내는 기능은 없다(OD-07 기본안 A, CP-10).

var base_dir: String


func _init(saves_dir: String = "user://saves") -> void:
	base_dir = saves_dir


func dir_for(slot: int) -> String:
	return "%s/slot_%d/creations" % [base_dir, slot]


static func valid_id(id: String) -> bool:
	if id.length() < 4 or id.length() > 40:
		return false
	for ch in id:
		if not ((ch >= "a" and ch <= "z") or (ch >= "0" and ch <= "9") or ch == "_"):
			return false
	return true


func path_for(slot: int, id: String) -> String:
	return "%s/%s.json" % [dir_for(slot), id]


## 성공하면 "", 아니면 까닭.
func write(slot: int, id: String, doc: Dictionary) -> String:
	if slot <= 0 or not valid_id(id):
		return "bad id"
	var errs := CreationCodec.validate(doc)
	if not errs.is_empty():
		return "invalid: " + ", ".join(PackedStringArray(errs))
	var text := CreationCodec.to_text(doc)
	if text.to_utf8_buffer().size() > CreationCodec.MAX_BYTES:
		return "too big"
	var dir := dir_for(slot)
	if DirAccess.make_dir_recursive_absolute(dir) != OK and not DirAccess.dir_exists_absolute(dir):
		return "cannot make folder"
	var tmp := "%s/%s.tmp.json" % [dir, id]
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return "cannot open"
	f.store_string(text)
	f.flush()
	f.close()
	var check := _read(tmp)
	if not check["ok"]:
		DirAccess.remove_absolute(tmp)
		return "verify failed"
	var final_path := path_for(slot, id)
	if FileAccess.file_exists(final_path):
		DirAccess.remove_absolute(final_path)
	if DirAccess.rename_absolute(tmp, final_path) != OK:
		return "cannot move"
	return ""


## {ok, data, error}
func read(slot: int, id: String) -> Dictionary:
	if not valid_id(id):
		return {"ok": false, "data": {}, "error": "bad id"}
	return _read(path_for(slot, id))


func _read(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {"ok": false, "data": {}, "error": "missing"}
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {"ok": false, "data": {}, "error": "cannot open"}
	if f.get_length() > CreationCodec.MAX_BYTES:
		f.close()
		return {"ok": false, "data": {}, "error": "too big"}
	var text := f.get_as_text()
	f.close()
	var json := JSON.new()
	if json.parse(text) != OK:
		return {"ok": false, "data": {}, "error": "parse"}
	var data = JsonUtil.normalize(json.data)
	var errs := CreationCodec.validate(data)
	if not errs.is_empty():
		return {"ok": false, "data": {}, "error": "invalid"}
	return {"ok": true, "data": data, "error": ""}


func exists(slot: int, id: String) -> bool:
	return valid_id(id) and FileAccess.file_exists(path_for(slot, id))


func remove(slot: int, id: String) -> bool:
	if not valid_id(id):
		return false
	var p := path_for(slot, id)
	if FileAccess.file_exists(p):
		return DirAccess.remove_absolute(p) == OK
	return true


## 폴더에 있는 작품 id들(임시 파일 제외).
func list_ids(slot: int) -> Array:
	var out: Array = []
	var d := DirAccess.open(dir_for(slot))
	if d == null:
		return out
	for f in d.get_files():
		if f.ends_with(".json") and not f.ends_with(".tmp.json"):
			out.append(f.trim_suffix(".json"))
	out.sort()
	return out


## 슬롯의 작품 폴더를 통째로 지운다(슬롯 지우기 때만).
func remove_all(slot: int) -> bool:
	var dir := dir_for(slot)
	var d := DirAccess.open(dir)
	if d != null:
		for f in d.get_files():
			d.remove(f)
		DirAccess.remove_absolute(dir)
	var parent := "%s/slot_%d" % [base_dir, slot]
	var pd := DirAccess.open(parent)
	if pd != null and pd.get_files().is_empty() and pd.get_directories().is_empty():
		DirAccess.remove_absolute(parent)
	return not DirAccess.dir_exists_absolute(dir)
