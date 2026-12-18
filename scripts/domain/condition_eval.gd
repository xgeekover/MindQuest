class_name ConditionEval
extends RefCounted
## 선언형 조건 판정 (ADR-010). 순수 함수만 둔다: 엔진·자동 로드·파일을 쓰지 않는다.
##
## 조건은 {"type": ..., 인자...} 사전이다. 어휘는 아래 TYPES에 정한 것만 쓴다.
## 판정에 쓰는 값은 두 가지다.
## - ctx: 게임 상태의 읽기 전용 요약(QuestContext). 예: {"flags": {}, "stars": {}, "facility_stage": {}}
## - counters: 퀘스트 단계가 진행되는 동안 모은 사건 횟수. 예: {"talk:npc_mimi": 1}
## 상태로 판정하는 조건(stars, flag, facility_stage…)은 ctx를, 사건으로 판정하는
## 조건(talk, study…)은 counters를 본다.

## 조건 어휘 전체. 값은 필수 인자 목록이다. E1에서 판정까지 만든 것은 IMPLEMENTED에 있다.
const TYPES := {
	"talk": ["npc"],
	"study": ["topic"],               # sessions(기본 1), min_correct(기본 1)
	"stars": ["topic", "n"],
	"minigame": ["id"],               # min_ratio(기본 0)
	"creation": ["activity"],
	"visit": ["region"],              # spot(선택)
	"has_item": ["id"],
	"flag": ["name"],                 # value(기본 true)
	"facility_stage": ["id", "n"],
	"td_level": ["n"],
	"project_done": ["id"],
	"hearts": ["npc", "n"],           # E3: 주민 친밀도 하트(주민 퀘스트 시작 조건)
	"adv_stage": ["id"],              # A4: 모험 스테이지를 한 번이라도 깼음(큰 등불)
	"adv_boss": ["world"],            # A4: 모험 세계 보스와 친구가 됐음
	"all": ["of"],
	"any": ["of"],
}

## 판정이 동작하는 어휘. E3부터 어휘 전체가 판정된다(새 어휘를 더하면 여기에도 넣어야 판정된다).
## E1: talk study stars flag facility_stage all any / E2: minigame td_level
## E3: creation visit has_item project_done hearts / A4: adv_stage adv_boss
const IMPLEMENTED := ["talk", "study", "stars", "flag", "facility_stage", "all", "any", "minigame", "td_level",
	"creation", "visit", "has_item", "project_done", "hearts", "adv_stage", "adv_boss"]

## 사건으로 판정하는 어휘. counters 키를 만든다.
const EVENT_TYPES := ["talk", "study", "minigame", "creation", "visit"]

## 보상·조건에 있으면 안 되는 키(CP-03 확률형 보상 금지).
const FORBIDDEN_KEYS := ["chance", "probability", "random", "weight", "odds", "drop_rate", "gacha"]

const MAX_DEPTH := 6


static func is_known(type: String) -> bool:
	return TYPES.has(type)


static func is_implemented(type: String) -> bool:
	return type in IMPLEMENTED


## 조건 하나의 형식을 검사한다. 오류 문장 배열(빈 배열이면 통과).
static func validate(cond, where: String = "cond", depth: int = 0) -> Array:
	var errs: Array = []
	if depth > MAX_DEPTH:
		return ["%s: 조건이 너무 깊게 겹쳐 있어요" % where]
	if typeof(cond) != TYPE_DICTIONARY:
		return ["%s: 조건은 사전이어야 해요" % where]
	var t := String(cond.get("type", ""))
	if not is_known(t):
		return ["%s: 모르는 조건 type '%s'" % [where, t]]
	for key in TYPES[t]:
		if not cond.has(key):
			errs.append("%s: %s 조건에 %s가 없어요" % [where, t, key])
	for k in cond.keys():
		if String(k) in FORBIDDEN_KEYS:
			errs.append("%s: 확률 키 '%s'는 쓸 수 없어요(CP-03)" % [where, k])
	if t in ["all", "any"] and cond.has("of"):
		var arr = cond["of"]
		if typeof(arr) != TYPE_ARRAY or arr.is_empty():
			errs.append("%s: %s.of는 비어 있지 않은 배열이어야 해요" % [where, t])
		else:
			for i in arr.size():
				errs.append_array(validate(arr[i], "%s.of[%d]" % [where, i], depth + 1))
	for key in ["n", "sessions", "min_correct"]:
		if cond.has(key) and (typeof(cond[key]) not in [TYPE_INT, TYPE_FLOAT] or float(cond[key]) < 0):
			errs.append("%s: %s는 0 이상의 수여야 해요" % [where, key])
	if cond.has("min_ratio") and (typeof(cond["min_ratio"]) not in [TYPE_INT, TYPE_FLOAT] \
			or float(cond["min_ratio"]) < 0.0 or float(cond["min_ratio"]) > 1.0):
		errs.append("%s: min_ratio는 0~1 사이 수여야 해요" % where)
	return errs


## 미니게임 조건의 기준 점수 비율을 백분율 정수로(카운터 키에 쓴다).
static func _ratio_pct(cond: Dictionary) -> int:
	return int(round(clampf(float(cond.get("min_ratio", 0.0)), 0.0, 1.0) * 100.0))


