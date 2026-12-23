extends "res://tests/test_case.gd"
## C3 구름 마을 꾸미기 규칙: 소품 목록·저장 다듬기·저장 칸(towns.cloud_town.decor).


func test_items() -> void:
	var its := CloudDecorCatalog.items()
	eq(its.size(), CloudDecorRules.MODELS.size(), "소품 여덟")
	var models := []
	var last := 0
	for it in its:
		ok(int(it.get("price", 0)) > 0, "%s 코인 가격" % it["id"])
		ok(int(it.get("price", 0)) >= last, "가격 순")
		last = int(it.get("price", 0))
		models.append(CloudDecorCatalog.model_of(String(it["id"])))
		ok(CloudDecorCatalog.is_decor_id(String(it["id"])))
	for m in CloudDecorRules.MODELS:
		ok(models.has(m), "모델 %s를 쓰는 소품" % m)
		var n := CloudDecorKit.build(m, CloudDecorRules.color_of(1))
		ok(n.get_child_count() > 0, "%s 모형" % m)
		n.free()
	ok(not CloudDecorCatalog.is_decor_id("sm_hat_knit"), "눈사람 소품은 아님")
	ok(not CloudDecorCatalog.is_decor_id("cd_nothing"), "모양만 맞는 없는 소품")
	ok(CloudDecorRules.valid_id("cd_bench") and not CloudDecorRules.valid_id("cd_Bench") and not CloudDecorRules.valid_id("bench") and not CloudDecorRules.valid_id("cd_"), "id 모양")
	ok(not CloudDecorCatalog.is_decor_id("없음"))


func test_sanitize() -> void:
	eq(CloudDecorRules.sanitize(null), {})
	eq(CloudDecorRules.sanitize([1, 2]), {})
	var raw := {"0": {"item": "cd_bench", "rot": 2, "color": 1}, "3": {"item": "cd_balloons", "rot": 9, "color": -2},
		"9": {"item": "cd_bench"}, "x": {"item": "cd_bench"}, "4": {"item": "모르는것"}, "5": "글자", 6: {"item": "cd_moon_swing", "rot": 1.5}}
	var s := CloudDecorRules.sanitize(raw)
	eq(s.keys().size(), 3, "알맞은 자리만 남음: %s" % str(s.keys()))
	eq(s["0"], {"item": "cd_bench", "rot": 2, "color": 1})
	eq(s["3"]["rot"], 3, "돌리기는 0~3으로 자름")
	eq(s["3"]["color"], 0, "색 번호는 0~3으로 자름")
	eq(s["6"]["rot"], 0, "소수 돌리기는 버림")
	eq(CloudDecorRules.placed_count(raw), 3)


func test_save_slot() -> void:
	var st := GameState.new()
	eq(st.towns.decor("cloud_town"), {}, "없으면 빈 값")
	ok(not st.doc.has("towns") or not (st.doc["towns"] as Dictionary).has("cloud_town"), "읽기만으로는 칸을 만들지 않음")
	var put := st.towns.set_decor_slot("cloud_town", 2, {"item": "cd_star_lamp", "rot": 1, "color": 3})
	eq(put, {"item": "cd_star_lamp", "rot": 1, "color": 3})
	eq(st.towns.decor("cloud_town").size(), 1)
	st.towns.set_decor_slot("cloud_town", 5, {"item": "cd_pinwheel"})
	eq(st.towns.decor("cloud_town")["5"]["rot"], 0)
	st.towns.set_decor_slot("cloud_town", 2, {})
	eq(st.towns.decor("cloud_town").keys(), ["5"], "빈 값이면 치움")
	eq(st.towns.set_decor_slot("cloud_town", 8, {"item": "cd_bench"}), {}, "자리 번호 밖은 무시")
	eq(st.towns.set_decor_slot("cloud_town", 1, {"item": "없는것"}).size(), 0, "모르는 소품은 놓지 않음")
	eq(st.towns.decor("cloud_town").size(), 1)
