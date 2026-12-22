class_name ReviewRules
extends RefCounted
## Q2(ADR-025): 다시 배우기 상자 규칙. 순수 규칙이라 저장·시간을 직접 읽지 않는다(오늘 날짜를 인자로 받는다).
## 항목 열쇠: 은행 문항은 문항 id, 생성 문항은 "gen:<주제>:<난이도>:<꼴>"(같은 개념을 여러 번 틀려도 하나).
## 항목: {"t": 주제, "d": 난이도, "box": 0~4, "due": "YYYY-MM-DD", "miss": n, "seen": "YYYY-MM-DD", "form": 꼴(생성 문항)}

## 상자에 들어갈 때 다음에 낼 때까지 날 수(상자 0 = 내일, 1 = 3일, 2 = 7일, 3 = 14일, 4 = 30일)
## Q7(재검토): 7일에서 끝나던 간격에 14일·30일을 더했다(학기 단위 기억). 옛 세이브의 상자 0~2는 그대로 읽힌다.
const INTERVALS := [1, 3, 7, 14, 30]
const MAX_BOX := 4
const MAX_ITEMS := 80


## 생성 문항의 문제 꼴: 숫자를 #로 바꾼 문제 글 + 유형 + 그림 종류. 다른 숫자로 같은 꼴을 다시 만들 때 쓴다.
static func form_of(q: Dictionary) -> String:
	var p := String(q.get("prompt", ""))
	var rx := RegEx.create_from_string("[0-9]+")
	p = rx.sub(p, "#", true)
	var vis = q.get("visual", {})
	var vk := String(vis.get("kind", "")) if typeof(vis) == TYPE_DICTIONARY else ""
	return "%s|%s|%s" % [String(q.get("type", "")), vk, p]


static func key_of(q: Dictionary) -> String:
	if bool(q.get("generated", false)):
		return "gen:%s:%d:%s" % [String(q.get("topic", "")), int(q.get("difficulty", 1)), form_of(q).md5_text().substr(0, 8)]
	return String(q.get("id", ""))


## 날짜 + n일(YYYY-MM-DD)
static func add_days(day: String, n: int) -> String:
	var u := Time.get_unix_time_from_datetime_string(day + "T12:00:00")
	return Time.get_date_string_from_unix_time(u + n * 86400)


static func valid_day(day) -> bool:
	if typeof(day) != TYPE_STRING:
		return false
	var s := String(day)
	return s.length() == 10 and s[4] == "-" and s[7] == "-" and s.substr(0, 4).is_valid_int() \
		and s.substr(5, 2).is_valid_int() and s.substr(8, 2).is_valid_int()


static func _num(v, fallback: int) -> int:
	return int(v) if typeof(v) in [TYPE_INT, TYPE_FLOAT] else fallback


static func _str(v) -> String:
	return String(v) if typeof(v) == TYPE_STRING else ""


## 깨진 항목은 그 항목만 버린다. 남은 항목 사전(복사본)을 돌려준다. MAX_ITEMS를 넘으면 한도까지 자른다.
static func sanitize(items) -> Dictionary:
	var out := {}
	if typeof(items) != TYPE_DICTIONARY:
		return out
	for k in items.keys():
		var e = items[k]
		if typeof(k) != TYPE_STRING or String(k) == "" or typeof(e) != TYPE_DICTIONARY:
			continue
		if typeof(e.get("t")) != TYPE_STRING or String(e["t"]) == "":
			continue
		if not valid_day(e.get("due")) or not valid_day(e.get("seen")):
			continue
		out[String(k)] = {"t": String(e["t"]), "d": clampi(_num(e.get("d"), 1), 1, 3),
			"box": clampi(_num(e.get("box"), 0), 0, MAX_BOX), "due": String(e["due"]), "miss": maxi(0, _num(e.get("miss"), 0)),
			"seen": String(e["seen"]), "form": _str(e.get("form"))}
	if out.size() > MAX_ITEMS:
		# 한 번 정렬해서 자른다(상자 낮고 최근에 본 것을 남김). 손으로 고친 큰 세이브에서도 멈추지 않게.
		var keys := out.keys()
		keys.sort_custom(func(x, y):
			var a2: Dictionary = out[x]
			var b2: Dictionary = out[y]
			if (int(a2["miss"]) > 0) != (int(b2["miss"]) > 0):
				return int(a2["miss"]) > 0   # 틀린 적 있는 항목을 먼저 남긴다(힌트로만 넣은 항목은 나중)
			if int(a2["box"]) != int(b2["box"]):
				return int(a2["box"]) < int(b2["box"])
			return String(a2["seen"]) > String(b2["seen"]))
		var cut := {}
		for i in MAX_ITEMS:
			cut[keys[i]] = out[keys[i]]
		out = cut
	return out


