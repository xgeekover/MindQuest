extends Node
## 모험 섬 공방 서비스(M1, docs/maker/PLAN_MAKER.md, ADR-023). 내 섬 목록·만들기·열기·저장·지우기·제목, 공방 문 열림.
## 섬 블록과 거리는 MakerStore 파일(.mqisle)에, 목록은 세이브 maker 칸(MakerSlice)에 둔다.
## 기존 기능과 엮지 않는다: 내 땅 가방·블록·코인을 쓰거나 바꾸지 않는다(A5: 연 블록 종류는 개수 제한 없이).

## 공방 문이 열리는 탐험 기록: 셈셈 들판 섬 구역 1 등불(§3.1)
const OPEN_STAGE := "w1_s1"
const LOCKED_TEXT := "셈셈 들판 섬에서 첫 등불을 켜면 공방이 열려요."


func _store() -> MakerStore:
	return Game.repository.maker_store() if Game.repository != null else null


func _ready_to_write() -> bool:
	return Game.has_profile() and not Game.read_only and _store() != null


func types() -> BlockTypes:
	return Content.block_types()


# ================================================================ 문

## 공방 문을 막는 까닭(""이면 열림)
func lock_reason() -> String:
	if not Game.has_profile():
		return LOCKED_TEXT
	if Game.state.adventure.is_cleared(OPEN_STAGE):
		return ""
	return LOCKED_TEXT


func is_open() -> bool:
	return lock_reason() == ""


# ================================================================ 목록

func list() -> Array:
	return Game.state.maker.maps() if Game.has_profile() else []


func count() -> int:
	return list().size()


func can_create() -> bool:
	return _ready_to_write() and count() < MakerCatalog.MAX_MAPS


func entry(id: String) -> Dictionary:
	return Game.state.maker.entry(id) if Game.has_profile() else {}


func title_of(e: Dictionary) -> String:
	return MakerCatalog.title_text(e.get("title", []))


## 공방 블록 판(블록 id 목록)
func palette() -> Array:
	var unlocked: Array = Game.state.build.unlocked() if Game.has_profile() else []
	return MakerCatalog.palette(types(), unlocked)


## 이 거리를 쓸 수 있나(A6). 프로필이 없으면 처음부터 쓰는 거리만.
func piece_open(k: int, n: int = 0) -> bool:
	if not Game.has_profile():
		return MakerCatalog.piece_open(k, n, [], [], false)
	var b := Game.state.build
	var has_portal := b.is_unlocked("portal") or b.count("portal") > 0 or not b.portals().is_empty()
	return MakerCatalog.piece_open(k, n, Game.state.adventure.cleared_ids(), Game.state.adventure.bosses(), has_portal)


# ================================================================ 내 땅에서 떠 오기

## 내 땅을 읽을 수 있나(땅을 연 적이 있고, 폴더가 이 세이브의 땅인지)
func land_available() -> bool:
	if not Game.has_profile() or not Game.state.build.has_land():
		return false
	var store: LandStore = Game.repository.land_store() if Game.repository != null and Game.repository.has_method("land_store") else null
	if store == null:
		return false
	return String(store.meta(Game.slot).get("land_id", "")) == Game.state.build.land_id()


## 내 땅(읽기만)에서 섬 크기만큼 떠 온다. 가운데는 내 땅에서 마지막으로 서 있던 곳.
func map_from_land(sz: int) -> MakerMap:
	var store: LandStore = Game.repository.land_store()
	var land := LandData.new(types())
	land.loader = store.loader_for(Game.slot)
	var lp: Vector3i = Game.state.build.last_pos()
	return MakerMap.from_land(land, Vector2i(lp.x, lp.z), sz, types())


# ================================================================ 만들기·열기·저장·지우기

## 새 섬을 만들고 파일로 저장한다. {"ok", "id", "map", "message"}
func create(size_i: int, ground: int, subject: int, title: Array) -> Dictionary:
	var no := {"ok": false, "id": "", "map": null, "message": ""}
	if not _ready_to_write():
		no["message"] = "지금은 만들 수 없어요."
		return no
	if count() >= MakerCatalog.MAX_MAPS:
		no["message"] = "섬은 %d개까지 만들 수 있어요. 목록에서 하나를 지우고 만들어 보세요." % MakerCatalog.MAX_MAPS
		return no
	if size_i < 0 or size_i >= MakerCatalog.SIZES.size() or ground < 0 or ground >= MakerCatalog.GROUND_NAMES.size() \
			or subject < 0 or subject >= MakerCatalog.SUBJECTS.size() or not MakerCatalog.valid_title(title):
		no["message"] = "섬 모양을 다시 골라 주세요."
		return no
	var m: MakerMap
	if ground == MakerCatalog.GROUND_LAND:
		if not land_available():
			no["message"] = "내 땅을 아직 열지 않았거나 읽을 수 없어요."
			return no
		m = map_from_land(int(MakerCatalog.SIZES[size_i]))
	else:
		m = MakerMap.blank(int(MakerCatalog.SIZES[size_i]), ground, types())
	m.subject = subject
	m.title = [int(title[0]), int(title[1]), int(title[2])]
	var id := Game.state.maker.next_id()
	while _store().exists(Game.slot, id):
		id = "isle_%03d" % (id.trim_prefix("isle_").to_int() + 1)
	var err := _store().write(Game.slot, id, MakerCodec.encode(m))
	if err != "":
		no["message"] = "섬을 저장하지 못했어요."
		return no
	var now := Time.get_datetime_string_from_system()
	Game.state.maker.add_map({"id": id, "size": m.size, "ground": ground, "subject": subject, "title": m.title.duplicate(),
		"cleared": false, "created": now, "updated": now})
	Game.mark_dirty()
	Game.save_now()
	return {"ok": true, "id": id, "map": m, "message": "새 섬을 만들었어요."}


