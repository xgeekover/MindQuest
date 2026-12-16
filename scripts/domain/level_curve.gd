class_name LevelCurve
extends RefCounted
## EXP·레벨 규칙 (GDD §4). 순수 함수만 제공한다.

const MAX_LEVEL := 50


static func exp_to_next(level: int) -> int:
	if level >= MAX_LEVEL:
		return 0
	return 100 + 50 * (max(level, 1) - 1)


## 현재 레벨·EXP에 gained를 더한 결과. {level, exp, levels_gained}
static func apply_exp(level: int, cur_exp: int, gained: int) -> Dictionary:
	var lv: int = clampi(level, 1, MAX_LEVEL)
	var cur: int = max(cur_exp, 0) + max(gained, 0)
	var gained_levels := 0
	while lv < MAX_LEVEL and cur >= exp_to_next(lv):
		cur -= exp_to_next(lv)
		lv += 1
		gained_levels += 1
	if lv >= MAX_LEVEL:
		cur = 0
	return {"level": lv, "exp": cur, "levels_gained": gained_levels}


static func progress_ratio(level: int, cur_exp: int) -> float:
	var need := exp_to_next(level)
	if need <= 0:
		return 1.0
	return clampf(float(cur_exp) / float(need), 0.0, 1.0)
