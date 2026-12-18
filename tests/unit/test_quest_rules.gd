extends "res://tests/test_case.gd"
## ConditionEval · QuestRules 골격 (ADR-010, T-E1-10). 화면 기능 없이 순수 함수만 검사한다.

const LAMP := {
	"id": "q_lamp", "band": [1, 2, 3],
	"requires": [{"type": "flag", "name": "ch1_done"}],
	"steps": [
		{"id": "s1", "cond": {"type": "talk", "npc": "npc_science"}},
		{"id": "s2", "cond": {"type": "study", "topic": "s3_electric", "sessions": 2, "min_correct": 3},
			"band_alt": {"1": {"topic": "s1_materials"}, "2": {"topic": "s2_magnet"}}},
		{"id": "s3", "cond": {"type": "stars", "topic": "s3_electric", "n": 2},
			"band_alt": {"1": {"topic": "s1_materials"}, "2": {"topic": "s2_magnet"}}},
	],
	"rewards": [{"type": "give_exp", "amount": 80}, {"type": "set_flag", "name": "q_lamp_done"}],
}


func _ctx(band := 3, stars := {}, flags := {"ch1_done": true}, stage := {}) -> Dictionary:
	return {"band": band, "stars": stars, "flags": flags, "facility_stage": stage}


func test_vocabulary_defined() -> void:
	for t in ["talk", "study", "stars", "minigame", "creation", "visit", "has_item", "flag",
			"facility_stage", "td_level", "project_done", "all", "any"]:
		ok(ConditionEval.is_known(t), "조건 어휘 %s 정의" % t)
	for t in ["set_flag", "give_coins", "give_exp", "give_item", "unlock_codex", "unlock_region",
			"unlock_building", "add_td", "add_heart", "start_quest", "show_dialogue"]:
		ok(QuestRules.ACTIONS.has(t), "행동 어휘 %s 정의" % t)
	for t in ConditionEval.IMPLEMENTED:
		ok(ConditionEval.is_known(t), "판정 구현 %s는 어휘 안에 있음" % t)
	# E3(T-E3-01): 어휘 전체가 판정된다. E1 7종 + E2 2종 + E3 5종(creation visit has_item project_done hearts)
	# + A4 2종(adv_stage adv_boss).
	for t in ConditionEval.TYPES.keys():
		ok(ConditionEval.is_implemented(t), "E3부터 판정 구현: %s" % t)
	eq(ConditionEval.IMPLEMENTED.size(), 16, "E1 7종 + E2 2종 + E3 5종 + A4 2종")
	ok(not ConditionEval.is_known("script"), "어휘 밖 type은 모름")


func test_validate_conditions() -> void:
	eq(ConditionEval.validate({"type": "stars", "topic": "m1_add", "n": 2}), [])
	ok(ConditionEval.validate({"type": "eval", "code": "x"})[0].contains("모르는"), "모르는 type 거부")
	ok(ConditionEval.validate({"type": "stars", "topic": "m1_add"})[0].contains("n"), "필수 인자 누락")
	ok(not ConditionEval.validate({"type": "flag", "name": "a", "chance": 0.5}).is_empty(), "확률 키 거부")
	ok(not ConditionEval.validate({"type": "all", "of": []}).is_empty(), "빈 all 거부")
	var nested := {"type": "any", "of": [{"type": "flag", "name": "a"}, {"type": "nope"}]}
	ok(ConditionEval.validate(nested)[0].contains("of[1]"), "안쪽 조건 위치 표시")
	ok(not ConditionEval.validate({"type": "stars", "topic": "x", "n": -1}).is_empty(), "음수 거부")
	ok(not ConditionEval.validate("flag").is_empty(), "사전이 아니면 거부")
	var deep := {"type": "flag", "name": "z"}
	for i in 10:
		deep = {"type": "all", "of": [deep]}
	ok(not ConditionEval.validate(deep).is_empty(), "지나친 중첩 거부")


