extends "res://tests/test_case.gd"
## 3.10.1 구름·사막 마을 그래픽 다듬기: 탈것·이야기 중 알림 미루기, 마을별 열기구 정류장 받침,
## 사막 마을 길 구역, 꾸미기 창 도우미(모형 상자·색 견본·단추 그림), 3D 놀이 창 고대비 윤곽선.


func _frames(n: int = 1) -> void:
	for i in n:
		await Engine.get_main_loop().process_frame


func _layer() -> ToastLayer:
	var tl := ToastLayer.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(tl)
	return tl


func test_toast_waits_during_ride() -> void:
	var tl := _layer()
	await _frames(1)
	EventBus.region_changed.emit("balloon_ride")
	ok(tl.is_held(), "열기구를 타는 동안 알림을 모아 둠")
	tl.show_toast("업적 하나", "achievement")
	eq(tl.pending_count(), 1, "알림이 줄에서 기다림")
	EventBus.region_changed.emit("cloud_town")
	ok(not tl.is_held(), "내리면 풀림")
	eq(tl.pending_count(), 0, "내리면 모아 둔 알림을 보여 줌")
	EventBus.region_changed.emit("train_ride")
	ok(tl.is_held(), "기차를 타는 동안도 모아 둠")
	EventBus.region_changed.emit("town")
	tl.free()
	var tw := _layer()
	EventBus.region_changed.emit("train_ride")
	tw.show_toast("조심해요", "warn")
	eq(tw.pending_count(), 0, "경고는 타는 동안에도 바로 보임")
	EventBus.region_changed.emit("town")
	tw.free()


func test_toast_waits_during_talk() -> void:
	var tl := _layer()
	await _frames(1)
	var talk := Node.new()
	talk.add_to_group(ToastLayer.TALK_GROUP)
	(Engine.get_main_loop() as SceneTree).root.add_child(talk)
	tl._process(1.0)
	ok(tl.is_held(), "주민·선생님과 이야기하는 동안 모아 둠")
	tl.show_toast("미션 완료", "mission")
	eq(tl.pending_count(), 1, "이야기하는 동안 알림이 기다림")
	talk.free()
	tl._process(1.0)
	ok(not tl.is_held(), "창을 닫으면 풀림")
	eq(tl.pending_count(), 0, "닫으면 모아 둔 알림을 보여 줌")
	tl.free()


func test_ground_pad_per_theme() -> void:
	var counts := {}
	for th in ["meadow", "snow", "desert"]:
		var n := Node3D.new()
		BalloonRideRegion.build_ground_pad(n, Vector3.ZERO, th)
		counts[th] = n.get_child_count()
		ok(n.get_child_count() >= 12, "%s 정류장 받침: 데크·테두리·풍선 기둥" % th)
		var st := TrainKit.build_station(th, 14.0)
		ok(st.get_child_count() > 0, "%s 기차역도 함께" % th)
		st.free()
		n.free()
	ok(counts["meadow"] != counts["desert"] or counts["snow"] != counts["desert"], "마을마다 꾸밈이 다름")


func test_desert_ground_paths() -> void:
	for k in DesertTownRegion.SPOTS.keys():
		var sp: Vector3 = DesertTownRegion.SPOTS[k]
		var to := Vector2(sp.x, sp.z)
		var mid := to.normalized() * (DesertTownRegion.PLAZA_R + (to.length() - DesertTownRegion.PLAZA_R) * 0.5)
		eq(DesertTownRegion.ground_kind(mid), "path", "광장에서 %s로 가는 길" % k)
	eq(DesertTownRegion.ground_kind(Vector2.ZERO), "plaza")
	var kinds := {}
	for kind in ["plaza", "rim", "path", "shore", "sand"]:
		kinds[DesertTownRegion.ground_color(kind).to_html()] = true
	eq(kinds.size(), 5, "구역마다 다른 색")
	var shades := {}
	for x in range(-24, 25, 3):
		for z in range(-24, 25, 3):
			shades[DesertTownRegion.sand_tint(Vector2(x, z)).to_html()] = true
	ok(shades.size() > 3, "모래에 밝고 진한 얼룩")


