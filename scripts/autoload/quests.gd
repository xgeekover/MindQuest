extends Node
## 퀘스트 (확장 E3, ADR-010, 02_SYSTEM_ARCHITECTURE §3.3).
## 규칙은 Domain(QuestRules · ConditionEval · QuestText)에, 저장은 Game.state.quests(QuestSlice)에 있다.
## 이 서비스는 EventBus 사건을 받아 규칙을 부르고, 끝난 퀘스트의 보상 행동을 다른 서비스의 공개 함수로 반영한다.
## - 판정은 사건이 올 때만 한다(매 프레임 돌지 않는다).
## - 진행 중인 퀘스트의 정의가 콘텐츠에서 사라져도 진행 기록은 지우지 않는다(세이브 보존).
## - 1장(메인 미션 10개)은 Missions에 그대로 두고, 1장을 다 끝내면 깃발 ch1_done만 켠다(T-E3-02 결정).

const CH1_FLAG := "ch1_done"
const MISSION_FLAG_PREFIX := "mission_done:"
const KIND_LABEL := {"main": "이야기", "facility": "배움터", "resident": "주민", "adventure": "모험"}

var _busy := false
var _again := false
var _quiet := false
## 화면에 보여 줄 이야기 대사 묶음 [{"title": 제목, "speaker": npc id, "lines": [...]}].
var _stories: Array = []


func _ready() -> void:
	EventBus.profile_loaded.connect(_on_profile_loaded)
	EventBus.profile_changed.connect(refresh)   # 학년군을 바꾸면 band_alt 단계를 새로 본다
	EventBus.talk_to_npc.connect(func(npc): on_event({"type": "talk", "npc": npc}))
	EventBus.session_finished.connect(func(s): on_event({"type": "study", "topic": String(s.get("topic", "")),
		"correct": int(s.get("correct", 0))}))
	EventBus.minigame_finished.connect(_on_minigame_finished)
	EventBus.creation_finished.connect(func(a): on_event({"type": "creation", "activity": a}))
	EventBus.region_changed.connect(func(r): on_event({"type": "visit", "region": r}))
	EventBus.facility_entered.connect(func(f): on_event({"type": "visit", "region": _region(), "spot": f}))
	# 상태가 바뀌는 사건: 사건 없이 다시 판정하고, 받을 수 있는 퀘스트가 바뀌었을 수 있으니 화면에 알린다.
	EventBus.topic_star_changed.connect(func(_t, _s): _on_state_changed())
	EventBus.facility_stage_changed.connect(func(_f, _s): _on_state_changed())
	EventBus.td_level_up.connect(func(_l): _on_state_changed())
	EventBus.item_acquired.connect(func(_i): _on_state_changed())
	EventBus.hearts_changed.connect(func(_n, _h): _on_state_changed())
	EventBus.mission_completed.connect(func(_m): _sync_ch1())
	EventBus.project_completed.connect(func(_p): _on_state_changed())   # project_done 조건
	# A4: adv_stage·adv_boss 조건, adv_open 깃발(모험 퀘스트 시작 조건)
	EventBus.adventure_stage_cleared.connect(func(_s, _n): _on_state_changed())
	EventBus.adventure_boss_cleared.connect(func(_w): _on_state_changed())
	EventBus.adventure_world_opened.connect(func(_w): _on_state_changed())


func _on_state_changed() -> void:
	if not Game.has_profile():
		return
	refresh()
	EventBus.quests_changed.emit()


func _region() -> String:
	return Game.state.world.region() if Game.has_profile() else "town"


func _on_minigame_finished(result: Dictionary) -> void:
	var mx := float(result.get("max", 0))
	var ratio := 0.0 if mx <= 0.0 else float(result.get("score", 0)) / mx
	on_event({"type": "minigame", "id": String(result.get("id", "")), "ratio": ratio})


func _on_profile_loaded() -> void:
	_stories.clear()
	if not Game.has_profile():
		return
	_quiet = true
	_sync_ch1()
	refresh()
	_quiet = false
	EventBus.quests_changed.emit()


## 1장(메인 미션) 진행을 깃발로 옮겨 적는다: 끝낸 미션마다 mission_done:<id>, 다 끝내면 ch1_done.
## 1장 기록(missions.main_done)은 그대로 두고 깃발만 더한다(T-E3-02). 예전 기록도 불러올 때 한 번 맞춘다.
## 깃발은 켜기만 하고 끄지 않는다.
func _sync_ch1() -> void:
	if not Game.has_profile():
		return
	var added := false
	for m in Content.main_missions():
		var f := MISSION_FLAG_PREFIX + String(m["id"])
		if Game.state.missions.is_main_done(String(m["id"])) and not Game.state.quests.flag(f):
			Game.state.quests.set_flag(f)
			added = true
	if not Game.state.quests.flag(CH1_FLAG) and Missions.current_main().is_empty() and not Content.main_missions().is_empty():
		Game.state.quests.set_flag(CH1_FLAG)
		added = true
	if added:
		Game.mark_dirty()
		refresh()