## {"ok", "map", "error"}. 파일이 없거나 망가졌으면 ok false(파일은 그대로 둔다).
func load_map(id: String) -> Dictionary:
	if not Game.has_profile() or _store() == null:
		return {"ok": false, "map": null, "error": "no profile"}
	if entry(id).is_empty():
		return {"ok": false, "map": null, "error": "unknown"}
	var r := _store().read(Game.slot, id)
	if not r["ok"]:
		return {"ok": false, "map": null, "error": r["error"]}
	return MakerCodec.decode(r["bytes"], types())


func is_broken(id: String) -> bool:
	return not load_map(id)["ok"]


## 고친 섬을 저장한다. 성공하면 "", 아니면 아이에게 보일 글.
func save_map(id: String, m: MakerMap) -> String:
	if not _ready_to_write():
		return "지금은 저장할 수 없어요."
	if entry(id).is_empty():
		return "섬을 찾지 못했어요."
	var err := _store().write(Game.slot, id, MakerCodec.encode(m))
	if err != "":
		return "섬을 저장하지 못했어요."
	Game.state.maker.update_map(id, {"title": m.title.duplicate(), "subject": m.subject, "cleared": m.cleared,
		"updated": Time.get_datetime_string_from_system()})
	Game.mark_dirty()
	Game.save_now()
	return ""


## 아이가 고른 섬을 지운다(화면에서 두 번 확인한 뒤 부른다).
func delete_map(id: String) -> bool:
	if not _ready_to_write():
		return false
	if not Game.state.maker.remove_map(id):
		return false
	_store().remove(Game.slot, id)
	Game.mark_dirty()
	Game.save_now()
	return true


# ================================================================ 나누기(M5, §6, OD-M02·M03 A)

## 섬 파일(바이트)을 엄격히 검사한다. {"ok", "map", "message"}
## 받는 것: 512KB 이하, 형식·확인값 맞음(MakerCodec), 거리 규칙(MakerRules.check_all), 도달 검사(MakerReach), 완성 표시.
## 실행되는 것이 없는 번호 형식이라 글자·스크립트가 들어갈 자리가 없다.
func check_island(bytes: PackedByteArray) -> Dictionary:
	var no := func(msg: String) -> Dictionary: return {"ok": false, "map": null, "message": msg}
	if bytes.is_empty() or bytes.size() > MakerCodec.MAX_FILE:
		return no.call("섬 파일이 아니거나 너무 커요.")
	var d := MakerCodec.decode(bytes, types())
	if not d["ok"]:
		return no.call("섬 파일이 아니거나 망가졌어요.")
	var m: MakerMap = d["map"]
	if not m.cleared:
		return no.call("완성하지 않은 섬이에요. 만든 친구가 '완성하기'로 깬 섬만 놀 수 있어요.")
	if not MakerRules.check_all(m, types()).is_empty():
		return no.call("규칙에 맞지 않는 거리가 있는 섬이에요.")
	if not MakerReach.analyze(m, types())["ok"]:
		return no.call("끝까지 갈 수 없는 섬이에요.")
	return {"ok": true, "map": m, "message": ""}


## 내 섬 파일들의 내용 해시(내가 만든 섬을 받은 섬으로 들이지 않게)
func _own_hashes() -> Dictionary:
	var out := {}
	if not Game.has_profile() or _store() == null:
		return out
	for e in list():
		var r := _store().read(Game.slot, String(e["id"]))
		if r["ok"]:
			out[MakerCodec.content_hash(r["bytes"])] = true
	return out


## 같은 컴퓨터의 다른 저장 칸에 있는 완성 섬(읽기만). [{"key", "slot", "hash", "title", "map"}]
## 다른 칸의 세이브는 열지 않고 그 칸 공방 폴더의 섬 파일만 읽는다. 만든 아이 별명은 보이지 않는다(OD-M07 A).
func friend_islands() -> Array:
	var out: Array = []
	if not Game.has_profile() or _store() == null:
		return out
	for s in range(1, SaveRepository.SLOT_COUNT + 1):
		if s == Game.slot:
			continue
		for id in _store().list_ids(s):
			var r := _store().read(s, id)
			if not r["ok"]:
				continue
			var c := check_island(r["bytes"])
			if c["ok"]:
				var m: MakerMap = c["map"]
				out.append({"key": "slot%d:%s" % [s, id], "slot": s, "hash": MakerCodec.content_hash(r["bytes"]),
					"title": MakerCatalog.title_text(m.title), "map": m})
	return out


