class_name QuestRules
extends RefCounted
## 퀘스트 진행 규칙 (ADR-010). 순수 함수만 둔다.
##
## 퀘스트 정의 예:
## {"id": "q_lamp", "requires": [cond...], "steps": [{"id": "s1", "cond": {...},
##   "band_alt": {"1": {"topic": "s1_materials"}}}], "rewards": [action...]}
## 진행 기록(세이브 quests.active.<id>): {"step": "s1", "counters": {}}
##
## 행동(보상)은 여기서 실행하지 않는다. 결과의 actions 배열로 돌려주고,
## 실제 반영은 서비스 계층이 한다(E2). 그래서 이 파일은 단위 테스트만으로 검증된다.

## 행동 어휘 전체. 값은 필수 인자 목록이다.
const ACTIONS := {
	"set_flag": ["name"],
	"give_coins": ["amount"],
	"give_exp": ["amount"],
	"give_item": ["id"],
	"unlock_codex": ["id"],
	"unlock_region": ["id"],
	"unlock_building": ["id"],
	"add_td": ["amount"],
	"add_heart": ["npc"],
	"start_quest": ["id"],
	"show_dialogue": ["lines"],
}

const ID_PREFIX := "q_"
const MAX_STEPS := 20


## 학년군 대체(band_alt)를 적용한 단계. 원본은 바꾸지 않는다.
static func resolve_step(step: Dictionary, band: int) -> Dictionary:
	var out := step.duplicate(true)
	var alt: Dictionary = step.get("band_alt", {})
	var key := str(band)
	if alt.has(key) and typeof(alt[key]) == TYPE_DICTIONARY:
		var cond: Dictionary = out.get("cond", {})
		for k in alt[key].keys():
			cond[k] = alt[key][k]
		out["cond"] = cond
	out.erase("band_alt")
	return out


static func step_index(quest: Dictionary, step_id: String) -> int:
	var steps: Array = quest.get("steps", [])
	for i in steps.size():
		if String(steps[i].get("id", "")) == step_id:
			return i
	return -1


## 시작 조건(requires)을 모두 채웠는지. requires가 없으면 true.
static func can_start(quest: Dictionary, ctx: Dictionary) -> bool:
	var band := int(ctx.get("band", 0))
	var bands: Array = quest.get("band", [])
	if not bands.is_empty() and band > 0 and not band in bands:
		return false
	for c in quest.get("requires", []):
		if not ConditionEval.evaluate(c, ctx, {}):
			return false
	return true


## 새 진행 기록. 단계가 없으면 빈 사전.
static func start(quest: Dictionary) -> Dictionary:
	var steps: Array = quest.get("steps", [])
	if steps.is_empty():
		return {}
	return {"step": String(steps[0]["id"]), "counters": {}}


## 사건 하나를 반영한다. 입력 progress는 바꾸지 않는다.
## 사건이 없을 때 상태만 다시 보려면 event에 {}를 준다(예: 별을 얻은 뒤).
## 돌려주는 값: {"progress": 새 기록, "advanced": 넘어간 단계 id 배열,
##   "done": 퀘스트 완료 여부, "actions": 완료 시 보상 행동 배열}
static func on_event(quest: Dictionary, progress: Dictionary, event: Dictionary, ctx: Dictionary) -> Dictionary:
	var result := {"progress": progress.duplicate(true), "advanced": [], "done": false, "actions": []}
	var steps: Array = quest.get("steps", [])
	var p: Dictionary = result["progress"]
	var idx := step_index(quest, String(p.get("step", "")))
	if idx < 0:
		return result
	var band := int(ctx.get("band", 0))
	var first := true
	var guard := 0
	while idx < steps.size() and guard <= MAX_STEPS:
		guard += 1
		var step := resolve_step(steps[idx], band)
		var cond: Dictionary = step.get("cond", {})
		var counters: Dictionary = p.get("counters", {})
		# 사건은 이 사건이 왔을 때 진행 중이던 단계에만 센다.
		if first and not event.is_empty():
			counters = ConditionEval.count_event(cond, event, counters)
			p["counters"] = counters
		first = false
		if not ConditionEval.evaluate(cond, ctx, counters):
			break
		result["advanced"].append(String(step["id"]))
		idx += 1
		p["counters"] = {}
		if idx >= steps.size():
			p.erase("step")
			result["done"] = true
			result["actions"] = quest.get("rewards", []).duplicate(true)
			break
		p["step"] = String(steps[idx]["id"])
	return result


