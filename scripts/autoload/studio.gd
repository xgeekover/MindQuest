extends Node
## 창작 스튜디오 (확장 E5, ADR-012, 02_SYSTEM_ARCHITECTURE §3.9).
## - 작품 저장·불러오기·이름 바꾸기·지우기. 내용은 슬롯 폴더의 파일(CreationStore), 목록만 메인 세이브에 둔다.
## - 내 집 12×12 격자 배치(놓기·돌리기·옮기기·치우기·되돌리기)와 전시 가구에 작품 걸기.
## - 마을 작품 게시판에 걸 작품(최대 3개).
## 아이가 지우라고 고른 것 말고는 아무것도 저절로 지우지 않는다. 망가진 파일도 목록에 "열 수 없는 작품"으로 남는다.

const PER_KIND_MAX := 12
const UNDO_MAX := 20
const BROKEN_TITLE := "열 수 없는 작품"

## 되돌리기용 이전 배치(이번 실행 동안만, 저장하지 않음).
var _undo: Array = []
## X8: 같이 다니는 친구 파일을 열 수 있는지(매 걸음 파일을 다시 읽지 않게). 작품이 바뀌면 비운다.
var _companion_ok := {}


func _ready() -> void:
	EventBus.profile_loaded.connect(_on_profile_loaded)
	EventBus.creations_changed.connect(func(): _companion_ok.clear())


func _on_profile_loaded() -> void:
	_companion_ok.clear()
	_undo.clear()
	_photo_thumbs.clear()


func _store() -> CreationStore:
	return Game.repository.creation_store() if Game.repository != null else null


func _ready_to_write() -> bool:
	return Game.has_profile() and not Game.read_only and _store() != null


# ================================================================ 작품 목록

func list(kind: String = "") -> Array:
	if not Game.has_profile():
		return []
	return Game.state.studio.creations_of(kind) if kind != "" else Game.state.studio.creations().duplicate()


func count(kind: String) -> int:
	return list(kind).size()


func can_save(kind: String) -> bool:
	return kind in CreationCodec.KINDS and count(kind) < PER_KIND_MAX


func entry(id: String) -> Dictionary:
	return Game.state.studio.find_creation(id) if Game.has_profile() else {}


## 화면에 보일 제목. 비어 있으면 기본 제목.
func title_of(e: Dictionary) -> String:
	var t := String(e.get("title", "")).strip_edges()
	if t.is_empty():
		return CreationCodec.default_title(String(e.get("kind", "")), int(e.get("n", 0)))
	return t


## 이름을 비워 두고 저장하면 붙을 기본 제목(미리 보기).
func next_title(kind: String) -> String:
	return CreationCodec.default_title(kind, Game.state.studio.peek_number(kind) if Game.has_profile() else 1)


## 제목 검사. 괜찮으면 "", 아니면 아이에게 보여 줄 까닭.
func check_title(raw: String) -> String:
	return NicknamePolicy.validate_title(raw)


## 작품 저장. {ok, id, message}
func save_creation(kind: String, doc: Dictionary, title: String = "") -> Dictionary:
	if not _ready_to_write():
		return {"ok": false, "id": "", "message": "지금은 저장할 수 없어요."}
	if not kind in CreationCodec.KINDS or String(doc.get("kind", "")) != kind:
		return {"ok": false, "id": "", "message": "저장할 수 없는 작품이에요."}
	if count(kind) >= PER_KIND_MAX:
		return {"ok": false, "id": "", "message": "%s %d개까지 모을 수 있어요. 보관함에서 하나를 지우고 저장해 보세요." % [
			{"paint": "그림은", "music": "노래는", "flipbook": "플립북은", "figure": "블록 친구는"}[kind], PER_KIND_MAX]}
	var why := check_title(title)
	if why != "":
		return {"ok": false, "id": "", "message": why}
	var st := Game.state.studio
	# 번호는 파일을 다 쓴 뒤에만 확정한다(실패한 저장이 번호를 써 버리지 않게).
	var n := st.peek_number(kind)
	var id := "%s_%03d" % [kind, n]
	while _store().exists(Game.slot, id) or not st.find_creation(id).is_empty():
		n += 1
		id = "%s_%03d" % [kind, n]
	var err := _store().write(Game.slot, id, doc)
	if err != "":
		return {"ok": false, "id": "", "message": "작품을 저장하지 못했어요. 그림이 너무 크면 조금 줄여 보세요."
				if err == "too big" else "작품을 저장하지 못했어요."}
	st.set_number(kind, n)
	st.add_creation({"id": id, "kind": kind, "n": n, "title": NicknamePolicy.sanitize_title(title),
			"created_at": Time.get_datetime_string_from_system()})
	Game.add_stat("creations_saved")
	Game.mark_dirty()
	EventBus.creation_saved.emit(id)
	EventBus.creations_changed.emit()
	Game.save_now()
	return {"ok": true, "id": id, "message": "보관함에 저장했어요."}


