class_name RewardRules
extends RefCounted
## 보상 규칙 (GDD §4). 오답은 0이며 절대 음수를 반환하지 않는다.


static func answer_exp(difficulty: int, hints_used: int, correct: bool) -> int:
	if not correct:
		return 0
	var base: int = 10 * clampi(difficulty, 1, 3)
	if hints_used > 0:
		return max(base / 2, 3)
	return base


static func answer_coins(correct: bool, hints_used: int) -> int:
	if not correct:
		return 0
	return 3 if hints_used > 0 else 5


static func session_bonus(correct_count: int, total: int) -> Dictionary:
	var bonus_exp: int = 20 + 5 * max(correct_count, 0)
	var coins := 10
	var perfect := total > 0 and correct_count >= total
	if perfect:
		coins += 10
	return {"exp": bonus_exp, "coins": coins, "perfect": perfect}


## score_ratio 0~1 → 미니게임 보상 (참여만 해도 최소 보상)
static func minigame_reward(score_ratio: float) -> Dictionary:
	var r := clampf(score_ratio, 0.0, 1.0)
	return {"exp": 10 + int(round(50.0 * r)), "coins": 4 + int(round(16.0 * r))}


static func levelup_coins(new_level: int) -> int:
	return 20 + 5 * new_level


## 창작 활동(채점 없음) 참여 보상
static func creation_reward() -> Dictionary:
	return {"exp": 25, "coins": 10}


## 주민 부탁 보상(고정값, ADR-014). 부탁 안에 든 학습·놀이 보상보다 작게 둔다:
## 학습 세션 1번은 보통 코인 25~40(정답 코인 + 세션 보너스), 미니게임은 4~20이다.
const REQUEST_REWARDS := {
	"study": {"exp": 20, "coins": 12},
	"minigame": {"exp": 15, "coins": 8},
	"talk": {"exp": 10, "coins": 6},
}


static func request_reward(kind: String) -> Dictionary:
	return REQUEST_REWARDS.get(kind, {"exp": 0, "coins": 0}).duplicate()
