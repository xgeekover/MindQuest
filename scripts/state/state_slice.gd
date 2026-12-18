class_name StateSlice
extends RefCounted
## 슬라이스 기반 클래스. 자기 하위 키만 만진다.

var _s: WeakRef


func _init(state: RefCounted) -> void:
	_s = weakref(state)


func _state() -> GameState:
	return _s.get_ref()


func _sec(key: String) -> Dictionary:
	return _state().section(key)