## {ok, data, error}. 망가졌거나 없는 파일은 ok=false.
func load_creation(id: String) -> Dictionary:
	if not Game.has_profile() or _store() == null:
		return {"ok": false, "data": {}, "error": "no profile"}
	var e := entry(id)
	if e.is_empty():
		return {"ok": false, "data": {}, "error": "unknown"}
	var res := _store().read(Game.slot, id)
	if res["ok"] and String(res["data"].get("kind", "")) != String(e.get("kind", "")):
		return {"ok": false, "data": {}, "error": "kind mismatch"}
	return res


func is_broken(id: String) -> bool:
	return not load_creation(id)["ok"]


func rename(id: String, title: String) -> String:
	if not _ready_to_write():
		return "지금은 바꿀 수 없어요."
	var why := check_title(title)
	if why != "":
		return why
	if not Game.state.studio.set_title(id, NicknamePolicy.sanitize_title(title)):
		return "작품을 찾지 못했어요."
	Game.mark_dirty()
	EventBus.creations_changed.emit()
	Game.save_now()
	return ""


## 아이가 고른 작품을 지운다(화면에서 두 번 확인한 뒤 부른다). 걸어 둔 곳에서도 내린다.
func delete_creation(id: String) -> bool:
	if not _ready_to_write():
		return false
	var st := Game.state.studio
	if not st.remove_creation(id):
		return false
	_store().remove(Game.slot, id)
	var cells := st.home_cells()
	var home_touched := false
	for k in cells.keys():
		if typeof(cells[k]) == TYPE_DICTIONARY and String(cells[k].get("show", "")) == id:
			cells[k].erase("show")
			home_touched = true
	if st.companion() == id:
		st.set_companion("")
		EventBus.companion_changed.emit("")
	var g := st.gallery()
	if id in g:
		g.erase(id)
		EventBus.gallery_changed.emit()
	if home_touched:
		EventBus.home_changed.emit()
	Game.mark_dirty()
	EventBus.creations_changed.emit()
	Game.save_now()
	return true


# ================================================================ 블록 친구(X8)

## 같이 다니는 블록 친구 id. 작품이 없어졌거나 열 수 없으면 "".
func companion_id() -> String:
	if not Game.has_profile():
		return ""
	var id := Game.state.studio.companion()
	if id == "":
		return ""
	var e := entry(id)
	if e.is_empty() or String(e.get("kind", "")) != "figure":
		return ""
	if not _companion_ok.has(id):
		_companion_ok[id] = not is_broken(id)
	return id if bool(_companion_ok[id]) else ""


## 같이 다니는 블록 친구의 칸(PackedByteArray). 없거나 열 수 없으면 빈 배열.
func companion_cells() -> PackedByteArray:
	var id := companion_id()
	if id == "":
		return PackedByteArray()
	var res := load_creation(id)
	if not res["ok"]:
		return PackedByteArray()
	return FigureData.decode(String(res["data"].get("vox", "")))