## 받은 섬(검사를 다시 통과한 것만). [{"key", "hash", "title", "map"}]
func received_islands() -> Array:
	var out: Array = []
	if not Game.has_profile() or _store() == null:
		return out
	for h in _store().list_received(Game.slot):
		var r := _store().read_received(Game.slot, h)
		if not r["ok"]:
			continue
		var c := check_island(r["bytes"])
		if c["ok"]:
			var m: MakerMap = c["map"]
			out.append({"key": "recv:" + String(h), "hash": String(h), "title": MakerCatalog.title_text(m.title), "map": m})
	return out


func received_count() -> int:
	return _store().list_received(Game.slot).size() if Game.has_profile() and _store() != null else 0


## 섬 파일 바이트를 받은 섬으로 들인다. {"ok", "message", "hash"}
func import_bytes(bytes: PackedByteArray) -> Dictionary:
	if not _ready_to_write():
		return {"ok": false, "message": "지금은 가져올 수 없어요.", "hash": ""}
	var c := check_island(bytes)
	if not c["ok"]:
		return {"ok": false, "message": String(c["message"]), "hash": ""}
	var h := MakerCodec.content_hash(bytes)
	if _own_hashes().has(h):
		return {"ok": false, "message": "내가 만든 섬이에요. 내 섬 목록에서 놀 수 있어요.", "hash": h}
	if _store().list_received(Game.slot).has(h):
		return {"ok": false, "message": "벌써 받은 섬이에요.", "hash": h}
	if received_count() >= MakerCatalog.MAX_RECEIVED:
		return {"ok": false, "message": "받은 섬은 %d개까지예요. 하나를 지우고 가져와 보세요." % MakerCatalog.MAX_RECEIVED, "hash": h}
	if _store().write_received(Game.slot, h, bytes) != "":
		return {"ok": false, "message": "섬을 저장하지 못했어요.", "hash": h}
	var m: MakerMap = c["map"]
	return {"ok": true, "message": "'%s' 섬을 받았어요!" % MakerCatalog.title_text(m.title), "hash": h}


## 고른 파일을 가져온다(.mqisle만, 크기 먼저 본다).
func import_file(path: String) -> Dictionary:
	if not path.to_lower().ends_with(MakerStore.EXT):
		return {"ok": false, "message": "섬 파일(.mqisle)만 가져올 수 있어요.", "hash": ""}
	var r := MakerStore.read_path(path)
	if not r["ok"]:
		return {"ok": false, "message": "섬 파일이 너무 크거나 읽을 수 없어요." if r["error"] == "too big" else "파일을 읽을 수 없어요.", "hash": ""}
	return import_bytes(r["bytes"])


## 완성한 내 섬을 섬 파일로 내보낸다(아이가 고른 곳). 성공하면 "", 아니면 아이에게 보일 글.
func export_to(id: String, path: String) -> String:
	if not Game.has_profile() or _store() == null:
		return "지금은 내보낼 수 없어요."
	if not bool(entry(id).get("cleared", false)):
		return "완성한 섬만 파일로 만들 수 있어요."
	var r := _store().read(Game.slot, id)
	if not r["ok"] or not check_island(r["bytes"])["ok"]:
		return "이 섬은 파일로 만들 수 없어요."
	var p := path if path.to_lower().ends_with(MakerStore.EXT) else path + MakerStore.EXT
	var f := FileAccess.open(p, FileAccess.WRITE)
	if f == null:
		return "그곳에는 저장할 수 없어요. 다른 곳을 골라 보세요."
	f.store_buffer(r["bytes"])
	f.close()
	if FileAccess.get_file_as_bytes(p) != r["bytes"]:
		return "파일을 다 쓰지 못했어요."
	return ""


func delete_received(h: String) -> bool:
	if not _ready_to_write():
		return false
	return _store().remove_received(Game.slot, h)


## 친구 섬을 끝까지 갔다: 처음 깬 섬이면 10코인(하루 3번까지). 준 코인 수(0이면 보상 없음).
func reward_friend(h: String) -> int:
	if not _ready_to_write() or not MakerStore.valid_hash(h) or Game.state.maker.played(h):
		return 0
	Game.state.maker.mark_played(h)
	var day := Time.get_date_string_from_system()
	var coins := 0
	if Game.state.maker.rewards_on(day) < MakerCatalog.FRIEND_DAILY:
		Game.state.maker.add_reward(day)
		Progression.grant_coins(MakerCatalog.FRIEND_COINS)
		coins = MakerCatalog.FRIEND_COINS
	Game.mark_dirty()
	Game.save_now()
	return coins