func test_decor_panel_helpers() -> void:
	var holder := Node3D.new()
	var m := MeshKit.box(Vector3(2.0, 3.0, 1.0), Color.WHITE, Vector3(0, 1.5, 0))
	holder.add_child(m)
	var box := CloudDecorPanel.model_bounds(holder)
	ok(absf(box.size.y - 3.0) < 0.05 and absf(box.size.x - 2.0) < 0.05, "모형 상자 크기: %s" % box.size)
	ok(absf(box.position.y) < 0.05, "바닥부터")
	holder.free()
	var empty := Node3D.new()
	eq(CloudDecorPanel.model_bounds(empty).size, Vector3(2, 2, 2), "빈 모형은 기본 상자")
	empty.free()
	var sw := CloudDecorPanel.swatch(Color("#ff8fb3"))
	eq(sw.get_width(), 18)
	var img := sw.get_image()
	ok(img.get_pixel(9, 9).is_equal_approx(Color("#ff8fb3")), "견본 가운데는 그 색")
	var st := ItemThumbStudio.new()
	for it in CloudDecorCatalog.items():
		var model: Node3D = st._model(it)
		ok(model != null and model.get_child_count() > 0, "%s 단추 그림 모형" % it["id"])
		if model:
			model.free()
	st.free()


func test_stage_outline() -> void:
	var mat := SnowStage.outline_material()
	ok(mat.grow and mat.cull_mode == BaseMaterial3D.CULL_FRONT, "윤곽선: 안팎을 뒤집어 부풀린 껍질")
	ok(mat.albedo_color.get_luminance() < 0.1, "검은 윤곽선")
	var root := Node3D.new()
	var a := MeshKit.box(Vector3.ONE, Color.RED, Vector3.ZERO)
	var inner := Node3D.new()
	var b := MeshKit.box(Vector3.ONE, Color.BLUE, Vector3.ZERO)
	inner.add_child(b)
	root.add_child(a)
	root.add_child(inner)
	SnowStage.apply_outline(root)
	ok(a.material_overlay == mat and b.material_overlay == mat, "안쪽 모형까지 윤곽선")
	root.free()


## 3.10.1 보완: 구름 꾸미기 무대 바닥과 열기구 정류장 판이 빛을 받아 흰색으로 넘치지 않게 한 단계 진한 색
func test_cloud_floors_not_blown_out() -> void:
	var st := SnowStage.new(false, true, "cloud")
	var floor_col := Color.WHITE
	for ch in st.world.get_children():
		if ch is MeshInstance3D and (ch as MeshInstance3D).material_override is StandardMaterial3D:
			floor_col = ((ch as MeshInstance3D).material_override as StandardMaterial3D).albedo_color
	ok(floor_col.get_luminance() < 0.7, "구름 무대 바닥이 진한 파스텔: %s" % floor_col.to_html(false))
	st.free()
	var pad := BalloonPad.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(pad)
	var bright := 0
	var baked := 0
	for mi in pad.get_child(0).find_children("*", "MeshInstance3D", true, false):   # 첫째 자식 = 구운 판(열기구 빼고)
		var m := (mi as MeshInstance3D).mesh
		if m is ArrayMesh and (m as ArrayMesh).get_surface_count() > 0:
			var arr := (m as ArrayMesh).surface_get_arrays(0)
			var cols: PackedColorArray = arr[Mesh.ARRAY_COLOR]
			var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var ns: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
			for i in cols.size():
				# 판 윗면만(위를 보는 면, 높이 0.4 아래): 기둥·풍선은 빼고 센다
				if ns[i].y < 0.9 or vs[i].y > 0.4:
					continue
				baked += 1
				if cols[i].get_luminance() > 0.85:
					bright += 1
	ok(baked > 0, "정류장 판 윗면 색을 읽음")
	ok(float(bright) / float(maxi(baked, 1)) < 0.2, "정류장 판 윗면이 흰색에 가깝지 않음(%d/%d)" % [bright, baked])
	pad.free()
