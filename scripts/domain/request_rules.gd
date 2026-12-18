class_name RequestRules
extends RefCounted
## 주민 부탁 고르기 (확장 GDD §4.4, ADR-013). 순수 함수.
## 오늘의 미션처럼 날짜 문자열로 결정적으로 고른다(오프라인, 서버 없음).
## 놓친 부탁은 다음 날 사라질 뿐 불이익이 없고, 연속 일수를 세지 않는다.

const DAILY_COUNT := 3
## 하루 목록은 이 순서로 한 가지씩 먼저 채운다(학습이 늘 하나는 들어가게).
const KIND_ORDER := ["study", "minigame", "talk"]
const KINDS := ["study", "minigame", "talk"]


## 학년군에 맞는 조건. 학습 부탁은 학년군별 조건(cond_by_band)을, 나머지는 cond를 쓴다. 없으면 {}.
static func condition(template: Dictionary, band: int) -> Dictionary:
	if template.has("cond_by_band"):
		var by: Dictionary = template["cond_by_band"]
		return by.get(str(band), {})
	return template.get("cond", {})


## 고를 수 있는 부탁: 마을 발전 단계가 되었고, 부탁하는 주민이 마을에 있고, 학년군 조건이 있는 것.
static func eligible(pool: Array, band: int, td_level: int, present_npcs: Array) -> Array:
	var out: Array = []
	for t in pool:
		if typeof(t) != TYPE_DICTIONARY:
			continue
		if int(t.get("min_td", 1)) > td_level:
			continue
		if not present_npcs.has(String(t.get("npc", ""))):
			continue
		var cond := condition(t, band)
		if cond.is_empty():
			continue
		# 전달 부탁은 받는 주민도 마을에 있어야 한다.
		if String(cond.get("type", "")) == "talk" and not present_npcs.has(String(cond.get("npc", ""))):
			continue
		out.append(t)
	out.sort_custom(func(a, b): return String(a["id"]) < String(b["id"]))
	return out


## 오늘의 부탁. 같은 날·같은 입력이면 늘 같은 결과다. 가능하면 종류마다 하나, 주민이 겹치지 않게 고른다.
static func pick(day: String, pool: Array, band: int, td_level: int, present_npcs: Array, count: int = DAILY_COUNT) -> Array:
	var cand := eligible(pool, band, td_level, present_npcs)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("requests:" + day)
	for i in range(cand.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp = cand[i]
		cand[i] = cand[j]
		cand[j] = tmp
	var out: Array = []
	var used_npc := {}
	for kind in KIND_ORDER:
		if out.size() >= count:
			break
		for t in cand:
			if String(t.get("kind", "")) == kind and not out.has(t) and not used_npc.has(String(t["npc"])):
				out.append(t)
				used_npc[String(t["npc"])] = true
				break
	for t in cand:
		if out.size() >= count:
			break
		if not out.has(t) and not used_npc.has(String(t["npc"])):
			out.append(t)
			used_npc[String(t["npc"])] = true
	for t in cand:
		if out.size() >= count:
			break
		if not out.has(t):
			out.append(t)
	return out
