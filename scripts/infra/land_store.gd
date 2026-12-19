class_name LandStore
extends RefCounted
## 내 땅 블록 파일 저장소(W2, ADR-020, docs/world3d/02 §4).
## - <saves>/slot_N/land/c_<기둥x>_<기둥z>.mqland : 64칸 기둥 하나. 처음 땅과 달라진 덩어리만.
## - <saves>/slot_N/land/meta.json : {"format": 1, "land_id": "..."} — 세이브 build.land_id와 맞춰 남의 땅을 막는다.
## - 쓰기: 임시 파일 → 다시 읽어 검사 → 옛 파일은 .old로 → 이름 바꾸기 → .old 지움. 중간에 끊겨도 .old로 되살린다.
## - 망가진 파일은 그 기둥만 열 수 없게 하고 파일은 건드리지 않는다.
## 파일 형식(작은 끝 바이트 순서):
##   "MQLD" u16 형식(1) i16 기둥x i16 기둥z u16 덩어리 수
##   덩어리마다: u8 lx(0~3) i8 cy u8 lz(0~3) u16 놓은 블록 수 u32 압축 길이 8바이트(압축 바이트 SHA-256 앞부분) 압축 바이트(deflate)
##   (압축 바이트를 먼저 맞춰 본 뒤 풀어서, 망가진 압축 바이트를 풀다가 엔진 오류가 나지 않게 한다)
##   "DLQM"

const FORMAT := 1
const MAGIC := "MQLD"
const TAIL := "DLQM"
const EXT := ".mqland"
const MAX_COMP := 6144

var base_dir: String


func _init(saves_dir: String = "user://saves") -> void:
	base_dir = saves_dir


func slot_dir(slot: int) -> String:
	return "%s/slot_%d" % [base_dir, slot]


func dir_for(slot: int) -> String:
	return "%s/land" % slot_dir(slot)


func path_for(slot: int, col: Vector2i) -> String:
	return "%s/c_%d_%d%s" % [dir_for(slot), col.x, col.y, EXT]


static func new_land_id() -> String:
	var t := Time.get_datetime_dict_from_system()
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	return "l%04d%02d%02d_%06x" % [t["year"], t["month"], t["day"], rng.randi() & 0xffffff]


func meta(slot: int) -> Dictionary:
	var p := dir_for(slot) + "/meta.json"
	if not FileAccess.file_exists(p):
		return {}
	var js := JSON.new()   # 망가진 파일에 엔진 오류를 남기지 않는 쪽(parse_string은 오류 로그를 냄)
	if js.parse(FileAccess.get_file_as_string(p)) != OK:
		return {}
	return js.data if typeof(js.data) == TYPE_DICTIONARY else {}


## 이 땅 폴더가 세이브의 land_id 것인지 확인한다. 아니면 폴더를 land.stale_<번호>로 옮긴다(지우지 않음).
## 세이브에 land_id가 없으면 ""를 넘긴다. 반환 {"moved": 옮긴 폴더 경로 또는 ""}
func claim(slot: int, land_id: String) -> Dictionary:
	var d := dir_for(slot)
	if not DirAccess.dir_exists_absolute(d):
		return {"moved": ""}
	var m := meta(slot)
	if land_id != "" and String(m.get("land_id", "")) == land_id:
		return {"moved": ""}
	# meta.json이 없거나 읽을 수 없으면(쓰는 중 꺼짐 등) 이 세이브의 땅으로 본다. 내 땅을 옆으로 치우지 않는다(W3 리뷰).
	# 다른 세이브의 땅은 읽을 수 있는 meta.json에 다른 id가 있어서 아래에서 옮겨진다.
	if land_id != "" and m.is_empty():
		write_meta(slot, land_id)
		return {"moved": "", "adopted": true}
	var k := 1
	while DirAccess.dir_exists_absolute("%s/land.stale_%d" % [slot_dir(slot), k]):
		k += 1
	var to := "%s/land.stale_%d" % [slot_dir(slot), k]
	if DirAccess.rename_absolute(d, to) != OK:
		push_warning("land: cannot move stale land folder")
		return {"moved": "", "error": "cannot move"}
	return {"moved": to}


