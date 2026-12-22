extends "res://tests/test_case.gd"
## M2 공방 거리(docs/maker/PLAN_MAKER.md §4·§5.1)를 실제 main.tscn 공방 지역에서 본다.
## 거리 판(닫힌 거리 안내) → 시작·도착·등불·상자·표지판 → 흐림이 길(두 번 누르기) → 큰 흐림이(틈) →
## 거리 칸·받침 지키기 → 거리 빼기·되돌리기 → 땅 모양 틀 → 저장·다시 열기 → 내 땅에서 떠 오기(내 땅은 그대로).

var tree: SceneTree
var main
var _old_repo
var _old_cfg := ""
var _old_reduce := false


func before_all() -> void:
	tree = Engine.get_main_loop()
	_old_repo = Game.repository
	Game.repository = JsonFileRepository.new("user://test_maker_m2")
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)
	_old_cfg = Settings.config_path
	Settings.config_path = "user://test_maker_m2_settings.cfg"
	_old_reduce = Settings.reduce_motion
	Settings.reduce_motion = true
	main = load("res://scenes/main.tscn").instantiate()
	tree.root.add_child(main)
	await _frames(3)
	Game.new_profile(1, "거리", 2, {})
	Game.complete_tutorial()
	Game.state.adventure.open_world("w1")
	Game.state.adventure.record_clear("w1_s1", {})
	main.enter_town()
	await _frames(3)


func after_all() -> void:
	var host: RegionHost = main.regions
	main.close_all_modals()
	if host.current_id() != "town":
		host.switch_to("town", "", true)
	main.queue_free()
	await _frames(2)
	Game.unload()
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)
	Game.repository = _old_repo
	Settings.config_path = _old_cfg
	Settings.reduce_motion = _old_reduce


func _frames(n: int = 1) -> void:
	for i in n:
		await tree.process_frame


func _wait_idle() -> void:
	for i in 240:
		if not main.regions.busy:
			return
		await tree.process_frame


func _mk() -> MakerRegion:
	return main.regions.current as MakerRegion


func _find(n: Node, nm: String) -> Node:
	return n.find_child(nm, true, false)


func _arr(v: Vector3i) -> Array:
	return [v.x, v.y, v.z]


func test_01_piece_tab() -> void:
	await _wait_idle()
	main.regions.switch_to(MakerRegion.ID, "from_town", true)
	await _frames(3)
	await _wait_idle()
	var r := _mk()
	eq(r.create_and_open(0, MakerCatalog.GROUND_FLAT, 3, [1, 2, 3]), "")
	r.set_side_tab("pieces")
	ok(_find(r.ui, "Piece_1") != null and _find(r.ui, "Piece_4") != null, "거리 단추")
	ok(_find(r.ui, "Block_grass") == null, "블록 단추는 다른 판")
	r.choose_piece(MakerCatalog.P_GATE)
	ok(r.message.contains("세 번째 등불"), "닫힌 큰 흐림이는 여는 방법")
	ok(r.piece_kind != MakerCatalog.P_GATE, "고르지 않음")
	r.choose_piece(MakerCatalog.P_ENEMY)
	eq(r.tool, "piece")
	ok(_find(r.ui, "Look_0") != null, "흐림이 모습 단추")
	r.choose_piece(MakerCatalog.P_ENEMY, 1)
	eq(r.piece_n & 3, 0, "깜빡 흐림이는 아직 닫힘")
	r.choose_piece(MakerCatalog.P_SIGN)
	ok(_find(r.ui, "SignPick") != null, "표지판 문장 고르기")
	r.set_side_tab("stamps")
	ok(_find(r.ui, "Stamp_hill") != null)
	r.set_side_tab("blocks")
	ok(_find(r.ui, "Block_grass") != null)


func test_02_place_pieces() -> void:
	var r := _mk()
	ok(r.place_piece({"k": MakerCatalog.P_START, "a": [3, 2, 3]})["ok"], "시작")
	ok(r.place_piece({"k": MakerCatalog.P_GOAL, "a": [28, 2, 28]})["ok"], "도착")
	ok(r.place_piece({"k": MakerCatalog.P_START, "a": [4, 2, 3]})["ok"], "시작을 옮김")
	eq(MakerRules.count_kind(r.map, MakerCatalog.P_START), 1, "시작은 하나")
	eq(MakerRules.start_cell(r.map), Vector3i(4, 2, 3))
	ok(r.place_piece({"k": MakerCatalog.P_LAMP, "a": [15, 2, 15]})["ok"])
	ok(r.place_piece({"k": MakerCatalog.P_CHEST, "a": [16, 2, 15]})["ok"])
	ok(r.place_piece({"k": MakerCatalog.P_SIGN, "a": [6, 2, 6], "n": 4})["ok"])
	ok(not r.place_piece({"k": MakerCatalog.P_CHEST, "a": [16, 2, 15]})["ok"], "같은 칸")
	ok(not r.place_piece({"k": MakerCatalog.P_CHEST, "a": [16, 5, 15]})["ok"], "공중")
	ok(not r.place_piece({"k": MakerCatalog.P_GATE, "a": [20, 2, 20]})["ok"], "닫힌 거리")
	# 흐림이: 화면을 두 번 눌러 길
	r.choose_piece(MakerCatalog.P_ENEMY, 0)
	r.view.rebuild_now()
	await _frames(2)
	var cam := r.rig.camera
	r.click(cam.unproject_position(r.global_position + Vector3(10.5, 2.0, 20.5)), false)
	ok(r.path_a != null, "길 첫 칸")
	r.click(cam.unproject_position(r.global_position + Vector3(14.5, 2.0, 20.5)), false)
	ok(r.path_a == null)
	var en := -1
	for i in r.map.pieces.size():
		if int(r.map.pieces[i]["k"]) == MakerCatalog.P_ENEMY:
			en = i
	ok(en >= 0, "흐림이 놓임: " + r.message)
	if en >= 0:
		eq(MakerRules.path_cells(r.map.pieces[en]).size(), 5, "다섯 칸 길")
	var mp := _find(r, "MakerPieces")
	ok(mp.get_node_or_null("Baked") != null and mp.get_node_or_null("PathDots") != null, "거리 모형(한 덩어리로 구움, M4)")
	var dots := 0
	for p in r.map.pieces:
		if int(p["k"]) in MakerCatalog.PATHS:
			dots += MakerRules.path_cells(p).size()
	eq((mp.get_node("PathDots") as MultiMeshInstance3D).multimesh.instance_count, dots, "길 점 수")


