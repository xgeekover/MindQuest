extends Node
## 살아있는 마을 (확장 E2): 마을 발전도(TD), 주민 친밀도, 주민 부탁, 시설 발전 4·5단계.
## 규칙은 Domain(TownDevRules · BondRules · RequestRules · ConditionEval · RewardRules)에,
## 저장은 Game.state.town(TownSlice)에 있다. 이 서비스는 사건을 받아 규칙을 부르고 시그널을 낸다.
## - 값은 오르기만 한다. 날짜가 지나도, 접속하지 않아도 줄지 않는다(ADR-013).
## - 날짜는 Missions.today() 한 곳에서만 읽는다(테스트는 Missions.day_override로 바꾼다).


func _ready() -> void:
	EventBus.profile_loaded.connect(_on_profile_loaded)
	EventBus.facility_stage_raised.connect(_on_stage_raised)
	EventBus.codex_unlocked.connect(func(_c): add_td("codex"))
	EventBus.session_finished.connect(_on_session_finished)
	EventBus.minigame_finished.connect(_on_minigame_finished)
	EventBus.creation_finished.connect(func(_a): add_td("creation"))
	EventBus.talk_to_npc.connect(on_talk)


func today() -> String:
	return Missions.today()


## 불러오는 동안에는 토스트를 띄우지 않는다(타이틀 화면에 쌓이지 않게). 대신 안내 한 줄을 남긴다.
var _quiet := false


func _on_profile_loaded() -> void:
	if not Game.has_profile():
		return
	_quiet = true
	seed_if_needed()
	ensure_requests()
	var opened := check_upgrades()
	_quiet = false
	if opened > 0 and not Game.read_only:
		Game.pending_notices.append("town_upgrades")


func _toast(text: String, kind: String) -> void:
	if not _quiet:
		EventBus.toast.emit(text, kind)


# ================================================================ 마을 발전도

func td_points() -> int:
	return Game.state.town.td_points() if Game.has_profile() else 0


func td_level() -> int:
	return TownDevRules.level_for(td_points())


func td_progress() -> Dictionary:
	return TownDevRules.progress(td_points())


## 2.0.0 이전 기록(또는 E2 이전 2.0.0 개발판 기록)에 첫 TD를 한 번 넣는다(04_SAVE_MIGRATION §4.3).
func seed_if_needed() -> bool:
	if not Game.has_profile() or Game.state.town.td_seeded():
		return false
	var pts := TownDevRules.initial_points(Progression.stage_sum(), Game.state.learning.codex_count(),
		Game.state.missions.achievement_count())
	Game.state.town.seed_td(pts)
	Game.mark_dirty()
	# 읽기 전용(더 새 버전) 기록은 저장되지 않으니 "자랐어요" 안내를 띄우지 않는다.
	if pts > 0 and not Game.read_only:
		Game.pending_notices.append("town_seeded")
	EventBus.td_changed.emit(td_points(), td_level())
	return true


## 활동 점수를 더한다. 단계가 오르면 알리고 시설 발전 조건을 다시 본다.
func add_td(source: String, times: int = 1) -> void:
	add_td_points(TownDevRules.points_for(source, times))


func add_td_points(n: int) -> void:
	if n <= 0 or not Game.has_profile():
		return
	var before := td_level()
	Game.state.town.add_td_points(n)
	Game.mark_dirty()
	var after := td_level()
	EventBus.td_changed.emit(td_points(), after)
	for lv in range(before + 1, after + 1):
		EventBus.td_level_up.emit(lv)
		_toast("마을이 발전했어요! 마을 발전도 %d단계" % lv, "level")
	if after > before:
		check_upgrades()
		ensure_requests()   # 새 주민이 이사 오면 다음 날부터 부탁 목록에 들어간다(오늘 목록은 그대로)


func _on_stage_raised(facility_id: String, from_stage: int, to_stage: int) -> void:
	if not Content.facility(facility_id).get("core", false):
		return
	add_td("facility_step", maxi(to_stage - maxi(from_stage, 0), 0))
	check_upgrades()


