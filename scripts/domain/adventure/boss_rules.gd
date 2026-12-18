class_name BossRules
extends RefCounted
## 보스 규칙 (T-A3-01·02·04, docs/adventure/01 §7.4). 보스는 안개 게이지를 두르고 있고,
## 특별 문제를 맞힐 때마다 게이지가 1칸씩 걷힌다. 다 걷히면 보스가 친구가 된다.
## 흐름: 피하기 구간(보스가 느린 안개 공을 던짐) → 보스가 지쳐 내려앉음 → 특별 문제 → 다시 피하기 …
##  - 맞히거나 틀리거나, 문제 하나가 끝나면 다음 피하기 구간이 온다. 도움 모드는 피하기 구간을 건너뛴다.
##  - 걷힌 칸은 절대 다시 차지 않는다. 틀려도 칸이 줄지 않을 뿐이다.
##  - 하트가 다 떨어지면 피하기 구간만 처음부터 다시 한다. 걷힌 칸은 그대로(OD-A05 A).
##  - 반드시 언젠가 이긴다: 같은 칸에서 2번 틀리면 다음 문제는 힌트가 열린 채로, 3번 틀리면 가장 쉬운 단계(2),
##    4번 틀리면 미미가 정답과 해설을 읽어 주고 그 칸이 걷힌다(문지기 흐림이와 같은 도움 사다리, A2).
##  - 마지막 칸은 "마지막 큰 문제": 순서·짝짓기·숫자 입력 유형을 고른다(있으면).
## 특별 문제(OD-A06 A): 이미 검수된 문제만, 난이도 2~3, 순서·짝짓기·숫자 입력을 먼저, 한 판 안에서 같은 문제 없음.
## CP-11 틀려도 하트·코인을 잃지 않는다. CP-12 시간 제한·응답 시간 입력이 없다.
## 순수 규칙이라 노드·자동 로드·파일을 쓰지 않는다.

const DODGE := "dodge"         # 피하기 구간
const QUESTION := "question"   # 특별 문제
const WON := "won"             # 이김(보스가 친구가 됨)

## 학년 묶음별 게이지 칸 수(1~2학년 = 1, 3~4학년 = 2, 5~6학년 = 3)
const GAUGE := {1: 5, 2: 6, 3: 7}
## 학년 묶음별 피하기 구간 걸음 수(60걸음 = 1초): 6·7·8초
const DODGE_STEPS := {1: 360, 2: 420, 3: 480}

const LEVEL_MIN := 2           # 특별 문제 난이도 범위
const LEVEL_MAX := 3
const HINT_AFTER := 2          # 같은 칸에서 이만큼 틀리면 다음 문제는 힌트가 열린 채로
const EASIER_AFTER := 3        # 이만큼 틀리면 가장 쉬운 단계(LEVEL_MIN)
const HELP_AFTER := 4          # 이만큼 틀리면 미미가 도와 그 칸이 걷힌다

## 특별 문제로 먼저 고르는 유형
const PREFERRED_TYPES := ["order", "match", "number"]


static func gauge_for(band: int) -> int:
	return int(GAUGE.get(clampi(band, 1, 3), 5))


static func dodge_steps(band: int) -> int:
	return int(DODGE_STEPS.get(clampi(band, 1, 3), 360))


## 새 보스 싸움. 도움 모드면 피하기 없이 바로 문제부터.
static func new_state(band: int, assist: bool = false) -> Dictionary:
	return {"band": clampi(band, 1, 3), "assist": assist, "total": gauge_for(band), "cleared": 0,
		"phase": QUESTION if assist else DODGE, "round": 1, "wrong_on_cell": 0, "wrong_total": 0,
		"right": 0, "helped": 0, "dodge_restarts": 0, "last_type": ""}


static func remaining(state: Dictionary) -> int:
	return maxi(0, int(state["total"]) - int(state["cleared"]))


## 지금 낼 문제가 마지막 큰 문제인가(남은 칸이 1칸)
static func is_final(state: Dictionary) -> bool:
	return remaining(state) == 1


static func is_won(state: Dictionary) -> bool:
	return String(state.get("phase", "")) == WON