## 행동 하나의 형식 검사.
static func validate_action(act, where: String = "action") -> Array:
	if typeof(act) != TYPE_DICTIONARY:
		return ["%s: 행동은 사전이어야 해요" % where]
	var t := String(act.get("type", ""))
	if not ACTIONS.has(t):
		return ["%s: 모르는 행동 type '%s'" % [where, t]]
	var errs: Array = []
	for key in ACTIONS[t]:
		if not act.has(key):
			errs.append("%s: %s 행동에 %s가 없어요" % [where, t, key])
	for k in act.keys():
		if String(k) in ConditionEval.FORBIDDEN_KEYS:
			errs.append("%s: 확률 키 '%s'는 쓸 수 없어요(CP-03)" % [where, k])
	if act.has("amount") and (typeof(act["amount"]) not in [TYPE_INT, TYPE_FLOAT] or float(act["amount"]) < 0):
		errs.append("%s: amount는 0 이상의 수여야 해요" % where)
	return errs


## 퀘스트 정의 형식 검사. 참조 무결성(npc·topic이 실제 있는지)은 검증기가 맡는다.
## prefix: 통합 프로젝트(E4)도 같은 형식을 쓰므로 id 접두어만 바꿔 부른다(ProjectRules).
static func validate_quest(quest, prefix: String = ID_PREFIX) -> Array:
	if typeof(quest) != TYPE_DICTIONARY:
		return ["퀘스트는 사전이어야 해요"]
	var qid := String(quest.get("id", ""))
	var errs: Array = []
	if not qid.begins_with(prefix):
		errs.append("id '%s'는 %s로 시작해야 해요" % [qid, prefix])
	var steps = quest.get("steps", [])
	if typeof(steps) != TYPE_ARRAY or steps.is_empty():
		errs.append("%s: 단계가 없어요" % qid)
		steps = []
	elif steps.size() > MAX_STEPS:
		errs.append("%s: 단계는 %d개까지예요" % [qid, MAX_STEPS])
	var seen := {}
	for i in steps.size():
		var s = steps[i]
		var where := "%s.steps[%d]" % [qid, i]
		if typeof(s) != TYPE_DICTIONARY or not s.has("id"):
			errs.append("%s: 단계 id가 없어요" % where)
			continue
		if seen.has(s["id"]):
			errs.append("%s: 단계 id '%s'가 겹쳐요" % [where, s["id"]])
		seen[s["id"]] = true
		errs.append_array(ConditionEval.validate(s.get("cond"), where + ".cond"))
		var alt = s.get("band_alt", {})
		if typeof(alt) != TYPE_DICTIONARY:
			errs.append("%s.band_alt: 사전이어야 해요" % where)
		else:
			for b in alt.keys():
				if not String(b) in ["1", "2", "3"]:
					errs.append("%s.band_alt: 학년군 '%s'는 1~3이어야 해요" % [where, b])
			for b in alt.keys():
				if String(b) in ["1", "2", "3"]:
					errs.append_array(ConditionEval.validate(resolve_step(s, int(b)).get("cond"), "%s(band %s)" % [where, b]))
	for i in quest.get("requires", []).size():
		errs.append_array(ConditionEval.validate(quest["requires"][i], "%s.requires[%d]" % [qid, i]))
	var rewards = quest.get("rewards", [])
	if typeof(rewards) != TYPE_ARRAY:
		errs.append("%s.rewards: 배열이어야 해요" % qid)
	else:
		for i in rewards.size():
			errs.append_array(validate_action(rewards[i], "%s.rewards[%d]" % [qid, i]))
	for k in quest.keys():
		if String(k) in ConditionEval.FORBIDDEN_KEYS:
			errs.append("%s: 확률 키 '%s'는 쓸 수 없어요(CP-03)" % [qid, k])
	return errs
