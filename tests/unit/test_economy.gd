extends "res://tests/test_case.gd"
## tools/economy_sim.py가 옮겨 적은 보상식·점수표가 실제 규칙과 같은지 본다(T-E2-01).
## 다르면 시뮬레이터를 고치고 `python3 tools/economy_sim.py --write`로 fixture와 E2_ECONOMY.md를 다시 만든다.

const FX := "res://tests/fixtures/economy_e2.json"
var fx: Dictionary


func before_all() -> void:
	fx = JSON.parse_string(FileAccess.get_file_as_string(FX))


func test_tables_match_rules() -> void:
	ok(fx != null and not fx.is_empty(), "fixture 읽기")
	eq(_ints(fx["level_points"]), TownDevRules.LEVEL_POINTS, "단계 표 일치")
	for k in TownDevRules.POINTS:
		eq(int(fx["points"].get(k, -1)), int(TownDevRules.POINTS[k]), "활동 점수 %s 일치" % k)
	eq(fx["points"].size(), TownDevRules.POINTS.size(), "활동 종류 수 일치")
	eq(_ints(fx["heart_points"]), BondRules.HEART_POINTS, "하트 표 일치")
	eq(int(fx["talk_points"]), BondRules.TALK_POINTS)
	eq(int(fx["request_heart"]), BondRules.REQUEST_POINTS)
	for kind in RewardRules.REQUEST_REWARDS:
		eq(int(fx["request_rewards"][kind]["coins"]), int(RewardRules.request_reward(kind)["coins"]), "부탁 코인 %s" % kind)
		eq(int(fx["request_rewards"][kind]["exp"]), int(RewardRules.request_reward(kind)["exp"]), "부탁 경험치 %s" % kind)
	for b in [1, 2, 3]:
		eq(int(fx["session_length"][str(b)]), int(Learning.SESSION_LENGTH[b]), "세션 길이 %d" % b)


func test_coin_formulas_match() -> void:
	for s in fx["coin_samples"]:
		match String(s["fn"]):
			"answer_coins":
				eq(RewardRules.answer_coins(bool(s["correct"]), int(s["hints"])), int(s["out"]), "정답 코인 식")
			"session_bonus":
				eq(int(RewardRules.session_bonus(int(s["correct"]), int(s["total"]))["coins"]), int(s["out"]), "세션 보너스 식")
			"minigame":
				eq(int(RewardRules.minigame_reward(float(s["ratio"]))["coins"]), int(s["out"]), "미니게임 코인 식 %s" % str(s["ratio"]))


## ADR-014 3항: 부탁 보상은 그 안에 든 학습보다 작다. 가장 적은 세션(1~2학년, 정답 1개)과도 비교한다.
func test_requests_never_beat_learning() -> void:
	var worst_session: int = RewardRules.answer_coins(true, 1) + int(RewardRules.session_bonus(1, 4)["coins"])
	for kind in RewardRules.REQUEST_REWARDS:
		ok(int(RewardRules.request_reward(kind)["coins"]) < worst_session,
			"%s 부탁 코인 < 가장 적은 세션 %d" % [kind, worst_session])
	ok(int(RewardRules.request_reward("study")["exp"]) <= int(RewardRules.session_bonus(0, 4)["exp"]), "학습 부탁 경험치 ≤ 세션 보너스")
	eq(RewardRules.request_reward("nope"), {"exp": 0, "coins": 0}, "모르는 부탁은 0")
	var r := RewardRules.request_reward("study")
	r["coins"] = 999
	eq(int(RewardRules.request_reward("study")["coins"]), 12, "돌려준 값을 바꿔도 표는 그대로")


## 보통 플레이(정답 75%, 하루 20분)는 30일 안에 10단계에 닿지 않고, 4단계는 첫 주에 닿는다(E2_ECONOMY.md 3절).
func test_pacing_summary() -> void:
	for key in fx["summary"]:
		var s: Dictionary = fx["summary"][key]
		ok(int(s["level_30"]) < TownDevRules.MAX_LEVEL, "%s: 30일 안에 최고 단계 아님" % key)
		if String(key).contains("보통"):
			ok(int(s["level_30"]) >= 7, "%s: 30일이면 7단계 이상" % key)


func _ints(a: Array) -> Array:
	var out: Array = []
	for v in a:
		out.append(int(v))
	return out


## 모험 모드(A4, T-A4-06): 시뮬레이터가 읽은 보상표가 AdventureRewards·BossRules와 같고,
## 다시 깨면 보상 코인이 0이며, 스테이지 한 판 코인이 같은 조건 학습 세션 한 번보다 적다.
func test_adventure_rewards_match() -> void:
	ok(fx.has("adventure"), "fixture에 모험 표")
	var rw: Dictionary = fx["adventure"]["rewards"]
	eq(int(rw["STAGE_FIRST_COINS"]), AdventureRewards.STAGE_FIRST_COINS)
	eq(int(rw["STAGE_REPEAT_COINS"]), AdventureRewards.STAGE_REPEAT_COINS)
	eq(int(rw["BOSS_FIRST_COINS"]), AdventureRewards.BOSS_FIRST_COINS)
	eq(int(rw["BOSS_REPEAT_COINS"]), AdventureRewards.BOSS_REPEAT_COINS)
	eq(int(rw["STAGE_FIRST_EXP"]), AdventureRewards.STAGE_FIRST_EXP)
	eq(int(rw["BOSS_FIRST_EXP"]), AdventureRewards.BOSS_FIRST_EXP)
	for b in [1, 2, 3]:
		eq(int(fx["adventure"]["boss_gauge"][str(b)]), BossRules.gauge_for(b), "게이지 %d" % b)
	eq(AdventureRewards.STAGE_REPEAT_COINS + AdventureRewards.BOSS_REPEAT_COINS, 0, "다시 깨기 보상 코인 0(OD-A10 A)")
	for key in fx["adventure"]["summary"]:
		var s: Dictionary = fx["adventure"]["summary"][key]
		ok(int(s["stage_run"]) < int(s["session_coins"]), "%s: 스테이지 한 판 %d < 세션 %d" % [key, s["stage_run"], s["session_coins"]])