## 임시 파일에 쓰고 바꿔 넣는다(쓰는 중 꺼져도 반쯤 쓴 meta.json이 남지 않게, W3 리뷰).
func write_meta(slot: int, land_id: String) -> bool:
	DirAccess.make_dir_recursive_absolute(dir_for(slot))
	var p := dir_for(slot) + "/meta.json"
	var tmp := p + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify({"format": FORMAT, "land_id": land_id}))
	f.flush()
	f.close()
	if FileAccess.file_exists(p) and DirAccess.remove_absolute(p) != OK:
		DirAccess.remove_absolute(tmp)
		return false
	return DirAccess.rename_absolute(tmp, p) == OK


## 파일이 있는 기둥들 {Vector2i: 놓은 블록 수}. 머리만 읽는다. 읽을 수 없는 파일은 0으로(열 때 망가진 기둥이 됨).
func index(slot: int) -> Dictionary:
	var out := {}
	var d := DirAccess.open(dir_for(slot))
	if d == null:
		return out
	for f in d.get_files():
		var col = _col_from_name(f)
		if col == null:
			continue
		var r := _parse(FileAccess.get_file_as_bytes(dir_for(slot) + "/" + f), col, false)
		var n := 0
		if r["ok"]:
			for c in r["placed"].keys():
				n += int(r["placed"][c])
		out[col] = n
	return out


static func _col_from_name(f: String):
	if not f.begins_with("c_") or not f.ends_with(EXT):
		return null
	var parts := f.trim_prefix("c_").trim_suffix(EXT).split("_")
	if parts.size() != 2 or not parts[0].is_valid_int() or not parts[1].is_valid_int():
		return null
	return Vector2i(int(parts[0]), int(parts[1]))


## {"ok", "chunks": {Vector3i: bytes}, "placed": {Vector3i: int}, "error"}. 파일이 없으면 빈 기둥(ok).
func load_col(slot: int, col: Vector2i) -> Dictionary:
	var p := path_for(slot, col)
	if not FileAccess.file_exists(p):
		if FileAccess.file_exists(p + ".old"):
			p = p + ".old"   # 이름 바꾸기 중간에 끊긴 경우
		else:
			return {"ok": true, "chunks": {}, "placed": {}, "error": ""}
	return _parse(FileAccess.get_file_as_bytes(p), col, true)


func loader_for(slot: int) -> Callable:
	return func(col: Vector2i) -> Dictionary: return load_col(slot, col)


static func _sha8(b: PackedByteArray) -> PackedByteArray:
	var h := HashingContext.new()
	h.start(HashingContext.HASH_SHA256)
	h.update(b)
	return h.finish().slice(0, 8)


static func encode(col: Vector2i, chunks: Dictionary, placed: Dictionary) -> PackedByteArray:
	var sp := StreamPeerBuffer.new()
	sp.put_data(MAGIC.to_ascii_buffer())
	sp.put_u16(FORMAT)
	sp.put_16(col.x)
	sp.put_16(col.y)
	var keys := chunks.keys()
	keys.sort_custom(func(a, b): return [a.y, a.x, a.z] < [b.y, b.x, b.z])
	sp.put_u16(keys.size())
	for c in keys:
		var raw: PackedByteArray = chunks[c]
		var comp := raw.compress(FileAccess.COMPRESSION_DEFLATE)
		sp.put_u8(c.x - col.x * 4)
		sp.put_8(c.y)
		sp.put_u8(c.z - col.y * 4)
		sp.put_u16(int(placed.get(c, LandData.count_placed(c, raw))))
		sp.put_u32(comp.size())
		sp.put_data(_sha8(comp))
		sp.put_data(comp)
	sp.put_data(TAIL.to_ascii_buffer())
	return sp.data_array


