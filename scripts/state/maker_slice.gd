class_name MakerSlice
extends StateSlice
## maker: 공방 섬 목록(M1, docs/maker/PLAN_MAKER.md §5.2, ADR-018 같은 버전 안 새 키).
## {"maps": [{"id", "size", "ground", "subject", "title": [a, b, c], "cleared", "created", "updated"}], "counter": int,
##  "played": {친구 섬 내용 해시: true}(M5 끝까지 간 친구 섬), "paid": {해시: true}(코인을 받은 섬),
##  "reward": {"day": "YYYY-MM-DD", "n": 그날 받은 횟수}}
## 섬 블록과 거리는 세이브가 아니라 슬롯 폴더 maker/ 의 파일에 있다(MakerStore).
## 읽기는 빈 키를 만들지 않는다(3.2.0 세이브를 그대로 둔다). 쓸 때만 만든다. 모르는 하위 키는 지우지 않는다.


func _doc() -> Dictionary:
	var d = _state().doc.get("maker")
	return d if typeof(d) == TYPE_DICTIONARY else {}


func _w() -> Dictionary:
	var m := _sec("maker")
	if typeof(m.get("maps")) != TYPE_ARRAY:
		m["maps"] = []
	if not (typeof(m.get("counter")) in [TYPE_INT, TYPE_FLOAT]):
		m["counter"] = 0
	return m


## 목록(복사본). 형식이 틀린 항목은 건너뛴다.
func maps() -> Array:
	var out: Array = []
	var raw = _doc().get("maps")
	if typeof(raw) != TYPE_ARRAY:
		return out
	for e in raw:
		if typeof(e) == TYPE_DICTIONARY and MakerStore.valid_id(String(e.get("id", ""))):
			out.append(e.duplicate(true))
	return out


func entry(id: String) -> Dictionary:
	for e in maps():
		if String(e["id"]) == id:
			return e
	return {}


func counter() -> int:
	var v = _doc().get("counter", 0)
	return maxi(0, int(v)) if typeof(v) in [TYPE_INT, TYPE_FLOAT] else 0


## 다음 섬 id를 정한다(목록에 없는 번호). 저장에 성공한 뒤 add_map으로 적는다.
func next_id() -> String:
	var n := counter() + 1
	while not entry("isle_%03d" % n).is_empty():
		n += 1
	return "isle_%03d" % n


func add_map(e: Dictionary) -> void:
	var m := _w()
	m["maps"].append(e.duplicate(true))
	var n := String(e["id"]).trim_prefix("isle_").to_int()
	m["counter"] = maxi(counter(), n)


## 같은 id 항목의 값을 바꾼다. 없으면 false.
func update_map(id: String, values: Dictionary) -> bool:
	var m := _w()
	for e in m["maps"]:
		if typeof(e) == TYPE_DICTIONARY and String(e.get("id", "")) == id:
			for k in values.keys():
				e[k] = values[k]
			return true
	return false


func remove_map(id: String) -> bool:
	var m := _w()
	var list: Array = m["maps"]
	for i in list.size():
		if typeof(list[i]) == TYPE_DICTIONARY and String(list[i].get("id", "")) == id:
			list.remove_at(i)
			return true
	return false


# ================================================================ 친구 섬 보상(M5, §7·OD-M08)

func played(h: String) -> bool:
	var p = _doc().get("played")
	return typeof(p) == TYPE_DICTIONARY and bool(p.get(h, false))


func mark_played(h: String, keep: int = 500) -> void:
	_mark("played", h, keep)


## 코인을 받은 친구 섬(처음 깨기 보상은 섬마다 한 번)
func paid(h: String) -> bool:
	var p = _doc().get("paid")
	return typeof(p) == TYPE_DICTIONARY and bool(p.get(h, false))


func mark_paid(h: String, keep: int = 500) -> void:
	_mark("paid", h, keep)


## 해시 표에 적는다. keep개를 넘으면 먼저 적은 것부터 지운다.
func _mark(key: String, h: String, keep: int) -> void:
	var m := _w()
	if typeof(m.get(key)) != TYPE_DICTIONARY:
		m[key] = {}
	var d: Dictionary = m[key]
	d[h] = true
	while d.size() > maxi(1, keep):
		d.erase(d.keys()[0])


## 오늘 받은 친구 섬 보상 횟수
func rewards_on(day: String) -> int:
	var r = _doc().get("reward")
	if typeof(r) != TYPE_DICTIONARY or String(r.get("day", "")) != day:
		return 0
	var n = r.get("n", 0)
	return maxi(0, int(n)) if typeof(n) in [TYPE_INT, TYPE_FLOAT] else 0


func add_reward(day: String) -> void:
	var m := _w()
	m["reward"] = {"day": day, "n": rewards_on(day) + 1}
