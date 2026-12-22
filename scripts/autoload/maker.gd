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
## Q5: 이 과목 섬에서 고를 수 있는 연습 주제(지금 학년군)
func topic_choices(subject: int) -> Array:
	var band := Game.band() if Game.has_profile() else 1
	return MakerPlay.topics_for(subject, band)


## Q5: 섬의 연습 주제. 섬 파일이 아니라 만든 아이의 세이브 목록 항목에만 있다(옛·새 섬 파일 형식 그대로).
## 값이 없거나, 글자가 아니거나, 지금 학년군·과목에서 고를 수 없으면 ""(과목 전체로 논다).
func topic_of(id: String) -> String:
	var e := entry(id)
	var t = e.get("topic", "")
	if typeof(t) != TYPE_STRING or String(t) == "":
		return ""
	var sub = e.get("subject", 3)
	var subject := clampi(int(sub), 0, MakerCatalog.SUBJECTS.size() - 1) if typeof(sub) in [TYPE_INT, TYPE_FLOAT] else 3
	return String(t) if topic_choices(subject).has(String(t)) else ""


func create(size_i: int, ground: int, subject: int, title: Array, topic: String = "") -> Dictionary:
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
	if topic != "" and not topic_choices(subject).has(topic):
		no["message"] = "연습할 주제를 다시 골라 주세요."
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
	var e := {"id": id, "size": m.size, "ground": ground, "subject": subject, "title": m.title.duplicate(),
		"cleared": false, "created": now, "updated": now}
	if topic != "":
		e["topic"] = topic   # Q5
	Game.state.maker.add_map(e)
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

## 한 번에 가져오는 파일 수(끌어 놓기·고르기 창)
const IMPORT_BATCH := 10
## 받은 섬·처음 깬 친구 섬 기록을 이만큼만 둔다(오래된 것부터 지움)
const PLAYED_KEEP := 500

## 검사 결과 기억(이번 실행 동안). 경로 → {"sig": 크기·고친 때, "ok", "map", "hash"}. 목록을 그릴 때마다 모든 섬을
## 다시 검사하지 않게 한다(M5 보안 리뷰: 큰 섬 수십 개를 매번 검사하면 화면이 멈춤). 파일이 바뀌면 sig가 달라져 다시 검사한다.
var _checked := {}


## 섬 파일(바이트)을 엄격히 검사한다. {"ok", "map", "message"}
## 받는 것: 512KB 이하, 형식·확인값 맞음(MakerCodec), 완성 표시, 거리 규칙(MakerRules.check_all), 도달 검사(MakerReach, 찾는 칸 수 한도).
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


static func _sig(path: String) -> String:
	if not FileAccess.file_exists(path):
		return ""
	var f := FileAccess.open(path, FileAccess.READ)
	var n := f.get_length() if f else -1
	if f:
		f.close()
	return "%d:%d" % [n, FileAccess.get_modified_time(path)]


## 파일 하나를 (기억해 둔 결과가 있으면 그것으로) 검사한다. {"ok", "map", "hash"}
func _check_path(path: String) -> Dictionary:
	var sig := _sig(path)
	var c: Dictionary = _checked.get(path, {})
	if not c.is_empty() and String(c["sig"]) == sig:
		return c
	var r := MakerStore.read_path(path)
	var out := {"sig": sig, "ok": false, "map": null, "hash": ""}
	if r["ok"]:
		var k := check_island(r["bytes"])
		out["ok"] = k["ok"]
		out["map"] = k["map"]
		out["hash"] = MakerCodec.content_hash(r["bytes"])
	_checked[path] = out
	return out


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


