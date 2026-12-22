extends "res://tests/test_case.gd"
## M1 모험 섬 공방(docs/maker/PLAN_MAKER.md §3·§5, ADR-023)을 실제 main.tscn에서 이어 본다.
## 마을 공방 문(닫힘·열림) → 목록 → 새 섬 → 놓기·빼기·채우기·비우기·되돌리기·판 밖 → 저장·다시 열기 →
## 내 땅 가방·코인은 그대로 → 12개 한도·지우기(두 번 확인) → 망가진 섬 → 옛 세이브는 maker 키를 만들지 않음 → 슬롯 지우기.
## 테스트는 차례로 이어진다.

var tree: SceneTree
var main
var _old_repo
var _old_cfg := ""
var _old_reduce := false


func before_all() -> void:
	tree = Engine.get_main_loop()
	_old_repo = Game.repository
	Game.repository = JsonFileRepository.new("user://test_maker_m1")
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)
	_old_cfg = Settings.config_path
	Settings.config_path = "user://test_maker_m1_settings.cfg"
	_old_reduce = Settings.reduce_motion
	Settings.reduce_motion = true
	main = load("res://scenes/main.tscn").instantiate()
	tree.root.add_child(main)
	await _frames(3)
	Game.new_profile(1, "공방", 2, {})
	Game.complete_tutorial()
	Game.state.adventure.open_world("w1")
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


func _go(region: String, gate: String = "") -> void:
	await _wait_idle()
	main.close_all_modals()
	await _frames(1)
	main.regions.switch_to(region, gate, true)
	await _frames(3)
	await _wait_idle()


func _mk() -> MakerRegion:
	return main.regions.current as MakerRegion


func _find(n: Node, nm: String) -> Node:
	return n.find_child(nm, true, false)


func test_01_gate_locked_then_open() -> void:
	var town: TownWorld = main.town_region.town if "town_region" in main else null
	ok(main.regions.has_region(MakerRegion.ID), "공방 지역 등록")
	ok(town != null and town.maker_gate != null, "마을에 공방 문")
	ok(Maker.lock_reason() != "", "처음엔 닫힘")
	ok(town.maker_gate.lock_reason() != "", "문도 닫힘")
	eq(town.maker_gate.interact_info().get("locked", false), true)
	ok(not Game.state.doc.has("maker"), "읽기만으로 maker 키를 만들지 않음")
	Game.state.adventure.record_clear("w1_s1", {"stars": [true, false, false]})
	eq(Maker.lock_reason(), "", "첫 등불 뒤 열림")
	town.refresh_region_gates()
	ok(not town._maker_closed.visible, "밧줄 걷힘")
	ok(town.MAKER_GATE_POS.distance_to(TownWorld.ADV_GATE_POS) > 20.0, "다른 입구와 떨어짐")


func test_02_enter_list_new() -> void:
	var bag_before: Dictionary = Game.state.build.bag()
	var coins_before := Game.coins()
	Game.state.build.note_got({"c_red": 1})   # 내 땅에서 빨강 블록을 열었다고 치기
	await _go(MakerRegion.ID, "from_town")
	var r := _mk()
	ok(r != null, "공방에 들어옴")
	ok(not main.hud.visible, "마을 HUD 숨김")
	eq(r.screen, "list")
	ok(_find(r.ui, "MakerList") != null, "목록 화면")
	ok(_find(r.ui, "NewIsland") != null and not (_find(r.ui, "NewIsland") as Button).disabled)
	r.show_new()
	ok(_find(r.ui, "MakerNew") != null, "새 섬 화면")
	r.ui.new_title = [0, 1, 0]
	r.ui._refresh_preview()
	eq((_find(r.ui, "TitlePreview") as Label).text, "반짝이는 동굴 대모험")
	eq(r.create_and_open(0, MakerCatalog.GROUND_FLAT, 0, [0, 1, 0]), "", "작은 섬 만들기")
	eq(r.screen, "edit")
	ok(r.map != null and r.map.size == 32)
	ok(_find(r.ui, "MakerTools") != null and _find(r.ui, "MakerBlocks") != null, "도구 띠·블록 판")
	ok(_find(r.ui, "Block_c_red") != null, "연 색 블록이 판에 있음")
	ok(_find(r.ui, "Block_c_blue") == null, "안 연 블록은 없음")
	ok(_find(r.ui, "Block_portal") == null and _find(r.ui, "Block_bedrock") == null)
	eq(Maker.count(), 1)
	eq(Game.state.build.bag(), bag_before, "내 땅 가방 그대로")
	eq(Game.coins(), coins_before, "코인 그대로")


