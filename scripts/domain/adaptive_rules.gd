class_name AdaptiveRules
extends RefCounted
## 규칙 기반 적응형 난이도 (ADR-004, Q2에서 ADR-025 §4로 고침). 주제 단위 상태를 받아 새 상태를 돌려준다.
## recent: 모든 정답 1(내리기에 씀). recent_nh: 힌트·도움 없이 맞힌 것만 1(오르기에 씀).
## 힌트를 권한 뒤 힌트로 맞힌 아이가 내려가지 않고, 힌트로만 맞히는 아이는 오르지 않는다.

const MIN_LEVEL := 1
const MAX_LEVEL := 3
const QUEUE_MAX := 6
## Q2(ADR-025 §4): 오르기는 힌트 없이 최근 6개 중 5개. 시뮬레이션으로 맞춤(찍기가 2단계 이상에 머무는 비율을 낮춤).
const PROMOTE_WINDOW := 6
const PROMOTE_NEED := 5
const DEMOTE_WINDOW := 5
const DEMOTE_MAX_CORRECT := 1
const HINT_SUGGEST_STREAK := 2


static func new_state() -> Dictionary:
	return {"level": 1, "recent": [], "recent_nh": [], "wrong_streak": 0}


## state를 복사해 결과를 반영한다. 반환 dict에는 이벤트 플래그가 함께 들어 있다.
## {state, promoted, demoted, suggest_hint}
static func update(state: Dictionary, correct: bool, assisted: bool = false) -> Dictionary:
	var s: Dictionary = state.duplicate(true)
	if not s.has("level"):
		s["level"] = 1
	if not s.has("recent"):
		s["recent"] = []
	if not s.has("wrong_streak"):
		s["wrong_streak"] = 0
	if typeof(s.get("recent_nh")) != TYPE_ARRAY:
		s["recent_nh"] = []
	var recent: Array = s["recent"]
	recent.append(1 if correct else 0)
	while recent.size() > QUEUE_MAX:
		recent.pop_front()
	var nh: Array = s["recent_nh"]
	nh.append(1 if (correct and not assisted) else 0)
	while nh.size() > QUEUE_MAX:
		nh.pop_front()
	s["wrong_streak"] = 0 if correct else int(s["wrong_streak"]) + 1

	var promoted := false
	var demoted := false
	var lv: int = int(s["level"])
	if nh.size() >= PROMOTE_WINDOW and _sum_last(nh, PROMOTE_WINDOW) >= PROMOTE_NEED and lv < MAX_LEVEL:
		lv += 1
		promoted = true
		recent.clear()
		nh.clear()
	elif recent.size() >= DEMOTE_WINDOW and _sum_last(recent, DEMOTE_WINDOW) <= DEMOTE_MAX_CORRECT and lv > MIN_LEVEL:
		lv -= 1
		demoted = true
		recent.clear()
		nh.clear()
	s["level"] = lv
	s["recent"] = recent
	s["recent_nh"] = nh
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