func _on_session_finished(summary: Dictionary) -> void:
	add_td("session")
	_count_event({"type": "study", "topic": String(summary.get("topic", "")), "correct": int(summary.get("correct", 0))})


func _on_minigame_finished(result: Dictionary) -> void:
	add_td("minigame")
	var mx := float(result.get("max", 0))
	var ratio := 0.0 if mx <= 0.0 else float(result.get("score", 0)) / mx
	_count_event({"type": "minigame", "id": String(result.get("id", "")), "ratio": ratio})


# ================================================================ 주민·친밀도

## 마을에 사는 NPC인가(새 주민은 마을 발전도 단계가 되어야 이사 온다).
func npc_present(npc_id: String) -> bool:
	var n := Content.npc(npc_id)
	if n.is_empty():
		return false
	return int(n.get("min_td", 1)) <= td_level()


func present_npcs() -> Array:
	var out: Array = []
	for n in Content.npcs():
		if npc_present(String(n["id"])):
			out.append(String(n["id"]))
	return out


func has_bond(npc_id: String) -> bool:
	return not Content.bond(npc_id).is_empty()


func hearts(npc_id: String) -> int:
	if not Game.has_profile():
		return 0
	return BondRules.hearts_for(Game.state.town.heart_points(npc_id))


func heart_points(npc_id: String) -> int:
	return Game.state.town.heart_points(npc_id) if Game.has_profile() else 0


func talked_today(npc_id: String) -> bool:
	return Game.has_profile() and Game.state.town.talk_day(npc_id) == today()


func add_heart_points(npc_id: String, n: int) -> void:
	if n <= 0 or not Game.has_profile() or not has_bond(npc_id):
		return
	var before := hearts(npc_id)
	Game.state.town.add_heart_points(npc_id, n)
	Game.mark_dirty()
	var after := hearts(npc_id)
	if after > before:
		EventBus.hearts_changed.emit(npc_id, after)
		_toast("%s 더 친해졌어요! 하트 %d개" % [Josa.wa(String(Content.npc(npc_id).get("name", ""))), after], "info")
		add_td("heart", after - before)


## 주민과 이야기하기: 하루 한 번 친밀도 +1, 전달 부탁 확인.
func on_talk(npc_id: String) -> void:
	if not Game.has_profile():
		return
	ensure_requests()
	if has_bond(npc_id):
		var gain := BondRules.talk_gain(talked_today(npc_id))
		Game.state.town.set_talk_day(npc_id, today())
		Game.mark_dirty()
		add_heart_points(npc_id, gain)
	_count_event({"type": "talk", "npc": npc_id})


## 대화 창에 보일 대사 후보. 친밀도 하트에 맞는 대사 묶음이 있으면 그것을, 없으면 기본 대사를 준다.
## 어느 줄을 보여 줄지는 화면이 고른다(규칙 판정에는 쓰지 않는다).
func dialogue_lines(npc_id: String, band: int) -> Array:
	var n := Content.npc(npc_id)
	var lines: Array = (n.get("lines", {}) as Dictionary).get(str(band), []).duplicate()
	# 마을의 핵심 시설이 모두 한 번 이상 복구되면 '불이 꺼졌어' 같은 처음 대사 대신 바뀐 대사를 쓴다(2.0.0).
	if n.has("lines_restored") and all_core_restored():
		var after: Array = (n["lines_restored"] as Dictionary).get(str(band), [])
		if not after.is_empty():
			lines = after.duplicate()
	var b := Content.bond(npc_id)
	if not b.is_empty():
		var hl: Dictionary = b.get("heart_lines", {})
		var key := BondRules.line_key(hl, hearts(npc_id))
		if key != "":
			var extra: Array = (hl[key] as Dictionary).get(str(band), [])
			if not extra.is_empty():
				return extra.duplicate()
	return lines


