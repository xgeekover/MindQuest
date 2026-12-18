extends Node
## 통합 프로젝트 (확장 E4, 02_SYSTEM_ARCHITECTURE §3.8).
## 진행 규칙은 퀘스트와 같은 QuestRules·ConditionEval을 쓰고(별도 엔진 없음), 보상 행동은 Quests.apply_action에 맡긴다.
## 이 서비스는 프로젝트의 받기·진행·만들기 결과·발표·자기 평가 기록만 한다.
## - 사건은 Quests가 정리해 EventBus.progress_event로 다시 보내 준 것을 받는다(같은 사건을 두 번 해석하지 않는다).
## - 학년군마다 프로젝트가 하나씩 있다. 받을 수 있는 것은 지금 학년군 것만, 진행 중인 것은 학년군이 바뀌어도 계속한다.
## - 자기 평가(별 1~3)는 완료 기록에만 남기고 보상을 바꾸지 않는다(OD-08). 보상은 발표 순간에 이미 반영된다.
## - 진행 중인 프로젝트의 정의가 콘텐츠에서 사라져도 진행 기록은 지우지 않는다(세이브 보존).

var _busy := false
var _again := false
var _quiet := false
## 발표가 끝나 화면에 보여 줄 프로젝트 id(자기 평가 창).
var _results: Array = []
## 방금 준비 단계를 끝낸 주민 -> 프로젝트 id (대화창이 계획 안내를 한 번 보여 준다).
var _prepared := {}


func _ready() -> void:
	EventBus.profile_loaded.connect(_on_profile_loaded)
	EventBus.progress_event.connect(on_event)


func _on_profile_loaded() -> void:
	_results.clear()
	_prepared.clear()
	if not Game.has_profile():
		return
	_quiet = true
	refresh()
	_quiet = false
	EventBus.projects_changed.emit()


func _silent() -> bool:
	return _quiet or Quests.is_quiet()


func _toast(text: String, kind: String = "mission") -> void:
	if not _silent():
		EventBus.toast.emit(text, kind)


# ================================================================ 읽기

func definition(project_id: String) -> Dictionary:
	return Content.project(project_id)


func is_active(project_id: String) -> bool:
	return Game.has_profile() and Game.state.projects.is_active(project_id)


func is_done(project_id: String) -> bool:
	return Game.has_profile() and Game.state.projects.is_done(project_id)


## 진행 중(콘텐츠 순서). 정의가 사라진 기록은 빼고 보여 준다.
func active_ids() -> Array:
	var out: Array = []
	if not Game.has_profile():
		return out
	for p in Content.projects():
		if Game.state.projects.is_active(String(p["id"])):
			out.append(String(p["id"]))
	return out


func done_ids() -> Array:
	var out: Array = []
	if not Game.has_profile():
		return out
	for p in Content.projects():
		if Game.state.projects.is_done(String(p["id"])):
			out.append(String(p["id"]))
	return out


## 게시판에 보일 지금 학년군의 프로젝트(진행 중·끝난 것 빼고). 시작 조건이 안 맞아도 보여 주고 summary의 locked로 알린다.
func board_ids() -> Array:
	var out: Array = []
	if not Game.has_profile():
		return out
	for p in Content.projects():
		var id := String(p["id"])
		if is_active(id) or is_done(id):
			continue
		if Game.band() in p.get("band", []):
			out.append(id)
	return out


## 지금 시작할 수 있는 프로젝트.
func available_ids() -> Array:
	var out: Array = []
	if not Game.has_profile():
		return out
	var ctx := Game.state.quest_context()
	for id in board_ids():
		if QuestRules.can_start(definition(id), ctx):
			out.append(id)
	return out


## 시작 조건 중 아직 안 맞은 것의 안내 문장.
func missing_requirements(project_id: String) -> Array:
	var out: Array = []
	var p := definition(project_id)
	if p.is_empty() or not Game.has_profile():
		return out
	var ctx := Game.state.quest_context()
	for c in p.get("requires", []):
		if not ConditionEval.evaluate(c, ctx, {}):
			out.append(QuestText.goal(c, Quests.names()))
	return out


