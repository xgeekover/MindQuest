class_name TownTravel
extends RefCounted
## S1: 마을 사이 기차 여행 규칙(ADR-026, docs/expansion/PLAN_S.md §3).
## - 마을 목록은 Content.towns()(snow_town 팩). 목록이 두 곳보다 적으면 기차역을 짓지 않는다.
## - 여는 조건: "open"(늘 열림) · "core_stage" n(여섯 배움터가 모두 n단계 이상).
## - 기차 장면 지역(train_ride)에는 "출발 마을>도착 마을" 글을 문(gate) 자리에 넘긴다.

const RIDE_REGION := "train_ride"
## 기차에서 내리면 도착 마을의 이 문 자리에 선다.
const ARRIVE_GATE := "station"


static func enabled() -> bool:
	return Content.towns().size() >= 2


## 지역 id → 마을 id(마을이 아닌 지역이면 "").
static func town_of_region(region_id: String) -> String:
	return String(Content.town_for_region(region_id).get("id", ""))


static func region_of(town_id: String) -> String:
	return String(Content.town(town_id).get("region", ""))


## 여섯 배움터(core) 단계. 프로필이 없으면 모두 0.
static func core_stages() -> Array:
	var out: Array = []
	for f in Content.core_facilities():
		out.append(Progression.facility_stage(String(f["id"])) if Game.has_profile() else 0)
	return out


## 순수 규칙: 여는 조건과 배움터 단계 목록으로 닫힌 이유를 돌려준다. ""이면 열림.
static func lock_reason_for(unlock: Dictionary, stages: Array) -> String:
	match String(unlock.get("type", "open")):
		"open":
			return ""
		"core_stage":
			var n := int(unlock.get("n", 1))
			var lit := 0
			for s in stages:
				if int(s) >= n:
					lit += 1
			if stages.size() > 0 and lit >= stages.size():
				return ""
			return "여섯 배움터를 모두 %d단계로 밝히면 기차가 달려요. (지금 %d곳)" % [n, lit]
	return "아직 갈 수 없어요."


static func lock_reason(town_id: String) -> String:
	var t := Content.town(town_id)
	if t.is_empty():
		return "아직 갈 수 없어요."
	return lock_reason_for(t.get("unlock", {}), core_stages())


static func is_open(town_id: String) -> bool:
	return lock_reason(town_id) == ""


## 지금 마을에서 갈 수 있는 다른 마을이 하나라도 있는지(역의 기차가 색을 띤다).
static func any_trip_open(from_town: String) -> bool:
	for t in Content.towns():
		var tid := String(t["id"])
		if tid != from_town and is_open(tid):
			return true
	return false


static func route_gate(from_town: String, to_town: String) -> String:
	return "%s>%s" % [from_town, to_town]


## "출발>도착" 글을 나눈다. 모양이 틀리면 빈 사전.
static func parse_route(gate: String) -> Dictionary:
	var parts := gate.split(">")
	if parts.size() != 2 or parts[0] == "" or parts[1] == "":
		return {}
	if Content.town(parts[0]).is_empty() or Content.town(parts[1]).is_empty():
		return {}
	return {"from": parts[0], "to": parts[1]}
