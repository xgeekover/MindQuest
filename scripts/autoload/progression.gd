extends Node
## EXP·레벨·코인·별·시설 복구 단계·마을 등급. 규칙은 Domain(LevelCurve/StarRules/RewardRules)에 있다.


func grant_exp(amount: int) -> void:
	if amount <= 0 or not Game.has_profile():
		return
	var before := Game.level()
	var res := LevelCurve.apply_exp(before, Game.exp_points(), amount)
	Game.state.profile.set_level_exp(int(res["level"]), int(res["exp"]))
	Game.mark_dirty()
	EventBus.exp_gained.emit(amount)
	for lv in range(before + 1, int(res["level"]) + 1):
		grant_coins(RewardRules.levelup_coins(lv))
		EventBus.leveled_up.emit(lv)


func grant_coins(amount: int) -> void:
	if amount <= 0 or not Game.has_profile():
		return
	Game.state.profile.set_coins(Game.coins() + amount)
	Game.mark_dirty()
	EventBus.coins_changed.emit(Game.coins(), amount)


func spend_coins(amount: int) -> bool:
	if amount < 0 or Game.coins() < amount:
		return false
	Game.state.profile.set_coins(Game.coins() - amount)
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


## 단계 기준을 줄일 때 쓰는 최대 별 수. 마을에 서는 시설(core, 3.5.0 영어 회관, S3 다른 마을 배움터)만 줄이고,
## 탐험 지역 학습소는 원래 기준을 쓴다.
func stage_max_stars(facility_id: String, band: int = -1) -> int:
	var f := Content.facility(facility_id)
	var reg := String(f.get("region", "town"))
	if not bool(f.get("core", false)) and reg != "town" and Content.town_for_region(reg).is_empty():
		return StarRules.BASE_MAX_STARS
	return facility_max_stars(facility_id, band)


## 복구 단계는 한 번 오르면 내려가지 않는다(학년군을 바꿔도 마을은 그대로).
func facility_stage(facility_id: String) -> int:
	if not Game.has_profile():
		return 0
	return Game.state.learning.facility_stage(facility_id)


func refresh_facility(facility_id: String) -> void:
	var stage := StarRules.facility_stage(facility_star_sum(facility_id), stage_max_stars(facility_id))
	var stored := facility_stage(facility_id)
	if stage > stored:
		var before := town_grade()
		Game.state.learning.set_facility_stage(facility_id, stage)
		Game.mark_dirty()
		EventBus.facility_stage_changed.emit(facility_id, stage)
		EventBus.facility_stage_raised.emit(facility_id, stored, stage)
		var after := town_grade()
		if int(after["index"]) != int(before["index"]):
			EventBus.town_grade_changed.emit(after)


## 마을 등급은 core 시설(1.x 여섯 곳)만 센다. 확장 지역 시설이 늘어도 이미 깬 등급이 내려가지 않게(ADR-008).
func stage_sum() -> int:
	var s := 0
	for f in Content.core_facilities():
		s += facility_stage(f["id"])
	return s


func town_grade() -> Dictionary:
	return StarRules.town_grade(stage_sum())


## 상점 구매. 성공하면 빈 문자열, 실패하면 아이에게 보여 줄 안내 문구를 돌려준다.
## 결제 수단은 게임 안 코인뿐이다(현금 결제·확률형 상품 없음, ADR-005).
## 여러 개 가질 수 있는 물건(광장 장식·내 집 가구·바닥).
const STACKABLE_KINDS := ["decor", "furniture", "floor"]
## 상점에서 팔지 않는 종류(E6 탐험 도구: 퀘스트로만 받는다).
const NOT_FOR_SALE_KINDS := ["tool"]


## 배움 조건(requires)이 아직 안 되면 까닭 문구(desc), 되면 "".
func locked_reason(it: Dictionary) -> String:
	var reqs: Array = it.get("requires", [])
	if reqs.is_empty() or not Game.has_profile():
		return ""
	var ctx := Game.state.quest_context()
	for c in reqs:
		if not ConditionEval.evaluate(c, ctx, {}):
			return String(it.get("desc", "아직 살 수 없어요."))
	return ""


func buy_item(item_id: String, qty: int = 1) -> String:
	var it := Content.item(item_id)
	if it.is_empty():
		return "없는 물건이에요."
	if String(it.get("kind", "")) in NOT_FOR_SALE_KINDS:
		return "상점에서 팔지 않는 물건이에요. 퀘스트로 받을 수 있어요."
	if Game.level() < int(it.get("level", 1)):
		return "레벨 %d부터 살 수 있어요." % int(it.get("level", 1))
	var stack := String(it.get("kind", "")) in STACKABLE_KINDS
	if not stack and Game.has_item(item_id):
		return "이미 가지고 있어요."
	qty = clampi(qty, 1, 10) if stack else 1
	var why := locked_reason(it)
	if why != "":
		return why
	if not spend_coins(int(it.get("price", 0)) * qty):
		return "코인이 조금 모자라요. 공부하고 미션을 하면 모을 수 있어요!"
	Game.add_item(item_id, qty)
	Game.add_stat("purchases")
	Game.save_now()
	return ""
