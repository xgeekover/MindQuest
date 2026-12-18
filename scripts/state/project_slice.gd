class_name ProjectSlice
extends StateSlice
## projects (E1 골격, E4에서 본격 사용)
## projects = {"active": {<id>: {"step": 단계 id, "counters": {}, "started": 시각}},
##             "done": {<id>: {"at": 끝낸 시각, "self": 0~3}}}
## self는 아이가 스스로 고른 별(1~3). 0은 고르지 않음. 어떤 보상 계산에도 쓰지 않는다(OD-08).


func _sub(key: String) -> Dictionary:
	var p := _sec("projects")
	if typeof(p.get(key)) != TYPE_DICTIONARY:
		p[key] = {}
	return p[key]


func is_done(project_id: String) -> bool:
	return _sec("projects").get("done", {}).has(project_id)


func is_active(project_id: String) -> bool:
	return _sec("projects").get("active", {}).has(project_id)


func active_ids() -> Array:
	return _sec("projects").get("active", {}).keys()


func done_ids() -> Array:
	return _sec("projects").get("done", {}).keys()


func progress(project_id: String) -> Dictionary:
	var p = _sec("projects").get("active", {}).get(project_id)
	return p.duplicate(true) if typeof(p) == TYPE_DICTIONARY else {}


func set_progress(project_id: String, p: Dictionary) -> void:
	_sub("active")[project_id] = p.duplicate(true)


## 완료 기록. 예전 형식(시각 문자열)도 읽을 수 있게 사전으로 돌려준다.
func record(project_id: String) -> Dictionary:
	var r = _sec("projects").get("done", {}).get(project_id)
	if typeof(r) == TYPE_DICTIONARY:
		return r.duplicate(true)
	if r == null:
		return {}
	return {"at": String(r), "self": 0}


func mark_done(project_id: String, now: String) -> void:
	_sub("active").erase(project_id)
	_sub("done")[project_id] = {"at": now, "self": 0}


func set_self(project_id: String, n: int) -> bool:
	if not is_done(project_id):
		return false
	var r := record(project_id)
	r["self"] = ProjectRules.clamp_self(n)
	_sub("done")[project_id] = r
	return true