## 같이 다닐 친구를 고른다(작품 보관함에서만 부른다). id가 ""이면 혼자 다닌다.
## 한 번에 한 명만. 성공하면 true.
func set_companion(id: String) -> bool:
	if not _ready_to_write():
		return false
	if id != "":
		var e := entry(id)
		if e.is_empty() or String(e.get("kind", "")) != "figure" or is_broken(id):
			return false
	if Game.state.studio.companion() == id:
		return true
	Game.state.studio.set_companion(id)
	Game.mark_dirty()
	EventBus.companion_changed.emit(id)
	Game.save_now()
	return true


# ================================================================ 마을 작품 게시판

func gallery_ids() -> Array:
	if not Game.has_profile():
		return []
	var out: Array = []
	for id in Game.state.studio.gallery():
		if not entry(String(id)).is_empty():
			out.append(String(id))
	return out


func in_gallery(id: String) -> bool:
	return id in gallery_ids()


## 걸려 있으면 내리고, 아니면 건다. 가득 차면 false.
## 마을 게시판에는 그림과 플립북(첫 장)만 건다. 열 수 없는 작품은 걸지 않는다.
func can_hang_in_town(id: String) -> bool:
	var e := entry(id)
	return not e.is_empty() and String(e.get("kind", "")) in ["paint", "flipbook"] and not is_broken(id)


func toggle_gallery(id: String) -> bool:
	if not _ready_to_write() or entry(id).is_empty():
		return false
	if not can_hang_in_town(id) and not in_gallery(id):
		return false
	var g := gallery_ids()
	if id in g:
		g.erase(id)
	else:
		if g.size() >= StudioSlice.GALLERY_MAX:
			return false
		g.append(id)
	Game.state.studio.set_gallery(g)
	Game.mark_dirty()
	EventBus.gallery_changed.emit()
	return true


# ================================================================ 내 집

## 배치 기록 원본(편집용). 화면은 valid_cells()를 쓴다.
func home_cells() -> Dictionary:
	return Game.state.studio.home_cells() if Game.has_profile() else {}


## 잘못된 기록을 걸러낸 배치(그리기·길찾기용). 원본은 지우지 않는다.
func valid_cells() -> Dictionary:
	return HomeRules.valid_entries(home_cells(), Content.item_map())


## 내 집에 놓을 수 있는 가진 물건 id(가구·바닥·광장 장식).
func placeable_ids() -> Array:
	var out: Array = []
	if not Game.has_profile():
		return out
	for it in Content.items():
		var iid := String(it["id"])
		if String(it.get("kind", "")) in HomeRules.PLACEABLE_KINDS and Game.has_item(iid):
			out.append(iid)
	return out


## 더 놓을 수 있는 수(광장과 집에 놓은 것을 뺀 것).
func left_count(item_id: String) -> int:
	return maxi(0, Game.item_qty(item_id) - Game.placed_count(item_id))


func check_place(item_id: String, x: int, z: int, rot: int, ignore_key: String = "") -> String:
	return HomeRules.check_place(home_cells(), Content.item_map(), item_id, x, z, rot,
			Game.item_qty(item_id), Game.state.inventory.plaza_count(item_id), ignore_key)


func _push_undo() -> void:
	_undo.append(home_cells().duplicate(true))
	while _undo.size() > UNDO_MAX:
		_undo.pop_front()


func _commit() -> void:
	Game.mark_dirty()
	EventBus.home_changed.emit()
	EventBus.decor_changed.emit()


## 놓기. 성공하면 "", 아니면 HomeRules.ERR_* 코드.
func place(item_id: String, x: int, z: int, rot: int = 0) -> String:
	if not _ready_to_write():
		return HomeRules.ERR_UNKNOWN
	rot = posmod(rot, 4)
	var why := check_place(item_id, x, z, rot)
	if why != "":
		return why
	var sp := HomeRules.spec(Content.item(item_id))
	_push_undo()
	home_cells()[HomeRules.key(sp["layer"], x, z)] = {"item": item_id, "rot": rot}
	_commit()
	return ""


func entry_at(key: String) -> Dictionary:
	var e = home_cells().get(key)
	return e if typeof(e) == TYPE_DICTIONARY else {}


