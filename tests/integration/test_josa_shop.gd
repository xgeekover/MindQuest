extends "res://tests/test_case.gd"
## 조사 선택(Josa)과 상점 구매 규칙(게임 코인만, 레벨 제한, 장식만 여러 개).

var _old_repo


func before_all() -> void:
	_old_repo = Game.repository
	Game.repository = JsonFileRepository.new("user://test_shop")


func after_all() -> void:
	Game.unload()
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)
	Game.repository = _old_repo


func test_josa() -> void:
	var cases := [
		["eul", "사과", "사과를"], ["eul", "수학", "수학을"], ["wa", "미미", "미미와"], ["wa", "셈 선생님", "셈 선생님과"],
		["i", "12", "12가"], ["i", "10", "10이"], ["i", "3", "3이"], ["i", "5", "5가"], ["eun", "6", "6은"], ["eun", "9", "9는"],
		["i", "3/4", "3/4이"], ["i", "2/5", "2/5가"], ["ieyo", "물", "물이에요"], ["ieyo", "나무", "나무예요"],
		["ro", "서울", "서울로"], ["ro", "학교", "학교로"], ["ro", "집", "집으로"], ["ro", "7", "7로"], ["ro", "3", "3으로"], ["ro", "2", "2로"],
		["ro", "1/2", "1/2로"], ["ro", "8/10", "8/10로"], ["ro", "2/4", "2/4로"], ["ro", "6/9", "6/9으로"], ["ro", "10", "10으로"], ["ro", "6", "6으로"],
		["eul", "곱셈(2단)", "곱셈(2단)을"], ["eul", '"하늘"', '"하늘"을'], ["eun", "", "는"],
	]
	for c in cases:
		eq(_josa(String(c[0]), String(c[1])), String(c[2]), "%s(%s)" % [c[0], c[1]])


func _josa(f: String, w: String) -> String:
	match f:
		"eul": return Josa.eul(w)
		"wa": return Josa.wa(w)
		"i": return Josa.i(w)
		"eun": return Josa.eun(w)
		"ieyo": return Josa.ieyo(w)
		"ro": return Josa.ro(w)
	return ""


func test_generated_text_has_no_josa_placeholder() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var bad := 0
	for t in Content.all_topics():
		var tid := String(t["id"])
		if not MathGenerator.supports(tid):
			continue
		for d in [1, 2, 3]:
			for k in 20:
				var q := MathGenerator.generate(tid, d, rng)
				var txt := "%s %s %s" % [q.get("prompt", ""), " ".join(PackedStringArray(q.get("hints", []))), q.get("explanation", "")]
				if txt.contains("을(를)") or txt.contains("이(가)") or txt.contains("은(는)") or txt.contains("와(과)"):
					bad += 1
					fail("조사 자리표시: " + txt)
	eq(bad, 0)
	for a in Content.achievements():
		ok(not String(a.get("desc", "")).contains("(를)"), "업적 설명 조사: " + String(a["id"]))


func test_shop_rules() -> void:
	ok(Game.new_profile(1, "상점", 2, {}), "프로필")
	var start := Game.coins()
	eq(Progression.buy_item("없는물건"), "없는 물건이에요.")
	ok(Progression.buy_item("hat_crown").begins_with("레벨 8부터"), "레벨 제한")
	eq(Game.coins(), start, "실패하면 코인 그대로")
	eq(Progression.buy_item("hat_cap"), "", "모자 구매")
	eq(Game.coins(), start - 30)
	eq(Progression.buy_item("hat_cap"), "이미 가지고 있어요.", "같은 모자 다시 안 삼")
	Game.data["profile"]["coins"] = 45
	eq(Progression.buy_item("decor_bench"), "", "장식 1")
	ok(Progression.buy_item("decor_bench").begins_with("코인이 조금 모자라요"), "코인 부족")
	eq(Game.coins(), 5, "코인은 음수가 되지 않아요")
	eq(Game.item_qty("decor_bench"), 1)
	eq(Game.stat("purchases"), 2)
	Game.data["profile"]["coins"] = 100
	eq(Progression.buy_item("decor_bench"), "", "장식 2")
	eq(Game.item_qty("decor_bench"), 2, "장식은 여러 개")
	ok(Game.place_decor(0, "decor_bench") and Game.place_decor(1, "decor_bench"), "두 자리에 놓기")
	ok(not Game.place_decor(2, "decor_bench"), "가진 개수보다 많이 못 놓음")
	ok(Game.place_decor(1, ""), "치우기")
	ok(Game.place_decor(2, "decor_bench"), "치운 뒤 다시 놓기")
	# 저장 후 다시 불러와도 유지
	ok(Game.save_now())
	Game.unload()
	ok(Game.load_profile(1))
	ok(Game.has_item("hat_cap"))
	eq(Game.item_qty("decor_bench"), 2)
	eq(String(Game.decor().get("2", "")), "decor_bench")
	for it in Content.items():
		if String(it.get("kind", "")) == "tool":
			eq(int(it.get("price", 0)), 0, "도구는 팔지 않음(퀘스트로만): " + String(it["id"]))
			continue
		ok(int(it.get("price", 0)) > 0, "가격은 코인으로만: " + String(it["id"]))
		ok(not it.has("cash") and not it.has("chance") and not it.has("random"), "현금·확률 필드 없음: " + String(it["id"]))
