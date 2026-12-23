extends "res://tests/test_case.gd"
## S4: 눈 결정 대칭 펼치기·눈사람 규칙·저장 칸(towns)·눈사람 소품.

const Pad = preload("res://scripts/ui/activities/snowflake_pad.gd")


func test_snowflake_expand() -> void:
	var c := Vector2(300, 200)
	var s := {"points": PackedVector2Array([c + Vector2(50, 10), c + Vector2(120, 30)]), "color": Color.BLUE, "width": 6.0}
	var out := SnowflakeMath.expand([s], c)
	eq(out.size(), 12, "여섯 번 돌리기 × 거울 = 열두 벌")
	eq((out[0]["points"] as PackedVector2Array)[0], s["points"][0], "첫 벌은 그린 그대로")
	for o in out:
		var p: Vector2 = o["points"][1]
		ok(absf(p.distance_to(c) - Vector2(120, 30).length()) < 0.01, "가운데에서 거리가 같음")
	# 60° 돌린 벌
	var p1: Vector2 = out[1]["points"][0]
	ok(p1.distance_to(c + Vector2(50, 10).rotated(TAU / 6.0)) < 0.01, "60° 돌림")
	# 거울 벌(7번째)은 위아래가 뒤집힘
	var pm: Vector2 = out[6]["points"][0]
	ok(pm.distance_to(c + Vector2(50, -10)) < 0.01, "가로선 거울")


func test_snowflake_limits() -> void:
	# 가장 많이 그렸을 때도 펼친 그림이 그림 한 장 한도 안
	ok(Pad.MAX_RAW_POINTS * Pad.COPIES <= CreationCodec.MAX_POINTS, "점 한도")
	ok(Pad.MAX_RAW_STROKES * Pad.COPIES <= CreationCodec.MAX_STROKES, "획 한도")
	eq(CreationCodec.kind_for_activity("act_snowflake"), "paint", "눈 결정은 그림으로 저장")
	eq(CreationCodec.activity_for_kind("paint"), "act_paint", "그림의 기본 활동은 그대로")


func test_snowman_rules() -> void:
	ok(SnowmanRules.stands([2, 1, 0]))
	ok(SnowmanRules.stands([1, 1, 1]), "같은 크기는 섬")
	ok(not SnowmanRules.stands([0, 1, 0]), "아래가 작으면 넘어짐")
	ok(not SnowmanRules.stands([2, 0, 1]), "위가 크면 굴러떨어짐")
	ok(SnowmanRules.why_not([0, 2, 0]).contains("아래"))
	ok(SnowmanRules.why_not([2, 0, 1]).contains("위"))
	eq(SnowmanRules.why_not([2, 2, 1]), "")
	eq(SnowmanRules.sanitize(null), SnowmanRules.default_design(), "깨진 값은 기본값")
	eq(SnowmanRules.sanitize({"sizes": [5, 1, 0]})["sizes"], [2, 1, 0], "범위 밖 크기는 기본값")
	eq(SnowmanRules.sanitize({"sizes": [1, 1, 0], "hat": 3})["hat"], "", "모자 칸이 글자가 아니면 비움")
	eq(SnowmanRules.slot_of_model("hat_bucket"), "hat")
	eq(SnowmanRules.slot_of_model("bed"), "")


func test_snowman_items() -> void:
	var n := 0
	for it in Content.items():
		if String(it["kind"]) != "snowman":
			continue
		n += 1
		ok(int(it.get("price", 0)) > 0, "%s 코인 가격" % it["id"])
		ok(SnowmanRules.slot_of_model(String(it["params"]["model"])) != "", "%s 칸이 있음" % it["id"])
		ok(not SnowmanKit.item_part(String(it["id"])).is_empty())
		var b := SnowmanKit.build({"sizes": [2, 1, 0], "hat": String(it["id"]) if String(it["params"]["model"]).begins_with("hat") else "",
			"scarf": String(it["id"]) if String(it["params"]["model"]) == "scarf" else "", "buttons": ""})
		ok(b.get_child_count() > 5, "%s 씌운 눈사람" % it["id"])
		b.free()
	ok(n >= 6, "소품 여러 개")
	eq(SnowmanPanel.items_for("hat").size(), 3, "모자 셋")
	ok(SnowmanKit.item_part("hat_cap").is_empty(), "아바타 모자는 눈사람에 쓰지 않음")


func test_towns_slice() -> void:
	var st := GameState.new({"towns": {"snow_town": {"future_key": 7}}, "other": 1})
	eq(st.towns.snowman("snow_town"), {}, "없으면 빈 값")
	eq(st.towns.snowman("forest"), {}, "모르는 마을도 빈 값")
	ok(not st.towns.seen("snow_town", "festival"))
	st.towns.set_snowman("snow_town", {"sizes": [2, 2, 1], "hat": "sm_hat_knit"})
	eq(st.towns.snowman("snow_town")["sizes"], [2, 2, 1])
	st.towns.set_seen("snow_town", "festival")
	ok(st.towns.seen("snow_town", "festival"))
	eq(st.doc["towns"]["snow_town"]["future_key"], 7, "모르는 칸은 지우지 않음")
	eq(st.doc["other"], 1)
	var empty := GameState.new({})
	empty.towns.snowman("snow_town")
	ok(not empty.doc.has("towns"), "읽기만 하면 칸을 만들지 않음")
