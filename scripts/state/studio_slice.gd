class_name StudioSlice
extends StateSlice
## studio (E5 창작 스튜디오, ADR-012, 03 §4.6)
## - creations: [{id, kind, title, created_at}] 작품 목록. 내용은 슬롯 폴더의 파일(CreationStore)에 있다.
## - counters: {kind: 지금까지 저장한 수} 기본 제목("그림 3")과 id에 쓴다. 지워도 줄지 않는다.
## - home.cells: 내 집 배치(HomeRules 형식). 광장 장식 자리(decor)와 따로 저장한다(R-12).
## - gallery: 마을 작품 게시판에 건 작품 id(최대 3개).
## - companion: 같이 다니는 블록 친구 작품 id(X8, 하나만). 없으면 "". 옛 세이브에는 없다.

const GALLERY_MAX := 3


func _studio() -> Dictionary:
	var st := _sec("studio")
	if typeof(st.get("creations")) != TYPE_ARRAY:
		st["creations"] = []
	if typeof(st.get("home")) != TYPE_DICTIONARY:
		st["home"] = {"cells": {}}
	if typeof(st["home"].get("cells")) != TYPE_DICTIONARY:
		st["home"]["cells"] = {}
	if typeof(st.get("gallery")) != TYPE_ARRAY:
		st["gallery"] = []
	if typeof(st.get("counters")) != TYPE_DICTIONARY:
		st["counters"] = {}
	return st


func creation_count() -> int:
	var c = _sec("studio").get("creations", [])
	return Array(c).size() if typeof(c) == TYPE_ARRAY else 0


func creations() -> Array:
	return _studio()["creations"]


func creations_of(kind: String) -> Array:
	var out: Array = []
	for c in creations():
		if typeof(c) == TYPE_DICTIONARY and String(c.get("kind", "")) == kind:
			out.append(c)
	return out


func find_creation(id: String) -> Dictionary:
	for c in creations():
		if typeof(c) == TYPE_DICTIONARY and String(c.get("id", "")) == id:
			return c
	return {}


func add_creation(entry: Dictionary) -> void:
	creations().append(entry)


func remove_creation(id: String) -> bool:
	var list := creations()
	for i in list.size():
		if typeof(list[i]) == TYPE_DICTIONARY and String(list[i].get("id", "")) == id:
			list.remove_at(i)
			return true
	return false


func set_title(id: String, title: String) -> bool:
	var c := find_creation(id)
	if c.is_empty():
		return false
	c["title"] = title
	return true


## 다음에 저장할 작품의 번호(바꾸지 않고 보기만). 기본 제목 미리 보기에 쓴다.
func peek_number(kind: String) -> int:
	return int(Dictionary(_studio()["counters"]).get(kind, 0)) + 1


## 저장에 성공한 번호를 기록한다(줄어들지는 않음).
func set_number(kind: String, n: int) -> void:
	var counters: Dictionary = _studio()["counters"]
	counters[kind] = max(int(counters.get(kind, 0)), n)


## 종류별로 지금까지 저장한 수를 하나 늘리고 새 번호를 돌려준다.
func next_number(kind: String) -> int:
	var counters: Dictionary = _studio()["counters"]
	var n := int(counters.get(kind, 0)) + 1
	counters[kind] = n
	return n


func home_cells() -> Dictionary:
	return _studio()["home"]["cells"]


func set_home_cells(cells: Dictionary) -> void:
	_studio()["home"]["cells"] = cells


## 내 집에 놓은 수(광장 장식 자리와 합쳐 가진 수를 넘지 않게 한다). 읽기만 하고 빈 키를 만들지 않는다.
func home_count(item_id: String) -> int:
	var st = _state().doc.get("studio")
	if typeof(st) != TYPE_DICTIONARY or typeof(st.get("home")) != TYPE_DICTIONARY:
		return 0
	var cells = st["home"].get("cells")
	if typeof(cells) != TYPE_DICTIONARY:
		return 0
	return HomeRules.count_item(cells, item_id)


func gallery() -> Array:
	return _studio()["gallery"]


func set_gallery(ids: Array) -> void:
	_studio()["gallery"] = ids.slice(0, GALLERY_MAX)


## 같이 다니는 블록 친구 id(X8). 없거나 형식이 틀리면 "".
func companion() -> String:
	var v = _sec("studio").get("companion", "")
	return String(v) if typeof(v) == TYPE_STRING else ""


func set_companion(id: String) -> void:
	var st := _studio()
	if id == "":
		st.erase("companion")
	else:
		st["companion"] = id
