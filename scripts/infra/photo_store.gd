class_name PhotoStore
extends RefCounted
## 내 땅 사진 저장소(W6, docs/world3d/02 §6.4). 내 땅에서 '사진 찍기'로 찍은 화면을 작품 보관함 '사진' 칸에 둔다.
## - 사진 하나 = JPG 파일 하나: <saves>/slot_N/photos/<id>.jpg (id = "p" + 찍은 때(PC 시계) + 차례, 예 p20261219_173012_0)
## - 화면 글자(이름·코인 등)는 숨기고 찍으므로 사진에는 땅·캐릭터만 담긴다. 크기는 960×540으로 줄여 저장(한 장 0.5MB 이하).
## - 쓰기는 원자적으로: 임시 파일에 쓰고 → 다시 읽어 그림인지 확인 → 이름 바꾸기. 슬롯마다 MAX장까지.
## - 망가진 파일은 "열 수 없는 사진"으로 보이고 지우기만 된다. 슬롯을 지우면 photos 폴더도 지운다(JsonFileRepository.delete_slot).
## - 밖으로 내보내기·올리기는 없다(인터넷을 쓰지 않음, OD-07 A와 같음). 2.2.0은 이 폴더를 모르고 건드리지 않는다.
## - 주인 표시(owner.json = 세이브의 땅 id). 2.2.0에서 슬롯을 지우면 photos/가 남으므로, 그 자리에 새로 만든 캐릭터에게
##   옛 사진이 보이지 않게 claim()이 남의 폴더를 photos.stale_<번호>로 옮긴다(지우지 않음, 내 땅 land.stale_와 같은 방식).

const MAX := 24
const W := 960
const H := 540
const QUALITY := 0.85
const MAX_BYTES := 512 * 1024

var base_dir: String


func _init(saves_dir: String = "user://saves") -> void:
	base_dir = saves_dir


func dir_for(slot: int) -> String:
	return "%s/slot_%d/photos" % [base_dir, slot]


static func valid_id(id: String) -> bool:
	if id.length() < 4 or id.length() > 40 or not id.begins_with("p"):
		return false
	for ch in id:
		if not ((ch >= "a" and ch <= "z") or (ch >= "0" and ch <= "9") or ch == "_"):
			return false
	return true


func path_for(slot: int, id: String) -> String:
	return "%s/%s.jpg" % [dir_for(slot), id]


## 사진 id 목록(새것 먼저). 임시 파일·모르는 파일은 빼고 센다.
func list(slot: int) -> Array:
	var out: Array = []
	var d := DirAccess.open(dir_for(slot))
	if d == null:
		return out
	for f in d.get_files():
		if f.ends_with(".jpg") and not f.ends_with(".tmp.jpg"):
			var id := f.get_basename()
			if valid_id(id):
				out.append(id)
	out.sort()
	out.reverse()
	return out


func count(slot: int) -> int:
	return list(slot).size()


static func new_id(unix: int, n: int = 0) -> String:
	var t := Time.get_datetime_dict_from_unix_time(unix)
	return "p%04d%02d%02d_%02d%02d%02d_%d" % [t["year"], t["month"], t["day"], t["hour"], t["minute"], t["second"], n]


## 사진 제목: 찍은 날짜("12월 19일 사진"). 날짜를 못 읽으면 "내 땅 사진".
static func title_of(id: String) -> String:
	if id.length() >= 9 and id.substr(1, 8).is_valid_int():
		return "%d월 %d일 사진" % [int(id.substr(5, 2)), int(id.substr(7, 2))]
	return "내 땅 사진"


func owner_of(slot: int) -> String:
	var p := dir_for(slot) + "/owner.json"
	if not FileAccess.file_exists(p):
		return ""
	var js := JSON.new()
	if js.parse(FileAccess.get_file_as_string(p)) != OK or typeof(js.data) != TYPE_DICTIONARY:
		return ""
	return String(js.data.get("land_id", ""))


