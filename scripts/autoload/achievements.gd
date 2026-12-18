extends Node
## 업적: content/achievements.json(과 팩의 achievements)의 조건을 통계/상태로 판정한다.

## items 업적이 세는 아이템 종류(R-13). 정의에 item_kinds가 없으면 1.x 다섯 종류만 센다.
## 새 종류(가구·도구 등)가 늘어도 예전 업적이 쉬워지지 않게 한다. 이미 받은 업적은 그대로 둔다.
const DEFAULT_ITEM_KINDS := ["decor", "hat", "outfit", "pet", "hair"]


func _ready() -> void:
	EventBus.stats_changed.connect(check_all)
	EventBus.leveled_up.connect(func(_l): check_all())
	EventBus.facility_stage_changed.connect(func(_f, _s): check_all())
	EventBus.codex_unlocked.connect(func(_c): check_all())
	EventBus.item_acquired.connect(func(_i): check_all())
	EventBus.profile_loaded.connect(check_all)
	EventBus.td_changed.connect(func(_p, _l): check_all())
	EventBus.hearts_changed.connect(func(_n, _h): check_all())
	EventBus.facility_upgraded.connect(func(_f, _l): check_all())
	EventBus.pet_grew.connect(func(_p, _s): check_all())


func progress(a: Dictionary) -> int:
	var kind := String(a.get("kind", "stat"))
	match kind:
		"stat":
			return Game.stat(String(a["stat"]))
		"level":
			return Game.level()
		"codex":
			return Game.state.learning.codex_count()
		"items":
			return item_count_of(a.get("item_kinds", DEFAULT_ITEM_KINDS))
		"facility_stage":
			return Progression.facility_stage(String(a["facility"]))
		"stage_sum":
			return Progression.stage_sum()
		"minigame_kinds":
			return Game.state.learning.minigame_count()
		"stars3":
			return Game.state.learning.topics_with_stars(3)
		"td_level":
			return TownLife.td_level()
		"max_hearts":
			return TownLife.max_hearts()
		"friends":
			return TownLife.residents_with_hearts(int(a.get("hearts", 3)))
		"upgrades":
			return TownLife.upgrade_steps()
		"pet_stage":
			return Character.max_pet_stage()
	return 0


## 가진 아이템 중 kinds에 드는 종류 수. 콘텐츠에 없는 id는 세지 않는다.
func item_count_of(kinds: Array) -> int:
	var n := 0
	for id in Game.state.inventory.item_ids():
		var it := Content.item(String(id))
		if not it.is_empty() and String(it.get("kind", "")) in kinds:
			n += 1
	return n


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