func test_evaluate_state_conditions() -> void:
	var ctx := _ctx(3, {"m1_add": 2}, {"a": true}, {"math": 1})
	ok(ConditionEval.evaluate({"type": "stars", "topic": "m1_add", "n": 2}, ctx), "별 2개 이상")
	ok(not ConditionEval.evaluate({"type": "stars", "topic": "m1_add", "n": 3}, ctx), "별 3개는 아직")
	ok(not ConditionEval.evaluate({"type": "stars", "topic": "none", "n": 1}, ctx), "진행 없는 주제")
	ok(ConditionEval.evaluate({"type": "flag", "name": "a"}, ctx), "깃발 켜짐")
	ok(not ConditionEval.evaluate({"type": "flag", "name": "b"}, ctx), "깃발 없음")
	ok(ConditionEval.evaluate({"type": "flag", "name": "b", "value": false}, ctx), "깃발 없음을 조건으로")
	ok(ConditionEval.evaluate({"type": "facility_stage", "id": "math", "n": 1}, ctx), "시설 단계")
	ok(not ConditionEval.evaluate({"type": "facility_stage", "id": "science", "n": 1}, ctx), "다른 시설")
	ok(ConditionEval.evaluate({"type": "all", "of": [{"type": "flag", "name": "a"},
		{"type": "facility_stage", "id": "math", "n": 1}]}, ctx), "all")
	ok(not ConditionEval.evaluate({"type": "all", "of": [{"type": "flag", "name": "a"},
		{"type": "flag", "name": "b"}]}, ctx), "all 하나라도 거짓")
	ok(ConditionEval.evaluate({"type": "any", "of": [{"type": "flag", "name": "b"},
		{"type": "flag", "name": "a"}]}, ctx), "any")
	# E1·E2 시험은 "판정 전이라 거짓"을 확인했다. E3에서 판정을 만들었으므로 실제 판정을 본다.
	ok(not ConditionEval.evaluate({"type": "has_item", "id": "x"}, ctx), "has_item: 아이템 정보가 없으면 거짓")
	ok(ConditionEval.evaluate({"type": "has_item", "id": "hat_cap"}, ctx.merged({"items": {"hat_cap": 1}})), "has_item 1개")
	ok(not ConditionEval.evaluate({"type": "has_item", "id": "hat_cap", "n": 2}, ctx.merged({"items": {"hat_cap": 1}})), "has_item 2개는 아직")
	ok(not ConditionEval.evaluate({"type": "project_done", "id": "p1"}, ctx), "project_done: 정보 없으면 거짓")
	ok(ConditionEval.evaluate({"type": "project_done", "id": "p1"}, ctx.merged({"projects": ["p1"]})), "project_done")
	ok(not ConditionEval.evaluate({"type": "hearts", "npc": "npc_bori", "n": 2}, ctx), "hearts: 정보 없으면 거짓")
	ok(ConditionEval.evaluate({"type": "hearts", "npc": "npc_bori", "n": 2}, ctx.merged({"hearts": {"npc_bori": 3}})), "hearts 3 ≥ 2")
	ok(not ConditionEval.evaluate({"type": "hearts", "npc": "npc_daon", "n": 1}, ctx.merged({"hearts": {"npc_bori": 3}})), "다른 주민 하트")
	ok(not ConditionEval.evaluate({"type": "creation", "activity": "act_paint"}, ctx), "creation: 사건 전이라 거짓")
	ok(not ConditionEval.evaluate({"type": "visit", "region": "town"}, ctx), "visit: 사건 전이라 거짓")
	ok(not ConditionEval.evaluate({"type": "td_level", "n": 2}, ctx), "td_level: 마을 발전도 정보가 없으면 거짓")
	ok(ConditionEval.evaluate({"type": "td_level", "n": 2}, ctx.merged({"td_level": 2})), "td_level 2 이상")
	ok(not ConditionEval.evaluate({"type": "td_level", "n": 3}, ctx.merged({"td_level": 2})), "td_level 3은 아직")
	ok(not ConditionEval.evaluate({"type": "eval"}, ctx), "모르는 type은 거짓")


