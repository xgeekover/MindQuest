extends "res://tests/test_case.gd"
## W2 블록 종류 팩(ADR-020, docs/world3d/02 §5): 고정 번호표, 성질 표, 처음 땅 층, 처음 가방.


func _types() -> BlockTypes:
	return Content.block_types()


func test_pack_loaded() -> void:
	ok(Content.has_pack("build"), "build 팩을 읽음")
	eq(Content.build_blocks().size(), 60, "W2 블록 18종 + W3 순간이동 문 + W4 색 블록 16종 + W5 빛 8·자연 8·모양 9")
	eq(Content.build_blocks().filter(func(b): return String(b.get("group", "")) == "light").size(), 8, "W5 빛 블록")
	eq(Content.build_blocks().filter(func(b): return String(b.get("group", "")) == "shape").size(), 9, "W5 모양 블록(보스)")
	eq(Content.block_types().num_of("lamp_warm"), 64, "빛 블록 번호는 64부터")
	eq(Content.block_types().num_of("moss"), 96, "자연 블록 번호는 96부터")
	eq(Content.block_types().num_of("pillar_white"), 128, "모양 블록 번호는 128부터")
	eq(Content.build_blocks().filter(func(b): return String(b.get("group", "")) == "color").size(), 16, "W4 색 블록(탐험으로 열기)")
	eq(Content.block_types().num_of("c_red"), 32, "색 블록 번호는 32부터")
	var nums := {}
	for b in Content.build_blocks():
		ok(not nums.has(int(b["num"])), "번호 겹침 없음 " + String(b["id"]))
		nums[int(b["num"])] = true


func test_frozen_numbers() -> void:
	# 땅 파일에 번호가 적히므로 고정 번호표와 같아야 한다
	var j = JSON.parse_string(FileAccess.get_file_as_string("res://tools/build_block_numbers.json"))
	ok(typeof(j) == TYPE_DICTIONARY, "번호표 읽음")
	var t := _types()
	for id in j["numbers"].keys():
		eq(t.num_of(String(id)), int(j["numbers"][id]), "번호 고정 " + String(id))
	eq(t.num_of("grass"), LandTerrain.GRASS)
	eq(t.num_of("dirt"), LandTerrain.DIRT)
	eq(t.num_of("stone"), LandTerrain.STONE)
	eq(t.num_of("bedrock"), LandTerrain.BEDROCK)


func test_flags() -> void:
	var t := _types()
	var glass := t.num_of("glass")
	var water := t.num_of("water")
	var sap := t.num_of("sapling")
	var plank := t.num_of("plank")
	eq(t.opaque[plank], 1, "나무판 불투명")
	eq(t.solid[plank], 1)
	eq(t.opaque[glass], 0, "유리는 비침")
	eq(t.solid[glass], 1, "유리는 단단함")
	eq(t.transparent[glass], 1)
	eq(t.liquid[water], 1, "물")
	eq(t.solid[water], 0, "물은 지나감")
	eq(t.shape[sap], BlockTypes.SHAPE_CROSS, "묘목 십자")
	eq(t.solid[sap], 0)
	eq(t.needs_support[sap], 1)
	eq(t.breakable[LandTerrain.BEDROCK], 0, "단단한 바닥은 못 부숨")
	eq(t.placeable[LandTerrain.BEDROCK], 0)
	ok(t.glow[t.num_of("sunset_stone")] > 0.0, "노을 돌은 빛남")
	ok(t.glow[t.num_of("campfire")] > 0.0, "모닥불은 빛남")
	eq(t.drops[plank], plank, "부수면 같은 블록")
	ok(t.top_color[LandTerrain.GRASS] != t.color[LandTerrain.GRASS], "잔디 윗면 색")


func test_unknown_number_is_kept_solid() -> void:
	var t := _types()
	ok(not t.has(200), "200번은 아직 없음")
	eq(t.solid[200], 1, "모르는 번호는 단단한 회색 블록")
	eq(t.opaque[200], 1)
	eq(t.breakable[200], 0, "모르는 블록은 부수지 않음(데이터 보존)")
	eq(t.id_of(200), "")


func test_terrain_layers() -> void:
	eq(LandTerrain.block_at_y(0), 0, "0층 빈 칸")
	eq(LandTerrain.block_at_y(5), 0)
	eq(LandTerrain.block_at_y(-1), LandTerrain.GRASS)
	for y in [-2, -3, -4]:
		eq(LandTerrain.block_at_y(y), LandTerrain.DIRT, "흙 %d" % y)
	for y in [-5, -20, -31]:
		eq(LandTerrain.block_at_y(y), LandTerrain.STONE, "돌 %d" % y)
	eq(LandTerrain.block_at_y(-32), LandTerrain.BEDROCK)
	var tp := LandTerrain.template(-1)
	eq(tp.size(), 4096)
	eq(int(tp[15 * 256 + 3]), LandTerrain.GRASS, "cy -1 맨 위층 잔디")
	eq(int(tp[0]), LandTerrain.STONE, "cy -1 맨 아래층(−16) 돌")
	eq(int(LandTerrain.template(-2)[0]), LandTerrain.BEDROCK, "cy -2 맨 아래층(−32) 단단한 바닥")
	ok(LandTerrain.in_bounds(Vector3i(-2048, -32, 2047)))
	ok(not LandTerrain.in_bounds(Vector3i(2048, 0, 0)))
	ok(not LandTerrain.in_bounds(Vector3i(0, -33, 0)))
	ok(not LandTerrain.in_bounds(Vector3i(0, 128, 0)))


func test_starter_bag() -> void:
	var bag := _types().starter_bag()
	eq(int(bag.get("plank", 0)), 64, "처음 가방 나무판 64")
	eq(int(bag.get("sapling", 0)), 3, "묘목 3")
	ok(not bag.has("bedrock"), "단단한 바닥 없음")
	var total := 0
	for k in bag.keys():
		total += int(bag[k])
		ok(_types().placeable[_types().num_of(k)] == 1, "놓을 수 있는 블록만 " + k)
	eq(total, 174, "처음 가방 합계(검증기 출력과 같음, W3 순간이동 문 2 더함)")
	eq(Content.block_types().portal_num, 19, "순간이동 문 번호")
