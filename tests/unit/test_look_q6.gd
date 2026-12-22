extends "res://tests/test_case.gd"
## Q6(PLAN_Q): 흐림이 외곽선·색, 보스 안개 막대 대비, 바다 판.


func test_enemy_outline_and_colors() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var e := AdvEnemy.new().setup("t1", EncounterRules.NORMAL, Vector2.ZERO)
	tree.root.add_child(e)
	var outlines := e.find_children("Outline*", "", true, false)
	eq(outlines.size(), 3, "몸 세 덩이마다 외곽선")
	var om := (outlines[0] as MeshInstance3D).material_override as StandardMaterial3D
	eq(om.cull_mode, BaseMaterial3D.CULL_FRONT, "뒤집은 껍데기")
	eq(om.albedo_color, AdvEnemy.OUTLINE, "진한 보라 외곽선")
	ok(AdvEnemy.GREY.b > AdvEnemy.GREY.g, "보랏빛 회색(돌과 다르게)")
	e.apply_status(EncounterRules.FRIEND, false)
	eq(om.albedo_color, AdvEnemy.OUTLINE_FRIEND, "반짝이는 금빛 외곽선")
	e.apply_status(EncounterRules.PASSED, false)
	ok(om.albedo_color.a < 0.5, "지나간 흐림이는 외곽선도 흐리게")
	e.free()


func test_boss_gauge_contrast() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var h := BossHud.new()
	tree.root.add_child(h)
	h.set_gauge(2, 5)
	eq(h.total_cells(), 5)
	var marks := 0
	for c in h.cells:
		if (c as Node).get_node_or_null("Cleared") != null:
			marks += 1
	eq(marks, 2, "걷힌 칸 둘에 ✓")
	# 남은 칸 색과 걷힌 칸 색의 밝기 차이가 크다
	ok(absf(BossHud.FOG.get_luminance() - BossHud.CLEARED.get_luminance()) > 0.4, "안개·걷힘 대비")
	h.free()


func test_sea_plane() -> void:
	var s := MeshKit.sea_plane(Vector3(1, -3, 2), 100.0)
	eq(String(s.name), "Sea")
	eq(s.position, Vector3(1, -3, 2))
	eq(s.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "그림자 없음")
	s.free()