## 핵심 시설(1.x 여섯 곳)이 모두 1단계 이상 복구됐는가.
func all_core_restored() -> bool:
	if not Game.has_profile():
		return false
	for f in Content.core_facilities():
		if Progression.facility_stage(String(f["id"])) < 1:
			return false
	return true


# ================================================================ 주민 부탁

## 오늘의 부탁을 준비한다. 날짜가 바뀌었으면 새로 고른다(지난 부탁은 사라질 뿐 불이익 없음).
func ensure_requests() -> void:
	if not Game.has_profile():
		return
	var town := Game.state.town
	if town.requests_day() == today():
		return
	var picked := RequestRules.pick(today(), Content.requests(), Game.band(), td_level(), present_npcs())
	var ids: Array = []
	for t in picked:
		ids.append(String(t["id"]))
	town.reset_requests(today(), ids)
	Game.mark_dirty()
	EventBus.requests_changed.emit()


## 화면용 목록: [{id, template, npc, npc_name, kind, text, done, claimed, reward}]. 콘텐츠에서 사라진 부탁은 뺀다.
func request_list() -> Array:
	var out: Array = []
	if not Game.has_profile():
		return out
	var states := Game.state.town.request_states()
	var ids: Array = states.keys()
	ids.sort()
	for id in ids:
		var t := Content.request(String(id))
		if t.is_empty():
			continue
		var st: Dictionary = states[id]
		out.append({"id": String(id), "template": t, "npc": String(t["npc"]),
			"npc_name": String(Content.npc(String(t["npc"])).get("name", "")),
			"kind": String(t["kind"]), "text": request_text(t),
			"done": bool(st.get("done", false)), "claimed": bool(st.get("claimed", false)),
			"reward": RewardRules.request_reward(String(t["kind"]))})
	return out


func request_text(t: Dictionary) -> String:
	var text := String(t.get("text", ""))
	var cond := RequestRules.condition(t, Game.band())
	if String(cond.get("type", "")) == "study":
		text = text.replace("{topic}", String(Content.topic(String(cond.get("topic", ""))).get("name", "")))
	return text


func _count_event(event: Dictionary) -> void:
	if not Game.has_profile():
		return
	ensure_requests()
	var town := Game.state.town
	var states := town.request_states()
	var changed := false
	for id in states.keys():
		var st: Dictionary = states[id]
		if bool(st.get("done", false)):
			continue
		var t := Content.request(String(id))
		if t.is_empty():
			continue
		var cond := RequestRules.condition(t, Game.band())
		var counters := ConditionEval.count_event(cond, event, st.get("counters", {}))
		if counters != st.get("counters", {}):
			town.set_request_counters(String(id), counters)
			changed = true
		if ConditionEval.evaluate(cond, Game.state.quest_context(), counters):
			town.mark_request_done(String(id))
			changed = true
			_toast("%s의 부탁을 해결했어요! 미션 창이나 마을 게시판에서 보상을 받아요." % Content.npc(String(t["npc"])).get("name", ""), "mission")
	if changed:
		Game.mark_dirty()
		EventBus.requests_changed.emit()


## 해결한 부탁의 보상을 받는다. 성공하면 true.
func claim_request(req_id: String) -> bool:
	if not Game.has_profile():
		return false
	var states := Game.state.town.request_states()
	if not states.has(req_id):
		return false
	var st: Dictionary = states[req_id]
	if not bool(st.get("done", false)) or bool(st.get("claimed", false)):
		return false
	var t := Content.request(req_id)
	if t.is_empty():
		return false
	Game.state.town.mark_request_claimed(req_id)
	var r := RewardRules.request_reward(String(t["kind"]))
	Progression.grant_exp(int(r["exp"]))
	Progression.grant_coins(int(r["coins"]))
	Game.add_stat("requests")
	add_td("request")
	add_heart_points(String(t["npc"]), BondRules.REQUEST_POINTS)
	Game.mark_dirty()
	EventBus.requests_changed.emit()
	Game.save_now()
	return true


