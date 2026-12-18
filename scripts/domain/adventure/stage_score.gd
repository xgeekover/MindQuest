class_name StageScore
extends RefCounted
## 스테이지 별 3개 (T-A2-07, docs/adventure/01 §8). 시설 별과 따로 센다.
## ① 큰 등불 켜기 ② 빛 조각 80% 이상 ③ 흐림이를 모두 반짝이로("지나가기"를 쓰면 못 받음, 다시 도전 횟수는 상관없음).
## 처음 정답률·걸린 시간은 쓰지 않는다(CP-12). 순수 규칙.

const SHARD_RATE_NUM := 4   # 80% = 4/5 (정수로 비교해 소수 오차가 없게)
const SHARD_RATE_DEN := 5


static func compute(goal_lit: bool, shards_got: int, shards_total: int, enemy_states: Array) -> Dictionary:
	var shards_ok := shards_total <= 0 or shards_got * SHARD_RATE_DEN >= shards_total * SHARD_RATE_NUM
	var friends := 0
	for s in enemy_states:
		if EncounterRules.is_friend(s):
			friends += 1
	var friends_ok := friends == enemy_states.size()
	var stars := int(goal_lit) + int(goal_lit and shards_ok) + int(goal_lit and friends_ok)
	return {"stars": stars, "goal": goal_lit, "shards": shards_ok, "friends": friends_ok,
		"shards_got": shards_got, "shards_total": shards_total, "shards_need": need(shards_total),
		"friends_got": friends, "friends_total": enemy_states.size()}


## 별 ②에 필요한 빛 조각 수
static func need(shards_total: int) -> int:
	return ceili(float(shards_total * SHARD_RATE_NUM) / float(SHARD_RATE_DEN))
