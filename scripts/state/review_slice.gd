class_name ReviewSlice
extends StateSlice
## review: 다시 배우기 상자(Q2, ADR-025, schema v2 안의 새 섹션).
## {"items": {열쇠: 항목}, "mastered": {주제: 숙달 수}, "forest_day": "YYYY-MM-DD"}
## 읽기는 빈 키를 만들지 않는다(3.3.0 세이브를 그대로 둔다). 쓸 때만 만든다. 깨진 항목은 읽을 때 버린다.


func _doc() -> Dictionary:
	var d = _state().doc.get("review")
	return d if typeof(d) == TYPE_DICTIONARY else {}


## 고칠 수 있는 항목 사전(깨진 항목은 이때 걸러서 다시 넣는다)
func items_w() -> Dictionary:
	var r := _sec("review")
	r["items"] = ReviewRules.sanitize(r.get("items"))
	return r["items"]


## 읽기 전용 복사본
func items() -> Dictionary:
	return ReviewRules.sanitize(_doc().get("items"))


## 항목 하나를 뺀다(낼 수 없게 된 항목: 콘텐츠에서 사라진 문항·주제)
func drop(key: String) -> void:
	items_w().erase(key)


func count() -> int:
	return items().size()


func mastered(topic_id: String) -> int:
	var m = _doc().get("mastered")
	if typeof(m) != TYPE_DICTIONARY:
		return 0
	var v = m.get(topic_id, 0)
	return int(v) if typeof(v) in [TYPE_INT, TYPE_FLOAT] else 0


func add_mastered(topic_id: String) -> void:
	var r := _sec("review")
	if typeof(r.get("mastered")) != TYPE_DICTIONARY:
		r["mastered"] = {}
	r["mastered"][topic_id] = mastered(topic_id) + 1


func practicing(topic_id: String) -> int:
	var n := 0
	for e in items().values():
		if String(e["t"]) == topic_id:
			n += 1
	return n


func forest_day() -> String:
	var v = _doc().get("forest_day", "")
	return String(v) if typeof(v) == TYPE_STRING else ""


func set_forest_day(day: String) -> void:
	_sec("review")["forest_day"] = day