## 불러오는 중처럼 알림·이야기를 띄우지 않는 때. Projects도 같이 따른다.
func is_quiet() -> bool:
	return _quiet


func _toast(text: String, kind: String) -> void:
	if not _quiet:
		EventBus.toast.emit(text, kind)


# ================================================================ 읽기

func definition(quest_id: String) -> Dictionary:
	return Content.quest(quest_id)


func is_active(quest_id: String) -> bool:
	return Game.has_profile() and Game.state.quests.is_active(quest_id)


func is_done(quest_id: String) -> bool:
	return Game.has_profile() and Game.state.quests.is_done(quest_id)


## 진행 중인 퀘스트 id(콘텐츠 순서). 정의가 사라진 기록은 빼고 보여 준다(기록은 그대로 둔다).
func active_ids() -> Array:
	var out: Array = []
	if not Game.has_profile():
		return out
	for q in Content.quests():
		if Game.state.quests.is_active(String(q["id"])):
			out.append(String(q["id"]))
	return out


## 지금 받을 수 있는 퀘스트(이야기 퀘스트는 저절로 시작하므로 빼고). giver를 주면 그 주민 것만.
func available_ids(giver: String = "") -> Array:
	var out: Array = []
	if not Game.has_profile():
		return out
	var ctx := Game.state.quest_context()
	for q in Content.quests():
		var id := String(q["id"])
		if String(q.get("kind", "")) == "main" or is_active(id) or is_done(id):
			continue
		if giver != "" and String(q.get("giver", "")) != giver:
			continue
		if _giver_present(q) and QuestRules.can_start(q, ctx):
			out.append(id)
	return out


func done_count() -> int:
	return Game.state.quests.done_count() if Game.has_profile() else 0


func _giver_present(q: Dictionary) -> bool:
	var g := String(q.get("giver", ""))
	return g == "" or TownLife.npc_present(g)


## 화면용 진행 요약. 단계 문장은 지금 학년군의 band_alt로 만든다.
## {"id","title","kind","giver","giver_name","step_index","step_count","hint","goal","have","need","done"}
func summary(quest_id: String) -> Dictionary:
	var q := definition(quest_id)
	if q.is_empty() or not Game.has_profile():
		return {}
	var steps: Array = q.get("steps", [])
	var out := {"id": quest_id, "title": String(q.get("title", quest_id)), "kind": String(q.get("kind", "")),
		"giver": String(q.get("giver", "")), "giver_name": String(Content.npc(String(q.get("giver", ""))).get("name", "")),
		"step_count": steps.size(), "step_index": 0, "hint": "", "goal": "", "have": 0, "need": 0,
		"done": is_done(quest_id), "desc": String(q.get("desc", ""))}
	if out["done"]:
		out["step_index"] = steps.size()
		return out
	var p := Game.state.quests.progress(quest_id)
	var idx := QuestRules.step_index(q, String(p.get("step", ""))) if not p.is_empty() else 0
	if idx < 0:
		idx = 0
	out["step_index"] = idx
	if idx < steps.size():
		var step := QuestRules.resolve_step(steps[idx], Game.band())
		var cond: Dictionary = step.get("cond", {})
		out["hint"] = String(step.get("text", ""))
		out["goal"] = QuestText.goal(cond, names())
		var pr := QuestText.progress(cond, Game.state.quest_context(), p.get("counters", {}))
		out["have"] = int(pr[0])
		out["need"] = int(pr[1])
	return out


## QuestText가 쓰는 이름표.
func names() -> Dictionary:
	var n := {"topic": {}, "npc": {}, "facility": {}, "minigame": {}, "item": {}, "region": {"town": "마인드 타운", "adv_map": "모험 지도"},
		"project": {}, "adv_stage": {}, "adv_world": {}}
	for t in Content.all_topics():
		n["topic"][t["id"]] = t.get("name", t["id"])
	for npc in Content.npcs():
		n["npc"][npc["id"]] = npc.get("name", npc["id"])
	for f in Content.facilities():
		n["facility"][f["id"]] = f.get("name", f["id"])
	for m in Content.minigames():
		n["minigame"][m["id"]] = m.get("name", m["id"])
	for it in Content.items():
		n["item"][it["id"]] = it.get("name", it["id"])
	for st in Content.adv_stages():
		n["adv_stage"][st["id"]] = st.get("title", st["id"])
	for w in Content.adv_worlds():
		n["adv_world"][w["id"]] = w.get("title", w["id"])
	return n


