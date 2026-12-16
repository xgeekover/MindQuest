extends RefCounted
## 아주 작은 테스트 베이스. test_* 메서드가 자동 실행된다.

var failures: Array = []
var checks := 0
var _current := ""


func _set_current(name: String) -> void:
	_current = name


func fail(msg: String) -> void:
	failures.append("%s: %s" % [_current, msg])


func ok(cond: bool, msg: String = "조건이 거짓") -> void:
	checks += 1
	if not cond:
		fail(msg)


func eq(actual, expected, msg: String = "") -> void:
	checks += 1
	if typeof(actual) != typeof(expected) and not (_is_num(actual) and _is_num(expected)):
		fail("%s 기대 %s(%s) 실제 %s(%s)" % [msg, str(expected), type_string(typeof(expected)), str(actual), type_string(typeof(actual))])
	elif actual != expected:
		fail("%s 기대 %s 실제 %s" % [msg, str(expected), str(actual)])


func _is_num(v) -> bool:
	return typeof(v) == TYPE_INT or typeof(v) == TYPE_FLOAT