## 칸에 있는 물건의 키(위층 물건 먼저, 없으면 바닥).
func key_at(cell: Vector2i) -> String:
	var cells := valid_cells()
	for layer in ["o", "f"]:
		var occ := HomeRules.occupancy(cells, Content.item_map(), layer)
		if occ.has(cell):
			return String(occ[cell])
	return ""


func remove(key: String) -> bool:
	if not _ready_to_write() or not home_cells().has(key):
		return false
	_push_undo()
	home_cells().erase(key)
	_commit()
	return true


## 같은 자리에서 90도 돌리기. 돌린 모양이 들어가지 않으면 까닭 코드.
func rotate(key: String) -> String:
	return move(key, -1, -1, 1)


## 옮기기(x, z가 -1이면 그 자리). drot만큼 돌린다.
func move(key: String, x: int, z: int, drot: int = 0) -> String:
	if not _ready_to_write():
		return HomeRules.ERR_UNKNOWN
	var e := entry_at(key)
	var pk := HomeRules.parse_key(key)
	if e.is_empty() or pk.is_empty():
		return HomeRules.ERR_UNKNOWN
	var nx := int(pk["x"]) if x < 0 else x
	var nz := int(pk["z"]) if z < 0 else z
	var nrot := posmod(int(e.get("rot", 0)) + drot, 4)
	var item_id := String(e.get("item", ""))
	var why := HomeRules.check_place(home_cells(), Content.item_map(), item_id, nx, nz, nrot,
			Game.item_qty(item_id), 0, key)
	if why != "":
		return why
	_push_undo()
	var moved := e.duplicate(true)
	moved["rot"] = nrot
	home_cells().erase(key)
	home_cells()[HomeRules.key(pk["layer"], nx, nz)] = moved
	_commit()
	return ""


func can_undo() -> bool:
	return not _undo.is_empty()


## 되돌리면 돌아갈 배치(읽기만, 없으면 {}). 내 땅 블록과 겹치는지 먼저 볼 때 쓴다(W3).
func peek_undo() -> Dictionary:
	return _undo.back() if not _undo.is_empty() else {}


## 바로 앞 배치로 되돌린다. 그 사이 광장에 놓아서 개수가 모자라면 되돌리지 않는다.
func undo() -> bool:
	if not _ready_to_write() or _undo.is_empty():
		return false
	var prev: Dictionary = _undo.back()
	var seen := {}
	for k in prev.keys():
		if typeof(prev[k]) != TYPE_DICTIONARY:
			continue
		var iid := String(prev[k].get("item", ""))
		if seen.has(iid):
			continue
		seen[iid] = true
		if HomeRules.count_item(prev, iid) + Game.state.inventory.plaza_count(iid) > Game.item_qty(iid):
			return false
	_undo.pop_back()
	Game.state.studio.set_home_cells(prev)
	_commit()
	return true


## 전시 가구에 작품을 건다(id가 ""이면 내린다). 가구가 받는 종류와 같아야 한다.
func set_display(key: String, creation_id: String) -> bool:
	if not _ready_to_write():
		return false
	var e := entry_at(key)
	if e.is_empty():
		return false
	var sp := HomeRules.spec(Content.item(String(e.get("item", ""))))
	if sp.is_empty() or String(sp["display"]) == "":
		return false
	if creation_id != "":
		var c := entry(creation_id)
		if c.is_empty() or String(c.get("kind", "")) != String(sp["display"]):
			return false
	_push_undo()
	if creation_id == "":
		e.erase("show")
	else:
		e["show"] = creation_id
	_commit()
	return true


# ================================================================ 내 땅 사진(W6, docs/world3d/02 §6.4)
## 사진은 메인 세이브에 목록을 두지 않고 슬롯 폴더의 JPG 파일만 쓴다(2.2.0은 photos 폴더를 모르고 건드리지 않는다).

var _photo_thumbs: Dictionary = {}   # "슬롯:id" → 작은 그림(작품 보관함을 열 때마다 JPG를 다시 풀지 않게)