static func _parse(bytes: PackedByteArray, col: Vector2i, decode: bool) -> Dictionary:
	var bad := func(why: String) -> Dictionary: return {"ok": false, "chunks": {}, "placed": {}, "error": why}
	if bytes.size() < 16:
		return bad.call("short")
	var sp := StreamPeerBuffer.new()
	sp.data_array = bytes
	if sp.get_data(4)[1].get_string_from_ascii() != MAGIC:
		return bad.call("magic")
	if sp.get_u16() != FORMAT:
		return bad.call("format")
	if sp.get_16() != col.x or sp.get_16() != col.y:
		return bad.call("column")
	var n := sp.get_u16()
	if n > 4 * 4 * (LandTerrain.MAX_CY - LandTerrain.MIN_CY + 1):
		return bad.call("count")
	var chunks := {}
	var placed := {}
	for i in n:
		if sp.get_available_bytes() < 17:
			return bad.call("truncated")
		var lx := sp.get_u8()
		var cy := sp.get_8()
		var lz := sp.get_u8()
		var pl := sp.get_u16()
		var clen := sp.get_u32()
		var sha: PackedByteArray = sp.get_data(8)[1]
		if lx > 3 or lz > 3 or cy < LandTerrain.MIN_CY or cy > LandTerrain.MAX_CY or pl > 4096 or clen > MAX_COMP:
			return bad.call("entry")
		if sp.get_available_bytes() < clen:
			return bad.call("truncated")
		var comp: PackedByteArray = sp.get_data(clen)[1]
		var c := Vector3i(col.x * 4 + lx, cy, col.y * 4 + lz)
		if placed.has(c):
			return bad.call("duplicate")
		placed[c] = pl
		if _sha8(comp) != sha:
			return bad.call("checksum")
		if decode:
			var raw := comp.decompress(4096, FileAccess.COMPRESSION_DEFLATE)
			if raw.size() != 4096:
				return bad.call("size")
			chunks[c] = raw
	if sp.get_available_bytes() != 4 or sp.get_data(4)[1].get_string_from_ascii() != TAIL:
		return bad.call("tail")
	return {"ok": true, "chunks": chunks, "placed": placed, "error": ""}


## 한 기둥 쓰기. chunks가 비면 파일을 치운다. 성공하면 "".
func save_col(slot: int, col: Vector2i, chunks: Dictionary, placed: Dictionary) -> String:
	var p := path_for(slot, col)
	if chunks.is_empty():
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(p)
		return ""
	DirAccess.make_dir_recursive_absolute(dir_for(slot))
	var data := encode(col, chunks, placed)
	var tmp := p + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return "cannot open"
	f.store_buffer(data)
	f.flush()
	f.close()
	var check := _parse(FileAccess.get_file_as_bytes(tmp), col, true)
	if not check["ok"] or check["chunks"].size() != chunks.size():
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


## 바뀐 기둥만 쓴다(처음 땅과 같아진 덩어리는 치움). 망가진 기둥은 쓰지 않는다(바뀔 수도 없음).
## {"written": n, "removed": n, "errors": [..]}
func save_dirty(slot: int, land: LandData, land_id: String) -> Dictionary:
	var out := {"written": 0, "removed": 0, "errors": []}
	if land.dirty_cols.is_empty():
		return out
	if land_id != "" and String(meta(slot).get("land_id", "")) != land_id:
		write_meta(slot, land_id)
	for col in land.dirty_cols.keys().duplicate():
		if land.broken_cols.has(col):
			land.dirty_cols.erase(col)
			continue
		land.prune_col(col)
		var cs := {}
		var pl := {}
		for c in land.column_chunk_keys(col):
			cs[c] = land.chunks[c]
			pl[c] = land.chunk_placed.get(c, 0)
		var e := save_col(slot, col, cs, pl)
		if e != "":
			out["errors"].append("%s: %s" % [col, e])
			continue
		land.dirty_cols.erase(col)
		if cs.is_empty():
			out["removed"] += 1
		else:
			out["written"] += 1
	return out


## 슬롯 지우기(JsonFileRepository.delete_slot): land/와 land.stale_* 폴더를 모두 지운다.
func remove_all(slot: int) -> bool:
	var sd := slot_dir(slot)
	var d := DirAccess.open(sd)
	if d == null:
		return true
	for sub in d.get_directories():
		if sub == "land" or sub.begins_with("land.stale_"):
			_remove_tree("%s/%s" % [sd, sub])
	return not DirAccess.dir_exists_absolute(dir_for(slot))


static func _remove_tree(path: String) -> void:
	var d := DirAccess.open(path)
	if d == null:
		return
	for f in d.get_files():
		DirAccess.remove_absolute("%s/%s" % [path, f])
	for sub in d.get_directories():
		_remove_tree("%s/%s" % [path, sub])
	DirAccess.remove_absolute(path)
