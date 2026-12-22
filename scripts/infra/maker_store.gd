class_name MakerStore
extends RefCounted
## 공방 섬 파일 저장소(M1, docs/maker/PLAN_MAKER.md §5.2, ADR-023).
## - 내 섬 하나 = 파일 하나: <saves>/slot_N/maker/<id>.mqisle (MakerCodec 형식)
## - 쓰기는 땅 파일과 같이 원자적으로: 임시 파일 → 다시 읽어 같은 바이트인지 → 옛 파일은 .old → 이름 바꾸기 → .old 지움.
##   중간에 끊겨 .old만 남았으면 읽을 때 .old를 쓴다.
## - 한 파일이 망가져도 그 섬만 "열 수 없는 섬"이 되고 다른 섬에는 영향이 없다. 망가진 파일은 지우지 않는다.
## - 슬롯을 지우면 maker 폴더도 함께 지운다(JsonFileRepository.delete_slot).
## - M5 받은 섬: <saves>/slot_N/maker/received/<내용 해시 64자>.mqisle. 이름이 곧 해시라 같은 섬은 한 번만.

const EXT := ".mqisle"

var base_dir: String


func _init(saves_dir: String = "user://saves") -> void:
	base_dir = saves_dir


func dir_for(slot: int) -> String:
	return "%s/slot_%d/maker" % [base_dir, slot]


## 내 섬 id: "isle_" + 숫자 3~6자리
static func valid_id(id: String) -> bool:
	if not id.begins_with("isle_"):
		return false
	var n := id.trim_prefix("isle_")
	return n.length() >= 3 and n.length() <= 6 and n.is_valid_int() and not n.begins_with("-") and not n.begins_with("+")


func path_for(slot: int, id: String) -> String:
	return "%s/%s%s" % [dir_for(slot), id, EXT]


## 성공하면 "", 아니면 까닭.
func write(slot: int, id: String, bytes: PackedByteArray) -> String:
	if slot <= 0 or not valid_id(id):
		return "bad id"
	if bytes.size() > MakerCodec.MAX_FILE:
		return "too big"
	var dir := dir_for(slot)
	if DirAccess.make_dir_recursive_absolute(dir) != OK and not DirAccess.dir_exists_absolute(dir):
		return "cannot make folder"
	var p := path_for(slot, id)
	var tmp := p + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return "cannot open"
	f.store_buffer(bytes)
	f.flush()
	f.close()
	if FileAccess.get_file_as_bytes(tmp) != bytes:
		DirAccess.remove_absolute(tmp)
		return "verify failed"
	var old := p + ".old"
	if FileAccess.file_exists(p):
		if FileAccess.file_exists(old):
			DirAccess.remove_absolute(old)
		if DirAccess.rename_absolute(p, old) != OK:
			DirAccess.remove_absolute(tmp)
			return "cannot rotate"
	if DirAccess.rename_absolute(tmp, p) != OK:
		if FileAccess.file_exists(old) and not FileAccess.file_exists(p):
			DirAccess.rename_absolute(old, p)
		return "cannot move"
	if FileAccess.file_exists(old):
		DirAccess.remove_absolute(old)
	return ""


## {"ok": bool, "bytes": PackedByteArray, "error": 까닭}. 없으면 ok false, error "missing".
func read(slot: int, id: String) -> Dictionary:
	if not valid_id(id):
		return {"ok": false, "bytes": PackedByteArray(), "error": "bad id"}
	var p := path_for(slot, id)
	if not FileAccess.file_exists(p):
		if FileAccess.file_exists(p + ".old"):
			p = p + ".old"
		else:
			return {"ok": false, "bytes": PackedByteArray(), "error": "missing"}
	var f := FileAccess.open(p, FileAccess.READ)
	if f == null:
		return {"ok": false, "bytes": PackedByteArray(), "error": "cannot open"}
	if f.get_length() > MakerCodec.MAX_FILE:
		f.close()
		return {"ok": false, "bytes": PackedByteArray(), "error": "too big"}
	var b := f.get_buffer(f.get_length())
	f.close()
	return {"ok": true, "bytes": b, "error": ""}


func exists(slot: int, id: String) -> bool:
	return valid_id(id) and (FileAccess.file_exists(path_for(slot, id)) or FileAccess.file_exists(path_for(slot, id) + ".old"))


