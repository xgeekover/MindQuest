class_name AdaptiveRules
extends RefCounted
## 규칙 기반 적응형 난이도 (ADR-004). 주제 단위 상태를 받아 새 상태를 돌려준다.

const MIN_LEVEL := 1
const MAX_LEVEL := 3
const QUEUE_MAX := 6
const PROMOTE_WINDOW := 5
const PROMOTE_NEED := 4
const DEMOTE_WINDOW := 4
const DEMOTE_MAX_CORRECT := 1
const HINT_SUGGEST_STREAK := 2


static func new_state() -> Dictionary:
	return {"level": 1, "recent": [], "wrong_streak": 0}


## state를 복사해 결과를 반영한다. 반환 dict에는 이벤트 플래그가 함께 들어 있다.
## {state, promoted, demoted, suggest_hint}
static func update(state: Dictionary, correct: bool) -> Dictionary:
	var s: Dictionary = state.duplicate(true)
	if not s.has("level"):
		s["level"] = 1
	if not s.has("recent"):
		s["recent"] = []
	if not s.has("wrong_streak"):
		s["wrong_streak"] = 0
	var recent: Array = s["recent"]
	recent.append(1 if correct else 0)
	while recent.size() > QUEUE_MAX:
		recent.pop_front()
	s["wrong_streak"] = 0 if correct else int(s["wrong_streak"]) + 1

	var promoted := false
	var demoted := false
	var lv: int = int(s["level"])
	if recent.size() >= PROMOTE_WINDOW and _sum_last(recent, PROMOTE_WINDOW) >= PROMOTE_NEED and lv < MAX_LEVEL:
		lv += 1
		promoted = true
		recent.clear()
	elif recent.size() >= DEMOTE_WINDOW and _sum_last(recent, DEMOTE_WINDOW) <= DEMOTE_MAX_CORRECT and lv > MIN_LEVEL:
		lv -= 1
		demoted = true
		recent.clear()
	s["level"] = lv
	s["recent"] = recent
	return {
		"state": s,
		"promoted": promoted,
		"demoted": demoted,
		"suggest_hint": int(s["wrong_streak"]) >= HINT_SUGGEST_STREAK,
	}


static func _sum_last(arr: Array, n: int) -> int:
	var total := 0
	var start: int = max(arr.size() - n, 0)
	for i in range(start, arr.size()):
		total += int(arr[i])
	return total