## 화면 위 추적 칸에 보일 퀘스트. 고른 것이 없으면 이야기 퀘스트, 그다음 먼저 받은 퀘스트.
func tracked_id() -> String:
	if not Game.has_profile():
		return ""
	var t := Game.state.quests.tracked()
	if t != "" and is_active(t) and not definition(t).is_empty():
		return t
	var act := active_ids()
	for id in act:
		if String(definition(id).get("kind", "")) == "main":
			return id
	return act[0] if not act.is_empty() else ""


func set_tracked(quest_id: String) -> void:
	if not Game.has_profile() or (quest_id != "" and not is_active(quest_id)):
		return
	Game.state.quests.set_tracked(quest_id)
	Game.mark_dirty()
	EventBus.quests_changed.emit()


## 주민 머리 위 표시: "!" 받을 퀘스트, "?" 이 주민에게 말을 걸어야 하는 단계. 없으면 "".
func npc_mark(npc_id: String) -> String:
	if not Game.has_profile():
		return ""
	for id in active_ids():
		var s := summary(id)
		var q := definition(id)
		var step: Dictionary = QuestRules.resolve_step(q["steps"][int(s["step_index"])], Game.band()) \
			if int(s["step_index"]) < q["steps"].size() else {}
		if ConditionEval.types_used(step.get("cond", {})).has("talk") and _talks_to(step.get("cond", {}), npc_id):
			return "?"
	return "!" if not available_ids(npc_id).is_empty() else ""


static func _talks_to(cond: Dictionary, npc_id: String) -> bool:
	if String(cond.get("type", "")) == "talk":
		return String(cond.get("npc", "")) == npc_id
	for sub in cond.get("of", []):
		if typeof(sub) == TYPE_DICTIONARY and _talks_to(sub, npc_id):
			return true
	return false


# ================================================================ 시작·진행

## 퀘스트를 받는다(주민 대화·퀘스트 창의 "받기" 버튼). 시작 조건이 안 맞으면 false.
func accept(quest_id: String) -> bool:
	var q := definition(quest_id)
	if q.is_empty() or not Game.has_profile() or is_active(quest_id) or is_done(quest_id):
		return false
	if not QuestRules.can_start(q, Game.state.quest_context()) or not _giver_present(q):
		return false
	return _start(q)


## 행동 start_quest와 이야기 퀘스트 자동 시작이 쓴다. 시작 조건(requires)은 보지 않는다(이어지는 이야기라서).
func start(quest_id: String) -> bool:
	var q := definition(quest_id)
	if q.is_empty() or not Game.has_profile() or is_active(quest_id) or is_done(quest_id):
		return false
	return _start(q)


func _start(q: Dictionary) -> bool:
	var id := String(q["id"])
	var p := QuestRules.start(q)
	if p.is_empty():
		return false
	Game.state.quests.set_progress(id, p)
	if Game.state.quests.tracked() == "" or not is_active(Game.state.quests.tracked()):
		Game.state.quests.set_tracked(id)
	Game.mark_dirty()
	EventBus.quest_started.emit(id)
	_toast("새 퀘스트: %s" % q.get("title", id), "mission")
	_queue_story(q, "intro")
	EventBus.quests_changed.emit()
	# 이미 채운 조건(예: 별을 미리 모아 둠)이면 바로 넘어간다.
	refresh()
	return true


## 사건 없이 다시 판정한다(상태 조건, 학년군 변경, 불러오기).
func refresh() -> void:
	on_event({})


## 사건 하나를 진행 중인 모든 퀘스트에 반영한다. 보상이 다른 사건을 부르면 끝난 뒤 한 번 더 본다.
func on_event(event: Dictionary) -> void:
	if not Game.has_profile():
		return
	# 같은 사건을 프로젝트(E4)에도 넘긴다. 받는 쪽이 다시 들어오는 것을 스스로 막는다.
	EventBus.progress_event.emit(event)
	if _busy:
		_again = true
		return
	_busy = true
	var ev := event
	var guard := 0
	while guard < 8:
		guard += 1
		_again = false
		var changed := _auto_start_main()
		for id in Game.state.quests.active_ids():
			var q := definition(String(id))
			if q.is_empty():
				continue
			var before := Game.state.quests.progress(String(id))
			var r := QuestRules.on_event(q, before, ev, Game.state.quest_context())
			if r["progress"] != before or r["done"]:
				changed = true
			for step_id in r["advanced"]:
				EventBus.quest_step_done.emit(String(id), String(step_id))
			if r["done"]:
				_complete(q, r["actions"])
			elif r["progress"] != before:
				Game.state.quests.set_progress(String(id), r["progress"])
				Game.mark_dirty()
				if not r["advanced"].is_empty():
					_toast("퀘스트 진행: %s" % q.get("title", id), "mission")
		ev = {}
		if changed:
			EventBus.quests_changed.emit()
		# 바뀐 것이 있으면(보상으로 상태가 바뀌었을 수 있음) 사건 없이 한 번 더 본다.
		if not changed and not _again:
			break
	_busy = false


