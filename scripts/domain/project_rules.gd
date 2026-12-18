class_name ProjectRules
extends RefCounted
## 통합 프로젝트 규칙 (확장 E4, 02_SYSTEM_ARCHITECTURE §3.8). 순수 함수만 둔다.
##
## 프로젝트는 퀘스트와 같은 형식(steps·requires·rewards)을 쓰고, 진행은 QuestRules.on_event로 한다.
## 별도 진행 엔진을 만들지 않고, 단계마다 "phase"(준비·조사·만들기·발표)라는 이름표만 더한다.
##
## {"id": "p_garden", "band": [1], "topics": ["s1_living", ...],
##  "steps": [
##    {"id": "prepare",  "phase": "prepare",  "cond": {"type": "talk", "npc": ...}},
##    {"id": "research", "phase": "research", "cond": {"type": "all", "of": [{"type": "study", "topic": ...}, ...]}},
##    {"id": "make",     "phase": "make",     "cond": {"type": "minigame", "id": <activity.id>}},
##    {"id": "present",  "phase": "present",  "npc": ..., "cond": {"type": "flag", "name": "presented:p_garden"}}],
##  "activity": {"id": "pa_garden", "rounds": [...]},
##  "rewards": [...]}
##
## 자기 평가(별 1~3 스스로 고르기, OD-08)는 진행 기록에만 남기고 어떤 보상 계산에도 넣지 않는다.
## 그래서 보상 행동은 완료 순간(발표 직후, 자기 평가 전)에 이미 정해진다.

const ID_PREFIX := "p_"
const ACTIVITY_PREFIX := "pa_"
const PHASES := ["prepare", "research", "make", "present"]
const PHASE_LABEL := {"prepare": "준비", "research": "조사", "make": "만들기", "present": "발표"}
const PRESENT_FLAG_PREFIX := "presented:"
const SELF_MIN := 1
const SELF_MAX := 3
const MIN_ROUNDS := 3
const MAX_ROUNDS := 8


static func present_flag(project_id: String) -> String:
	return PRESENT_FLAG_PREFIX + project_id


## 단계 순서대로의 phase 이름.
static func phase_of(project: Dictionary, step_index: int) -> String:
	var steps: Array = project.get("steps", [])
	if step_index < 0 or step_index >= steps.size():
		return ""
	return String(steps[step_index].get("phase", ""))


## 조사 단계의 주제별 상태. counters는 진행 기록의 것(조사 단계가 진행 중일 때만 의미가 있다).
## 돌려주는 값: [{"topic": id, "min_correct": n, "done": bool}]
static func research_status(project: Dictionary, step_index: int, counters: Dictionary) -> Array:
	var out: Array = []
	var steps: Array = project.get("steps", [])
	var ri := -1
	for i in steps.size():
		if String(steps[i].get("phase", "")) == "research":
			ri = i
	if ri < 0:
		return out
	var cond: Dictionary = steps[ri].get("cond", {})
	for sub in cond.get("of", []):
		if typeof(sub) != TYPE_DICTIONARY or String(sub.get("type", "")) != "study":
			continue
		var done := step_index > ri
		if step_index == ri:
			done = ConditionEval.evaluate(sub, {}, counters)
		out.append({"topic": String(sub.get("topic", "")), "min_correct": int(sub.get("min_correct", 1)), "done": done})
	return out


## 자기 평가 값 정리: 1~3만 기록한다. 0은 "고르지 않음".
static func clamp_self(n: int) -> int:
	return n if n >= SELF_MIN and n <= SELF_MAX else 0


## 만들기 활동 형식 검사.
static func validate_activity(act, pid: String) -> Array:
	var where := "%s.activity" % pid
	if typeof(act) != TYPE_DICTIONARY:
		return ["%s: 사전이어야 해요" % where]
	var errs: Array = []
	if not String(act.get("id", "")).begins_with(ACTIVITY_PREFIX):
		errs.append("%s: id는 %s로 시작해야 해요" % [where, ACTIVITY_PREFIX])
	var rounds = act.get("rounds", [])
	if typeof(rounds) != TYPE_ARRAY or rounds.size() < MIN_ROUNDS or rounds.size() > MAX_ROUNDS:
		errs.append("%s: 라운드는 %d~%d개여야 해요" % [where, MIN_ROUNDS, MAX_ROUNDS])
		return errs
	for i in rounds.size():
		var r = rounds[i]
		var w := "%s.rounds[%d]" % [where, i]
		if typeof(r) != TYPE_DICTIONARY:
			errs.append("%s: 사전이어야 해요" % w)
			continue
		if String(r.get("prompt", "")) == "":
			errs.append("%s: prompt가 없어요" % w)
		match String(r.get("kind", "")):
			"order":
				var cards = r.get("cards", [])
				if typeof(cards) != TYPE_ARRAY or cards.size() < 3 or cards.size() > 6:
					errs.append("%s: 순서 카드는 3~6장이어야 해요" % w)
				elif _has_dup_or_empty(cards):
					errs.append("%s: 카드 글자가 비었거나 겹쳐요" % w)
			"choose":
				var opts = r.get("options", [])
				if typeof(opts) != TYPE_ARRAY or opts.size() < 2 or opts.size() > 4:
					errs.append("%s: 보기는 2~4개여야 해요" % w)
				elif _has_dup_or_empty(opts):
					errs.append("%s: 보기 글자가 비었거나 겹쳐요" % w)
				elif typeof(r.get("answer")) not in [TYPE_INT, TYPE_FLOAT] or int(r["answer"]) < 0 or int(r["answer"]) >= opts.size():
					errs.append("%s: answer가 보기 범위 밖이에요" % w)
			_:
				errs.append("%s: kind는 order 또는 choose여야 해요" % w)
	return errs


