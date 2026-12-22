extends "res://tests/test_case.gd"
## Y5 블록 윗면 이어 붙이기(PLAN_Y P3-2): 같은 블록이 같은 높이로 붙은 쪽 모서리는 비트로 표시해
## 셰이더가 홈을 그리지 않는다. 다른 블록·높이가 다른 이웃·위가 막힌 이웃 쪽은 예전처럼 모서리.
## 처음 땅 한 장은 모든 쪽이 이어짐. 옆면·비침 면은 그대로. 꺼진 시설 색·하늘 설정.

var t: BlockTypes


func before_all() -> void:
	t = Content.block_types()


## 덩어리 메시에서 윗면(법선 +y) 중 블록 칸(x, z)의 꼭짓점 색 알파들
func _top_alphas(m: ArrayMesh, x: int, y: int, z: int) -> Array:
	var arr := m.surface_get_arrays(0)
	var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var ns: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	var cs: PackedColorArray = arr[Mesh.ARRAY_COLOR]
	var out: Array = []
	# 면은 꼭짓점 4개씩 붙어 있다. 면 가운데가 그 칸 윗면 가운데인 면만 고른다.
	for f in range(0, vs.size(), 4):
		var ctr := (vs[f] + vs[f + 1] + vs[f + 2] + vs[f + 3]) * 0.25
		if ns[f].y > 0.5 and ctr.distance_to(Vector3(x + 0.5, y + 1.0, z + 0.5)) < 0.01:
			for k in 4:
				out.append(cs[f + k].a)
	return out


func _seams(m: ArrayMesh, x: int, y: int, z: int) -> int:
	var a := _top_alphas(m, x, y, z)
	if a.size() < 4:
		return -1
	# 한 면의 네 꼭짓점은 같은 값이어야 한다(셰이더가 면 안에서 섞지 않게)
	var first := LandMesher.seams_of(float(a[0]))
	for v in a:
		if LandMesher.seams_of(float(v)) != first:
			return -2
	return first


func test_01_single_block_all_edges() -> void:
	var land := LandData.new(t)
	land.set_block(Vector3i(5, 3, 5), t.num_of("plank"))
	var m := LandMesher.build_chunk(land, Vector3i(0, 0, 0))
	eq(_seams(m, 5, 3, 5), 0, "혼자 있는 블록은 네 모서리 모두 그림(예전과 같음)")


func test_02_same_block_flush_neighbors() -> void:
	var land := LandData.new(t)
	var p := t.num_of("plank")
	land.set_block(Vector3i(5, 3, 5), p)
	land.set_block(Vector3i(4, 3, 5), p)   # x-
	land.set_block(Vector3i(6, 3, 5), p)   # x+
	land.set_block(Vector3i(5, 3, 6), p)   # z+
	land.set_block(Vector3i(5, 3, 4), p)   # z-
	var m := LandMesher.build_chunk(land, Vector3i(0, 0, 0))
	eq(_seams(m, 5, 3, 5), LandMesher.SEAM_ALL, "네 쪽 모두 같은 높이 같은 블록이면 홈 없음")
	eq(_seams(m, 4, 3, 5), 2, "왼쪽 블록은 x+ 쪽만 이어짐")
	eq(_seams(m, 6, 3, 5), 1, "오른쪽 블록은 x- 쪽만 이어짐")
	eq(_seams(m, 5, 3, 6), 8, "z+ 블록은 z- 쪽만 이어짐")
	eq(_seams(m, 5, 3, 4), 4, "z- 블록은 z+ 쪽만 이어짐")


func test_03_different_block_or_height_keeps_edge() -> void:
	var land := LandData.new(t)
	var p := t.num_of("plank")
	var other := t.num_of("brick")
	ok(other != p and other > 0, "다른 블록 종류")
	land.set_block(Vector3i(5, 3, 5), p)
	land.set_block(Vector3i(6, 3, 5), other)      # 다른 종류 → 모서리
	land.set_block(Vector3i(4, 3, 5), p)
	land.set_block(Vector3i(4, 4, 5), p)          # 왼쪽 이웃 위가 막힘 → 높이가 다름 → 모서리
	land.set_block(Vector3i(5, 2, 6), p)          # 한 칸 아래 이웃 → 이어지지 않음
	var m := LandMesher.build_chunk(land, Vector3i(0, 0, 0))
	eq(_seams(m, 5, 3, 5), 0, "다른 종류·위가 막힌 이웃·높이가 다른 이웃 쪽은 모서리 그대로")


