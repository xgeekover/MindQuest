extends Node
## 업적: content/achievements.json의 조건을 통계/상태로 판정한다.


func _ready() -> void:
	EventBus.stats_changed.connect(check_all)
	EventBus.leveled_up.connect(func(_l): check_all())
	EventBus.facility_stage_changed.connect(func(_f, _s): check_all())
	EventBus.codex_unlocked.connect(func(_c): check_all())
	EventBus.item_acquired.connect(func(_i): check_all())
	EventBus.profile_loaded.connect(check_all)


func progress(a: Dictionary) -> int:
	var kind := String(a.get("kind", "stat"))
	match kind:
		"stat":
			return Game.stat(String(a["stat"]))
		"level":
			return Game.level()
		"codex":
			return Game.data["codex"].size()
		"items":
			return Game.data["inventory"].size()
		"facility_stage":
			return Progression.facility_stage(String(a["facility"]))
		"stage_sum":
			return Progression.stage_sum()
		"minigame_kinds":
			return Game.data["minigames"].size()
		"stars3":
			var n := 0
			for k in Game.data["topics"].keys():
				if int(Game.data["topics"][k].get("stars", 0)) >= 3:
					n += 1
			return n
	return 0


func check_all() -> void:
	if not Game.has_profile():
		return
	for a in Content.achievements():
		var id := String(a["id"])
		if Game.has_achievement(id):
			continue
		if progress(a) >= int(a["goal"]):
			Game.record_achievement(id)
			Progression.grant_coins(int(a.get("coins", 20)))
			EventBus.achievement_unlocked.emit(id)
			EventBus.toast.emit("업적 달성: %s" % a["name"], "achievement")