func test_03_edit_tools() -> void:
	var r := _mk()
	var grass := r.types.num_of("grass")
	r.choose_block("brick")
	eq(r.block_id, "brick")
	r.choose_block("c_blue")
	eq(r.block_id, "brick", "안 연 블록은 고를 수 없음")
	ok(r.place_at(Vector3i(5, 2, 5))["ok"], "놓기")
	eq(r.map.get_block(Vector3i(5, 2, 5)), r.types.num_of("brick"))
	eq(r.land.get_block(Vector3i(5, 2, 5)), r.types.num_of("brick"), "땅도 같이")
	ok(not r.place_at(Vector3i(5, 2, 5))["ok"], "이미 있음")
	ok(not r.place_at(Vector3i(32, 2, 5))["ok"], "판 밖")
	ok(not r.place_at(Vector3i(5, 24, 5))["ok"], "높이 밖")
	ok(r.dig_at(Vector3i(5, 1, 6))["ok"], "잔디 빼기")
	eq(r.map.get_block(Vector3i(5, 1, 6)), 0)
	ok(not r.dig_at(Vector3i(5, -1, 6))["ok"], "판 밖 땅은 못 뺌")
	ok(r.fill_box(Vector3i(10, 2, 10), Vector3i(13, 4, 12), false)["ok"], "채우기")
	eq(r.map.get_block(Vector3i(12, 3, 11)), r.types.num_of("brick"))
	ok(r.fill_box(Vector3i(11, 2, 10), Vector3i(11, 4, 12), true)["ok"], "비우기")
	eq(r.map.get_block(Vector3i(11, 3, 11)), 0)
	ok(not r.fill_box(Vector3i(0, 0, 0), Vector3i(31, 23, 31), false)["ok"], "너무 큰 상자")
	ok(r.fill_box(Vector3i(-4, 2, -4), Vector3i(0, 2, 0), false)["ok"], "판 밖은 잘라 채움")
	eq(r.map.get_block(Vector3i(0, 2, 0)), r.types.num_of("brick"))
	ok(r.dirty, "바뀜 표시")
	# 되돌리기: 마지막 셋(판 밖 채우기, 비우기, 채우기)
	ok(r.undo())
	eq(r.map.get_block(Vector3i(0, 2, 0)), 0)
	ok(r.undo())
	eq(r.map.get_block(Vector3i(11, 3, 11)), r.types.num_of("brick"))
	ok(r.undo())
	eq(r.map.get_block(Vector3i(12, 3, 11)), 0)
	eq(r.land.get_block(Vector3i(12, 3, 11)), 0, "땅도 되돌림")
	ok(r.undo())
	eq(r.map.get_block(Vector3i(5, 1, 6)), grass, "뺀 잔디 돌아옴")
	for i in 30:
		r.place_at(Vector3i(20, 2 + (i % 20), 20 + i / 20))
	var n := 0
	while r.undo():
		n += 1
	eq(n, MakerCatalog.UNDO_MAX, "되돌리기는 20번까지")
	ok(r.fill_box(Vector3i(20, 2, 20), Vector3i(20, 23, 21), true)["ok"], "남은 탑 비우기(카메라 앞을 가리지 않게)")
	# 도구와 누르기(채우기 첫 칸 → 둘째 칸)
	r.set_tool("fill")
	eq(r.tool, "fill")
	ok((_find(r.ui, "Tool_fill") as Button).button_pressed, "고른 도구 표시")
	r.view.rebuild_now()
	await _frames(2)
	var cam := r.rig.camera
	var top := r.global_position + Vector3(16.5, 2.0, 16.5)
	var sp := cam.unproject_position(top)
	var hit := r.ray_at(sp)
	ok(hit.get("hit", false), "화면 가운데 섬을 가리킴")
	r.click(sp, false)
	ok(r.fill_a != null, "첫 칸")
	r.click(cam.unproject_position(r.global_position + Vector3(17.5, 2.0, 17.5)), false)
	ok(r.fill_a == null, "둘째 칸에서 채움")
	ok(r.map.get_block(Vector3i(16, 2, 16)) != 0 or r.map.get_block(Vector3i(17, 2, 17)) != 0, "누른 상자에 블록")
	r.set_tool("place")
	r.pan(1, 0)
	r.pan(-1, 0)
	r.center_view()
	eq(r.focus.position, Vector3(16, MakerCatalog.WALK_Y, 16), "가운데로")