func test_evaluate_event_conditions() -> void:
	var talk := {"type": "talk", "npc": "npc_mimi"}
	var c := {}
	ok(not ConditionEval.evaluate(talk, {}, c), "말 걸기 전")
	var c2 := ConditionEval.count_event(talk, {"type": "talk", "npc": "npc_other"}, c)
	ok(not ConditionEval.evaluate(talk, {}, c2), "다른 주민")
	var c3 := ConditionEval.count_event(talk, {"type": "talk", "npc": "npc_mimi"}, c2)
	ok(ConditionEval.evaluate(talk, {}, c3), "말 걸기 후")
	eq(c, {}, "입력 counters는 바뀌지 않음")
	var study := {"type": "study", "topic": "m1_add", "sessions": 2, "min_correct": 3}
	var s := ConditionEval.count_event(study, {"type": "study", "topic": "m1_add", "correct": 2}, {})
	eq(s, {}, "정답 부족한 세션은 세지 않음")
	s = ConditionEval.count_event(study, {"type": "study", "topic": "m1_add", "correct": 3}, s)
	ok(not ConditionEval.evaluate(study, {}, s), "세션 1회")
	s = ConditionEval.count_event(study, {"type": "study", "topic": "m1_add", "correct": 5}, s)
	ok(ConditionEval.evaluate(study, {}, s), "세션 2회")
	var both := {"type": "all", "of": [talk, study]}
	var b := ConditionEval.count_event(both, {"type": "talk", "npc": "npc_mimi"}, {})
	ok(b.has("talk:npc_mimi"), "all 안쪽 사건도 셈")
	var mg := {"type": "minigame", "id": "mg_calc_rush", "min_ratio": 0.5}
	var m := ConditionEval.count_event(mg, {"type": "minigame", "id": "mg_calc_rush", "ratio": 0.4}, {})
	ok(not ConditionEval.evaluate(mg, {}, m), "미니게임 점수 비율 부족")
	m = ConditionEval.count_event(mg, {"type": "minigame", "id": "mg_file_sort", "ratio": 1.0}, m)
	ok(not ConditionEval.evaluate(mg, {}, m), "다른 미니게임은 세지 않음")
	m = ConditionEval.count_event(mg, {"type": "minigame", "id": "mg_calc_rush", "ratio": 0.5}, m)
	ok(ConditionEval.evaluate(mg, {}, m), "기준 비율 이상이면 참(경계값 포함)")
	ok(ConditionEval.evaluate({"type": "minigame", "id": "mg_calc_rush"}, {},
		ConditionEval.count_event({"type": "minigame", "id": "mg_calc_rush"}, {"type": "minigame", "id": "mg_calc_rush", "ratio": 0.0}, {})),
		"min_ratio 없으면 한 번 하면 참")
	ok(not ConditionEval.validate({"type": "minigame", "id": "x", "min_ratio": 1.5}).is_empty(), "min_ratio 1 초과 거부")


func test_quest_flow_with_band_alt() -> void:
	ok(not QuestRules.can_start(LAMP, _ctx(3, {}, {})), "시작 조건 미충족")
	ok(QuestRules.can_start(LAMP, _ctx()), "시작 조건 충족")
	ok(not QuestRules.can_start(LAMP.merged({"band": [3]}, true), _ctx(1)), "학년군 밖")
	var p := QuestRules.start(LAMP)
	eq(p, {"step": "s1", "counters": {}})
	var r := QuestRules.on_event(LAMP, p, {"type": "talk", "npc": "npc_math"}, _ctx(1))
	eq(r["progress"]["step"], "s1", "다른 주민은 진행 안 함")
	r = QuestRules.on_event(LAMP, p, {"type": "talk", "npc": "npc_science"}, _ctx(1))
	eq(r["advanced"], ["s1"])
	eq(r["progress"], {"step": "s2", "counters": {}}, "다음 단계, counters 초기화")
	eq(p, {"step": "s1", "counters": {}}, "입력 진행 기록은 바뀌지 않음")
	p = r["progress"]
	# 1학년군은 band_alt로 s1_materials를 공부해야 한다.
	r = QuestRules.on_event(LAMP, p, {"type": "study", "topic": "s3_electric", "correct": 5}, _ctx(1))
	eq(r["advanced"], [], "다른 학년군 주제는 세지 않음")
	r = QuestRules.on_event(LAMP, p, {"type": "study", "topic": "s1_materials", "correct": 4}, _ctx(1))
	p = r["progress"]
	eq(p["step"], "s2", "세션 1/2")
	# 이미 별 2개가 있으면 s3는 사건 없이 바로 넘어간다.
	r = QuestRules.on_event(LAMP, p, {"type": "study", "topic": "s1_materials", "correct": 3},
		_ctx(1, {"s1_materials": 2}))
	eq(r["advanced"], ["s2", "s3"], "상태 조건은 이어서 판정")
	ok(r["done"], "완료")
	ok(not r["progress"].has("step"), "완료 기록에는 단계 없음")
	eq(r["actions"], LAMP["rewards"], "보상은 데이터로만 돌려줌")
	r["actions"][0]["amount"] = 9999
	eq(LAMP["rewards"][0]["amount"], 80, "보상은 복사본")


