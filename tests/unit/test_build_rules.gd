extends "res://tests/test_case.gd"
## W2 가방·놓기·파기 규칙(OD-W04 B "주운 만큼만", OD-W06 땅 파기·물·나무).

var t: BlockTypes


func before_all() -> void:
	t = Content.block_types()


func test_bag() -> void:
	var bag := {}
	eq(BuildBag.add(bag, "plank", 5), 5)
	eq(BuildBag.count(bag, "plank"), 5)
	ok(BuildBag.take(bag, "plank", 2))
	eq(BuildBag.count(bag, "plank"), 3)
	ok(not BuildBag.take(bag, "plank", 4), "모자라면 못 꺼냄")
	ok(BuildBag.take(bag, "plank", 3))
	ok(not bag.has("plank"), "0개면 칸을 비움")
	eq(BuildBag.add(bag, "dirt", 10000), 9999, "한 칸 9,999개")
	eq(BuildBag.add(bag, "dirt", 1), 0, "꽉 차면 안 들어감")
	var s := BuildBag.sanitize({"a": 3, "b": -1, "c": 20000, "d": "x", "future_block": 7})
	eq(s, {"a": 3, "c": 9999, "future_block": 7}, "정리: 음수·글자 버림, 모르는 id는 둠")
	var raw := {"a": 3.0, "b": -1, "c": 20000, "d": "x"}
	var same := raw
	BuildBag.sanitize_in_place(raw)
	ok(is_same(raw, same), "그 자리에서 정리(같은 사전)")
	eq(raw, {"a": 3, "c": 9999}, "그 자리 정리 결과")


func test_place_and_dig() -> void:
	var land := LandData.new(t)
	var bag := {"plank": 2}
	var r := BuildRules.place(land, bag, Vector3i(0, 0, 0), "plank")
	ok(r["ok"], "놓기")
	eq(BuildBag.count(bag, "plank"), 1, "가방에서 하나 줄어듦")
	eq(BuildRules.place(land, bag, Vector3i(0, 0, 0), "plank")["reason"], "occupied", "있는 자리")
	eq(BuildRules.place(land, bag, Vector3i(1, 0, 0), "glass")["reason"], "empty_bag", "가방에 없음")
	r = BuildRules.dig(land, bag, Vector3i(0, 0, 0))
	ok(r["ok"], "부수기")
	eq(BuildBag.count(bag, "plank"), 2, "돌려받음")
	r = BuildRules.dig(land, bag, Vector3i(5, -1, 5))
	ok(r["ok"], "잔디 파기")
	eq(r["got"], {"grass": 1}, "잔디는 잔디로")
	eq(land.get_block(Vector3i(5, -1, 5)), 0)
	r = BuildRules.dig(land, bag, Vector3i(5, -10, 5))
	eq(r["got"], {"stone": 1}, "돌 파기")
	eq(BuildRules.dig(land, bag, Vector3i(5, -32, 5))["reason"], "unbreakable", "단단한 바닥")
	eq(BuildRules.dig(land, bag, Vector3i(5, 3, 5))["reason"], "empty")
	eq(BuildRules.place(land, {"bedrock": 1}, Vector3i(9, 0, 9), "bedrock")["reason"], "not_placeable")
	eq(BuildRules.place(land, {"plank": 1}, Vector3i(2048, 0, 0), "plank")["reason"], "edge")
	eq(BuildRules.place(land, {"zzz": 1}, Vector3i(1, 0, 1), "zzz")["reason"], "unknown")


func test_water_replace() -> void:
	var land := LandData.new(t)
	var bag := {"water": 1, "plank": 1}
	ok(BuildRules.place(land, bag, Vector3i(2, 0, 2), "water")["ok"])
	eq(BuildBag.count(bag, "water"), 0)
	var r := BuildRules.place(land, bag, Vector3i(2, 0, 2), "plank")
	ok(r["ok"], "물 칸에 블록 놓기")
	eq(r["got"], {"water": 1}, "그 물은 가방으로")
	eq(BuildBag.count(bag, "water"), 1)
	eq(land.get_block(Vector3i(2, 0, 2)), t.num_of("plank"))


