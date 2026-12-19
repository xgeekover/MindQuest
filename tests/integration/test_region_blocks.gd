extends "res://tests/test_case.gd"
## 그래픽 개편 V4 지역·모험 배경(docs/visual/03 §3·§4, 07 §2): 모험 땅은 블록 하나가 한 색이고 풀 블록 무늬가 없다.
## 칸·충돌은 그대로(모험 테스트·도달 검사가 따로 확인), 겉모습만 둥근 블록이다.


func _mm(root: Node, n: String) -> MultiMeshInstance3D:
	return root.get_node_or_null(n) as MultiMeshInstance3D


func test_stage_ground_has_no_grass_slab() -> void:
	var rows := [
		"..........",
		"...===....",
		"..........",
		"##^###<>|#",
		"##########",
	]
	var grid := StageGrid.parse(rows)
	for theme in ["field", "data", "forest"]:
		var t := StageBuilder.build(grid, theme)
		ok(t.get_node_or_null("Grass") == null, "%s: 갈색 블록 위 초록 판(풀 블록 무늬) 없음" % theme)
		var g := _mm(t, "Ground")
		ok(g != null and g.material_override == BlockKit.plastic_glow_vc(), "%s: 둥근 플라스틱 블록 땅" % theme)
		ok(g.multimesh.mesh is ArrayMesh, "%s: 둥근 블록 메시" % theme)
		var ab: AABB = g.multimesh.mesh.get_aabb()
		ok(ab.size.is_equal_approx(Vector3(1, 1, StageBuilder.DEPTH)), "%s: 칸 크기 그대로 %s" % [theme, ab.size])
		# 맨 위 블록은 "top" 색, 그 아래는 같은 계열의 다른 색(한 블록 = 한 색)
		var th: Dictionary = StageBuilder.THEMES[theme]
		var cols: PackedColorArray = g.get_meta("colors")
		var top := Color(th["top"])
		var dirt := Color(th["dirt"])
		var tops := 0
		var browns := 0
		for c in cols:
			for k in 5:
				if c.is_equal_approx(top.lerp(top.darkened(0.08), float(k) / 5.0)):
					tops += 1
			if c.is_equal_approx(dirt) and theme != "data":
				browns += 1
		ok(tops >= 6, "%s: 맨 위 블록 %d개가 위 색" % [theme, tops])
		for n in ["Planks", "Thorns", "Belts", "Vines", "Hills", "Clouds"]:
			var m := _mm(t, n)
			if m:
				ok(m.material_override == BlockKit.plastic_glow_vc(), "%s %s 블록 재질" % [theme, n])
		t.free()


func test_stage_hill_mesh_is_stepped() -> void:
	var m := StageBuilder._hill_mesh()
	var ab := m.get_aabb()
	ok(absf(ab.size.y - 1.0) < 0.01 and absf(ab.size.x - 2.0) < 0.01, "먼 산 메시 높이 1·폭 2 %s" % ab.size)


func test_goal_lantern_one_draw() -> void:
	var g := StageBuilder.goal_lantern(Vector2(3, 2))
	var geoms := g.find_children("*", "MeshInstance3D", true, false)
	eq(geoms.size(), 1, "큰 등불 그리기 1번(이름표 빼고)")
	ok(g.find_child("*", true, false) != null)
	eq(String(g.name), "GoalLantern")
	g.free()


func test_props_blocks() -> void:
	var p := StageProps.new()
	p.lanterns = [{"id": "l1", "feet": Vector2(2, 1)}]
	p.fruits = [{"id": "fruit1", "feet": Vector2(3, 1)}]
	p.feathers = [{"id": "feather1", "feet": Vector2(4, 1)}]
	p.flowers = [{"id": "flower1", "feet": Vector2(5, 1)}]
	p.cards = [{"id": "codex1", "feet": Vector2(6, 1)}]
	p.movers = [{"id": "b1", "x": 7.0, "y": 1.0, "w": 2.0, "base_y": 1.0, "rise": 2.0, "period": 3.0}]
	p.scale_pans = [{"id": "p1", "x": 10.0, "base_y": 1.0, "w": 2.0}]
	p.clouds = [Vector2i(12, 1)]
	Engine.get_main_loop().root.add_child(p)
	for n in ["Fruit_fruit1", "Feather_feather1", "Flower_flower1", "Card_codex1", "Book_b1", "Pan_p1"]:
		var node := p.get_node_or_null(n)
		ok(node != null, n)
		if node:
			eq(node.find_children("*", "GeometryInstance3D", true, false).size(), 1, n + " 그리기 1번")
	p.set_lantern("l1", true)
	var lamp := p.get_node("Lantern_l1/Lamp") as MeshInstance3D
	ok((lamp.material_override as StandardMaterial3D).emission_enabled, "등불 켜면 빛남")
	p.set_lantern("l1", false)
	ok(not (lamp.material_override as StandardMaterial3D).emission_enabled, "끄면 꺼짐")
	ok(p.item_visible("fruit1"))
	p.hide_item("fruit1")
	ok(not p.item_visible("fruit1"), "주운 열매 숨김 그대로")
	ok(p.get_node_or_null("CloudTiles") is MultiMeshInstance3D, "구름 발판은 MultiMesh 하나 그대로")
	p.queue_free()
	await Engine.get_main_loop().process_frame


func test_enemy_and_boss_keep_shape_plastic() -> void:
	var e := AdvEnemy.new()
	e.feet = Vector2(2, 1)
	Engine.get_main_loop().root.add_child(e)
	ok(is_equal_approx(e._mat.roughness, BlockKit.PLASTIC_ROUGH + 0.12), "흐림이 재질은 플라스틱(OD-V09 A)")
	ok(e.find_children("*", "MeshInstance3D", true, false).any(func(m): return (m as MeshInstance3D).mesh is SphereMesh), "흐림이 모양은 공 그대로")
	e.queue_free()
	await Engine.get_main_loop().process_frame
