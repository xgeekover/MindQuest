class_name AdventureSlice
extends StateSlice
## adventure: 모험 기록 (A4, ADR-018, docs/adventure/02 §6)
## {"worlds": [열린 세계 id], "stages": {스테이지 id: 기록}, "bosses": [보스와 친구가 된 세계 id], "assist": null|bool}
## 스테이지 기록 {"clear": bool, "clears": int, "stars": [bool, bool, bool], "best_shards": int, "codex": bool}
##  - 별은 별마다 한 번이라도 받은 적이 있으면 true로 남는다(한 판에 다 받을 필요 없음, 다시 해도 줄지 않음).
##  - 판 자체(하트·이번 판 빛 조각)는 저장하지 않는다.
## 도구(구름 장화)는 다른 탐험 도구처럼 inventory에 있다(여기에 따로 두지 않는다).
## 읽기는 빈 키를 만들지 않는다(1.x·2.0.0 세이브를 그대로 둔다). 쓸 때만 만든다.


func _doc() -> Dictionary:
	var d = _state().doc.get("adventure")
	return d if typeof(d) == TYPE_DICTIONARY else {}


func _w() -> Dictionary:
	var a := _sec("adventure")
	if typeof(a.get("worlds")) != TYPE_ARRAY:
		a["worlds"] = []
	if typeof(a.get("stages")) != TYPE_DICTIONARY:
		a["stages"] = {}
	if typeof(a.get("bosses")) != TYPE_ARRAY:
		a["bosses"] = []
	if not a.has("assist"):
		a["assist"] = null
	return a


func worlds() -> Array:
	var w = _doc().get("worlds")
	return w if typeof(w) == TYPE_ARRAY else []


func is_world_open(world_id: String) -> bool:
	return worlds().has(world_id)


## 처음 열면 true
func open_world(world_id: String) -> bool:
	var a := _w()
	if a["worlds"].has(world_id):
		return false
	a["worlds"].append(world_id)
	return true


func stage(stage_id: String) -> Dictionary:
	var st = _doc().get("stages")
	if typeof(st) != TYPE_DICTIONARY or typeof(st.get(stage_id)) != TYPE_DICTIONARY:
		return {}
	return st[stage_id]


func is_cleared(stage_id: String) -> bool:
	return bool(stage(stage_id).get("clear", false))


## 한 번이라도 깬 스테이지 id(조건 판정용 복사본)
func cleared_ids() -> Array:
	var out: Array = []
	var st = _doc().get("stages")
	if typeof(st) == TYPE_DICTIONARY:
		for k in st.keys():
			if typeof(st[k]) == TYPE_DICTIONARY and bool(st[k].get("clear", false)):
				out.append(String(k))
	return out


## 별 3칸(받은 적 있는 별). 기록이 없으면 [false, false, false]
func stars_of(stage_id: String) -> Array:
	var s = stage(stage_id).get("stars")
	var out: Array = [false, false, false]
	if typeof(s) == TYPE_ARRAY:
		for i in mini(3, s.size()):
			out[i] = bool(s[i])
	return out


func star_count(stage_id: String) -> int:
	var n := 0
	for b in stars_of(stage_id):
		n += int(b)
	return n


## 판 결과를 기록에 합친다. first: 이번이 처음 깬 것인지.
## result: {goal, shards, friends(별 조건 bool), shards_got}
func record_clear(stage_id: String, result: Dictionary) -> bool:
	var a := _w()
	var rec: Dictionary = a["stages"].get(stage_id, {}) if typeof(a["stages"].get(stage_id)) == TYPE_DICTIONARY else {}
	var first := not bool(rec.get("clear", false))
	var old := stars_of(stage_id)
	var now := [bool(result.get("goal", true)), bool(result.get("shards", false)), bool(result.get("friends", false))]
	var stars: Array = []
	for i in 3:
		stars.append(bool(old[i]) or bool(now[i]))
	rec["clear"] = true
	rec["clears"] = int(rec.get("clears", 0)) + 1
	rec["stars"] = stars
	rec["best_shards"] = maxi(int(rec.get("best_shards", 0)), int(result.get("shards_got", 0)))
	if not rec.has("codex"):
		rec["codex"] = false
	a["stages"][stage_id] = rec
	return first


## 스테이지에서 도감 카드를 주웠음(처음이면 true)
func take_codex(stage_id: String) -> bool:
	var a := _w()
	var rec: Dictionary = a["stages"].get(stage_id, {}) if typeof(a["stages"].get(stage_id)) == TYPE_DICTIONARY else {}
	if bool(rec.get("codex", false)):
		return false
	rec["codex"] = true
	if not rec.has("clear"):
		rec["clear"] = false
	a["stages"][stage_id] = rec
	return true


func bosses() -> Array:
	var b = _doc().get("bosses")
	return b if typeof(b) == TYPE_ARRAY else []


func boss_done(world_id: String) -> bool:
	return bosses().has(world_id)


## 보스와 처음 친구가 되면 true
func mark_boss(world_id: String) -> bool:
	var a := _w()
	if a["bosses"].has(world_id):
		return false
	a["bosses"].append(world_id)
	return true


## 도움 모드 설정. null이면 학년군 기본값을 쓴다.
func assist_setting():
	var v = _doc().get("assist")
	return v if typeof(v) == TYPE_BOOL else null


func set_assist(on) -> void:
	_w()["assist"] = on