func test_support_and_pop() -> void:
	var land := LandData.new(t)
	var bag := {"sapling": 1, "campfire": 1, "plank": 1}
	eq(BuildRules.place(land, bag, Vector3i(0, 3, 0), "sapling")["reason"], "no_support", "공중에 묘목 안 됨")
	ok(BuildRules.place(land, bag, Vector3i(0, 0, 0), "sapling")["ok"], "잔디 위 묘목")
	var r := BuildRules.dig(land, bag, Vector3i(0, -1, 0))
	ok(r["ok"])
	eq(r["got"], {"grass": 1, "sapling": 1}, "받침을 파면 묘목도 가방으로")
	eq(land.get_block(Vector3i(0, 0, 0)), 0)
	ok(BuildRules.place(land, bag, Vector3i(0, -1, 0), "plank")["ok"])
	ok(BuildRules.place(land, bag, Vector3i(0, 0, 0), "campfire")["ok"], "나무판 위 모닥불")


func test_bag_full_blocks_dig() -> void:
	var land := LandData.new(t)
	var bag := {"grass": 9999}
	eq(BuildRules.dig(land, bag, Vector3i(0, -1, 0))["reason"], "bag_full", "가방이 꽉 차면 파지 않음")
	eq(land.get_block(Vector3i(0, -1, 0)), LandTerrain.GRASS, "땅은 그대로")
	bag = {"grass": 9998, "sapling": 1}
	ok(BuildRules.place(land, bag, Vector3i(0, 0, 0), "sapling")["ok"])
	bag["sapling"] = 9999
	eq(BuildRules.dig(land, bag, Vector3i(0, -1, 0))["reason"], "bag_full", "위 묘목 자리도 확인")


func test_tree_growth() -> void:
	var land := LandData.new(t)
	var bag := {"sapling": 1}
	ok(BuildRules.place(land, bag, Vector3i(10, 0, 10), "sapling")["ok"])
	ok(TreeGrowth.grow(land, Vector3i(10, 0, 10)), "묘목이 나무로")
	var log := t.num_of("log")
	var leaf := t.num_of("leaves")
	for y in 4:
		eq(land.get_block(Vector3i(10, y, 10)), log, "줄기 %d" % y)
	eq(land.get_block(Vector3i(10, 5, 10)), leaf, "꼭대기 잎")
	eq(land.get_block(Vector3i(12, 3, 10)), leaf, "옆 잎")
	eq(land.get_block(Vector3i(12, 3, 12)), 0, "모서리는 비움")
	var s := TreeGrowth.shape(Vector3i(10, 0, 10), 4)
	eq(s["trunk"].size(), 4)
	# 같은 자리 다시 키우면 같은 모양(무작위 없음)
	var land2 := LandData.new(t)
	land2.set_block(Vector3i(10, 0, 10), t.num_of("sapling"))
	land2.set_block(Vector3i(13, 2, 10), t.num_of("brick"))
	ok(TreeGrowth.grow(land2, Vector3i(10, 0, 10)))
	eq(land2.get_block(Vector3i(13, 2, 10)), t.num_of("brick"), "지은 블록은 잎으로 덮지 않음")
	var land3 := LandData.new(t)
	land3.set_block(Vector3i(0, 0, 0), t.num_of("sapling"))
	land3.set_block(Vector3i(0, 2, 0), t.num_of("brick"))
	ok(not TreeGrowth.grow(land3, Vector3i(0, 0, 0)), "줄기 자리가 막히면 안 자람")
	eq(land3.get_block(Vector3i(0, 0, 0)), t.num_of("sapling"))
	ok(not TreeGrowth.grow(land3, Vector3i(5, 0, 5)), "빈 칸은 안 자람")
