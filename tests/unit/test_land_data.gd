extends "res://tests/test_case.gd"
## W2 땅 데이터(ADR-020 2·3항): 처음 땅, 바꾸면 덩어리 만들기, 놓은 블록 수·한도, 치우기, 땅 끝, 망가진 기둥.

var t: BlockTypes


func before_all() -> void:
	t = Content.block_types()


func test_terrain_read_without_chunks() -> void:
	var land := LandData.new(t)
	eq(land.get_block(Vector3i(5, -1, 7)), LandTerrain.GRASS)
	eq(land.get_block(Vector3i(-2000, -10, 1999)), LandTerrain.STONE)
	eq(land.get_block(Vector3i(0, 0, 0)), 0)
	eq(land.chunks.size(), 0, "읽기만으로 덩어리를 만들지 않음")
	eq(land.get_block(Vector3i(5000, -1, 0)), 0, "땅 밖은 빈 칸")


func test_set_materializes_and_counts() -> void:
	var land := LandData.new(t)
	var plank := t.num_of("plank")
	var seen: Array = []
	land.block_changed.connect(func(p, o, n): seen.append([p, o, n]))
	ok(land.set_block(Vector3i(3, 0, 3), plank), "나무판 놓기")
	eq(land.chunks.size(), 1, "덩어리 하나 생김")
	eq(land.placed_total, 1, "놓은 블록 1")
	eq(land.get_block(Vector3i(3, 0, 3)), plank)
	eq(seen.size(), 1, "알림 한 번")
	ok(land.set_block(Vector3i(3, -1, 3), 0), "잔디 파기")
	eq(land.placed_total, 1, "판 자리는 세지 않음")
	ok(land.set_block(Vector3i(3, -1, 3), plank), "판 자리에 나무판")
	eq(land.placed_total, 2, "처음 땅과 다른 블록은 셈")
	ok(land.set_block(Vector3i(3, -1, 3), LandTerrain.GRASS), "잔디로 되돌림")
	eq(land.placed_total, 1)
	ok(land.set_block(Vector3i(3, 0, 3), plank), "같은 블록 다시 놓기는 그대로 true")
	eq(seen.size(), 4, "바뀌지 않으면 알림 없음")
	var c := LandData.chunk_of(Vector3i(3, 0, 3))
	eq(int(land.chunk_placed[c]), LandData.count_placed(c, land.chunks[c]), "덩어리 수 = 다시 센 수")
	ok(land.dirty_cols.has(Vector2i(0, 0)), "바뀐 기둥 표시")


func test_negative_coords_and_index() -> void:
	var land := LandData.new(t)
	eq(LandData.chunk_of(Vector3i(-1, -1, -17)), Vector3i(-1, -1, -2))
	eq(LandData.col_of(Vector3i(-1, 0, -65)), Vector2i(-1, -2))
	eq(LandData.local_index(Vector3i(-1, -1, -1)), 15 + 15 * 16 + 15 * 256)
	var p := Vector3i(-2048, 127, -2048)
	ok(land.set_block(p, t.num_of("glass")), "땅 구석 맨 위")
	eq(land.get_block(p), t.num_of("glass"))
	ok(not land.set_block(Vector3i(-2049, 0, 0), 6), "땅 밖은 못 놓음")
	ok(not land.set_block(Vector3i(0, 128, 0), 6), "128층은 못 놓음")
	ok(not land.set_block(Vector3i(0, -33, 0), 0), "−33층은 없음")


func test_limit() -> void:
	var land := LandData.new(t)
	land.placed_total = LandData.MAX_PLACED - 1
	ok(land.set_block(Vector3i(0, 0, 0), 6), "한도 바로 아래는 놓임")
	ok(not land.set_block(Vector3i(1, 0, 0), 6), "200만 개 한도")
	ok(land.set_block(Vector3i(0, 0, 0), 0), "부수기는 됨")
	ok(land.set_block(Vector3i(0, -1, 0), 0), "파기는 한도와 상관없음")


func test_prune_back_to_terrain() -> void:
	var land := LandData.new(t)
	land.set_block(Vector3i(20, 0, 20), 6)
	land.set_block(Vector3i(20, 0, 20), 0)
	eq(land.chunks.size(), 1)
	eq(land.prune_col(Vector2i(0, 0)), 1, "처음 땅과 같아진 덩어리 치움")
	eq(land.chunks.size(), 0)


func test_broken_column_refuses_edit() -> void:
	var land := LandData.new(t)
	land.loader = func(col: Vector2i) -> Dictionary:
		if col == Vector2i(1, 0):
			return {"ok": false, "error": "checksum"}
		return {"ok": true, "chunks": {}, "placed": {}}
	ok(land.set_block(Vector3i(10, 0, 10), 6), "멀쩡한 기둥")
	ok(not land.set_block(Vector3i(70, 0, 10), 6), "망가진 기둥은 바꿀 수 없음")
	ok(land.is_broken_at(Vector3i(100, 5, 50)))
	eq(land.get_block(Vector3i(70, -1, 10)), LandTerrain.GRASS, "망가진 기둥은 처음 땅처럼 보임")
	ok(not land.dirty_cols.has(Vector2i(1, 0)))


func test_top_y() -> void:
	var land := LandData.new(t)
	eq(land.top_y(4, 4), 0, "처음 땅 위는 0층")
	land.set_block(Vector3i(4, 0, 4), 6)
	land.set_block(Vector3i(4, 1, 4), 6)
	eq(land.top_y(4, 4), 2)
	land.set_block(Vector3i(4, 5, 4), t.num_of("water"))
	eq(land.top_y(4, 4), 2, "물은 서는 블록이 아님")
