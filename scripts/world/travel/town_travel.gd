class_name TownTravel
extends RefCounted
## S1: 마을 사이 기차 여행 규칙(ADR-026, docs/expansion/PLAN_S.md §3).
## - 마을 목록은 Content.towns()(snow_town 팩). 목록이 두 곳보다 적으면 기차역을 짓지 않는다.
## - 여는 조건: "open"(늘 열림) · "core_stage" n(여섯 배움터가 모두 n단계 이상).
## - 기차 장면 지역(train_ride)에는 "출발 마을>도착 마을" 글을 문(gate) 자리에 넘긴다.

const RIDE_REGION := "train_ride"
## C1: 열기구로 가는 마을(towns.json travel "balloon")을 오갈 때의 장면 지역
const BALLOON_REGION := "balloon_ride"
## O1: 잠수함으로 가는 마을(towns.json travel "submarine")을 오갈 때의 장면 지역
const SUB_REGION := "submarine_ride"
## J1: 타임머신으로 가는 마을(towns.json travel "timemachine")을 오갈 때의 장면 지역
const TIME_REGION := "timemachine_ride"
## U1: 지하터널 열차로 가는 마을(towns.json travel "tunnel")을 오갈 때의 장면 지역
const TUNNEL_REGION := "tunnel_ride"
## 기차에서 내리면 도착 마을의 이 문 자리에 선다.
const ARRIVE_GATE := "station"
## O1: 잠수함을 타고 항구 마을(port)로 돌아오면 이 문 자리(항구 앞)에 선다.
const HARBOR_GATE := "harbor"
## J1: 타임머신을 타고 정류장 마을(port)로 돌아오면 이 문 자리(타임머신 정류장 앞)에 선다.
const TIMEPORT_GATE := "timeport"
## 3.12.1: 열기구를 타고 마인드 타운에 닿으면 열기구 정류장 앞
const BALLOONPORT_GATE := "balloonport"
## U1: 지하터널 열차를 타고 마인드 타운에 닿으면 지하철역 앞
const TUNNELPORT_GATE := "tunnelport"
## 정류장 마을(port)과만 오가는 탈것(O1 잠수함, J1 타임머신, 3.12.1 열기구, U1 지하터널 열차)
const PORT_TRAVELS := ["submarine", "timemachine", "balloon", "tunnel"]
## 탈것 이름과 마인드 타운 쪽 정류장 이름(3.12.1: 탈것마다 갈 수 있는 마을이 정해져 있다, Joon 12-24)
const VEHICLE_WORDS := {"train": ["기차", "기차역"], "balloon": ["열기구", "열기구 정류장"],
	"submarine": ["잠수함", "잠수함 항구"], "timemachine": ["타임머신", "타임머신 정류장"],
	"tunnel": ["지하터널 열차", "지하철역"]}


static func enabled() -> bool:
	return Content.towns().size() >= 2


## 지역 id → 마을 id(마을이 아닌 지역이면 "").
static func town_of_region(region_id: String) -> String:
	return String(Content.town_for_region(region_id).get("id", ""))


static func region_of(town_id: String) -> String:
	return String(Content.town(town_id).get("region", ""))


## C1: 그 마을로 가는 탈것("train"·"balloon"·"submarine"·"timemachine"·"tunnel").
static func travel_of(town_id: String) -> String:
	return String(Content.town(town_id).get("travel", "train"))


## O1: 잠수함 마을이 떠나고 닿는 마을(towns.json "port"). J1 타임머신 마을도 같다. 그런 마을이 아니면 "".
static func port_of(town_id: String) -> String:
	if not travel_of(town_id) in PORT_TRAVELS:
		return ""
	return String(Content.town(town_id).get("port", "town"))


## 정류장 마을의 탈것 이름("잠수함"·"타임머신"·"열기구")과 정류장 이름("잠수함 항구"·"타임머신 정류장"·"열기구 정류장")
static func _port_words(town_id: String) -> Array:
	return VEHICLE_WORDS.get(travel_of(town_id), VEHICLE_WORDS["submarine"])


## 3.12.1: 그 마을 자기 정류장(기차역·구름 마을 열기구 정류장·바닷속 항구·쥐라기 정류장)이 쓰는 탈것.
## 정류장 마을(port)은 자기 탈것, 그 밖의 마을은 기차.
static func home_vehicle(town_id: String) -> String:
	var tr := travel_of(town_id)
	return tr if tr in PORT_TRAVELS else "train"


