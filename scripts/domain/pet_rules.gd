class_name PetRules
extends RefCounted
## 펫 성장 규칙 (확장 E6, ADR-013, 02_SYSTEM_ARCHITECTURE §3.7).
## - 성장 점수(pts)는 펫을 데리고 한 공부·놀이·탐험으로만 오른다. 시간·날짜를 읽는 함수가 없다.
## - 점수와 단계는 내려가지 않는다. 단계표가 나중에 바뀌어도 이미 오른 단계는 그대로 둔다.
## - 돌보기(쓰다듬기·놀아 주기·간식 주기)는 친밀도만 올린다. 성장·보상에는 쓰지 않는다(OD-06 A).
## 기록 모양: {"pts": int, "stage": int, "affinity": int, "places": {장소 id: 1}}

const POINTS := {"study": 3, "minigame": 1, "creation": 1, "explore": 2}
const AFFINITY_MAX := 30
const CARE_ACTIONS := ["pat", "play", "treat"]
const STAGE_NAMES := ["아기", "어린이", "어른"]
const MAX_STAGE := 2


static func empty_record() -> Dictionary:
	return {"pts": 0, "stage": 0, "affinity": 0, "places": {}}


## 저장된 기록을 고쳐 읽는다. 모르는 값은 0, 음수는 0. 단계는 점수로 계산한 것과 저장된 것 중 큰 쪽.
static func normalize(rec, stages: Array) -> Dictionary:
	var out := empty_record()
	if typeof(rec) != TYPE_DICTIONARY:
		return out
	out["pts"] = maxi(_int(rec.get("pts", 0)), 0)
	out["affinity"] = clampi(_int(rec.get("affinity", 0)), 0, AFFINITY_MAX)
	var places = rec.get("places", {})
	if typeof(places) == TYPE_DICTIONARY:
		for k in places.keys():
			out["places"][String(k)] = 1
	out["stage"] = clampi(maxi(_int(rec.get("stage", 0)), stage_for(int(out["pts"]), stages)), 0, MAX_STAGE)
	return out


## 점수에 맞는 단계(0~2). stages는 [{stage, need}] need 오름차순.
static func stage_for(pts: int, stages: Array) -> int:
	var s := 0
	for st in stages:
		if typeof(st) != TYPE_DICTIONARY:
			continue
		if pts >= _int(st.get("need", 0)):
			s = maxi(s, _int(st.get("stage", 0)))
	return clampi(s, 0, MAX_STAGE)


## 다음 단계까지 필요한 점수(목표 need). 더 자랄 단계가 없으면 -1.
static func next_need(stage: int, stages: Array) -> int:
	var best := -1
	for st in stages:
		if typeof(st) != TYPE_DICTIONARY:
			continue
		if _int(st.get("stage", 0)) == stage + 1:
			best = _int(st.get("need", 0))
	return best


## 지금 단계의 시작 점수(진행 막대의 왼쪽 끝).
static func stage_need(stage: int, stages: Array) -> int:
	for st in stages:
		if typeof(st) == TYPE_DICTIONARY and _int(st.get("stage", 0)) == stage:
			return _int(st.get("need", 0))
	return 0


## 활동 하나를 반영한다. event_type: study·minigame·creation·explore.
## explore는 place(시설 id 또는 지역 id)마다 펫 하나에 한 번만 점수를 준다.
## 반환 {"rec": 새 기록, "added": 오른 점수, "grew": 단계가 올랐나, "stage": 새 단계}
static func gain(rec, event_type: String, place: String, stages: Array) -> Dictionary:
	var r := normalize(rec, stages)
	var before := int(r["stage"])
	var add := int(POINTS.get(event_type, 0))
	if event_type == "explore":
		if place == "" or r["places"].has(place):
			add = 0
		else:
			r["places"][place] = 1
	r["pts"] = int(r["pts"]) + add
	r["stage"] = maxi(before, stage_for(int(r["pts"]), stages))
	return {"rec": r, "added": add, "grew": int(r["stage"]) > before, "stage": int(r["stage"])}


## 돌보기. 친밀도만 1 오른다(최대 AFFINITY_MAX). 모르는 행동이면 그대로.
static func care(rec, action: String, stages: Array) -> Dictionary:
	var r := normalize(rec, stages)
	if action in CARE_ACTIONS:
		r["affinity"] = mini(int(r["affinity"]) + 1, AFFINITY_MAX)
	return r


## 단계 이름(아기·어린이·어른).
static func stage_name(stage: int) -> String:
	return STAGE_NAMES[clampi(stage, 0, MAX_STAGE)]


## 펫 크기(단계마다). 아기도 1.x 펫과 크게 다르지 않게 0.9배에서 시작한다.
static func scale_for(stage: int) -> float:
	return [0.9, 1.05, 1.2][clampi(stage, 0, MAX_STAGE)]


static func _int(v) -> int:
	if typeof(v) == TYPE_INT:
		return v
	if typeof(v) == TYPE_FLOAT:
		return int(v)
	if typeof(v) == TYPE_STRING and String(v).is_valid_int():
		return int(v)
	return 0
