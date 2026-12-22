class_name BuildSlice
extends StateSlice
## build: 내 땅 짓기 기록(W2, ADR-020, docs/world3d/02 §4)
## {"land_id": String, "bag": {블록 id: 개수}, "unlocked": [블록 id], "last_pos": [x, y, z], "saplings": [[x, y, z, 심은 시각(땅 시계 초)]],
##  "clock": 내 땅에 있었던 시간(초, 묘목 자라기용), "portals": [[x, y, z]], "fly_left": 남은 날기 시간(초)}  ← W3에서 더함
## 블록 자체는 세이브가 아니라 슬롯 폴더 land/에 있다(LandStore).
## 읽기는 빈 키를 만들지 않는다(2.2.0 세이브를 그대로 둔다). 쓸 때만 만든다.
## 모르는 하위 키·모르는 블록 id는 지우지 않는다(옛·새 버전 오가기).


func _doc() -> Dictionary:
	var d = _state().doc.get("build")
	return d if typeof(d) == TYPE_DICTIONARY else {}


func _w() -> Dictionary:
	var b := _sec("build")
	if typeof(b.get("bag")) != TYPE_DICTIONARY:
		b["bag"] = {}
	if typeof(b.get("unlocked")) != TYPE_ARRAY:
		b["unlocked"] = []
	if typeof(b.get("saplings")) != TYPE_ARRAY:
		b["saplings"] = []
	if not b.has("land_id"):
		b["land_id"] = ""
	return b


func has_land() -> bool:
	return land_id() != ""


func land_id() -> String:
	var v = _doc().get("land_id")
	return String(v) if typeof(v) == TYPE_STRING else ""


## 처음 내 땅을 열 때: 새 땅 id와 처음 가방(starter)을 넣는다. 이미 있으면 아무것도 안 함. 새로 열었으면 true.
func start_land(new_id: String, starter: Dictionary) -> bool:
	if has_land():
		return false
	var b := _w()
	b["land_id"] = new_id
	var bag: Dictionary = b["bag"]
	for k in starter.keys():
		BuildBag.add(bag, String(k), int(starter[k]))
		_unlock(b, String(k))
	return true


## 가방(세이브 안의 그 Dictionary). 고치면 세이브에 바로 반영된다. 키를 만들므로 쓸 때만 부른다.
## 여러 번 불러도 같은 사전을 돌려준다(먼저 받은 참조가 끊기지 않음).
func bag_for_write() -> Dictionary:
	var b := _w()
	BuildBag.sanitize_in_place(b["bag"])
	return b["bag"]


## 읽기용 복사본
func bag() -> Dictionary:
	return BuildBag.sanitize(_doc().get("bag"))


func count(id: String) -> int:
	return BuildBag.count(bag(), id)


func unlocked() -> Array:
	var u = _doc().get("unlocked")
	return u.duplicate() if typeof(u) == TYPE_ARRAY else []


func is_unlocked(id: String) -> bool:
	return unlocked().has(id)


## 가방에 들어온 블록을 "얻은 종류"로 적는다. 처음이면 true.
func note_got(got: Dictionary) -> Array:
	var b := _w()
	var fresh: Array = []
	for k in got.keys():
		if _unlock(b, String(k)):
			fresh.append(String(k))
	return fresh


static func _unlock(b: Dictionary, id: String) -> bool:
	if b["unlocked"].has(id):
		return false
	b["unlocked"].append(id)
	return true


func last_pos() -> Vector3i:
	var p = _doc().get("last_pos")
	if typeof(p) == TYPE_ARRAY and p.size() == 3:
		var v := Vector3i(int(p[0]), int(p[1]), int(p[2]))
		if LandTerrain.in_bounds(v):
			return v
	return Vector3i.ZERO


func set_last_pos(p: Vector3i) -> void:
	_w()["last_pos"] = [p.x, p.y, p.z]


# ---------------------------------------------------------------- W3: 땅 시계·묘목·순간이동 문·날기

## 망가진 세이브(숫자가 아닌 값)는 0으로 읽는다.
static func _num(v) -> float:
	return float(v) if typeof(v) in [TYPE_INT, TYPE_FLOAT] else 0.0


func clock() -> float:
	return maxf(0.0, _num(_doc().get("clock", 0.0)))


## 반올림하지 않는다: 화면마다 1/60초씩 더하는데 0.01로 맞추면 시간이 20% 빨리/느리게 간다(W3 리뷰).
func set_clock(v: float) -> void:
	_w()["clock"] = maxf(0.0, v)


static func _cells(raw, n: int) -> Array:
	var out: Array = []
	if typeof(raw) != TYPE_ARRAY:
		return out
	for e in raw:
		if typeof(e) == TYPE_ARRAY and e.size() >= n:
			var ok := true
			for i in n:
				if not typeof(e[i]) in [TYPE_INT, TYPE_FLOAT]:
					ok = false
			if ok:
				out.append(e.duplicate())
	return out


## 심은 묘목 [[x, y, z, 심은 땅 시계]] (복사본)
func saplings() -> Array:
	return _cells(_doc().get("saplings"), 4)


func set_saplings(list: Array) -> void:
	_w()["saplings"] = list


## 놓인 순간이동 문 [[x, y, z]] (복사본)
func portals() -> Array:
	return _cells(_doc().get("portals"), 3)


func set_portals(list: Array) -> void:
	_w()["portals"] = list


func fly_left() -> float:
	return clampf(_num(_doc().get("fly_left", 0.0)), 0.0, 3600.0)


func set_fly_left(v: float) -> void:
	_w()["fly_left"] = clampf(v, 0.0, 3600.0)


# ---------------------------------------------------------------- Q5: 설계 과제 {"design": {"now": id, "done": [id]}}

func _design() -> Dictionary:
	var d = _doc().get("design")
	return d if typeof(d) == TYPE_DICTIONARY else {}


## 지금 고른 설계 과제 id(없으면 "")
func design_now() -> String:
	var v = _design().get("now", "")
	return String(v) if typeof(v) == TYPE_STRING else ""


func set_design_now(id: String) -> void:
	var b := _w()
	if typeof(b.get("design")) != TYPE_DICTIONARY:
		b["design"] = {}
	b["design"]["now"] = id


## 끝낸 설계 과제 id(복사본, 글자가 아닌 값은 버림)
func design_done() -> Array:
	var out: Array = []
	var v = _design().get("done")
	if typeof(v) == TYPE_ARRAY:
		for e in v:
			if typeof(e) == TYPE_STRING and not out.has(e):
				out.append(String(e))
	return out


## 처음 끝냈으면 true
func mark_design_done(id: String) -> bool:
	var done := design_done()
	if done.has(id):
		return false
	var b := _w()
	if typeof(b.get("design")) != TYPE_DICTIONARY:
		b["design"] = {}
	# 원래 배열이 있으면 덧붙이기만 한다(새 버전이 넣은 다른 값도 지우지 않음)
	if typeof(b["design"].get("done")) == TYPE_ARRAY:
		b["design"]["done"].append(id)
	else:
		b["design"]["done"] = [id]
	return true