## 화면용 요약.
## {"id","title","desc","result","band","phase","phase_index","phase_label","hint","goal",
##  "research": [{"topic","name","facility","band","done"}], "activity", "present_npc","present_npc_name",
##  "done","self","at","locked","missing","band_mismatch"}
func summary(project_id: String) -> Dictionary:
	var p := definition(project_id)
	if p.is_empty() or not Game.has_profile():
		return {}
	var steps: Array = p.get("steps", [])
	var present_npc := String(steps[steps.size() - 1].get("npc", "")) if not steps.is_empty() else ""
	var out := {"id": project_id, "title": String(p.get("title", project_id)), "desc": String(p.get("desc", "")),
		"result": String(p.get("result", "")), "band": p.get("band", []), "phase": "", "phase_index": -1,
		"phase_label": "", "hint": "", "goal": "", "research": [], "activity": String(p.get("activity", {}).get("id", "")),
		"present_npc": present_npc, "present_npc_name": String(Content.npc(present_npc).get("name", "")),
		"done": is_done(project_id), "active": is_active(project_id), "self": 0, "at": "",
		"locked": false, "missing": [], "band_mismatch": not Game.band() in p.get("band", [])}
	var idx := -1
	var counters := {}
	if out["done"]:
		var r := Game.state.projects.record(project_id)
		out["self"] = int(r.get("self", 0))
		out["at"] = String(r.get("at", ""))
		idx = steps.size()
	elif out["active"]:
		var pr := Game.state.projects.progress(project_id)
		idx = maxi(QuestRules.step_index(p, String(pr.get("step", ""))), 0)
		counters = pr.get("counters", {})
	else:
		out["missing"] = missing_requirements(project_id)
		out["locked"] = not out["missing"].is_empty()
	out["phase_index"] = idx
	if idx >= 0 and idx < steps.size():
		var step: Dictionary = steps[idx]
		out["phase"] = String(step.get("phase", ""))
		out["phase_label"] = String(ProjectRules.PHASE_LABEL.get(out["phase"], ""))
		out["hint"] = String(step.get("text", ""))
		match out["phase"]:
			"present":
				out["goal"] = "%s에게 '발표하기'" % out["present_npc_name"]
			"make":
				out["goal"] = "'%s' 끝내기" % String(p.get("activity", {}).get("name", "만들기"))
			_:
				out["goal"] = QuestText.goal(step.get("cond", {}), Quests.names())
	var research: Array = []
	for r in ProjectRules.research_status(p, idx, counters):
		var t := Content.topic(String(r["topic"]))
		research.append({"topic": r["topic"], "name": String(t.get("name", r["topic"])),
			"facility": String(t.get("facility", "")), "band": int(t.get("band", 0)),
			"min_correct": int(r["min_correct"]), "done": bool(r["done"])})
	out["research"] = research
	return out


## 지금 단계 phase("" = 진행 중 아님).
func phase(project_id: String) -> String:
	return String(summary(project_id).get("phase", ""))


## 만들기 활동 정보(MinigameHost가 쓴다). 프로젝트 이름·색을 덧붙인다.
func activity_info(project_id: String) -> Dictionary:
	var p := definition(project_id)
	var act: Dictionary = p.get("activity", {})
	if act.is_empty():
		return {}
	var info := act.duplicate(true)
	info["kind"] = "minigame"
	info["script"] = "res://scripts/ui/activities/project_builder.gd"
	info["project"] = project_id
	return info


## 주민 머리 위 표시: "?" = 이 주민에게 이야기하거나 발표할 단계.
func npc_mark(npc_id: String) -> String:
	if not Game.has_profile():
		return ""
	for id in active_ids():
		if present_target(id) == npc_id:
			return "?"
		var p := definition(id)
		var s := summary(id)
		if String(s["phase"]) == "prepare" and String(p["steps"][0].get("cond", {}).get("npc", "")) == npc_id:
			return "?"
	return ""


## 발표 단계이면 발표를 들을 주민 id, 아니면 "".
func present_target(project_id: String) -> String:
	var s := summary(project_id)
	return String(s.get("present_npc", "")) if String(s.get("phase", "")) == "present" else ""


## 이 주민 앞에서 발표할 수 있는 프로젝트 id 목록.
func presentable_for(npc_id: String) -> Array:
	var out: Array = []
	for id in active_ids():
		if present_target(id) == npc_id:
			out.append(id)
	return out


# ================================================================ 시작·진행

