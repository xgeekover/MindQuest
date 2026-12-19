extends "res://tests/test_case.gd"
## W2 덩어리 메시(ADR-020 1항): 드러난 면만, 꼭짓점 그늘, 비침 겉면, 십자 모양, 물 윗면, 처음 땅 한 장,
## 경계 블록을 바꾸면 이웃 덩어리도 다시 만듦, 블록 하나 바꾸기 16ms 이하.

var t: BlockTypes


func before_all() -> void:
	t = Content.block_types()


func _tris(m: ArrayMesh, s: int = 0) -> int:
	if m == null or s >= m.get_surface_count():
		return 0
	return m.surface_get_array_index_len(s) / 3


func _verts(m: ArrayMesh, s: int = 0) -> PackedVector3Array:
	return m.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]


func test_single_block_in_air() -> void:
	var land := LandData.new(t)
	land.set_block(Vector3i(5, 3, 5), t.num_of("plank"))
	var m := LandMesher.build_chunk(land, Vector3i(0, 0, 0))
	ok(m != null)
	eq(m.get_surface_count(), 1, "불투명 겉면만")
	eq(_tris(m), 12, "면 6개 = 삼각형 12")
	eq(int(m.get_meta("clear_surface")), -1)


func test_two_blocks_share_face_and_ground_hides_bottom() -> void:
	var land := LandData.new(t)
	land.set_block(Vector3i(5, 3, 5), 6)
	land.set_block(Vector3i(6, 3, 5), 6)
	eq(_tris(LandMesher.build_chunk(land, Vector3i(0, 0, 0))), 20, "맞닿은 면 2개 빠짐(10면)")
	var land2 := LandData.new(t)
	land2.set_block(Vector3i(5, 0, 5), 6)
	eq(_tris(LandMesher.build_chunk(land2, Vector3i(0, 0, 0))), 10, "땅 위 블록은 바닥 면 없음(5면)")


func test_ambient_occlusion_corner() -> void:
	var land := LandData.new(t)
	land.set_block(Vector3i(5, 0, 5), 6)
	land.set_block(Vector3i(6, 1, 5), 6)   # 윗면 한쪽 위를 막음
	var m := LandMesher.build_chunk(land, Vector3i(0, 0, 0))
	var arr := m.surface_get_arrays(0)
	var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var ns: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	var uv2: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV2]
	var dark := 0
	var bright := 0
	for i in vs.size():
		if ns[i].y > 0.99 and vs[i].y == 1.0 and vs[i].x >= 5.0 and vs[i].x <= 6.0 and vs[i].z >= 5.0 and vs[i].z <= 6.0:
			if vs[i].x == 6.0:
				ok(uv2[i].x < 1.0, "막힌 쪽 꼭짓점은 어두움")
				dark += 1
			else:
				eq(uv2[i].x, 1.0, "열린 쪽은 밝음")
				bright += 1
	eq(dark, 2)
	eq(bright, 2)


func test_glass_and_water_go_clear_surface() -> void:
	var land := LandData.new(t)
	land.set_block(Vector3i(2, 0, 2), 6)
	land.set_block(Vector3i(3, 0, 2), t.num_of("glass"))
	land.set_block(Vector3i(4, 0, 2), t.num_of("glass"))
	var m := LandMesher.build_chunk(land, Vector3i(0, 0, 0))
	eq(m.get_surface_count(), 2, "불투명 + 비침")
	eq(int(m.get_meta("clear_surface")), 1)
	eq(_tris(m, 0), 10, "나무판은 유리 쪽 면도 그림(유리는 비침)")
	eq(_tris(m, 1), 14, "유리 둘: 맞닿은 면·나무판 쪽 면·바닥 빼고 7면")
	var land2 := LandData.new(t)
	land2.set_block(Vector3i(2, -1, 2), t.num_of("water"))   # 판 자리에 물
	var m2 := LandMesher.build_chunk(land2, Vector3i(0, -1, 0))
	eq(int(m2.get_meta("clear_surface")), 1)
	var vs := _verts(m2, 1)
	var top_seen := false
	for v in vs:
		if absf(v.y - (15 + LandMesher.WATER_TOP)) < 0.001:
			top_seen = true
	ok(top_seen, "물 윗면은 조금 낮게")
	eq(_tris(m2, 1), 2, "물은 위만 드러남(옆·아래는 흙)")


func test_cross_shape() -> void:
	# W3: 작은 장식은 납작한 십자 판 대신 작은 상자(묘목 3개, 모닥불 4개 × 6면 × 삼각형 2)
	var land := LandData.new(t)
	land.set_block(Vector3i(1, 0, 1), t.num_of("sapling"))
	var m := LandMesher.build_chunk(land, Vector3i(0, 0, 0))
	eq(_tris(m), 36, "묘목 = 줄기·잎·잎끝 상자 3개")
	eq(t.look[t.num_of("sapling")], BlockTypes.LOOK_PLANT)
	eq(t.look[t.num_of("campfire")], BlockTypes.LOOK_FIRE)
	var land2 := LandData.new(t)
	land2.set_block(Vector3i(1, 0, 1), t.num_of("campfire"))
	var m2 := LandMesher.build_chunk(land2, Vector3i(0, 0, 0))
	eq(_tris(m2), 48, "모닥불 = 장작 둘·불꽃 둘")
	var uv2: PackedVector2Array = m2.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV2]
	var lit := 0
	var dark := 0
	for u in uv2:
		if u.y > 0.0:
			lit += 1
		else:
			dark += 1
	ok(lit > 0 and dark > 0, "불꽃만 빛나고 장작은 안 빛남")
	# 감는 방향이 정육면체 면과 같은 규칙인지(앞면이 바깥): 첫 삼각형 법선 방향 비교
	ok(_wind(m) == _wind(_cube_mesh()), "작은 상자 면 감기 = 블록 면 감기")