func test_state_recheck_and_unknown_step() -> void:
	var q := {"id": "q_star", "steps": [{"id": "a", "cond": {"type": "stars", "topic": "m1_add", "n": 1}}],
		"rewards": []}
	var p := QuestRules.start(q)
	eq(QuestRules.on_event(q, p, {}, _ctx(3, {}))["done"], false, "별 없음")
	eq(QuestRules.on_event(q, p, {}, _ctx(3, {"m1_add": 1}))["done"], true, "사건 없이 상태로 완료")
	var lost := QuestRules.on_event(q, {"step": "gone"}, {}, _ctx(3, {"m1_add": 1}))
	eq(lost["advanced"], [], "콘텐츠에서 사라진 단계는 진행하지 않음(기록 유지)")
	eq(lost["progress"], {"step": "gone"})
	eq(QuestRules.start({"id": "q_empty", "steps": []}), {})


func test_validate_quest() -> void:
	eq(QuestRules.validate_quest(LAMP), [], "올바른 퀘스트")
	var bad := {"id": "lamp", "steps": [{"id": "s", "cond": {"type": "talk", "npc": "n"}},
		{"id": "s", "cond": {"type": "fly"}, "band_alt": {"7": {}}}],
		"rewards": [{"type": "give_coins", "amount": 10, "chance": 0.1}, {"type": "pay_money"}],
		"random": true}
	var joined := " | ".join(PackedStringArray(QuestRules.validate_quest(bad)))
	ok(joined.contains("q_로 시작"), "id 접두어")
	ok(joined.contains("겹쳐요"), "단계 id 중복")
	ok(joined.contains("모르는 조건 type 'fly'"), "모르는 조건")
	ok(joined.contains("학년군 '7'"), "잘못된 학년군")
	ok(joined.contains("확률 키 'chance'"), "보상 확률 키(CP-03)")
	ok(joined.contains("모르는 행동 type 'pay_money'"), "모르는 행동")
	ok(joined.contains("확률 키 'random'"), "퀘스트 확률 키")
	var alt_bad := {"id": "q_x", "steps": [{"id": "s", "cond": {"type": "stars", "topic": "a", "n": 1},
		"band_alt": {"1": {"n": -2}}}]}
	ok(not QuestRules.validate_quest(alt_bad).is_empty(), "band_alt 적용 후 조건도 검사")
	ok(not QuestRules.validate_quest({"id": "q_none"}).is_empty(), "단계 없음")


func test_quest_context_from_state() -> void:
	var st := GameState.new(SaveSchema.default_save("테스트", 2, {}, "2026-12-17T15:00:00"))
	st.learning.topic("m2_mul")["stars"] = 2
	st.quests.set_flag("ch1_done")
	st.learning.set_facility_stage("math", 1)
	var ctx := st.quest_context()
	eq(ctx["band"], 2)
	eq(ctx["stars"], {"m2_mul": 2})
	eq(ctx["flags"], {"ch1_done": true})
	eq(ctx["facility_stage"].get("math"), 1)
	ctx["flags"]["hack"] = true
	ok(not st.quests.flag("hack"), "요약을 바꿔도 저장 문서는 그대로")
	ok(QuestRules.can_start(LAMP, st.quest_context()), "실제 상태로 시작 조건 판정")