## 답 하나를 반영한다. items는 고쳐 쓴다. 돌려주는 값: {"event": "added"|"missed"|"up"|"mastered"|"held"|"none", "key": 열쇠, "topic": 주제}
## 시계가 거꾸로 가면(today < seen) seen을 오늘로 보고 아무것도 앞당기지 않는다.
static func on_answer(items: Dictionary, q: Dictionary, correct: bool, assisted: bool, today: String) -> Dictionary:
	var key := key_of(q)
	var topic := String(q.get("topic", ""))
	if key == "" or topic == "":
		return {"event": "none", "key": key, "topic": topic}
	var e: Dictionary = items.get(key, {})
	if not correct:
		if e.is_empty():
			e = {"t": topic, "d": int(q.get("difficulty", 1)), "box": 0, "miss": 1, "form": form_of(q) if bool(q.get("generated", false)) else ""}
			e["due"] = add_days(today, INTERVALS[0])
			e["seen"] = today
			items[key] = e
			_trim(items)
			return {"event": "added", "key": key, "topic": topic}
		e["box"] = maxi(0, int(e.get("box", 0)) - 1)   # Q7(재검토): 틀리면 한 칸만 내린다(다시 내일 나온다)
		e["miss"] = int(e.get("miss", 0)) + 1
		e["due"] = add_days(today, INTERVALS[0])
		e["seen"] = today
		return {"event": "missed", "key": key, "topic": topic}
	if e.is_empty():
		# Q7(재검토): 힌트·도움으로 맞힌 문제도 상자에 넣어 내일 혼자 다시 풀게 한다
		if assisted:
			e = {"t": topic, "d": int(q.get("difficulty", 1)), "box": 0, "miss": 0, "form": form_of(q) if bool(q.get("generated", false)) else ""}
			e["due"] = add_days(today, INTERVALS[0])
			e["seen"] = today
			items[key] = e
			_trim(items)
			return {"event": "added", "key": key, "topic": topic}
		return {"event": "none", "key": key, "topic": topic}
	var seen := String(e.get("seen", today))
	if today < seen:
		e["seen"] = today
		return {"event": "none", "key": key, "topic": topic}
	if today < String(e.get("due", today)):
		return {"event": "none", "key": key, "topic": topic}   # 복습 날이 아님(벼락치기 방지)
	e["seen"] = today
	if assisted:
		e["due"] = add_days(today, 1)
		return {"event": "held", "key": key, "topic": topic}
	var box := int(e.get("box", 0))
	if box >= MAX_BOX:
		items.erase(key)
		return {"event": "mastered", "key": key, "topic": topic}
	box += 1
	e["box"] = box
	e["due"] = add_days(today, INTERVALS[box])
	return {"event": "up", "key": key, "topic": topic}


## 오늘 낼 항목 열쇠(due가 이른 순). topics가 비어 있지 않으면 그 주제들만.
static func due_keys(items: Dictionary, today: String, topics: Array = [], limit: int = -1) -> Array:
	var keys: Array = []
	for k in items.keys():
		var e: Dictionary = items[k]
		if String(e.get("due", "9999")) > today:
			continue
		if not topics.is_empty() and not String(e.get("t", "")) in topics:
			continue
		keys.append(k)
	keys.sort_custom(func(a, b):
		var da := String(items[a]["due"])
		var db := String(items[b]["due"])
		return da < db if da != db else String(a) < String(b))
	if limit >= 0 and keys.size() > limit:
		keys.resize(limit)
	return keys


## 한도를 넘으면 힌트로만 넣은 항목(miss 0), 숙달에 가까운 것(상자 높음), 오래 안 본 것 순서로 뺀다.
static func _trim(items: Dictionary) -> void:
	while items.size() > MAX_ITEMS:
		var worst := ""
		for k in items.keys():
			if worst == "":
				worst = k
				continue
			if _drop_first(items[k], items[worst]):
				worst = k
		items.erase(worst)


## a를 b보다 먼저 뺄까
static func _drop_first(a: Dictionary, b: Dictionary) -> bool:
	var am := int(a.get("miss", 0)) > 0
	var bm := int(b.get("miss", 0)) > 0
	if am != bm:
		return not am
	if int(a["box"]) != int(b["box"]):
		return int(a["box"]) > int(b["box"])
	return String(a["seen"]) < String(b["seen"])
