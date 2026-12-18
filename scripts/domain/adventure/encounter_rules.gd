class_name EncounterRules
extends RefCounted
## 흐림이 만남 규칙 (T-A2-03, docs/adventure/01 §7.1·7.3).
## 맞히면 흐림이가 반짝이(친구)가 되고 빛 조각 3개를 떨어뜨린다.
## 틀리면 해설을 보고 "다시 도전"(같은 주제 새 문제, 두 번째부터 힌트가 열려 있음) 또는 "지나가기"(흐림이가 졸며 투명해짐).
## 큰 흐림이(문지기)는 지나가기가 없고, 막히지 않게 단계적으로 돕는다:
##   2번 틀리면 힌트가 열린 채로, 3번 틀리면 한 단계 쉬운 문제(level − 1), 그것도 틀리면 미미가 정답과 해설을 읽어 주고 문이 열린다.
## CP-11: 틀려도 하트·코인·빛 조각을 잃지 않는다. 이 규칙은 그런 값을 줄이는 결과를 내지 않는다.
## CP-12: 응답 시간을 받지 않는다(빨리 풀어도 더 얻지 않음).
## 순수 규칙이라 노드·자동 로드·파일을 쓰지 않는다.

const NORMAL := "normal"
const GATE := "gate"

## 상태
const ACTIVE := "active"     # 아직 만나지 않았거나 다시 도전 중
const FRIEND := "friend"     # 반짝이가 됨(맞힘, 또는 문지기가 도와서 열림)
const PASSED := "passed"     # 지나가기: 졸며 투명해짐(별 ③ 못 받음)

const SHARDS_PER_FRIEND := 3
const GATE_HINT_AFTER := 2     # 문지기: 이만큼 틀리면 다음 문제는 힌트가 열린 채로
const GATE_EASIER_AFTER := 3   # 이만큼 틀리면 한 단계 쉬운 문제
const GATE_OPEN_AFTER := 4     # 이만큼 틀리면(쉬운 문제도 틀림) 정답을 알려 주고 열린다


static func new_state(role: String) -> Dictionary:
	return {"role": GATE if role == GATE else NORMAL, "status": ACTIVE, "tries": 0, "wrong": 0, "helped": false}


## 이번에 낼 문제를 어떻게 낼지: 처음부터 열어 둘 힌트 수, 적응형 level에서 낮출 단계
static func plan(state: Dictionary) -> Dictionary:
	var tries := int(state.get("tries", 0))
	var wrong := int(state.get("wrong", 0))
	if String(state.get("role", NORMAL)) == GATE:
		return {"hints_open": 1 if wrong >= GATE_HINT_AFTER else 0, "level_drop": 1 if wrong >= GATE_EASIER_AFTER else 0}
	return {"hints_open": 1 if tries >= 1 else 0, "level_drop": 0}


## 답 하나를 반영한다. 돌려주는 값:
## {state, outcome: "friend"|"retry"|"helped_open", choices: ["retry"(, "pass")], shards, reveal,
##  hearts_lost: 0, coins_lost: 0, shards_lost: 0}
static func on_answer(state: Dictionary, correct: bool) -> Dictionary:
	var s := state.duplicate()
	s["tries"] = int(s.get("tries", 0)) + 1
	var out := {"state": s, "outcome": "retry", "choices": [], "shards": 0, "reveal": false,
		"hearts_lost": 0, "coins_lost": 0, "shards_lost": 0}
	if String(s.get("status", ACTIVE)) != ACTIVE:
		out["outcome"] = "done"
		return out
	if correct:
		s["status"] = FRIEND
		out["outcome"] = "friend"
		out["shards"] = SHARDS_PER_FRIEND
		return out
	s["wrong"] = int(s.get("wrong", 0)) + 1
	if String(s["role"]) == GATE:
		if int(s["wrong"]) >= GATE_OPEN_AFTER:
			s["status"] = FRIEND
			s["helped"] = true
			out["outcome"] = "helped_open"
			out["reveal"] = true
			out["shards"] = SHARDS_PER_FRIEND
		else:
			out["choices"] = ["retry"]
		return out
	out["choices"] = ["retry", "pass"]
	return out


## 지나가기. 문지기는 지나갈 수 없다(돌려주는 ok가 false).
static func on_pass(state: Dictionary) -> Dictionary:
	var s := state.duplicate()
	if String(s.get("role", NORMAL)) == GATE or String(s.get("status", ACTIVE)) != ACTIVE:
		return {"ok": false, "state": s}
	s["status"] = PASSED
	return {"ok": true, "state": s}


## 닿으면 문제가 나오는가
static func triggers(state: Dictionary) -> bool:
	return String(state.get("status", ACTIVE)) == ACTIVE


## 길을 막고 있는가(문지기가 아직 열리지 않음)
static func blocks(state: Dictionary) -> bool:
	return String(state.get("role", NORMAL)) == GATE and String(state.get("status", ACTIVE)) == ACTIVE


static func is_friend(state: Dictionary) -> bool:
	return String(state.get("status", ACTIVE)) == FRIEND