## 시작 조건이 맞은 이야기(main) 퀘스트를 저절로 시작한다.
func _auto_start_main() -> bool:
	var started := false
	var ctx := Game.state.quest_context()
	for q in Content.quests():
		var id := String(q["id"])
		if String(q.get("kind", "")) != "main" or is_active(id) or is_done(id):
			continue
		if QuestRules.can_start(q, ctx):
			Game.state.quests.set_progress(id, QuestRules.start(q))
			if Game.state.quests.tracked() == "" or not is_active(Game.state.quests.tracked()):
				Game.state.quests.set_tracked(id)
			Game.mark_dirty()
			EventBus.quest_started.emit(id)
			_toast("새 이야기: %s" % q.get("title", id), "mission")
			_queue_story(q, "intro")
			started = true
			ctx = Game.state.quest_context()
	return started


func _complete(q: Dictionary, actions: Array) -> void:
	var id := String(q["id"])
	Game.state.quests.mark_done(id, Time.get_datetime_string_from_system())
	Game.mark_dirty()
	_queue_story(q, "outro")
	for act in actions:
		apply_action(act)
	EventBus.quest_completed.emit(id)
	_toast("퀘스트 완료: %s" % q.get("title", id), "mission")
	if not _quiet:
		Game.save_now()


# ================================================================ 행동(보상)

## 행동 하나를 반영한다. 다른 서비스의 공개 함수만 부른다. 모르는 행동·없는 대상은 건너뛴다.
func apply_action(act: Dictionary) -> bool:
	if not QuestRules.validate_action(act).is_empty() or not Game.has_profile():
		return false
	match String(act["type"]):
		"set_flag":
			Game.state.quests.set_flag(String(act["name"]), bool(act.get("value", true)))
			Game.mark_dirty()
		"give_coins":
			Progression.grant_coins(int(act["amount"]))
		"give_exp":
			Progression.grant_exp(int(act["amount"]))
		"give_item":
			if Content.item(String(act["id"])).is_empty():
				return false
			Game.add_item(String(act["id"]), maxi(int(act.get("qty", 1)), 1))
			_toast("선물 받았어요: %s" % Content.item(String(act["id"])).get("name", ""), "info")
		"unlock_codex":
			return Game.unlock_codex(String(act["id"]))
		"unlock_region":
			Game.state.world.unlock(String(act["id"]))
			Game.mark_dirty()
		"unlock_building":
			Game.state.world.unlock_building(String(act["id"]))
			Game.mark_dirty()
		"add_td":
			TownLife.add_td_points(int(act["amount"]))
		"add_heart":
			TownLife.add_heart_points(String(act["npc"]), maxi(int(act.get("amount", 1)), 1))
		"start_quest":
			return start(String(act["id"]))
		"show_dialogue":
			_stories.append({"title": String(act.get("title", "")), "speaker": String(act.get("speaker", "")),
				"lines": Array(act["lines"]).duplicate()})
			EventBus.quest_story_ready.emit()
	return true


# ================================================================ 이야기 대사

func _queue_story(q: Dictionary, key: String) -> void:
	var lines: Array = q.get(key, [])
	if lines.is_empty() or _quiet:
		return
	_stories.append({"title": String(q.get("title", "")), "speaker": String(q.get("giver", "")), "lines": lines.duplicate()})
	EventBus.quest_story_ready.emit()


## 다른 서비스(Projects)가 이야기 대사를 쌓는다. {"title","speaker","lines"}
func queue_story(story: Dictionary) -> void:
	var lines: Array = story.get("lines", [])
	if lines.is_empty() or _quiet:
		return
	_stories.append({"title": String(story.get("title", "")), "speaker": String(story.get("speaker", "")),
		"lines": lines.duplicate()})
	EventBus.quest_story_ready.emit()


func has_story() -> bool:
	return not _stories.is_empty()


## 가장 먼저 쌓인 이야기 하나를 꺼낸다.
func take_story() -> Dictionary:
	return _stories.pop_front() if not _stories.is_empty() else {}
