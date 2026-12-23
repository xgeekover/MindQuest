extends "res://tests/test_case.gd"
## D3: 모래 병(분수)·오아시스 물길(판 풀 수 있는지)·물항아리(물 많을수록 낮은 음) 규칙.


func test_bottle_rules() -> void:
	eq(SandBottleRules.LAYERS, 8)
	eq(SandBottleRules.sanitize([0, 3, 9, -1, "a", 2.5, 7]), [0, 3, 7], "모르는 값은 버림")
	eq(SandBottleRules.sanitize([1, 1, 1, 1, 1, 1, 1, 1, 1, 1]).size(), 8, "여덟 칸을 넘지 않음")
	eq(SandBottleRules.sanitize("모래"), [], "배열이 아니면 빈 병")
	ok(SandBottleRules.is_full([0, 1, 2, 3, 4, 5, 6, 7]))
	ok(not SandBottleRules.is_full([0, 1]))
	eq(SandBottleRules.reduced(4, 8), [1, 2])
	eq(SandBottleRules.reduced(6, 8), [3, 4])
	eq(SandBottleRules.reduced(3, 8), [3, 8])
	eq(SandBottleRules.fraction_text(3, 2), "8분의 3")
	eq(SandBottleRules.fraction_text(4, 3), "8분의 4(= 2분의 1)", "5~6학년은 약분한 꼴도")
	eq(SandBottleRules.fraction_text(3, 3), "8분의 3", "약분이 안 되면 그대로")
	eq(SandBottleRules.fraction_text(8, 3), "8분의 8(= 1)")
	ok(SandBottleRules.fill_text([0, 0, 1], 1).contains("8칸 중 3칸"), "1~2학년은 칸 수로")
	ok(SandBottleRules.fill_text([0, 0, 1], 2).contains("8분의 3"), "3학년부터 분수")
	eq(SandBottleRules.color_counts([2, 0, 2, 2]), [[2, 3], [0, 1]], "색마다 칸 수(처음 나온 차례)")
	eq(SandBottleRules.NAMES.size(), SandBottleRules.COLORS.size())


func test_waterway_levels() -> void:
	ok(WaterwayRules.level_count() >= 3, "판 셋 이상")
	for i in WaterwayRules.level_count():
		var lv := WaterwayRules.level(i)
		var w := int(lv["w"])
		var h := int(lv["h"])
		eq((lv["tiles"] as Array).size(), h, "판 %d 줄 수" % i)
		eq((lv["start"] as Array).size(), h)
		for y in h:
			eq((lv["tiles"][y] as Array).size(), w, "판 %d 칸 수" % i)
			for x in w:
				ok(WaterwayRules.BASE.has(WaterwayRules.kind_at(lv, Vector2i(x, y))), "알려진 조각")
		ok(WaterwayRules.path_exists(lv), "판 %d: 조각 모양으로 길이 있음" % i)
		ok(WaterwayRules.solved(lv, WaterwayRules.answer_rots(lv)), "판 %d: 정답 회전으로 이어짐" % i)
		ok(not WaterwayRules.solved(lv, WaterwayRules.start_rots(lv)), "판 %d: 처음에는 끊김" % i)
		ok(WaterwayRules.flow(lv, WaterwayRules.start_rots(lv)).size() < w * h, "처음 물이 모든 칸에 닿지 않음")


func test_waterway_flow_rules() -> void:
	eq(WaterwayRules.openings("line", 0), [0, 2])
	eq(WaterwayRules.openings("line", 1), [1, 3])
	eq(WaterwayRules.openings("bend", 3), [3, 0])
	eq(WaterwayRules.openings("rock", 2), [])
	ok(not WaterwayRules.can_rotate("rock"), "바위는 안 돎")
	ok(WaterwayRules.can_rotate("bend"))
	# 1×1 판: 곧은 길이 옆으로 누우면 샘 → 나무
	var lv := {"w": 1, "h": 1, "src": 0, "dst": 0, "tiles": [["line:1"]], "start": [[0]]}
	ok(WaterwayRules.solved(lv, [[1]]))
	ok(not WaterwayRules.solved(lv, [[0]]), "세로면 물이 못 들어감")
	eq(WaterwayRules.flow(lv, [[0]]).size(), 0)
	# 바위 하나뿐이면 길이 없음
	ok(not WaterwayRules.path_exists({"w": 1, "h": 1, "src": 0, "dst": 0, "tiles": [["rock:0"]], "start": [[0]]}))
	# 마주 보지 않으면 이어지지 않음: 오른쪽으로 연 칸 옆이 위아래 길
	var lv2 := {"w": 2, "h": 1, "src": 0, "dst": 0, "tiles": [["line:1", "line:1"]], "start": [[1, 0]]}
	eq(WaterwayRules.flow(lv2, [[1, 0]]).size(), 1, "두 번째 칸은 마른 채")
	ok(WaterwayRules.solved(lv2, [[1, 1]]))


func test_jar_pitch() -> void:
	for i in JarRig.COUNT - 1:
		ok(JarRig.level_of(i) > JarRig.level_of(i + 1), "물이 많을수록 낮은 음(%d)" % i)
	ok(JarRig.level_of(JarRig.COUNT - 1) > 0.1, "높은 도도 물이 조금 있음")
	eq(JarRig.COUNT, IciclePanel.NOTES.size(), "음 여덟 개")