## 3.12.1: from_town에서 이 탈것으로 갈 수 있는 마을 id(열렸는지와 따로, 마을 순서대로). 탈것마다 행선지가 정해져 있다.
## - 기차: 기차 마을끼리(마인드 타운·눈꽃 마을·사막 마을). 열기구·잠수함·타임머신 마을에는 기차가 없다.
## - 열기구·잠수함·타임머신: 정류장 마을(port, 마인드 타운)에서는 그 탈것 마을로만, 그 탈것 마을에서는 정류장 마을로만.
static func destinations(from_town: String, vehicle: String) -> Array:
	var out: Array = []
	if vehicle in PORT_TRAVELS:
		if travel_of(from_town) == vehicle:
			var p := port_of(from_town)
			if p != "" and p != from_town and not Content.town(p).is_empty():
				out.append(p)
			return out
		for t in Content.towns():
			var tid := String(t["id"])
			if tid != from_town and travel_of(tid) == vehicle and port_of(tid) == from_town:
				out.append(tid)
		return out
	if travel_of(from_town) in PORT_TRAVELS:
		return out
	for t in Content.towns():
		var tid2 := String(t["id"])
		if tid2 != from_town and not travel_of(tid2) in PORT_TRAVELS:
			out.append(tid2)
	return out


## O1: 이 두 마을 사이를 오갈 수 있는 길인지(여는 조건과 따로). ""이면 갈 수 있다.
## 잠수함 마을은 항구 마을(port)과만 오간다: 다른 마을에서는 항구 마을로 먼저 가야 한다.
static func route_reason(from_town: String, to_town: String) -> String:
	var to_port := port_of(to_town)
	if to_port != "" and from_town != to_port:
		var w := _port_words(to_town)
		return "%s %s에서 %s 타요." % [String(Content.town(to_port).get("name", "마인드 타운")), w[1], Josa.eul(String(w[0]))]
	var from_port := port_of(from_town)
	if from_port != "" and to_town != from_port:
		var w2 := _port_words(from_town)
		return "%s %s %s에만 닿아요." % [Josa.eun(String(w2[0])), String(Content.town(from_port).get("name", "마인드 타운")), String(w2[1])]
	return ""


## O1: 도착 마을에서 설 문 자리. 잠수함을 타고 항구 마을에 닿으면 항구 앞, J1 타임머신이면 타임머신 정류장 앞,
## 3.12.1 열기구면 열기구 정류장 앞, 그 밖은 역(정류장) 앞.
static func arrive_gate(from_town: String, to_town: String) -> String:
	if port_of(from_town) != "" and port_of(from_town) == to_town:
		match travel_of(from_town):
			"timemachine":
				return TIMEPORT_GATE
			"balloon":
				return BALLOONPORT_GATE
			"tunnel":
				return TUNNELPORT_GATE
		return HARBOR_GATE
	return ARRIVE_GATE


## C1: 두 마을 사이 장면 지역. 어느 한쪽이 잠수함 마을이면 잠수함(O1), 열기구 마을이면 열기구, 아니면 기차.
static func ride_region(from_town: String, to_town: String) -> String:
	if travel_of(from_town) == "tunnel" or travel_of(to_town) == "tunnel":
		return TUNNEL_REGION
	if travel_of(from_town) == "timemachine" or travel_of(to_town) == "timemachine":
		return TIME_REGION
	if travel_of(from_town) == "submarine" or travel_of(to_town) == "submarine":
		return SUB_REGION
	if travel_of(from_town) == "balloon" or travel_of(to_town) == "balloon":
		return BALLOON_REGION
	return RIDE_REGION


## 여섯 배움터(core) 단계. 프로필이 없으면 모두 0.
static func core_stages() -> Array:
	var out: Array = []
	for f in Content.core_facilities():
		out.append(Progression.facility_stage(String(f["id"])) if Game.has_profile() else 0)
	return out


## 순수 규칙: 여는 조건과 배움터 단계 목록으로 닫힌 이유를 돌려준다. ""이면 열림.
## "town_stage"(D1)는 stages에 그 마을(unlock.town) 배움터 단계를 넘긴다.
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
		"town_stage":
			var n2 := int(unlock.get("n", 1))
			var lit2 := 0
			for s in stages:
				if int(s) >= n2:
					lit2 += 1
			if stages.size() > 0 and lit2 >= stages.size():
				return ""
			var tname := String(Content.town(String(unlock.get("town", ""))).get("name", "앞 마을"))
			return "%s 배움터 %d곳을 모두 %d단계로 밝히면 갈 수 있어요. (지금 %d곳)" % [tname, stages.size(), n2, lit2]
	return "아직 갈 수 없어요."


