extends Node
## EXP·레벨·코인·별·시설 복구 단계·마을 등급. 규칙은 Domain(LevelCurve/StarRules/RewardRules)에 있다.


func grant_exp(amount: int) -> void:
	if amount <= 0 or not Game.has_profile():
		return
	var p: Dictionary = Game.data["profile"]
	var res := LevelCurve.apply_exp(int(p["level"]), int(p["exp"]), amount)
	p["exp"] = res["exp"]
	var before := int(p["level"])
	p["level"] = res["level"]
	Game.mark_dirty()
	EventBus.exp_gained.emit(amount)
	for lv in range(before + 1, int(res["level"]) + 1):
		grant_coins(RewardRules.levelup_coins(lv))
		EventBus.leveled_up.emit(lv)


func grant_coins(amount: int) -> void:
	if amount <= 0 or not Game.has_profile():
		return
	Game.data["profile"]["coins"] = Game.coins() + amount
	Game.mark_dirty()
	EventBus.coins_changed.emit(Game.coins(), amount)


func spend_coins(amount: int) -> bool:
	if amount < 0 or Game.coins() < amount:
		return false
	Game.data["profile"]["coins"] = Game.coins() - amount
	Game.mark_dirty()
	EventBus.coins_changed.emit(Game.coins(), -amount)
	return true


## 주제 별 재계산. 별이 처음 1개가 되면 도감 카드를 해금한다.
func refresh_topic(topic_id: String) -> int:
	var prog := Game.topic_progress(topic_id)
	var old := int(prog.get("stars", 0))
	var stars := StarRules.stars_for(prog)
	if stars != old:
		prog["stars"] = stars
		Game.mark_dirty()
		EventBus.topic_star_changed.emit(topic_id, stars)
	if stars >= 1:
		var cx := Content.codex_for_topic(topic_id)
		if not cx.is_empty():
			Game.unlock_codex(String(cx["id"]))
	var t := Content.topic(topic_id)
	if not t.is_empty():
		refresh_facility(String(t["facility"]))
	return stars


func facility_star_sum(facility_id: String, band: int = -1) -> int:
	var b := band if band > 0 else Game.band()
	var total := 0
	for t in Content.topics_for(facility_id, b):
		if Game.has_topic_progress(t["id"]):
			total += int(Game.topic_progress(t["id"]).get("stars", 0))
	return total


func facility_max_stars(facility_id: String, band: int = -1) -> int:
	var b := band if band > 0 else Game.band()
	return Content.topics_for(facility_id, b).size() * 3


## 복구 단계는 한 번 오르면 내려가지 않는다(학년군을 바꿔도 마을은 그대로).
func facility_stage(facility_id: String) -> int:
	return int(Game.data.get("facility_stage", {}).get(facility_id, 0))


func refresh_facility(facility_id: String) -> void:
	var stage := StarRules.facility_stage(facility_star_sum(facility_id))
	var stored := facility_stage(facility_id)
	if stage > stored:
		var before := town_grade()
		Game.data["facility_stage"][facility_id] = stage
		Game.mark_dirty()
		EventBus.facility_stage_changed.emit(facility_id, stage)
		var after := town_grade()
		if int(after["index"]) != int(before["index"]):
			EventBus.town_grade_changed.emit(after)


func stage_sum() -> int:
	var s := 0
	for f in Content.facilities():
		s += facility_stage(f["id"])
	return s


func town_grade() -> Dictionary:
	return StarRules.town_grade(stage_sum())


## 상점 구매. 성공하면 빈 문자열, 실패하면 아이에게 보여 줄 안내 문구를 돌려준다.
## 결제 수단은 게임 안 코인뿐이다(현금 결제·확률형 상품 없음, ADR-005).
func buy_item(item_id: String) -> String:
	var it := Content.item(item_id)
	if it.is_empty():
		return "없는 물건이에요."
	if Game.level() < int(it.get("level", 1)):
		return "레벨 %d부터 살 수 있어요." % int(it.get("level", 1))
	if String(it.get("kind", "")) != "decor" and Game.has_item(item_id):
		return "이미 가지고 있어요."
	if not spend_coins(int(it.get("price", 0))):
		return "코인이 조금 모자라요. 공부하고 미션을 하면 모을 수 있어요!"
	Game.add_item(item_id)
	Game.add_stat("purchases")
	Game.save_now()
	return ""
