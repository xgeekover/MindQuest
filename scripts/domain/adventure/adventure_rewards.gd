class_name AdventureRewards
extends RefCounted
## 모험 보상 상수 (T-A4-05, docs/adventure/02 §7, ADV-07). 콘텐츠(json)에는 보상 수치를 두지 않는다.
## OD-A10 A(Joon "기본안대로 A4 시작", 2026-12-18): 스테이지는 처음 깰 때만 코인 10, 다시 깨면 코인 0.
## 별에는 코인을 주지 않는다(별은 기록일 뿐). 확률·연속 접속 보상 없음(CP-03·05).
## 문제마다 받는 경험치·코인은 학습 세션과 같은 규칙(Learning.submit_one)으로 따로 들어온다.

const STAGE_FIRST_EXP := 30
const STAGE_FIRST_COINS := 10
const STAGE_REPEAT_EXP := 10
const STAGE_REPEAT_COINS := 0
const BOSS_FIRST_EXP := 60
const BOSS_FIRST_COINS := 20
const BOSS_REPEAT_EXP := 10
const BOSS_REPEAT_COINS := 0


## 스테이지를 깼을 때 보상 {exp, coins}
static func stage(first: bool) -> Dictionary:
	return {"exp": STAGE_FIRST_EXP if first else STAGE_REPEAT_EXP, "coins": STAGE_FIRST_COINS if first else STAGE_REPEAT_COINS}


## 보스와 친구가 됐을 때 보상 {exp, coins}. 처음이면 도구·도감 카드는 서비스가 따로 준다.
static func boss(first: bool) -> Dictionary:
	return {"exp": BOSS_FIRST_EXP if first else BOSS_REPEAT_EXP, "coins": BOSS_FIRST_COINS if first else BOSS_REPEAT_COINS}