## 이번 특별 문제를 어떻게 낼지. base_level은 그 주제의 적응형 단계.
## {level(2~3), hints_open, final, easier}
static func plan(state: Dictionary, base_level: int) -> Dictionary:
	var w := int(state.get("wrong_on_cell", 0))
	var level := clampi(base_level, LEVEL_MIN, LEVEL_MAX)
	var easier := false
	if w >= EASIER_AFTER and level > LEVEL_MIN:
		level = LEVEL_MIN
		easier = true
	return {"level": level, "hints_open": 1 if w >= HINT_AFTER else 0, "final": is_final(state), "easier": easier}


## 피하기 구간이 끝남(시간이 다 됨) → 보스가 내려앉고 문제
static func on_dodge_done(state: Dictionary) -> Dictionary:
	var s := state.duplicate()
	if String(s["phase"]) == DODGE:
		s["phase"] = QUESTION
	return s


## 피하기 구간에서 하트가 다 떨어짐 → 피하기 구간만 처음부터. 걷힌 칸은 그대로(OD-A05 A).
static func on_hearts_out(state: Dictionary) -> Dictionary:
	var s := state.duplicate()
	if String(s["phase"]) == DODGE:
		s["dodge_restarts"] = int(s["dodge_restarts"]) + 1
	return s


## 특별 문제의 답 하나를 반영한다. 응답 시간은 받지 않는다(CP-12).
## 돌려주는 값 {state, outcome: "cleared"|"retry"|"helped"|"won", reveal, cleared_now, hearts_lost: 0, coins_lost: 0}
## outcome "won"은 마지막 칸이 걷혀 이긴 경우(맞혀서든 미미 도움이든). helped는 reveal(정답 읽어 줌)과 함께 온다.
static func on_answer(state: Dictionary, correct: bool, qtype: String = "") -> Dictionary:
	var s := state.duplicate()
	var out := {"state": s, "outcome": "retry", "reveal": false, "cleared_now": 0, "hearts_lost": 0, "coins_lost": 0}
	if String(s["phase"]) != QUESTION:
		out["outcome"] = "ignored"
		return out
	s["last_type"] = qtype
	var clear := false
	if correct:
		s["right"] = int(s["right"]) + 1
		clear = true
		out["outcome"] = "cleared"
	else:
		s["wrong_on_cell"] = int(s["wrong_on_cell"]) + 1
		s["wrong_total"] = int(s["wrong_total"]) + 1
		if int(s["wrong_on_cell"]) >= HELP_AFTER:
			s["helped"] = int(s["helped"]) + 1
			clear = true
			out["outcome"] = "helped"
			out["reveal"] = true
	if clear:
		s["cleared"] = mini(int(s["total"]), int(s["cleared"]) + 1)
		s["wrong_on_cell"] = 0
		out["cleared_now"] = 1
	if int(s["cleared"]) >= int(s["total"]):
		s["phase"] = WON
		if out["outcome"] == "cleared":
			out["outcome"] = "won"
		elif out["outcome"] == "helped":
			out["outcome"] = "won"
		return out
	# 다음 차례: 피하기 구간(도움 모드는 바로 다음 문제)
	s["round"] = int(s["round"]) + 1
	s["phase"] = QUESTION if bool(s["assist"]) else DODGE
	return out


## 특별 문제 후보 고르기(T-A3-02). candidates는 서로 다른 문제들(이미 이번 판에서 낸 것은 빠져 있음).
## 점수: 난이도 2~3이면 +4, 먼저 고르는 유형이면 +2(마지막 큰 문제는 +10), 바로 앞 문제와 같은 유형이면 −3(유형 섞기).
## 같은 점수면 앞의 것(후보는 이미 무작위 순서). 돌려주는 값은 고른 문제, 없으면 {}.
static func pick(candidates: Array, final: bool, last_type: String = "") -> Dictionary:
	var best: Dictionary = {}
	var best_score := -1000
	for q in candidates:
		if typeof(q) != TYPE_DICTIONARY or q.is_empty():
			continue
		var sc := score(q, final, last_type)
		if sc > best_score:
			best_score = sc
			best = q
	return best


static func score(q: Dictionary, final: bool, last_type: String = "") -> int:
	var t := String(q.get("type", ""))
	var d := int(q.get("difficulty", 1))
	var sc := 0
	if d >= LEVEL_MIN and d <= LEVEL_MAX:
		sc += 4
	if t in PREFERRED_TYPES:
		sc += 10 if final else 2
	if not final and last_type != "" and t == last_type:
		sc -= 3
	return sc