## 게시판의 "시작하기". 학년군·시작 조건이 안 맞거나 이미 했으면 false.
func accept(project_id: String) -> bool:
	var p := definition(project_id)
	if p.is_empty() or not Game.has_profile() or is_active(project_id) or is_done(project_id):
		return false
	if not QuestRules.can_start(p, Game.state.quest_context()):
		return false
	var pr := QuestRules.start(p)
	if pr.is_empty():
		return false
	pr["started"] = Time.get_datetime_string_from_system()
	Game.state.projects.set_progress(project_id, pr)
	Game.add_stat("projects_started")
	Game.mark_dirty()
	EventBus.project_started.emit(project_id)
	_toast("프로젝트 시작: %s" % p.get("title", project_id))
	Quests.queue_story({"title": String(p.get("title", "")), "speaker": String(p.get("giver", "")),
		"lines": Array(p.get("intro", [])).duplicate()})
	EventBus.projects_changed.emit()
	refresh()
	return true


## 만들기 활동 결과. 점수 비율을 사건으로 보낸다. 보상은 프로젝트를 끝낼 때 한 번만 준다.
func record_make(project_id: String, score: int, max_score: int) -> Dictionary:
	var info := activity_info(project_id)
	var ratio := 0.0 if max_score <= 0 else float(score) / float(max_score)
	var result := {"id": String(info.get("id", "")), "project": project_id, "score": score, "max": max_score,
		"exp": 0, "coins": 0, "new_best": false}
	if info.is_empty() or not is_active(project_id):
		return result
	Game.add_stat("project_makes")
	on_event({"type": "minigame", "id": String(info["id"]), "ratio": ratio})
	Game.save_now()
	return result


## 발표하기(주민 대화창의 버튼). 발표 단계일 때만 된다. 끝나면 보상을 주고 자기 평가 창을 띄운다.
func present(project_id: String) -> bool:
	if phase(project_id) != "present":
		return false
	Game.state.quests.set_flag(ProjectRules.present_flag(project_id))
	Game.mark_dirty()
	refresh()
	return is_done(project_id)


## 자기 평가(1~3, 0은 고르지 않음). 기록만 하고 보상·점수·TD를 바꾸지 않는다.
func set_self_rating(project_id: String, n: int) -> bool:
	if not is_done(project_id):
		return false
	var ok := Game.state.projects.set_self(project_id, n)
	if ok:
		Game.mark_dirty()
		Game.save_now()
		EventBus.projects_changed.emit()
	return ok


func refresh() -> void:
	on_event({})


func on_event(event: Dictionary) -> void:
	if not Game.has_profile():
		return
	if _busy:
		_again = true
		return
	_busy = true
	var ev := event
	var guard := 0
	while guard < 8:
		guard += 1
		_again = false
		var changed := false
		for id in Game.state.projects.active_ids():
			var p := definition(String(id))
			if p.is_empty():
				continue
			var before := Game.state.projects.progress(String(id))
			var r := QuestRules.on_event(p, before, ev, Game.state.quest_context())
			# started 같은 덧붙인 값은 규칙이 그대로 돌려준다(입력을 복사하므로).
			if r["progress"] != before or r["done"]:
				changed = true
			for step_id in r["advanced"]:
				EventBus.project_step_done.emit(String(id), String(step_id))
				if String(step_id) == "prepare" and String(ev.get("type", "")) == "talk":
					_prepared[String(ev.get("npc", ""))] = String(id)
			if r["done"]:
				_complete(p, r["actions"])
			elif r["progress"] != before:
				Game.state.projects.set_progress(String(id), r["progress"])
				Game.mark_dirty()
				if not r["advanced"].is_empty():
					var s := summary(String(id))
					_toast("프로젝트 %s 단계: %s" % [s["phase_label"], p.get("title", id)])
		ev = {}
		if changed:
			EventBus.projects_changed.emit()
		if not changed and not _again:
			break
	_busy = false


func _complete(p: Dictionary, actions: Array) -> void:
	var id := String(p["id"])
	Game.state.projects.mark_done(id, Time.get_datetime_string_from_system())
	Game.add_stat("projects")
	Game.mark_dirty()
	for act in actions:
		Quests.apply_action(act)
	EventBus.project_completed.emit(id)
	_toast("프로젝트 완성: %s" % p.get("title", id))
	if not _silent():
		_results.append(id)
		EventBus.project_result_ready.emit()
		Game.save_now()


## 이 주민과의 대화로 방금 준비 단계를 끝낸 프로젝트 id(한 번만 돌려준다).
func take_prepared(npc_id: String) -> String:
	var id := String(_prepared.get(npc_id, ""))
	_prepared.erase(npc_id)
	return id


# ================================================================ 완성 창

func has_result() -> bool:
	return not _results.is_empty()


func take_result() -> String:
	return String(_results.pop_front()) if not _results.is_empty() else ""