## 사건 하나가 이 조건에서 셀 counters 키. 해당 없으면 "".
## 사건 예: {"type": "talk", "npc": "npc_mimi"}, {"type": "study", "topic": "m1_add", "correct": 4}
static func counter_key(cond: Dictionary, event: Dictionary) -> String:
	var t := String(cond.get("type", ""))
	if t != String(event.get("type", "")):
		return ""
	match t:
		"talk":
			if String(event.get("npc", "")) == String(cond.get("npc", "")):
				return "talk:%s" % cond["npc"]
		"study":
			if String(event.get("topic", "")) == String(cond.get("topic", "")) \
					and int(event.get("correct", 0)) >= int(cond.get("min_correct", 1)):
				return "study:%s:%d" % [cond["topic"], int(cond.get("min_correct", 1))]
		"minigame":
			# 사건 예: {"type": "minigame", "id": "mg_calc_rush", "ratio": 0.75}
			if String(event.get("id", "")) == String(cond.get("id", "")) \
					and float(event.get("ratio", 0.0)) + 0.0001 >= float(cond.get("min_ratio", 0.0)):
				return "minigame:%s:%d" % [cond["id"], _ratio_pct(cond)]
		"creation":
			# 사건 예: {"type": "creation", "activity": "act_paint"}
			if String(event.get("activity", "")) == String(cond.get("activity", "")):
				return "creation:%s" % cond["activity"]
		"visit":
			# 사건 예: {"type": "visit", "region": "town", "spot": "science"}. spot이 없는 조건은 지역만 본다.
			if String(event.get("region", "")) == String(cond.get("region", "")):
				var spot := String(cond.get("spot", ""))
				if spot == "" or String(event.get("spot", "")) == spot:
					return "visit:%s:%s" % [cond["region"], spot]
	return ""


## 사건을 counters에 반영한 새 사전을 돌려준다(입력은 바꾸지 않는다). all/any 안쪽까지 본다.
static func count_event(cond: Dictionary, event: Dictionary, counters: Dictionary) -> Dictionary:
	var out := counters.duplicate(true)
	_count_into(cond, event, out, 0)
	return out


static func _count_into(cond: Dictionary, event: Dictionary, out: Dictionary, depth: int) -> void:
	if depth > MAX_DEPTH:
		return
	var t := String(cond.get("type", ""))
	if t in ["all", "any"]:
		for sub in cond.get("of", []):
			if typeof(sub) == TYPE_DICTIONARY:
				_count_into(sub, event, out, depth + 1)
		return
	var key := counter_key(cond, event)
	if key != "":
		out[key] = int(out.get(key, 0)) + 1


## 조건 판정. 모르는 type, 아직 판정을 만들지 않은 type은 false.
static func evaluate(cond, ctx: Dictionary, counters: Dictionary = {}, depth: int = 0) -> bool:
	if depth > MAX_DEPTH or typeof(cond) != TYPE_DICTIONARY:
		return false
	var t := String(cond.get("type", ""))
	match t:
		"all":
			var arr: Array = cond.get("of", [])
			if arr.is_empty():
				return false
			for sub in arr:
				if not evaluate(sub, ctx, counters, depth + 1):
					return false
			return true
		"any":
			for sub in cond.get("of", []):
				if evaluate(sub, ctx, counters, depth + 1):
					return true
			return false
		"talk":
			return int(counters.get("talk:%s" % cond.get("npc", ""), 0)) >= 1
		"study":
			var key := "study:%s:%d" % [cond.get("topic", ""), int(cond.get("min_correct", 1))]
			return int(counters.get(key, 0)) >= int(cond.get("sessions", 1))
		"stars":
			var stars: Dictionary = ctx.get("stars", {})
			return int(stars.get(String(cond.get("topic", "")), 0)) >= int(cond.get("n", 1))
		"flag":
			var flags: Dictionary = ctx.get("flags", {})
			var want = cond.get("value", true)
			if not flags.has(String(cond.get("name", ""))):
				return want == false
			return flags[String(cond["name"])] == want
		"facility_stage":
			var st: Dictionary = ctx.get("facility_stage", {})
			return int(st.get(String(cond.get("id", "")), 0)) >= int(cond.get("n", 1))
		"minigame":
			return int(counters.get("minigame:%s:%d" % [cond.get("id", ""), _ratio_pct(cond)], 0)) >= 1
		"td_level":
			return int(ctx.get("td_level", 0)) >= int(cond.get("n", 1))
		"creation":
			return int(counters.get("creation:%s" % cond.get("activity", ""), 0)) >= int(cond.get("n", 1))
		"visit":
			return int(counters.get("visit:%s:%s" % [cond.get("region", ""), cond.get("spot", "")], 0)) >= 1
		"has_item":
			var items: Dictionary = ctx.get("items", {})
			return int(items.get(String(cond.get("id", "")), 0)) >= int(cond.get("n", 1))
		"project_done":
			var projects: Array = ctx.get("projects", [])
			return String(cond.get("id", "")) in projects
		"hearts":
			var hearts: Dictionary = ctx.get("hearts", {})
			return int(hearts.get(String(cond.get("npc", "")), 0)) >= int(cond.get("n", 1))
		"adv_stage":
			return String(cond.get("id", "")) in ctx.get("adv_stages", [])
		"adv_boss":
			return String(cond.get("world", "")) in ctx.get("adv_bosses", [])
	return false


## 조건에 쓰인 모든 type(겹친 것 포함). 검증기·보고서용.
static func types_used(cond, depth: int = 0) -> Array:
	var out: Array = []
	if depth > MAX_DEPTH or typeof(cond) != TYPE_DICTIONARY:
		return out
	var t := String(cond.get("type", ""))
	out.append(t)
	if t in ["all", "any"]:
		for sub in cond.get("of", []):
			for x in types_used(sub, depth + 1):
				if not x in out:
					out.append(x)
	return out