static func lock_reason(town_id: String) -> String:
	var t := Content.town(town_id)
	if t.is_empty():
		return "아직 갈 수 없어요."
	var u: Dictionary = t.get("unlock", {})
	if String(u.get("type", "")) == "town_stage":
		return lock_reason_for(u, town_stages(String(u.get("town", ""))))
	return lock_reason_for(u, core_stages())


## 그 마을 배움터 단계 목록(D1). 프로필이 없으면 모두 0.
static func town_stages(town_id: String) -> Array:
	var out: Array = []
	for f in town_facilities(town_id):
		out.append(Progression.facility_stage(String(f["id"])) if Game.has_profile() else 0)
	return out


static func is_open(town_id: String) -> bool:
	return lock_reason(town_id) == ""


## 지금 마을에서 갈 수 있는 다른 마을이 하나라도 있는지(역의 기차가 색을 띤다). 잠수함 길 규칙(O1)도 본다.
## 3.12.1: vehicle을 주면 그 탈것으로 갈 수 있는 마을만 본다(기차역은 "train").
static func any_trip_open(from_town: String, vehicle := "") -> bool:
	if vehicle != "":
		for tid0 in destinations(from_town, vehicle):
			if is_open(String(tid0)):
				return true
		return false
	for t in Content.towns():
		var tid := String(t["id"])
		if tid != from_town and is_open(tid) and route_reason(from_town, tid) == "":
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


# ================================================================ S3 온기 등급(마인드 타운 밖 마을)

## 온기 등급 이름(0 꽁꽁 언 마을 · 1 녹기 시작한 마을 · 2 따뜻한 마을 · 3 눈꽃 축제 마을)
## 마을마다 towns.json "grades"(이름 네 개)로 바꿀 수 있다(D1 사막 마을: 물길 등급).
const WARMTH_NAMES := ["꽁꽁 언 마을", "녹기 시작한 마을", "따뜻한 마을", "눈꽃 축제 마을"]


static func grade_names(town_id: String) -> Array:
	var g = Content.town(town_id).get("grades", [])
	if typeof(g) == TYPE_ARRAY and (g as Array).size() == 4:
		return g
	return WARMTH_NAMES


## 그 마을에 서는 배움터(시설 region이 그 마을 지역).
static func town_facilities(town_id: String) -> Array:
	var reg := region_of(town_id)
	var out: Array = []
	if reg == "" or reg == "town":
		return out
	for f in Content.facilities():
		if String(f.get("region", "")) == reg:
			out.append(f)
	return out


## 순수 규칙: 배움터 단계 목록 → 온기 등급 0~3.
## 합 0이면 0, 1~3이면 1, 4 이상이면 2, 모든 배움터가 1단계 이상이고 합이 8 이상이면 3.
static func warmth_index_for(stages: Array) -> int:
	if stages.is_empty():
		return 0
	var sum := 0
	var all_lit := true
	for s in stages:
		sum += int(s)
		if int(s) < 1:
			all_lit = false
	if all_lit and sum >= 8:
		return 3
	if sum >= 4:
		return 2
	if sum >= 1:
		return 1
	return 0


static func warmth(town_id: String) -> Dictionary:
	var stages := town_stages(town_id)
	var idx := warmth_index_for(stages)
	var sum := 0
	for s in stages:
		sum += int(s)
	return {"index": idx, "name": String(grade_names(town_id)[idx]), "sum": sum, "max": stages.size() * 3}


# ================================================================ S5 처음 온 날·눈사람·축제 표시

## 다른 마을에서 한 일을 한 번 적는다(towns.<마을>.seen.<key>) + 퀘스트 깃발 "<마을>_<key>".
## 처음 적을 때만 true. 퀘스트를 다시 판정한다.
static func mark(town_id: String, key: String) -> bool:
	if not Game.has_profile() or Game.read_only or Game.state.towns.seen(town_id, key):
		return false
	Game.state.towns.set_seen(town_id, key)
	Game.state.quests.set_flag("%s_%s" % [town_id, key])
	Game.mark_dirty()
	Quests.refresh()
	EventBus.quests_changed.emit()
	return true


## 눈꽃 축제가 열렸는지(한 번 열리면 계속, PLAN_S §4.4).
static func festival_open(town_id: String) -> bool:
	if not Game.has_profile():
		return false
	return Game.state.towns.seen(town_id, "festival") or int(warmth(town_id)["index"]) >= 3


## 그 마을 안내를 맡은 사람(people 중 story가 있는 첫 사람). 없으면 "".
static func guide_of(town_id: String) -> String:
	for p in Content.town(town_id).get("people", []):
		if typeof(p.get("story")) == TYPE_DICTIONARY:
			return String(p.get("id", ""))
	return ""