func write_owner(slot: int, land_id: String) -> bool:
	if land_id == "":
		return false
	DirAccess.make_dir_recursive_absolute(dir_for(slot))
	var p := dir_for(slot) + "/owner.json"
	var f := FileAccess.open(p + ".tmp", FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify({"land_id": land_id}))
	f.flush()
	f.close()
	if FileAccess.file_exists(p):
		DirAccess.remove_absolute(p)   # Windows에서 이름 바꾸기가 기존 파일을 덮지 못하는 경우 대비(LandStore.write_meta와 같음)
	return DirAccess.rename_absolute(p + ".tmp", p) == OK


## 이 사진 폴더가 세이브(land_id) 것인지 본다. 돌려주는 값 {ours, moved}.
## - 폴더가 없으면 ours. 세이브에 땅 id가 없으면 ours=false(옮기지 않음). 주인 표시가 없으면(쓰는 중 꺼짐 등) land_id가 있을 때 내 것으로 삼는다.
## - 다른 주인 것이면 move=true일 때 photos.stale_<번호>로 옮기고 ours(빈 폴더에서 새로 시작), move=false면 ours=false.
func claim(slot: int, land_id: String, move: bool = true) -> Dictionary:
	var d := dir_for(slot)
	if not DirAccess.dir_exists_absolute(d):
		return {"ours": true, "moved": ""}
	var o := owner_of(slot)
	if land_id == "":
		return {"ours": false, "moved": ""}   # 땅을 아직 열지 않은 세이브: 아무 사진도 내 것이 아니다(옮기지도 않음)
	if o == land_id:
		return {"ours": true, "moved": ""}
	if o == "":   # 주인 표시가 없거나 읽을 수 없음(쓰는 중 꺼짐 등): 내 땅 meta.json과 같이 내 것으로 삼는다
		if move:
			write_owner(slot, land_id)
		return {"ours": true, "moved": ""}
	if not move:
		return {"ours": false, "moved": ""}
	var k := 1
	while DirAccess.dir_exists_absolute("%s/slot_%d/photos.stale_%d" % [base_dir, slot, k]):
		k += 1
	var to := "%s/slot_%d/photos.stale_%d" % [base_dir, slot, k]
	if DirAccess.rename_absolute(d, to) != OK:
		push_warning("photos: cannot move stale photo folder")
		return {"ours": false, "moved": ""}
	return {"ours": true, "moved": to}


