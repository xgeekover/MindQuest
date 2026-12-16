class_name AnswerChecker
extends RefCounted
## 문항 유형별 채점. 문항 dict 형식은 ADR-004 참조.

const TYPES := ["choice", "ox", "number", "text", "order", "match"]


static func check(q: Dictionary, given) -> bool:
	match String(q.get("type", "")):
		"choice":
			return typeof(given) in [TYPE_INT, TYPE_FLOAT] and int(given) == int(q["answer"])
		"ox":
			return String(given).strip_edges().to_upper() == String(q["answer"]).to_upper()
		"number":
			return _check_number(q, given)
		"text":
			return _check_text(q, given)
		"order":
			return _check_order(q, given)
		"match":
			return _check_match(q, given)
	return false


static func normalize_text(s: String) -> String:
	var t := s.strip_edges().to_lower()
	for ch in [" ", ".", ",", "!", "?", "~", "'", "\""]:
		t = t.replace(ch, "")
	return t


static func parse_number(given) -> Variant:
	if typeof(given) in [TYPE_INT, TYPE_FLOAT]:
		return float(given)
	var s := String(given).strip_edges().replace(",", "").replace(" ", "")
	if s.is_empty():
		return null
	if s.is_valid_float() or s.is_valid_int():
		return float(s)
	return null


static func _check_number(q: Dictionary, given) -> bool:
	var v = parse_number(given)
	if v == null:
		return false
	var tol: float = float(q.get("tolerance", 0.000001))
	return absf(float(v) - float(q["answer"])) <= tol


static func _check_text(q: Dictionary, given) -> bool:
	var g := normalize_text(String(given))
	if g.is_empty():
		return false
	var accepted = q["answer"]
	if typeof(accepted) != TYPE_ARRAY:
		accepted = [accepted]
	for a in accepted:
		if normalize_text(String(a)) == g:
			return true
	return false


static func _check_order(q: Dictionary, given) -> bool:
	if typeof(given) != TYPE_ARRAY:
		return false
	var expected: Array = q["answer"]
	if given.size() != expected.size():
		return false
	for i in expected.size():
		if String(given[i]) != String(expected[i]):
			return false
	return true


## q.answer = [[왼쪽, 오른쪽], ...], given = {왼쪽: 오른쪽}
static func _check_match(q: Dictionary, given) -> bool:
	if typeof(given) != TYPE_DICTIONARY:
		return false
	var pairs: Array = q["answer"]
	if given.size() != pairs.size():
		return false
	for p in pairs:
		if String(given.get(String(p[0]), "")) != String(p[1]):
			return false
	return true


## 화면에 보여 줄 정답 문자열
static func answer_text(q: Dictionary) -> String:
	match String(q.get("type", "")):
		"choice":
			return String(q["choices"][int(q["answer"])])
		"ox":
			return String(q["answer"])
		"number":
			var v := float(q["answer"])
			if is_equal_approx(v, roundf(v)):
				return str(int(roundf(v))) + String(q.get("unit", ""))
			return str(v) + String(q.get("unit", ""))
		"text":
			var a = q["answer"]
			return String(a[0]) if typeof(a) == TYPE_ARRAY else String(a)
		"order":
			return " → ".join(PackedStringArray(q["answer"]))
		"match":
			var parts := PackedStringArray()
			for p in q["answer"]:
				parts.append("%s - %s" % [p[0], p[1]])
			return ", ".join(parts)
	return ""