func photo_store() -> PhotoStore:
	if Game.repository == null or not Game.repository.has_method("photo_store"):
		return null
	return Game.repository.photo_store()


## 이 세이브의 사진 id 목록(새것 먼저). 남의 사진 폴더(2.2.0에서 지운 슬롯에 남은 것)는 옆으로 옮기고 보이지 않는다.
func photo_ids() -> Array:
	var ps := photo_store()
	if ps == null or not Game.has_profile():
		return []
	if not ps.claim(Game.slot, Game.state.build.land_id(), not Game.read_only)["ours"]:
		return []
	return ps.list(Game.slot)


func photo_count() -> int:
	return photo_ids().size()


## 지금 사진을 찍을 수 없으면 까닭(아이에게 보일 문장), 찍을 수 있으면 "".
func photo_block_reason() -> String:
	if not Game.has_profile() or photo_store() == null:
		return "지금은 사진을 저장할 수 없어요."
	if Game.read_only:
		return "보기만 하는 중이라 사진을 저장할 수 없어요."
	if Game.state.build.land_id() == "":
		return "내 땅을 연 뒤에 사진을 찍을 수 있어요."
	if not photo_store().claim(Game.slot, Game.state.build.land_id())["ours"]:
		return "사진 폴더를 정리하지 못해서 지금은 사진을 저장할 수 없어요. 게임을 다시 켜 보세요."
	if photo_count() >= PhotoStore.MAX:
		return "사진이 %d장 가득 찼어요. 작품 보관함 '사진'에서 지운 뒤 찍어 보세요." % PhotoStore.MAX
	return ""


## 찍은 화면을 저장한다. 돌려주는 값 {ok, id, text} (text = 아이에게 보일 문장)
func save_photo(img: Image) -> Dictionary:
	var why := photo_block_reason()
	if why != "":
		return {"ok": false, "id": "", "text": why}
	if photo_store().owner_of(Game.slot) == "":
		Game.save_now()   # 첫 사진: 주인 표시(땅 id)를 쓰기 전에 그 땅 id가 세이브에 있도록
	var r := photo_store().save(Game.slot, img, -1, Game.state.build.land_id())
	if not r["ok"]:
		var text: String = {"full": "사진이 %d장 가득 찼어요." % PhotoStore.MAX,
			"not_ours": "사진 폴더를 정리하지 못해서 지금은 사진을 저장할 수 없어요. 게임을 다시 켜 보세요.",
			"bad_image": "사진을 찍지 못했어요. 다시 눌러 보세요."}.get(String(r["reason"]), "사진을 저장하지 못했어요.")
		return {"ok": false, "id": "", "text": text}
	EventBus.creations_changed.emit()
	return {"ok": true, "id": String(r["id"]),
		"text": "사진을 찍었어요(%d/%d). 작품 보관함 '사진'에서 볼 수 있어요." % [photo_count(), PhotoStore.MAX]}


## 작품 보관함 카드용 작은 그림(288×162). 망가진 사진이면 null.
func photo_thumb(id: String) -> Texture2D:
	var key := "%d:%s" % [Game.slot, id]
	if _photo_thumbs.has(key):
		return _photo_thumbs[key]
	var img := photo_image(id)
	var tex: Texture2D = null
	if img != null:
		img.resize(288, 162, Image.INTERPOLATE_BILINEAR)
		tex = ImageTexture.create_from_image(img)
	_photo_thumbs[key] = tex
	return tex


func photo_image(id: String) -> Image:
	var ps := photo_store()
	return ps.load_image(Game.slot, id) if ps != null and Game.has_profile() else null


## 아이가 고른 사진을 지운다(화면에서 두 번 확인한 뒤 부른다).
func delete_photo(id: String) -> bool:
	if not Game.has_profile() or Game.read_only or photo_store() == null or not id in photo_ids():
		return false
	if not photo_store().delete(Game.slot, id):
		return false
	_photo_thumbs.erase("%d:%s" % [Game.slot, id])
	EventBus.creations_changed.emit()
	return true