func test_e3_event_conditions() -> void:
	var cr := {"type": "creation", "activity": "act_paint", "n": 2}
	var c := ConditionEval.count_event(cr, {"type": "creation", "activity": "act_music"}, {})
	ok(c.is_empty(), "다른 활동은 세지 않음")
	c = ConditionEval.count_event(cr, {"type": "creation", "activity": "act_paint"}, c)
	ok(not ConditionEval.evaluate(cr, {}, c), "작품 1개는 아직(n=2)")
	c = ConditionEval.count_event(cr, {"type": "creation", "activity": "act_paint"}, c)
	ok(ConditionEval.evaluate(cr, {}, c), "작품 2개")
	var spot := {"type": "visit", "region": "town", "spot": "museum"}
	var v := ConditionEval.count_event(spot, {"type": "visit", "region": "town", "spot": "library"}, {})
	ok(not ConditionEval.evaluate(spot, {}, v), "다른 배움터에 들어감")
	v = ConditionEval.count_event(spot, {"type": "visit", "region": "town"}, v)
	ok(not ConditionEval.evaluate(spot, {}, v), "장소 없는 지역 사건은 장소 조건을 채우지 않음")
	v = ConditionEval.count_event(spot, {"type": "visit", "region": "town", "spot": "museum"}, v)
	ok(ConditionEval.evaluate(spot, {}, v), "박물관에 들어감")
	var region := {"type": "visit", "region": "town"}
	var r := ConditionEval.count_event(region, {"type": "visit", "region": "town", "spot": "math"}, {})
	ok(ConditionEval.evaluate(region, {}, r), "장소 없는 조건은 그 지역 어디든")
	ok(ConditionEval.validate({"type": "hearts", "npc": "npc_bori"})[0].contains("n"), "hearts 필수 인자 n")


func test_quest_text() -> void:
	var names := {"topic": {"m1_addsub": "덧셈과 뺄셈"}, "npc": {"npc_math": "셈 선생님", "npc_bori": "보리"},
		"facility": {"museum": "역사 박물관", "math": "수학 아카데미"}, "minigame": {"mg_calc_rush": "계산 달리기", "act_paint": "그림 그리기"},
		"item": {"decor_lamp": "가로등"}, "region": {"town": "마인드 타운"}}
	eq(QuestText.goal({"type": "talk", "npc": "npc_math"}, names), "셈 선생님과 이야기하기")
	eq(QuestText.goal({"type": "talk", "npc": "npc_bori"}, names), "보리와 이야기하기")
	eq(QuestText.goal({"type": "study", "topic": "m1_addsub", "min_correct": 3}, names), "'덧셈과 뺄셈' 공부 한 번 하기(3문제 이상 맞히기)")
	eq(QuestText.goal({"type": "study", "topic": "m1_addsub", "sessions": 2}, names), "'덧셈과 뺄셈' 공부 2번 하기")
	eq(QuestText.goal({"type": "minigame", "id": "mg_calc_rush"}, names), "'계산 달리기' 놀이 한 번 하기")
	eq(QuestText.goal({"type": "minigame", "id": "mg_calc_rush", "min_ratio": 0.5}, names), "'계산 달리기' 놀이에서 점수 50% 이상 받기")
	eq(QuestText.goal({"type": "creation", "activity": "act_paint"}, names), "'그림 그리기'에서 작품 하나 만들기")
	eq(QuestText.goal({"type": "visit", "region": "town", "spot": "museum"}, names), "역사 박물관에 들어가 보기")
	eq(QuestText.goal({"type": "facility_stage", "id": "math", "n": 2}, names), "수학 아카데미를 2단계까지 복구하기")
	eq(QuestText.goal({"type": "td_level", "n": 6}, names), "마을 발전도 6단계 만들기")
	eq(QuestText.goal({"type": "has_item", "id": "decor_lamp"}, names), "가로등 갖기")
	eq(QuestText.goal({"type": "hearts", "npc": "npc_bori", "n": 2}, names), "보리 친밀도 하트 2개 만들기")
	eq(QuestText.progress({"type": "study", "topic": "m1_addsub", "sessions": 2, "min_correct": 3}, {},
		{"study:m1_addsub:3": 1}), [1, 2], "공부 1/2")
	eq(QuestText.progress({"type": "td_level", "n": 6}, {"td_level": 9}, {}), [6, 6], "넘쳐도 목표에서 멈춤")
	eq(QuestText.progress({"type": "talk", "npc": "npc_math"}, {}, {}), [0, 0], "숫자 없는 조건")