func test_04_side_and_clear_faces_unchanged() -> void:
	var land := LandData.new(t)
	var p := t.num_of("plank")
	land.set_block(Vector3i(5, 3, 5), p)
	land.set_block(Vector3i(6, 3, 5), p)
	var g := t.num_of("glass")
	land.set_block(Vector3i(8, 3, 5), g)
	land.set_block(Vector3i(9, 3, 5), g)
	var m := LandMesher.build_chunk(land, Vector3i(0, 0, 0))
	var arr := m.surface_get_arrays(0)
	var ns: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	var cs: PackedColorArray = arr[Mesh.ARRAY_COLOR]
	var side_ok := true
	for i in ns.size():
		if ns[i].y < 0.5 and not is_equal_approx(cs[i].a, 1.0):
			side_ok = false
	ok(side_ok, "옆면·밑면은 알파 1(예전처럼 네 모서리)")
	var ci := int(m.get_meta("clear_surface"))
	ok(ci >= 0, "비침 겉면 있음")
	var ca: PackedColorArray = m.surface_get_arrays(ci)[Mesh.ARRAY_COLOR]
	ok(absf(ca[0].a - float(LandMesher.CLEAR_ALPHA["glass"])) < 0.01, "유리 알파는 비침 정도 그대로")


func test_05_ground_sheet_seamless() -> void:
	var m := LandMesher.ground_mesh(t, [Vector2i(0, 0)])
	var cs: PackedColorArray = m.surface_get_arrays(0)[Mesh.ARRAY_COLOR]
	for c in cs:
		eq(LandMesher.seams_of(c.a), LandMesher.SEAM_ALL, "처음 땅은 칸 사이 홈 없음")
	ok(cs[0].r > 0.0 and cs[0].g > 0.0, "잔디 색은 그대로")


func test_06_shader_and_sleep_colors() -> void:
	var sh := load("res://assets/shaders/block_voxel.gdshader") as Shader
	ok(sh != null and sh.code.contains("seams") and sh.code.contains("cell_vary"), "셰이더에 이음 비트·칸 색")
	var mat := ShaderMaterial.new()
	mat.shader = sh
	var cv = mat.get_shader_parameter("cell_vary")
	ok(cv == null or (float(cv) > 0.0 and float(cv) <= 0.08), "칸 색 차이는 작게")
	# 꺼진 시설: 회색 대신 푸른 회색 + 시설 색 조금(채도가 낮지만 0은 아님)
	for col in [Color("#3B6FE0"), Color("#2E9B57"), Color("#D9822B")]:
		var s := FacilitySite.sleep_color(col)
		ok(s.s > 0.08 and s.s < 0.45, "잠든 색 채도 낮음(%.2f)" % s.s)
		ok(s.v > 0.5 and s.v < 0.8, "잠든 색 밝기 중간(%.2f)" % s.v)
	ok(FacilitySite.sleep_color(Color("#3B6FE0")) != FacilitySite.sleep_color(Color("#D9822B")), "시설마다 잠든 색이 조금 다름")


func test_07_town_sky_and_glow_quality() -> void:
	var tree: SceneTree = Engine.get_main_loop()
	var old_q := Settings.graphics_quality
	Settings.graphics_quality = 1
	var w := TownWorld.new()
	tree.root.add_child(w)
	await tree.process_frame
	var env: Environment = w._env.environment
	eq(env.background_mode, Environment.BG_SKY, "하늘 그라데이션")
	ok(env.sky != null and env.sky.sky_material is ProceduralSkyMaterial, "하늘 재질")
	eq(env.ambient_light_source, Environment.AMBIENT_SOURCE_COLOR, "주변광은 예전처럼 색")
	eq(env.tonemap_mode, Environment.TONE_MAPPER_LINEAR, "톤 매핑 그대로")
	ok(not w._sun.shadow_enabled, "해 그림자는 끔(ADR-006, Y0 시험 렌더)")
	ok(not env.glow_enabled, "보통 품질: 빛 번짐 없음")
	Settings.graphics_quality = 2
	w.apply_env_quality()
	ok(env.glow_enabled, "높음 품질: 빛 번짐")
	Settings.graphics_quality = old_q
	w.apply_env_quality()
	w.queue_free()
	await tree.process_frame