## 그림을 줄여 JPG로 저장한다. 돌려주는 값 {ok, id, reason}. reason: full·bad_image·too_big·cannot_write·not_ours
## owner(세이브의 땅 id)를 주면 처음 저장할 때 주인 표시를 쓴다.
func save(slot: int, img: Image, unix: int = -1, owner: String = "") -> Dictionary:
	if slot <= 0:
		return {"ok": false, "id": "", "reason": "cannot_write"}
	if img == null or img.is_empty():
		return {"ok": false, "id": "", "reason": "bad_image"}
	var o := owner_of(slot)
	if owner != "" and o != "" and o != owner:
		return {"ok": false, "id": "", "reason": "not_ours"}   # 남의 사진 폴더(옆으로 옮기지 못함)에는 쓰지 않는다
	_clean_tmp(slot)
	if count(slot) >= MAX:
		return {"ok": false, "id": "", "reason": "full"}
	var small := img.duplicate() as Image
	if small.is_compressed():
		small.decompress()
	small.convert(Image.FORMAT_RGB8)
	# 창이 16:9가 아니면(4:3·21:9 등) 가운데를 16:9로 잘라 늘어나 보이지 않게 한다
	var sw := small.get_width()
	var sh := small.get_height()
	var cw := mini(sw, int(round(sh * float(W) / float(H))))
	var ch := mini(sh, int(round(sw * float(H) / float(W))))
	if cw > 0 and ch > 0 and (cw != sw or ch != sh):
		small = small.get_region(Rect2i((sw - cw) / 2, (sh - ch) / 2, cw, ch))
	small.resize(W, H, Image.INTERPOLATE_BILINEAR)
	var buf := small.save_jpg_to_buffer(QUALITY)
	if buf.is_empty():
		return {"ok": false, "id": "", "reason": "bad_image"}
	if buf.size() > MAX_BYTES:
		return {"ok": false, "id": "", "reason": "too_big"}
	var dir := dir_for(slot)
	if DirAccess.make_dir_recursive_absolute(dir) != OK and not DirAccess.dir_exists_absolute(dir):
		return {"ok": false, "id": "", "reason": "cannot_write"}
	if owner != "" and not FileAccess.file_exists(dir + "/owner.json"):
		write_owner(slot, owner)
	# 이름의 날짜·시각은 이 PC의 시계(일광 절약 시간 포함) 기준(제목 "12월 19일 사진"이 아이가 찍은 날과 같도록)
	var t := unix if unix >= 0 else Time.get_unix_time_from_datetime_dict(Time.get_datetime_dict_from_system())
	var id := new_id(t)
	var n := 0
	while FileAccess.file_exists(path_for(slot, id)) and n < 50:
		n += 1
		id = new_id(t, n)
	var tmp := "%s/%s.tmp.jpg" % [dir, id]
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return {"ok": false, "id": "", "reason": "cannot_write"}
	f.store_buffer(buf)
	f.flush()
	f.close()
	if load_image_file(tmp) == null:
		DirAccess.remove_absolute(tmp)
		return {"ok": false, "id": "", "reason": "cannot_write"}
	if DirAccess.rename_absolute(tmp, path_for(slot, id)) != OK:
		DirAccess.remove_absolute(tmp)
		return {"ok": false, "id": "", "reason": "cannot_write"}
	return {"ok": true, "id": id, "reason": ""}


## 쓰다 꺼져 남은 임시 파일(사용자 자료가 아님)을 치운다
func _clean_tmp(slot: int) -> void:
	var d := DirAccess.open(dir_for(slot))
	if d == null:
		return
	for f in d.get_files():
		if f.ends_with(".tmp.jpg") or f.ends_with(".json.tmp"):
			DirAccess.remove_absolute("%s/%s" % [dir_for(slot), f])


## 사진 그림(망가졌거나 없으면 null)
func load_image(slot: int, id: String) -> Image:
	if not valid_id(id):
		return null
	return load_image_file(path_for(slot, id))


static func load_image_file(path: String) -> Image:
	if not FileAccess.file_exists(path):
		return null
	var bytes := FileAccess.get_file_as_bytes(path)
	if bytes.size() < 4 or bytes[0] != 0xFF or bytes[1] != 0xD8:   # JPG 머리가 아니면 망가진 것
		return null
	var img := Image.new()
	if img.load_jpg_from_buffer(bytes) != OK or img.is_empty():
		return null
	return img


func delete(slot: int, id: String) -> bool:
	if not valid_id(id):
		return false
	var p := path_for(slot, id)
	if not FileAccess.file_exists(p):
		return false
	return DirAccess.remove_absolute(p) == OK


## 슬롯을 지울 때: photos 폴더와 photos.stale_* 폴더 전체
func remove_all(slot: int) -> bool:
	var sd := "%s/slot_%d" % [base_dir, slot]
	var root := DirAccess.open(sd)
	if root == null:
		return true
	for sub in root.get_directories():
		if sub == "photos" or sub.begins_with("photos.stale_"):
			var path := "%s/%s" % [sd, sub]
			var d := DirAccess.open(path)
			if d != null:
				for f in d.get_files():
					DirAccess.remove_absolute("%s/%s" % [path, f])
			DirAccess.remove_absolute(path)
	return not DirAccess.dir_exists_absolute(dir_for(slot))
