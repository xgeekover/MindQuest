extends "res://tests/test_case.gd"
## 마을 발전도·친밀도·부탁 규칙(Domain, 순수 함수). T-E2-02/04/05, ADR-008/013.

const FROZEN_LEVELS := [0, 20, 60, 120, 200, 300, 420, 560, 720, 900]


func test_td_table_frozen_and_independent() -> void:
	eq(TownDevRules.LEVEL_POINTS, FROZEN_LEVELS, "단계 표 동결(바꾸려면 새 ADR)")
	eq(TownDevRules.MAX_LEVEL, 10)
	eq(TownDevRules.INITIAL, {"facility_step": 10, "codex": 2, "achievement": 1}, "첫 계산 표 동결")
	# ADR-008: 1.1.0 마을 등급표는 그대로다.
	eq(StarRules.STAGE_THRESHOLDS, [2, 6, 10], "시설 복구 기준 불변")
	var names: Array = []
	var mins: Array = []
	for g in StarRules.TOWN_GRADES:
		names.append(g["name"])
		mins.append(g["min"])
	eq(mins, [0, 3, 7, 12, 18], "마을 등급 기준 불변")
	eq(names, ["꺼진 마을", "깨어나는 마을", "활기찬 마을", "빛나는 마을", "지식의 도시"], "마을 등급 이름 불변")


func test_td_levels() -> void:
	eq(TownDevRules.level_for(0), 1)
	eq(TownDevRules.level_for(19), 1)
	eq(TownDevRules.level_for(20), 2, "경계값")
	eq(TownDevRules.level_for(899), 9)
	eq(TownDevRules.level_for(900), 10)
	eq(TownDevRules.level_for(99999), 10, "최고 단계 고정")
	eq(TownDevRules.level_for(-5), 1, "음수는 1단계")
	eq(TownDevRules.next_threshold(1), 20)
	eq(TownDevRules.next_threshold(9), 900)
	eq(TownDevRules.next_threshold(10), -1, "마지막 단계")
	var p := TownDevRules.progress(70)
	eq(p, {"level": 3, "points": 70, "base": 60, "next": 120, "into": 10, "need": 50})
	eq(TownDevRules.progress(1000)["need"], 0, "최고 단계는 남은 점수 0")
	eq(TownDevRules.points_for("session"), 3)
	eq(TownDevRules.points_for("session", 3), 9)
	eq(TownDevRules.points_for("nope"), 0, "모르는 활동 0")
	eq(TownDevRules.points_for("session", -2), 0, "음수 횟수 0")
	eq(TownDevRules.initial_points(18, 26, 10), 180 + 52 + 10, "다 복구한 기존 아이")
	eq(TownDevRules.level_for(TownDevRules.initial_points(18, 26, 10)), 5, "다 복구한 아이는 5단계쯤에서 시작")
	eq(TownDevRules.initial_points(0, 0, 0), 0, "새 아이는 0")


func test_hearts() -> void:
	eq(BondRules.hearts_for(0), 0)
	eq(BondRules.hearts_for(2), 0)
	eq(BondRules.hearts_for(3), 1)
	eq(BondRules.hearts_for(35), 5)
	eq(BondRules.hearts_for(500), 5, "최대 5칸")
	eq(BondRules.need_for_next(3), 5, "2칸까지 5점")
	eq(BondRules.need_for_next(35), 0, "최대면 0")
	eq(BondRules.talk_gain(false), 1, "오늘 처음 말 걸면 1점")
	eq(BondRules.talk_gain(true), 0, "같은 날 다시 말 걸면 0(반복 클릭 방지)")
	var lines := {"1": ["a"], "3": ["b"], "5": ["c"]}
	eq(BondRules.line_key(lines, 0), "", "하트 0은 기본 대사")
	eq(BondRules.line_key(lines, 2), "1")
	eq(BondRules.line_key(lines, 4), "3")
	eq(BondRules.line_key(lines, 5), "5")


const POOL := [
	{"id": "r_s1", "npc": "a", "kind": "study", "cond_by_band": {"1": {"type": "study", "topic": "t1", "min_correct": 3},
		"2": {"type": "study", "topic": "t2", "min_correct": 3}}},
	{"id": "r_s2", "npc": "b", "kind": "study", "cond_by_band": {"1": {"type": "study", "topic": "t1b", "min_correct": 3}}},
	{"id": "r_m1", "npc": "b", "kind": "minigame", "cond": {"type": "minigame", "id": "mg_x", "min_ratio": 0.5}},
	{"id": "r_m2", "npc": "c", "kind": "minigame", "cond": {"type": "minigame", "id": "mg_y", "min_ratio": 0.5}},
	{"id": "r_t1", "npc": "c", "kind": "talk", "cond": {"type": "talk", "npc": "a"}},
	{"id": "r_t2", "npc": "a", "kind": "talk", "cond": {"type": "talk", "npc": "d"}},
	{"id": "r_late", "npc": "d", "kind": "study", "min_td": 4, "cond_by_band": {"1": {"type": "study", "topic": "t9", "min_correct": 3}}},
]


func test_request_eligible() -> void:
	var e := RequestRules.eligible(POOL, 1, 1, ["a", "b", "c"])
	var ids: Array = e.map(func(t): return t["id"])
	eq(ids, ["r_m1", "r_m2", "r_s1", "r_s2", "r_t1"], "주민 d가 없으면 d에게 전달·d의 부탁 빠짐, id 순")
	ids = RequestRules.eligible(POOL, 2, 9, ["a", "b", "c", "d"]).map(func(t): return t["id"])
	ok(not ids.has("r_s2") and not ids.has("r_late"), "학년군 2 조건이 없는 학습 부탁은 빠짐")
	ok(ids.has("r_t2"), "d가 이사 오면 전달 부탁 가능")
	ok(not RequestRules.eligible(POOL, 1, 3, ["a", "b", "c", "d"]).map(func(t): return t["id"]).has("r_late"), "min_td 미달")
	eq(RequestRules.condition(POOL[0], 2)["topic"], "t2", "학년군별 조건")
	eq(RequestRules.condition(POOL[1], 3), {}, "학년군 조건 없으면 빈 조건")


func test_request_pick_deterministic() -> void:
	var present := ["a", "b", "c", "d"]
	var a := RequestRules.pick("2026-12-17", POOL, 1, 5, present)
	var b := RequestRules.pick("2026-12-17", POOL, 1, 5, present)
	eq(a, b, "같은 날 같은 결과")
	eq(a.size(), 3, "하루 3개")
	var kinds: Array = a.map(func(t): return t["kind"])
	kinds.sort()
	eq(kinds, ["minigame", "study", "talk"], "종류마다 하나")
	var npcs := {}
	for t in a:
		npcs[t["npc"]] = true
	eq(npcs.size(), 3, "부탁하는 주민이 겹치지 않음")
	var differs := false
	for d in ["2026-12-18", "2026-12-19", "2026-12-20", "2026-12-21", "2026-12-22"]:
		var o := RequestRules.pick(d, POOL, 1, 5, present)
		eq(o.size(), 3, "%s도 3개" % d)
		if o.map(func(t): return t["id"]) != a.map(func(t): return t["id"]):
			differs = true
	ok(differs, "날짜가 바뀌면 목록이 바뀜")
	eq(RequestRules.pick("2026-12-17", [], 1, 5, present), [], "후보가 없으면 빈 목록")
	eq(RequestRules.pick("2026-12-17", POOL, 1, 1, ["a"]).size(), 1, "후보가 하나면 하나만")
