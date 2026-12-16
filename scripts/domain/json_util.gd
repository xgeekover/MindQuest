class_name JsonUtil
extends RefCounted
## Godot의 JSON 파서는 모든 숫자를 float로 돌려준다.
## 정수 값(1.0)을 int(1)로 바꿔 두면 `in`, Array.has(), Dictionary 키 비교에서 생기는 미묘한 버그를 막을 수 있다.


static func normalize(v):
	match typeof(v):
		TYPE_FLOAT:
			if is_finite(v) and v == floorf(v) and absf(v) < 9.0e15:
				return int(v)
			return v
		TYPE_ARRAY:
			var out: Array = []
			for e in v:
				out.append(normalize(e))
			return out
		TYPE_DICTIONARY:
			var d := {}
			for k in v.keys():
				d[k] = normalize(v[k])
			return d
	return v


static func parse(text: String):
	var json := JSON.new()
	if json.parse(text) != OK:
		return null
	return normalize(json.data)