## 주민 머리 위 표시: "!" 오늘 부탁이 있음, "★" 해결해서 보상 대기, "" 없음.
func npc_request_mark(npc_id: String) -> String:
	var mark := ""
	for e in request_list():
		if e["npc"] != npc_id or e["claimed"]:
			continue
		if e["done"]:
			return "★"
		mark = "!"
	return mark


# ================================================================ 시설 발전 4·5

func upgrade_level(facility_id: String) -> int:
	return Game.state.town.upgrade_level(facility_id) if Game.has_profile() else 0


## 시설의 지금 단계(0~5). 0~3은 1.1.0 복구 단계, 4·5는 발전 단계.
func facility_level(facility_id: String) -> int:
	return maxi(Progression.facility_stage(facility_id), upgrade_level(facility_id))


## 다음 발전 단계 정의(없으면 {}).
func next_upgrade(facility_id: String) -> Dictionary:
	var cur := upgrade_level(facility_id)
	for u in Content.upgrades_for(facility_id):
		if int(u["stage"]) > cur:
			return u
	return {}


func upgrade_steps() -> int:
	var n := 0
	if not Game.has_profile():
		return n
	for fid in Game.state.town.upgrades().keys():
		n += maxi(int(Game.state.town.upgrades()[fid]) - 3, 0)
	return n


## 조건을 만족한 발전 단계를 순서대로 연다. 한 번 열린 단계는 닫히지 않는다. 새로 연 수를 돌려준다.
func check_upgrades() -> int:
	var opened := 0
	if not Game.has_profile():
		return opened
	var guard := 0
	var changed := true
	while changed and guard < 20:
		guard += 1
		changed = false
		for f in Content.core_facilities():
			var fid := String(f["id"])
			var u := next_upgrade(fid)
			if u.is_empty():
				continue
			if int(u["stage"]) != maxi(upgrade_level(fid), 3) + 1:
				continue
			if ConditionEval.evaluate(u.get("cond", {}), Game.state.quest_context()):
				Game.state.town.set_upgrade_level(fid, int(u["stage"]))
				Game.mark_dirty()
				EventBus.facility_upgraded.emit(fid, int(u["stage"]))
				_toast("%s 생겼어요!" % Josa.i(String(u.get("name", ""))), "level")
				add_td("upgrade")
				opened += 1
				changed = true
	return opened


# ================================================================ 화면용 요약

func residents_with_hearts(min_hearts: int) -> int:
	var n := 0
	for id in Content.bond_npcs():
		if hearts(id) >= min_hearts:
			n += 1
	return n


func max_hearts() -> int:
	var m := 0
	for id in Content.bond_npcs():
		m = maxi(m, hearts(id))
	return m


## 다음 마을 발전도 단계에서 생기는 것(마을 게시판·마을 정보에 보여 준다).
func level_features(level: int) -> Array:
	var out: Array = []
	var kinds := {}
	for p in Content.town_props():
		if int(p.get("min_td", 1)) == level:
			var m := String(p.get("model", ""))
			if not kinds.has(m):
				kinds[m] = 0
			kinds[m] += 1
	const NAMES := {"lamp": "가로등", "bench": "벤치", "flowerbed": "꽃밭", "flower_cart": "꽃수레",
		"fountain": "분수", "shop": "새 상점", "banners": "광장 깃발", "festival": "축제 불빛"}
	for m in kinds.keys():
		out.append(String(NAMES.get(m, m)))
	for n in Content.npcs():
		if int(n.get("min_td", 1)) == level:
			out.append("새 주민 %s" % n.get("name", ""))
	for u in Content.upgrades():
		var c: Dictionary = u.get("cond", {})
		for sub in c.get("of", []):
			if String(sub.get("type", "")) == "td_level" and int(sub.get("n", 0)) == level:
				if not out.has("배움터 발전 %d단계" % int(u["stage"])):
					out.append("배움터 발전 %d단계" % int(u["stage"]))
	return out