## 같은 컴퓨터의 다른 저장 칸에 있는 완성 섬(읽기만). [{"key", "slot", "hash", "title", "map", "path"}]
## 다른 칸의 세이브는 열지 않고 그 칸 공방 폴더의 섬 파일만 읽는다. 만든 아이 별명은 보이지 않는다(OD-M07 A).
func friend_islands() -> Array:
	var out: Array = []
	if not Game.has_profile() or _store() == null:
		return out
	for s in range(1, SaveRepository.SLOT_COUNT + 1):
		if s == Game.slot:
			continue
		for id in _store().list_ids(s):
			var p := _store().path_for(s, id)
			var c := _check_path(p)
			if c["ok"]:
				var m: MakerMap = c["map"]
				out.append({"key": "slot%d:%s" % [s, id], "slot": s, "hash": String(c["hash"]),
					"title": MakerCatalog.title_text(m.title), "map": m, "path": p})
	return out


## 받은 섬(검사를 통과한 것만). [{"key", "hash", "title", "map", "path"}]
func received_islands() -> Array:
	var out: Array = []
	if not Game.has_profile() or _store() == null:
		return out
	for h in _store().list_received(Game.slot):
		var p := _store().received_path(Game.slot, String(h))
		var c := _check_path(p)
		if c["ok"]:
			var m: MakerMap = c["map"]
			out.append({"key": "recv:" + String(h), "hash": String(h), "title": MakerCatalog.title_text(m.title), "map": m, "path": p})
	return out


## 놀기 직전 그 섬 하나만 새로 읽어 다시 검사한다(기억한 결과를 믿지 않음). {"ok", "map", "hash"}
func recheck(path: String) -> Dictionary:
	_checked.erase(path)
	return _check_path(path)


func received_count() -> int:
	return _store().list_received(Game.slot).size() if Game.has_profile() and _store() != null else 0


## 섬 파일 바이트를 받은 섬으로 들인다. {"ok", "message", "hash"}. own: 내 섬 해시(여러 파일을 한꺼번에 가져올 때 한 번만 셈).
## 값싼 검사(해시·같은 섬·한도)를 먼저 하고 무거운 검사는 그 뒤에.
func import_bytes(bytes: PackedByteArray, own = null) -> Dictionary:
	if not _ready_to_write():
		return {"ok": false, "message": "지금은 가져올 수 없어요.", "hash": ""}
	if bytes.is_empty() or bytes.size() > MakerCodec.MAX_FILE:
		return {"ok": false, "message": "섬 파일이 아니거나 너무 커요.", "hash": ""}
	var h := MakerCodec.content_hash(bytes)
	var mine: Dictionary = own if own is Dictionary else _own_hashes()
	if mine.has(h):
		return {"ok": false, "message": "내가 만든 섬이에요. 내 섬 목록에서 놀 수 있어요.", "hash": h}
	var have: Array = _store().list_received(Game.slot)
	if have.has(h):
		return {"ok": false, "message": "벌써 받은 섬이에요.", "hash": h}
	if have.size() >= MakerCatalog.MAX_RECEIVED:
		return {"ok": false, "message": "받은 섬은 %d개까지예요. 하나를 지우고 가져와 보세요." % MakerCatalog.MAX_RECEIVED, "hash": h}
	var c := check_island(bytes)
	if not c["ok"]:
		return {"ok": false, "message": String(c["message"]), "hash": ""}
	if _store().write_received(Game.slot, h, bytes) != "":
		return {"ok": false, "message": "섬을 저장하지 못했어요.", "hash": h}
	var m: MakerMap = c["map"]
	return {"ok": true, "message": "'%s' 섬을 받았어요!" % MakerCatalog.title_text(m.title), "hash": h}


## 네트워크 공유 폴더·장치 경로는 받지 않는다(이 컴퓨터의 파일만).
static func _local_path(path: String) -> bool:
	return not (path.begins_with("\\\\") or path.begins_with("//"))


## 고른 파일을 가져온다(.mqisle만, 크기 먼저 본다).
func import_file(path: String, own = null) -> Dictionary:
	if not path.to_lower().ends_with(MakerStore.EXT):
		return {"ok": false, "message": "섬 파일(.mqisle)만 가져올 수 있어요.", "hash": ""}
	if not _local_path(path):
		return {"ok": false, "message": "이 컴퓨터에 있는 섬 파일만 가져올 수 있어요.", "hash": ""}
	var r := MakerStore.read_path(path)
	if not r["ok"]:
		return {"ok": false, "message": "섬 파일이 너무 크거나 읽을 수 없어요." if r["error"] == "too big" else "파일을 읽을 수 없어요.", "hash": ""}
	return import_bytes(r["bytes"], own)


