extends "res://tests/test_case.gd"
## 드로우콜 절약용 메시 굽기(MeshKit.bake·multimesh)가 모양·색을 잃지 않는지 확인한다(NFR-02, ADR-006).


func _geoms(n: Node, out: Array = []) -> Array:
	if n is GeometryInstance3D:
		out.append(n)
	for ch in n.get_children():
		_geoms(ch, out)
	return out


func test_balloon_bakes_to_one_draw() -> void:
	var n := MeshKit.decor_model("balloon")
	var g := _geoms(n)
	eq(g.size(), 1, "풍선 7개가 메시 1개로 합쳐져요")
	var mesh: Mesh = (g[0] as MeshInstance3D).mesh
	var cols: PackedColorArray = mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR]
	var uniq := {}
	for c in cols:
		uniq[c.to_html()] = true
	eq(uniq.size(), 5, "풍선 다섯 가지 색이 그대로 남아요")
	n.free()


func test_glow_parts_stay_glowing() -> void:
	# V3: 빛나는 전구도 기둥과 한 메시로 굽고, 빛 세기는 꼭짓점 UV.x에 담는다(BlockKit.bake_blocks).
	var n := MeshKit.decor_model("lamp")
	var g := _geoms(n)
	eq(g.size(), 1, "가로등은 기둥과 전구가 한 메시(그리기 1번)")
	var mi := g[0] as MeshInstance3D
	ok(mi.material_override == BlockKit.plastic_glow_vc(), "빛 세기를 읽는 블록 재질")
	var uv: PackedVector2Array = mi.mesh.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV]
	var lit := 0
	var dark := 0
	for u in uv:
		if u.x > 1.5:
			lit += 1
		elif u.x == 0.0:
			dark += 1
	ok(lit > 0, "전구 꼭짓점은 빛남(세기 2)")
	ok(dark > 0, "기둥 꼭짓점은 빛나지 않음")
	n.free()


func test_nested_bake_keeps_vertex_colors() -> void:
	var n := MeshKit.decor_model("flowerbed")   # 꽃밭(이미 구운 꽃무더기)을 다시 굽는다
	var g := _geoms(n)
	eq(g.size(), 1, "꽃밭은 메시 1개")
	var cols: PackedColorArray = (g[0] as MeshInstance3D).mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR]
	var has_pink := false
	for c in cols:
		if c.is_equal_approx(Color("#ff6f91")):
			has_pink = true
	ok(has_pink, "안쪽 꽃 색(분홍)이 흰색으로 덮이지 않아요")
	n.free()


func test_every_decor_model_bakes() -> void:
	for it in Content.items():
		var model := String(it.get("params", {}).get("model", ""))
		if model == "":
			continue
		var n := MeshKit.decor_model(model)
		var g := _geoms(n)
		ok(g.size() >= 1 and g.size() <= 3, "%s 장식 드로우 %d개(1~3)" % [model, g.size()])
		n.free()


func test_multimesh_counts() -> void:
	var xf := [Transform3D.IDENTITY, Transform3D(Basis.IDENTITY, Vector3(1, 0, 0))]
	var mmi := MeshKit.multimesh(BoxMesh.new(), xf, [Color.RED, Color.BLUE])
	eq(mmi.multimesh.instance_count, 2, "인스턴스 2개")
	# 헤드리스(더미 렌더러)는 인스턴스 색을 되돌려 주지 않아 색 자체는 화면 캡처로 확인했다(TEST_REPORT).
	ok(mmi.multimesh.use_colors, "인스턴스별 색을 쓰도록 설정")
	ok((mmi.material_override as StandardMaterial3D).vertex_color_use_as_albedo, "재질이 인스턴스 색을 받아요")
	mmi.free()
