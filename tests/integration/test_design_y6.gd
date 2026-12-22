extends "res://tests/test_case.gd"
## Y6 장소 꾸미기(PLAN_Y P3-5): 모험 지도 들판에 바닥 무늬·꽃·돌. 그래픽 품질 "낮음"이면 넣지 않고,
## 길과 스테이지 자리 가까이에는 두지 않는다. 버전 3.2.0.

var tree: SceneTree
var _old_q := 1
var _old_repo


func before_all() -> void:
	tree = Engine.get_main_loop()
	_old_q = Settings.graphics_quality
	_old_repo = Game.repository
	Game.repository = JsonFileRepository.new("user://test_design_y6")
	Game.unload()
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)
	Game.new_profile(1, "하늘", 3, {"hair_style": "short", "hair": "#6d4c41", "outfit": "#4caf50", "pet": "pet_puppy"})


func after_all() -> void:
	Settings.graphics_quality = _old_q
	Settings.apply_quality()
	Game.unload()
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)
	Game.repository = _old_repo


func _map() -> AdventureMapRegion:
	var m := AdventureMapRegion.new()
	tree.root.add_child(m)
	await tree.process_frame
	return m


func test_01_decor_by_quality() -> void:
	var counts: Array = []
	for q in [0, 1, 2]:
		Settings.graphics_quality = q
		var m := await _map()
		counts.append(m.decor_points.size())
		eq(m.decor_points.size(), int(AdventureMapRegion.DECOR_BY_QUALITY[q]), "품질 %d 꾸밈 수" % q)
		# 길·스테이지 자리에서 떨어져 있음
		var pts: Array = [Vector3(-11, 0, 3.0)]
		for i in m.stages().size():
			pts.append(m._spot(i))
		var bad := 0
		for p in m.decor_points:
			if AdventureMapRegion._near_path(p, pts, 1.9):
				bad += 1
		eq(bad, 0, "품질 %d: 길·자리 가까이 꾸밈 없음" % q)
		m.queue_free()
		await tree.process_frame
	ok(counts[0] == 0 and counts[1] < counts[2], "낮음은 꾸밈 없음, 높음이 가장 많음 %s" % str(counts))


func test_02_decor_is_baked_one_mesh() -> void:
	Settings.graphics_quality = 1
	var m := await _map()
	# 꾸밈은 들판 모형과 함께 한 메시로 굽는다: 꾸밈 수만큼 노드가 늘지 않음
	var meshes := m.find_children("*", "MeshInstance3D", true, false).size()
	ok(meshes < 40, "모험 지도 메시 노드 수가 적음(%d)" % meshes)
	m.queue_free()
	await tree.process_frame


func test_03_version() -> void:
	# 3.2.0 이후 판(3.3.0 공방 M6)도 통과하게: 3.2.0보다 낮지 않으면 된다
	var v := String(ProjectSettings.get_setting("application/config/version")).split(".")
	ok(v.size() == 3 and (int(v[0]) > 3 or (int(v[0]) == 3 and int(v[1]) >= 2)), "버전 3.2.0 이상(%s)" % ".".join(v))