func remove(slot: int, id: String) -> bool:
	if not valid_id(id):
		return false
	var p := path_for(slot, id)
	for q in [p, p + ".old", p + ".tmp"]:
		if FileAccess.file_exists(q):
			DirAccess.remove_absolute(q)
	return not exists(slot, id)


## 폴더 안 내 섬 id(정렬)
func list_ids(slot: int) -> Array:
	var out: Array = []
	var d := DirAccess.open(dir_for(slot))
	if d == null:
		return out
	for f in d.get_files():
		if f.ends_with(EXT):
			var id := f.trim_suffix(EXT)
			if valid_id(id):
				out.append(id)
	out.sort()
	return out


## 슬롯 지우기: maker 폴더와 그 아래 폴더의 파일을 모두 지운다(빈 slot_N 폴더는 창작물 저장소가 마지막에 지움).
func remove_all(slot: int) -> bool:
	var dir := dir_for(slot)
	var d := DirAccess.open(dir)
	if d == null:
		return true
	for sub in d.get_directories():
		var sp := "%s/%s" % [dir, sub]
		var sd := DirAccess.open(sp)
		if sd != null:
			for f in sd.get_files():
				DirAccess.remove_absolute("%s/%s" % [sp, f])
		DirAccess.remove_absolute(sp)
	for f in d.get_files():
		DirAccess.remove_absolute("%s/%s" % [dir, f])
	DirAccess.remove_absolute(dir)
	return not DirAccess.dir_exists_absolute(dir)


# ================================================================ 받은 섬(M5)

func received_dir(slot: int) -> String:
	return "%s/received" % dir_for(slot)


## 받은 섬 이름 = 내용 해시(SHA-256, 소문자 16진 64자)
static func valid_hash(h: String) -> bool:
	if h.length() != 64:
		return false
	for ch in h:
		if not ch in "0123456789abcdef":
			return false
	return true


func received_path(slot: int, h: String) -> String:
	return "%s/%s%s" % [received_dir(slot), h, EXT]


func write_received(slot: int, h: String, bytes: PackedByteArray) -> String:
	if slot <= 0 or not valid_hash(h):
		return "bad hash"
	if bytes.size() > MakerCodec.MAX_FILE:
		return "too big"
	var dir := received_dir(slot)
	if DirAccess.make_dir_recursive_absolute(dir) != OK and not DirAccess.dir_exists_absolute(dir):
		return "cannot make folder"
	var p := received_path(slot, h)
	var tmp := p + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return "cannot open"
	f.store_buffer(bytes)
	f.flush()
	f.close()
	if FileAccess.get_file_as_bytes(tmp) != bytes or DirAccess.rename_absolute(tmp, p) != OK:
		DirAccess.remove_absolute(tmp)
		return "cannot write"
	return ""


func read_received(slot: int, h: String) -> Dictionary:
	if not valid_hash(h):
		return {"ok": false, "bytes": PackedByteArray(), "error": "bad hash"}
	return read_path(received_path(slot, h))


## 아무 파일 읽기(크기 먼저 본다). {"ok", "bytes", "error"}
static func read_path(p: String) -> Dictionary:
	if not FileAccess.file_exists(p):
		return {"ok": false, "bytes": PackedByteArray(), "error": "missing"}
	var f := FileAccess.open(p, FileAccess.READ)
	if f == null:
		return {"ok": false, "bytes": PackedByteArray(), "error": "cannot open"}
	if f.get_length() > MakerCodec.MAX_FILE:
		f.close()
		return {"ok": false, "bytes": PackedByteArray(), "error": "too big"}
	var b := f.get_buffer(f.get_length())
	f.close()
	return {"ok": true, "bytes": b, "error": ""}


func list_received(slot: int) -> Array:
	var out: Array = []
	var d := DirAccess.open(received_dir(slot))
	if d == null:
		return out
	for f in d.get_files():
		if f.ends_with(EXT) and valid_hash(f.trim_suffix(EXT)):
			out.append(f.trim_suffix(EXT))
	out.sort()
	return out


func remove_received(slot: int, h: String) -> bool:
	if not valid_hash(h):
		return false
	for q in [received_path(slot, h), received_path(slot, h) + ".tmp"]:
		if FileAccess.file_exists(q):
			DirAccess.remove_absolute(q)
	return not FileAccess.file_exists(received_path(slot, h))