func test_04_save_reopen() -> void:
	var r := _mk()
	r.place_at(Vector3i(3, 20, 3))
	var id := r.map_id
	var copy := r.map.copy()
	eq(r.save(), "", "저장")
	ok(not r.dirty)
	r.place_at(Vector3i(4, 20, 4))
	r.show_list()   # 나가면 저장
	eq(r.screen, "list")
	ok(r.map == null, "판 닫힘")
	eq(r.open_map(id), "", "다시 열기")
	eq(r.map.get_block(Vector3i(3, 20, 3)), copy.get_block(Vector3i(3, 20, 3)))
	ok(r.map.get_block(Vector3i(4, 20, 4)) != 0, "목록으로 갈 때 저장됨")
	eq(Maker.entry(id)["title"], [0, 1, 0])
	ok(Game.state.doc.has("maker"), "쓸 때 maker 키")


func test_05_limit_delete_broken() -> void:
	var r := _mk()
	r.show_list()
	for i in MakerCatalog.MAX_MAPS - 1:
		ok(Maker.create(i % 3, i % 3, i % 4, [i, i, i % 10])["ok"], "섬 %d" % (i + 2))
	eq(Maker.count(), MakerCatalog.MAX_MAPS)
	ok(not Maker.can_create())
	ok(not Maker.create(0, 1, 0, [0, 0, 0])["ok"], "12개 한도")
	r.show_list()
	ok((_find(r.ui, "NewIsland") as Button).disabled, "새 섬 단추 꺼짐")
	# 망가진 섬: 그 섬만 열 수 없음
	var ids: Array = Maker.list().map(func(e): return String(e["id"]))
	var bad := String(ids[1])
	var f := FileAccess.open(Game.repository.maker_store().path_for(Game.slot, bad), FileAccess.WRITE)
	f.store_buffer("MQIS-broken".to_ascii_buffer())
	f.close()
	ok(Maker.is_broken(bad))
	ok(not Maker.is_broken(String(ids[0])), "다른 섬은 그대로")
	ok(r.open_map(bad) != "", "열 수 없는 섬")
	r.show_list()
	ok(_find(r.ui, "Open_" + bad) == null, "열기 단추 없음")
	# 지우기: 두 번 확인
	(_find(r.ui, "Delete_" + bad) as Button).pressed.emit()
	await _frames(1)
	eq(Maker.count(), MakerCatalog.MAX_MAPS, "한 번 누르면 아직 안 지움")
	(_find(r.ui, "ConfirmDelete") as Button).pressed.emit()
	await _frames(1)
	eq(Maker.count(), MakerCatalog.MAX_MAPS - 1, "확인하면 지움")
	ok(not Game.repository.maker_store().exists(Game.slot, bad), "파일도 지움")
	ok(Maker.can_create())


func test_06_town_and_slot() -> void:
	var r := _mk()
	r.go_town()
	await _frames(3)
	await _wait_idle()
	eq(main.regions.current_id(), "town", "마을로")
	ok(main.hud.visible, "HUD 다시 보임")
	var p: Node3D = main.regions.current.get_player()
	ok(p.global_position.distance_to(TownWorld.MAKER_GATE_POS) < 4.0, "공방 문 앞에 섬")
	ok(Game.save_now())
	ok(Game.load_profile(1), "다시 불러오기")
	eq(Maker.count(), MakerCatalog.MAX_MAPS - 1, "목록 그대로")
	ok(DirAccess.dir_exists_absolute(Game.repository.maker_store().dir_for(1)))
	# 옛(3.2.0) 세이브처럼 maker 키가 없는 프로필
	ok(Game.new_profile(2, "옛기록", 1, {}))
	eq(Maker.list(), [], "빈 목록")
	ok(not Game.state.doc.has("maker"), "읽기만으로 키를 만들지 않음")
	ok(Game.load_profile(1))
	Game.unload()
	ok(Game.repository.delete_slot(1))
	ok(not DirAccess.dir_exists_absolute(Game.repository.maker_store().dir_for(1)), "슬롯 지우면 섬 폴더도")
