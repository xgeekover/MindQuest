extends Node
## 지식 세계 탐험 (E7). 지역 열기(마을 발전 단계 조건)와 숨은 표식 찾기를 맡는다.
## - 지역 정의·표식 글은 knowledge_world 팩(regions.json)에 있고, 여기서는 규칙과 기록만 다룬다.
## - 표식은 돋보기(tool_magnifier)가 있어야 보인다. 찾아도 코인·경험치는 주지 않는다(경제 변화 없음).
## - 지역 학습소는 core가 아닌 시설이라 마을 등급·"모든 시설" 미션은 그대로다(ADR-008).

const MAGNIFIER := "tool_magnifier"

var _quiet := false


func _ready() -> void:
	EventBus.profile_loaded.connect(_on_profile_loaded)
	# 단계가 오른 알림("마을이 발전했어요") 뒤에 "새 탐험 지역" 알림이 오도록 한 박자 늦춘다.
	EventBus.td_level_up.connect(func(_l): check_unlocks.call_deferred())


func _on_profile_loaded() -> void:
	if not Game.has_profile():
		return
	_quiet = true
	check_unlocks()
	_quiet = false


## 조건을 채운 지역을 연다. 새로 연 지역 id 목록을 돌려준다.
func check_unlocks() -> Array:
	var opened: Array = []
	if not Game.has_profile():
		return opened
	var ctx := Game.state.quest_context()
	for r in Content.regions():
		var rid := String(r["id"])
		if Game.state.world.is_unlocked(rid):
			continue
		if ConditionEval.evaluate(r.get("unlock", {}), ctx, {}):
			Game.state.world.unlock(rid)
			opened.append(rid)
			Game.mark_dirty()
			EventBus.region_unlocked.emit(rid)
			if not _quiet:
				EventBus.toast.emit("새 탐험 지역이 열렸어요: %s! 마을 가장자리의 길 입구로 가 보세요." % r.get("name", rid), "level")
	return opened


func is_open(region_id: String) -> bool:
	return Game.has_profile() and Game.state.world.is_unlocked(region_id)


## 닫힌 지역 문을 눌렀을 때 보여 줄 안내. 열려 있으면 "".
func lock_reason(region_id: String) -> String:
	if is_open(region_id):
		return ""
	var r := Content.region(region_id)
	var cond: Dictionary = r.get("unlock", {})
	if String(cond.get("type", "")) == "td_level":
		return "%s 길은 마을 발전 %d단계가 되면 열려요. (지금 %d단계)" % [r.get("name", region_id), int(cond.get("n", 1)), TownLife.td_level() if Game.has_profile() else 0]
	return "%s 길은 아직 닫혀 있어요." % r.get("name", region_id)


func can_see_markers() -> bool:
	return Character.has_tool(MAGNIFIER)


func found_ids(region_id: String) -> Array:
	return Game.state.world.spots_found(region_id) if Game.has_profile() else []


func is_found(region_id: String, marker_id: String) -> bool:
	return found_ids(region_id).has(marker_id)


func marker_total(region_id: String) -> int:
	return Content.region(region_id).get("markers", []).size()


## 지역 표식 중 찾은 수(콘텐츠에 있는 표식만 센다. 나중에 지운 표식 기록은 세지 않는다).
func found_count(region_id: String) -> int:
	var n := 0
	var got := found_ids(region_id)
	for m in Content.region(region_id).get("markers", []):
		if got.has(String(m["id"])):
			n += 1
	return n


## 표식을 찾는다. 처음이면 기록하고 true. 돋보기가 없거나 모르는 표식이면 false.
func find(region_id: String, marker_id: String) -> bool:
	if not Game.has_profile() or not can_see_markers():
		return false
	if Content.region_marker(region_id, marker_id).is_empty():
		return false
	if not Game.state.world.mark_spot(region_id, marker_id):
		return false
	Game.mark_dirty()
	EventBus.marker_found.emit(region_id, marker_id)
	var n := found_count(region_id)
	var total := marker_total(region_id)
	var title := String(Content.region_marker(region_id, marker_id).get("title", ""))
	if n >= total:
		EventBus.toast.emit("%s의 숨은 표식을 모두 찾았어요! (%d / %d)" % [Content.region(region_id).get("name", ""), n, total], "codex")
	else:
		EventBus.toast.emit("탐험 카드: %s (%d / %d)" % [title, n, total], "codex")
	return true