static func _has_dup_or_empty(arr: Array) -> bool:
	var seen := {}
	for a in arr:
		var s := String(a).strip_edges()
		if s == "" or seen.has(s):
			return true
		seen[s] = true
	return false


## 프로젝트 정의 형식 검사. 퀘스트 검사(QuestRules.validate_quest)에 단계 구성 규칙을 더한다.
## 참조 무결성(주제·주민·도감·아이템이 실제 있는지)은 검증기(tools/validate_content.py)가 맡는다.
static func validate_project(project) -> Array:
	var errs := QuestRules.validate_quest(project, ID_PREFIX)
	if typeof(project) != TYPE_DICTIONARY:
		return errs
	var pid := String(project.get("id", ""))
	var steps: Array = project.get("steps", []) if typeof(project.get("steps")) == TYPE_ARRAY else []
	var phases: Array = []
	for s in steps:
		phases.append(String(s.get("phase", "")) if typeof(s) == TYPE_DICTIONARY else "")
	if phases != PHASES:
		errs.append("%s: 단계는 준비·조사·만들기·발표 순서로 하나씩이어야 해요 (지금 %s)" % [pid, phases])
		return errs
	var bands = project.get("band", [])
	if typeof(bands) != TYPE_ARRAY or bands.is_empty():
		errs.append("%s: band(학년군)가 없어요" % pid)
	var topics = project.get("topics", [])
	if typeof(topics) != TYPE_ARRAY or topics.size() < 2:
		errs.append("%s: 엮는 주제는 2개 이상이어야 해요" % pid)
		topics = []
	# 준비: 주민과 이야기
	if String(steps[0].get("cond", {}).get("type", "")) != "talk":
		errs.append("%s: 준비 단계는 talk 조건이어야 해요" % pid)
	# 조사: 엮은 주제마다 study 하나씩(순서 상관없음)
	var rc: Dictionary = steps[1].get("cond", {})
	var studied: Array = []
	if String(rc.get("type", "")) != "all":
		errs.append("%s: 조사 단계는 all 조건이어야 해요" % pid)
	else:
		for sub in rc.get("of", []):
			if typeof(sub) != TYPE_DICTIONARY or String(sub.get("type", "")) != "study":
				errs.append("%s: 조사 단계에는 study 조건만 둬요" % pid)
				continue
			studied.append(String(sub.get("topic", "")))
	var want: Array = []
	for t in topics:
		want.append(String(t))
	var a := studied.duplicate()
	a.sort()
	want.sort()
	if a != want:
		errs.append("%s: 조사 단계의 주제 %s가 엮는 주제 %s와 달라요" % [pid, a, want])
	if steps[1].has("band_alt") or steps[2].has("band_alt"):
		errs.append("%s: 프로젝트는 학년군별로 따로 있으므로 band_alt를 쓰지 않아요" % pid)
	# 만들기: 이 프로젝트의 만들기 활동
	var act = project.get("activity", {})
	errs.append_array(validate_activity(act, pid))
	var mc: Dictionary = steps[2].get("cond", {})
	if String(mc.get("type", "")) != "minigame" or typeof(act) != TYPE_DICTIONARY \
			or String(mc.get("id", "")) != String(act.get("id", "")):
		errs.append("%s: 만들기 단계는 이 프로젝트 활동의 minigame 조건이어야 해요" % pid)
	# 발표: 주민 앞에서 발표 버튼을 누르면 켜지는 깃발
	var pc: Dictionary = steps[3].get("cond", {})
	if String(pc.get("type", "")) != "flag" or String(pc.get("name", "")) != present_flag(pid):
		errs.append("%s: 발표 단계는 flag '%s' 조건이어야 해요" % [pid, present_flag(pid)])
	if String(steps[3].get("npc", "")) == "":
		errs.append("%s: 발표 단계에 npc(발표 들을 주민)가 없어요" % pid)
	# 자기 평가가 보상에 섞이면 안 된다(OD-08).
	for r in project.get("rewards", []):
		if typeof(r) == TYPE_DICTIONARY:
			for k in r.keys():
				if String(k) in ["self", "self_rating", "rating", "score"]:
					errs.append("%s: 보상에 자기 평가·점수 키 '%s'를 쓸 수 없어요" % [pid, k])
	return errs