func _wind(m: ArrayMesh) -> int:
	var a := m.surface_get_arrays(0)
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var c := (v[idx[1]] - v[idx[0]]).cross(v[idx[2]] - v[idx[0]])
	return 1 if c.dot(n[idx[0]]) > 0.0 else -1


func _cube_mesh() -> ArrayMesh:
	var land := LandData.new(t)
	land.set_block(Vector3i(1, 3, 1), t.num_of("plank"))
	return LandMesher.build_chunk(land, Vector3i(0, 0, 0))


func test_pristine_chunks() -> void:
	var land := LandData.new(t)
	eq(LandMesher.build_chunk(land, Vector3i(0, 0, 0)), null, "빈 하늘 덩어리는 메시 없음")
	eq(LandMesher.build_chunk(land, Vector3i(0, -2, 0)), null, "둘러싸인 땅속은 메시 없음")
	var m := LandMesher.build_chunk(land, Vector3i(0, -1, 0))
	eq(_tris(m), 512, "처음 땅 덩어리를 그냥 만들면 윗면 256칸")
	var g := LandMesher.ground_mesh(t, [Vector2i(0, 0), Vector2i(-3, 3)])
	eq(_tris(g), 4, "처음 땅 한 장 = 덩어리마다 네모 하나")
	var uv: PackedVector2Array = g.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV]
	ok(uv.has(Vector2(16, 16)), "윗면 한 장 UV 0~16(칸마다 모서리)")
	ok(_verts(g).has(Vector3(-48, 0, 48)), "덩어리 자리(땅 원점 기준)")
	var land2 := LandData.new(t)
	land2.set_block(Vector3i(0, -1, 0), 0)
	eq(_tris(LandMesher.build_chunk(land2, Vector3i(-1, -1, 0))), 512 + 2 * 1, "옆 덩어리에서 판 자리 쪽 옆면 1개가 더 드러남")


func test_edge_of_world_faces() -> void:
	var land := LandData.new(t)
	land.set_block(Vector3i(2047, 0, 5), 6)
	eq(_tris(LandMesher.build_chunk(land, Vector3i(127, 0, 0))), 10, "땅 끝 블록도 바깥쪽 면을 그림")


func test_view_rebuilds_neighbors_and_timing() -> void:
	var land := LandData.new(t)
	var view := LandView.new()
	view.setup(land, 1)
	Engine.get_main_loop().root.add_child(view)
	view.focus(Vector3(8, 0, 8))
	view.rebuild_now()
	eq(view.chunk_nodes.size(), 0, "처음 땅만 있으면 덩어리 메시 없음")
	ok(view.ground_node != null, "처음 땅 윗면 메시 하나")
	eq(view.ground_quads, 9 * 16, "보이는 기둥 3×3 × 덩어리 16 = 윗면 144장을 한 메시로")
	eq(view.surface_count(), 1, "처음 땅만 있으면 드로우콜 1")
	# 덩어리 경계(x=15)에 놓기 → 그 덩어리와 오른쪽 덩어리
	land.set_block(Vector3i(15, 0, 4), 6)
	ok(view._dirty_chunks.has(Vector3i(0, 0, 0)) and view._dirty_chunks.has(Vector3i(1, 0, 0)), "경계면 이웃도 다시 만듦")
	ok(view._urgent.has(Vector3i(1, 0, 0)), "면 이웃은 바로")
	var ms := view.rebuild_now()
	ok(view.chunk_nodes.has(Vector3i(0, 0, 0)), "블록 덩어리 메시")
	ok(not view.chunk_nodes.has(Vector3i(1, 0, 0)), "옆 덩어리는 그릴 것이 없음")
	# 땅을 파면 그 덩어리는 한 장에서 빠지고 따로 그림
	land.set_block(Vector3i(20, -1, 4), 0)
	var ms2 := view.rebuild_now()
	ok(view.chunk_nodes.has(Vector3i(1, -1, 0)), "판 덩어리는 따로 메시")
	ok(view.chunk_nodes.has(Vector3i(0, -1, 0)), "판 덩어리 옆 땅속 덩어리도 옆면 메시")
	eq(view.ground_quads, 9 * 16 - 5, "판 덩어리와 옆 네 덩어리는 한 장에서 빠짐")
	# 모서리 칸(0,0,0 쪽)을 바꾸면 면 이웃만 바로, 꼭짓점 그늘 이웃은 나눠서
	land.set_block(Vector3i(16, 0, 16), 6)
	ok(view._urgent.has(Vector3i(1, 0, 0)) and view._urgent.has(Vector3i(0, 0, 1)), "면 이웃")
	ok(not view._urgent.has(Vector3i(0, 0, 0)) and view._dirty_chunks.has(Vector3i(0, 0, 0)), "대각 이웃은 나중")
	view.rebuild_urgent()
	ok(view._dirty_chunks.has(Vector3i(0, 0, 0)), "대각 이웃은 아직 남음")
	view.rebuild_now()
	print("  [측정] 놓기 다시 만들기 %.1fms, 파기 다시 만들기 %.1fms" % [ms, ms2])
	# 블록 하나 바꾸기: 판 덩어리 안에서 다시 하나 더
	land.set_block(Vector3i(21, -1, 4), 0)
	var ms3 := view.rebuild_now()
	print("  [측정] 땅속 덩어리 블록 하나 바꾸기 %.1fms" % ms3)
	ok(ms3 <= 16.0, "블록 하나 바꾸기 16ms 이하(%.1fms)" % ms3)
	view.queue_free()