func test_03_guards_undo() -> void:
	var r := _mk()
	r.choose_block("brick")
	ok(not r.place_at(Vector3i(15, 2, 15))["ok"], "등불 칸에 블록 못 넣음")
	ok(not r.place_at(Vector3i(12, 2, 20))["ok"], "흐림이 길 위에 블록 못 넣음")
	ok(not r.dig_at(Vector3i(15, 1, 15))["ok"], "등불 받침 못 뺌")
	var res := r.fill_box(Vector3i(14, 1, 14), Vector3i(17, 2, 16), true)
	ok(res["ok"] and String(res["message"]).contains("그대로"), "비우기는 거리 칸을 건너뜀")
	eq(r.map.get_block(Vector3i(15, 1, 15)), r.types.num_of("grass"), "등불 받침 남음")
	eq(r.map.get_block(Vector3i(14, 1, 14)), 0)
	ok(r.undo(), "비우기 되돌림")
	eq(r.map.get_block(Vector3i(14, 1, 14)), r.types.num_of("grass"))
	var before: Array = r.map.pieces.duplicate(true)
	ok(r.remove_piece_at(Vector3i(12, 2, 20))["ok"], "길 가운데를 눌러도 흐림이 빼기")
	eq(r.map.pieces.size(), before.size() - 1)
	ok(r.undo(), "거리 빼기 되돌림")
	eq(r.map.pieces, before, "거리 돌아옴")
	ok(not r.remove_piece_at(Vector3i(1, 2, 1))["ok"], "없는 곳")


func test_04_stamps_save_reopen() -> void:
	var r := _mk()
	ok(r.apply_stamp(Vector3i(24, 2, 8), "hill")["ok"], "언덕")
	eq(r.map.get_block(Vector3i(24, 3, 8)), r.types.num_of("grass"))
	ok(r.apply_stamp(Vector3i(8, 2, 26), "pond")["ok"], "연못")
	eq(r.map.get_block(Vector3i(8, 1, 26)), r.types.num_of("water"))
	ok(r.apply_stamp(Vector3i(20, 2, 26), "stairs", Vector3i(1, 0, 0))["ok"], "계단")
	ok(r.apply_stamp(Vector3i(29, 2, 2), "bridge", Vector3i(1, 0, 0))["ok"], "다리(판 밖은 잘림)")
	eq(r.map.get_block(Vector3i(31, 1, 2)), r.types.num_of("plank"))
	r.choose_stamp("hill")
	eq(r.tool, "stamp")
	var id := r.map_id
	var copy := r.map.copy()
	eq(r.save(), "")
	r.show_list()
	eq(r.open_map(id), "")
	ok(r.map.same_as(copy), "거리까지 같은 섬")
	eq(MakerRules.check_all(r.map, r.types), [], "규칙에 맞음")


func test_05_from_land() -> void:
	var r := _mk()
	r.show_list()
	ok(not Maker.land_available(), "내 땅을 열기 전")
	r.show_new()
	ok((_find(r.ui, "시작 땅_3") as Button).disabled, "떠 오기 단추 꺼짐")
	# 내 땅을 열고 블록 하나 놓고 저장(내 집 지역과 같은 저장소)
	var store: LandStore = Game.repository.land_store()
	var lid := LandStore.new_land_id()
	Game.state.build.start_land(lid, r.types.starter_bag())
	store.write_meta(Game.slot, lid)
	var land := LandData.new(r.types)
	land.set_block(Vector3i(3, 0, 4), r.types.num_of("brick"))
	land.set_block(Vector3i(3, 1, 4), r.types.num_of("glass"))
	store.save_dirty(Game.slot, land, lid)
	Game.state.build.set_last_pos(Vector3i(3, 0, 4))
	Game.save_now()
	var bag_before: Dictionary = Game.state.build.bag()
	ok(Maker.land_available(), "내 땅 읽을 수 있음")
	r.show_new()
	ok(not (_find(r.ui, "시작 땅_3") as Button).disabled, "떠 오기 단추 켜짐")
	eq(r.create_and_open(0, MakerCatalog.GROUND_LAND, 0, [2, 2, 2]), "", "떠 온 섬")
	eq(r.map.ground, MakerCatalog.GROUND_LAND)
	eq(r.map.get_block(Vector3i(16, 2, 16)), r.types.num_of("brick"), "가운데 = 마지막 자리")
	eq(r.map.get_block(Vector3i(16, 3, 16)), r.types.num_of("glass"))
	r.choose_block("plank")
	r.place_at(Vector3i(16, 4, 16))
	r.save()
	var check := LandData.new(r.types)
	check.loader = store.loader_for(Game.slot)
	eq(check.get_block(Vector3i(3, 2, 4)), 0, "내 땅은 그대로")
	eq(Game.state.build.bag(), bag_before, "가방 그대로")
