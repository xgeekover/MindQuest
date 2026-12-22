extends Node
## 메인 미션(스토리)과 오늘의 미션.
## 오늘의 미션은 날짜 시작 시점의 통계 스냅숏과 현재 통계의 차이로 진행도를 계산한다.

const DAILY_COUNT := 3

var day_override := ""   # 테스트용


func _ready() -> void:
	EventBus.profile_loaded.connect(_on_profile_loaded)
	EventBus.stats_changed.connect(_on_change)
	EventBus.facility_stage_changed.connect(func(_f, _s): _on_change())
	EventBus.codex_unlocked.connect(func(_c): _on_change())


func today() -> String:
	return day_override if day_override != "" else DailyMissions.today()


func _on_profile_loaded() -> void:
	ensure_daily()
	_on_change()


func ensure_daily() -> void:
	if not Game.has_profile():
		return
	var ms := Game.state.missions
	if ms.daily_day() == today() and not ms.daily().is_empty():
		return
	# Q5: 복습이 있는 날에만 나오는 미션(when_review)은 뽑기에서 빼고, 복습할 문항이 있으면 하나 더 붙인다.
	var pool: Array = Content.daily_pool().filter(func(m): return not bool(m.get("when_review", false)))
	var picked := DailyMissions.pick(today(), pool, DAILY_COUNT)
	if Learning.due_today_count() > 0:
		for m in Content.daily_pool():
			if bool(m.get("when_review", false)):
				picked.append(m)
	var daily := {}
	for mission in picked:
		daily[mission["id"]] = {"base": _metric(mission), "claimed": false}
	ms.reset_daily(today(), daily)
	Game.mark_dirty()


func _metric(mission: Dictionary) -> int:
	var key := String(mission.get("stat", ""))
	if key == "codex":
		return Game.state.learning.codex_count()
	return Game.stat(key)


func daily_list() -> Array:
	var out: Array = []
	if not Game.has_profile():
		return out
	var daily: Dictionary = Game.state.missions.daily()
	for mission in Content.daily_pool():
		if daily.has(mission["id"]):
			var st: Dictionary = daily[mission["id"]]
			var count: int = min(_metric(mission) - int(st["base"]), int(mission["goal"]))
			out.append({"mission": mission, "count": max(count, 0), "goal": int(mission["goal"]), "claimed": bool(st["claimed"])})
	return out


func claim_daily(mission_id: String) -> bool:
	for entry in daily_list():
		if entry["mission"]["id"] == mission_id and not entry["claimed"] and entry["count"] >= entry["goal"]:
			Game.state.missions.mark_daily_claimed(mission_id)
			Progression.grant_exp(int(entry["mission"].get("exp", 30)))
			Progression.grant_coins(int(entry["mission"].get("coins", 20)))
			Game.mark_dirty()
			EventBus.mission_completed.emit(mission_id)
			EventBus.mission_updated.emit()
			return true
	return false


## 메인 미션은 순서대로 진행한다. 진행은 끝낸 미션 id 목록(main_done)으로 저장하고(ADR-008),
## 화면에 쓰는 "몇 번째인가"는 콘텐츠 순서에서 처음으로 끝나지 않은 미션의 위치로 계산한다.
func main_index() -> int:
	if not Game.has_profile():
		return 0
	var mains := Content.main_missions()
	for i in mains.size():
		if not Game.state.missions.is_main_done(String(mains[i]["id"])):
			return i
	return mains.size()


func current_main() -> Dictionary:
	var mains := Content.main_missions()
	var i := main_index()
	return mains[i] if i < mains.size() else {}


func is_main_done(mission: Dictionary) -> bool:
	var c: Dictionary = mission.get("check", {})
	match String(c.get("type", "")):
		"tutorial":
			return bool(Game.profile().get("tutorial_done", false))
		"facility_stage":
			return Progression.facility_stage(String(c["facility"])) >= int(c.get("stage", 1))
		"all_stage":
			for f in Content.core_facilities():
				if Progression.facility_stage(f["id"]) < int(c.get("stage", 1)):
					return false
			return true
		"town_grade":
			return int(Progression.town_grade()["index"]) >= int(c.get("index", 1))
		"stat":
			return Game.stat(String(c["stat"])) >= int(c.get("goal", 1))
	return false


## 메인 미션 완료를 확인하고 연속으로 진행한다.
func _on_change() -> void:
	if not Game.has_profile():
		return
	var advanced := false
	var guard := 0
	while guard < 20:
		guard += 1
		var m := current_main()
		if m.is_empty() or not is_main_done(m):
			break
		Game.state.missions.mark_main_done(String(m["id"]))
		Progression.grant_exp(int(m.get("exp", 50)))
		Progression.grant_coins(int(m.get("coins", 30)))
		Game.mark_dirty()
		EventBus.mission_completed.emit(String(m["id"]))
		EventBus.toast.emit("미션 완료: %s" % m["title"], "mission")
		advanced = true
	EventBus.mission_updated.emit()
	if advanced:
		Game.save_now()