## 여러 파일 가져오기(한 번에 IMPORT_BATCH개까지). 아이에게 보일 글 목록.
func import_files(paths: Array) -> Array:
	var lines: Array = []
	var own := _own_hashes()
	for i in paths.size():
		if i >= IMPORT_BATCH:
			lines.append("한 번에 %d개까지 가져올 수 있어요. 나머지는 다시 가져와 주세요." % IMPORT_BATCH)
			break
		lines.append(String(import_file(String(paths[i]), own)["message"]))
	return lines


## 완성한 내 섬을 섬 파일로 내보낸다(아이가 고른 곳). 성공하면 "", 아니면 아이에게 보일 글.
## 게임 저장 폴더 안에는 쓰지 않고, 확장자를 붙여 준 이름이 이미 있으면 덮어쓰지 않는다. 임시 파일에 다 쓴 뒤 이름을 바꾼다.
func export_to(id: String, path: String) -> String:
	if not Game.has_profile() or _store() == null:
		return "지금은 내보낼 수 없어요."
	if not bool(entry(id).get("cleared", false)):
		return "완성한 섬만 파일로 만들 수 있어요."
	var r := _store().read(Game.slot, id)
	if not r["ok"] or not check_island(r["bytes"])["ok"]:
		return "이 섬은 파일로 만들 수 없어요."
	if not _local_path(path):
		return "그곳에는 저장할 수 없어요. 다른 곳을 골라 보세요."
	var added := not path.to_lower().ends_with(MakerStore.EXT)
	var p := path + MakerStore.EXT if added else path
	var saves := ProjectSettings.globalize_path(_store().base_dir).simplify_path()
	var target := ProjectSettings.globalize_path(p).simplify_path()
	if target.begins_with(saves + "/") or target == saves:
		return "게임 저장 폴더 안에는 저장할 수 없어요. 다른 곳을 골라 보세요."
	if added and FileAccess.file_exists(p):
		return "같은 이름의 파일이 벌써 있어요. 다른 이름을 골라 보세요."
	var tmp := p + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return "그곳에는 저장할 수 없어요. 다른 곳을 골라 보세요."
	f.store_buffer(r["bytes"])
	f.close()
	if FileAccess.get_file_as_bytes(tmp) != r["bytes"]:
		DirAccess.remove_absolute(tmp)
		return "파일을 다 쓰지 못했어요."
	if FileAccess.file_exists(p):
		DirAccess.remove_absolute(p)
	if DirAccess.rename_absolute(tmp, p) != OK:
		DirAccess.remove_absolute(tmp)
		return "파일을 다 쓰지 못했어요."
	return ""


func delete_received(h: String) -> bool:
	if not _ready_to_write():
		return false
	return _store().remove_received(Game.slot, h)


## 친구 섬을 끝까지 갔다. 처음 깬 섬이면 10코인(하루 3번까지). 준 코인 수, 오늘 한도에 걸렸으면 -1, 그 밖은 0.
## 한도에 걸린 날 깬 섬은 아직 코인을 받지 않았으므로 다른 날 다시 깨면 받는다.
func reward_friend(h: String) -> int:
	if not _ready_to_write() or not MakerStore.valid_hash(h):
		return 0
	var sl := Game.state.maker
	sl.mark_played(h, PLAYED_KEEP)
	var coins := 0
	if not sl.paid(h):
		var day := Time.get_date_string_from_system()
		if sl.rewards_on(day) < MakerCatalog.FRIEND_DAILY:
			sl.add_reward(day)
			sl.mark_paid(h, PLAYED_KEEP)
			Progression.grant_coins(MakerCatalog.FRIEND_COINS)
			coins = MakerCatalog.FRIEND_COINS
		else:
			coins = -1
	Game.mark_dirty()
	Game.save_now()
	return coins
