extends "res://tests/test_case.gd"
## 그래픽 개편 V3 마을 배경(docs/visual/03 VR-31~37): 블록 굽기, 바닥 타일, 언덕, 시설 한 덩어리, 가까운 이름표만.


func _geoms(n: Node) -> Array:
	return n.find_children("*", "GeometryInstance3D", true, false)


func _tris(m: Mesh) -> int:
	var a := m.surface_get_arrays(0)
	if a[Mesh.ARRAY_INDEX] != null:
		return (a[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
	return (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3


func test_edge_box_and_tile_meshes() -> void:
	var m := BlockKit.edge_box_mesh(Vector3(2.0, 1.0, 0.5), 0.1)
	var ab := m.get_aabb()
	ok(ab.size.is_equal_approx(Vector3(2.0, 1.0, 0.5)), "둥근 블록 크기는 그대로 %s" % ab.size)
	eq(_tris(m), 108, "나눔 3: 삼각형 108")
	ok(BlockKit.edge_box_mesh(Vector3(2.0, 1.0, 0.5), 0.1) == m, "같은 블록은 메시를 같이 씀")
	var t := BlockKit.tile_mesh(2.0, 0.5, 0.1)
	eq(_tris(t), 22, "바닥 타일 삼각형 22(바닥 면 없음)")
	var tb := t.get_aabb()
	ok(is_equal_approx(tb.end.y, 0.0) and is_equal_approx(tb.size.x, 2.0), "타일 윗면 높이 0, 폭 2")


func test_bake_blocks_one_draw_with_glow() -> void:
	var n := Node3D.new()
	n.add_child(MeshKit.box(Vector3(1, 1, 1), Color("#ff0000")))
	n.add_child(MeshKit.sphere(0.4, Color("#00ff00"), Vector3(0, 1, 0), 1.5))
	n.add_child(MeshKit.cylinder(0.2, 1.0, Color("#0000ff"), Vector3(1, 0, 0)))
	n.add_child(MeshKit.cone(1.0, 1.6, Color("#ffff00"), Vector3(-1, 0, 0)))
	n.add_child(MeshKit.prism(Vector3(4, 1.2, 3), Color("#ff00ff"), Vector3(0, 3, 0)))
	n.add_child(MeshKit.torus(0.8, 0.95, Color("#00ffff"), Vector3(0, 4, 0), 0.5))
	n.add_child(MeshKit.box(Vector3(1, 1, 1), Color(1, 1, 1, 0.5)))   # 투명은 따로
	n.add_child(MeshKit.text3d("글자"))                                # 글자는 버림
	var out := BlockKit.bake_blocks(n)
	var g := _geoms(out)
	eq(g.size(), 2, "불투명·빛나는 조각은 한 메시, 투명 조각만 따로")
	var baked := out.get_node("Baked") as MeshInstance3D
	ok(baked.material_override == BlockKit.plastic_glow_vc())
	var a := baked.mesh.surface_get_arrays(0)
	var cols: PackedColorArray = a[Mesh.ARRAY_COLOR]
	var uvs: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
	var seen := {}
	var glow_green := 0
	for k in cols.size():
		seen[cols[k].to_html(false)] = true
		if cols[k].to_html(false) == "00ff00" and is_equal_approx(uvs[k].x, 1.5):
			glow_green += 1
	for c in ["ff0000", "00ff00", "0000ff", "ffff00", "ff00ff", "00ffff"]:
		ok(seen.has(c), "색 그대로 " + c)
	ok(glow_green > 0, "빛나는 조각의 세기 1.5가 UV에 남음")
	eq(out.find_children("*", "Label3D", true, false).size(), 0, "글자 없음")
	out.free()


func test_decor_models_are_blocks() -> void:
	for it in Content.items():
		if String(it.get("kind", "")) != "decor":
			continue
		var model := String(it["params"].get("model", ""))
		var n := MeshKit.decor_model(model)
		var g := _geoms(n)
		eq(g.size(), 1, "%s 장식 그리기 1번" % model)
		var a := (g[0] as MeshInstance3D).mesh.surface_get_arrays(0)
		ok(a[Mesh.ARRAY_TEX_UV] != null, "%s 블록 재질 메시" % model)
		n.free()


func test_town_world_blocks() -> void:
	var w := TownWorld.new()
	Engine.get_main_loop().root.add_child(w)
	await Engine.get_main_loop().process_frame
	# 바닥 종류
	eq(w._ground_kind(Vector2(0, 0)), "plaza", "가운데는 광장")
	eq(w._ground_kind(Vector2(7.5, 0)), "rim", "광장 테두리")
	for id in w.sites.keys():
		var p := (w.sites[id] as Node3D).position
		var mid := Vector2(p.x, p.z) * 0.5
		eq(w._ground_kind(mid), "path", "%s 가는 길" % id)
	eq(w._ground_kind(Vector2(30, 30)), "grass")
	eq(w._ground_kind(Vector2(60, 0)), "", "섬 밖")
	var tiles2 := w.get_node("GroundTiles2") as MultiMeshInstance3D
	var tiles1 := w.get_node("GroundTiles1") as MultiMeshInstance3D
	ok(tiles2.multimesh.instance_count > 300 and tiles1.multimesh.instance_count > 100, "바닥 타일 %d + %d" % [tiles2.multimesh.instance_count, tiles1.multimesh.instance_count])
	# 언덕: 옆면에 흙이 보이는 풀 블록 무늬 금지(07 §2) → 모든 언덕 블록은 한 가지 초록 계열
	var hills_n := w.get_node("Hills") as MultiMeshInstance3D
	var hills := hills_n.multimesh
	ok(hills.instance_count > 100, "언덕 블록 %d" % hills.instance_count)
	var hcols: PackedColorArray = hills_n.get_meta("colors")
	eq(hcols.size(), hills.instance_count)
	var bad := ""
	for c in hcols:
		if not (c.g > c.r and c.g > c.b) and bad == "":
			bad = c.to_html()
	ok(bad == "", "언덕은 초록 한 색 블록 " + bad)
	# 길을 막는 부딪힘은 예전 그대로(평평한 땅 상자)
	ok(w.find_children("*", "StaticBody3D", false, false).size() > 0)
	# 시설: 단계와 상관없이 한 덩어리
	for id in w.sites.keys():
		var s: FacilitySite = w.sites[id]
		for st in [0, 1, 2, 3]:
			s.set_stage(st, false)
			var model := s._shell.get_node("Model")
			eq(_geoms(model).size(), 1, "%s 복구 %d 그리기 1번" % [id, st])
		for lv in [4, 5]:
			s.set_upgrade(lv, false)
			eq(_geoms(s._shell.get_node("Model")).size(), 1, "%s 발전 %d 그리기 1번" % [id, lv])
		ok(s._shell.get_child_count() == 1, "%s 겉모습 노드 하나" % id)
		eq(s.find_children("*", "StaticBody3D", true, false).size(), 3, "%s 부딪힘 본관·별관·탑" % id)
		ok(s.interact_point().distance_to(s.global_position) > 4.0, "%s 입구 자리 그대로" % id)
		s.set_upgrade(0, false)
		s.set_stage(0, false)
	# 장식 자리: 받침과 장식이 한 덩어리
	for p in w.plots:
		eq(_geoms(p).size(), 1, "장식 자리 그리기 1번")
	# 이름표: 가까운 것만
	w.player = PlayerController.new() if w.player == null else w.player
	var npc: TownNpc = w.npcs.values()[0]
	var tag: Label3D = null
	for l in npc.find_children("*", "Label3D", true, false):
		if l.is_in_group(TownWorld.NEAR_LABEL):
			tag = l
	ok(tag != null, "주민 이름표는 가까운 것만 그룹")
	w.player.global_position = npc.global_position + Vector3(40, 0, 0)
	w.update_near_labels()
	ok(not tag.visible, "멀리 있으면 주민 이름 숨김")
	w.player.global_position = npc.global_position + Vector3(2, 0, 0)
	w.update_near_labels()
	ok(tag.visible, "가까이 가면 주민 이름 보임")
	var sign: Label3D = w.sites.values()[0]._sign
	ok(not sign.is_in_group(TownWorld.NEAR_LABEL), "시설 이름은 늘 보임(길 찾기)")
	w.queue_free()
	await Engine.get_main_loop().process_frame
