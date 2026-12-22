extends "res://tests/test_case.gd"
## W3 내 땅 짓기 화면(ADR-020, docs/world3d/02 §6): 마을 → 내 집(이제 블록 땅의 집 터), 처음 집 블록,
## 블록 짓기 버튼으로 놓기·파기·칠하기·끌어 채우기·되돌리기, 위층 가리기, 블록 가게, 멀리 보고 눌러 가기,
## 순간이동 문, 날기, 보기 방식(설정), 가구와 블록이 서로 막기, 저장 → 다시 열기(블록·가방 그대로).
## 실제 main.tscn 위에서 돈다(헤드리스: 노드·상태로 확인).

var tree: SceneTree
var main
var _old_repo
var _old_cfg := ""
var _old_reduce := false


func before_all() -> void:
	HomeUi.more_open = true   # Q4: 2차 메뉴(작품 보관함·가게·멀리 보기·사진 등)는 "더 보기" 안
	tree = Engine.get_main_loop()
	_old_repo = Game.repository
	Game.repository = JsonFileRepository.new("user://test_land_build")
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)
	_old_cfg = Settings.config_path
	Settings.config_path = "user://test_land_build_settings.cfg"
	_old_reduce = Settings.reduce_motion
	Settings.reduce_motion = true
	main = load("res://scenes/main.tscn").instantiate()
	tree.root.add_child(main)
	await _frames(3)
	Game.new_profile(1, "땅시험", 2, {})
	main.enter_town()
	await _frames(3)


func after_all() -> void:
	HomeUi.more_open = false
	Settings.reduce_motion = _old_reduce
	main.queue_free()
	await _frames(2)
	Game.unload()
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)
	Game.repository = _old_repo
	Settings.config_path = _old_cfg


func _frames(n: int = 1) -> void:
	for i in n:
		await tree.process_frame


func _wait_idle(host: RegionHost, want: String) -> void:
	for i in 300:
		if not host.busy and host.current_id() == want:
			return
		await _frames(1)
	fail("전환이 끝나지 않음: " + host.current_id())


func _buttons(node: Node, out: Array = []) -> Array:
	if node is Button and node.is_visible_in_tree():
		out.append(node)
	for ch in node.get_children():
		_buttons(ch, out)
	return out


func _find_button(root: Node, text: String, exact := true) -> Button:
	for b in _buttons(root):
		var t: String = b.text
		if (exact and t == text) or (not exact and t.begins_with(text)):
			return b
	return null


func _press(root: Node, text: String, exact := true) -> bool:
	var b := _find_button(root, text, exact)
	if b == null or b.disabled:
		fail("버튼 없음 또는 꺼짐: " + text)
		return false
	b.pressed.emit()
	return true



func _home() -> HomeRegion:
	return main.regions.current as HomeRegion


func test_01_enter_land() -> void:
	main.world.player.global_position = TownWorld.HOME_GATE_POS + Vector3(-1.0, 0, 0)
	await tree.physics_frame
	main.world.home_gate.interact()
	await _wait_idle(main.regions, "home")
	await _frames(3)
	var h := _home()
	ok(h != null and h.session != null, "내 땅 세션")
	ok(h.session.fresh, "처음 땅")
	ok(h.get_player() is LandPlayer, "칸 모터 캐릭터")
	var t := Content.block_types()
	eq(h.session.land.get_block(Vector3i(0, -1, 0)), t.num_of("plank"), "집 바닥은 나무판 블록")
	eq(h.session.land.get_block(Vector3i(6, 0, 0)), t.num_of("white"), "벽 블록")
	ok(h.view.chunk_nodes.size() > 0 and h.view.ground_node != null, "땅을 그림")
	var room := HomeRegion.room_of(h.get_player().global_position)
	ok(room.x > 0 and room.x < 12 and room.y > 0 and room.y < 12, "집 안에서 시작: %s" % room)
	ok(absf(h.get_player().position.y) < 0.01, "바닥 위에 섬")
	ok(_find_button(h.ui, "블록 짓기", false) != null, "블록 짓기 버튼")
	ok(_find_button(h.ui, "블록 가게") != null and _find_button(h.ui, "멀리 보기") != null, "가게·멀리 보기 버튼")
	var f := FileAccess.file_exists(Game.repository.land_store().dir_for(1) + "/meta.json")
	ok(f, "처음 땅을 파일로 저장")


func test_02_walk_out_door() -> void:
	var h := _home()
	var p: LandPlayer = h.get_player()
	p.walk_to(h.to_global(Vector3(0.5, 0, 12.5)))
	for i in 240:
		await tree.physics_frame
		if p.position.z > 11.5:
			break
	ok(p.position.z > 11.0, "문으로 걸어 나감(z %.2f)" % p.position.z)
	ok(absf(p.position.y) < 0.01, "땅 위")


func test_03_block_mode_place_dig_paint_fill_undo() -> void:
	var h := _home()
	_press(h.ui, "블록 짓기", false)
	await _frames(2)
	ok(h.block_mode and not h.get_player().click_walk, "블록 짓기 모드(누르기는 짓기)")
	ok(_find_button(h.ui, "놓기") != null and _find_button(h.ui, "파기") != null and _find_button(h.ui, "칠하기") != null, "도구 버튼")
	var tile = h.ui.find_child("Tile_plank", true, false)
	ok(tile != null and (tile.find_child("TileText", true, false) as Label).text.begins_with("나무판("), "가방 블록 타일(X7: 이름(개수))")
	var t := Content.block_types()
	h.choose_block("brick")
	var before := h.session.build.count("brick")
	var r := h.act_block(Vector3i(10, 0, 20))
	ok(r["ok"], "벽돌 놓기")
	eq(h.session.build.count("brick"), before - 1)
	h.set_tool("dig")
	ok(h.act_block(Vector3i(12, -1, 20))["ok"], "땅 파기")
	ok(h.message.begins_with("가방에 넣었어요"), "가방 안내: " + h.message)
	h.set_tool("paint")
	h.choose_block("white")
	h.set_tool("paint")
	ok(h.act_block(Vector3i(10, 0, 20))["ok"], "칠하기")
	eq(h.session.land.get_block(Vector3i(10, 0, 20)), t.num_of("white"))
	h.set_tool("place")
	h.choose_block("plank")
	var f := h.fill_blocks(Vector3i(14, 0, 18), Vector3i(17, 0, 21))
	eq(int(f["placed"]), 16, "끌어 채우기 4×4")
	_press(h.ui, "되돌리기", false)   # X7: "되돌리기 (Z)"
	await _frames(1)
	eq(h.session.land.get_block(Vector3i(14, 0, 18)), 0, "채우기 되돌림")
	var pc: Vector3i = h.get_player().cell()
	eq(h.act_block(pc)["reason"], "player", "캐릭터 자리에는 못 놓음")
	ok(h.act_block(Vector3i(-3, 0, -3))["ok"], "집 안 빈 칸에도 블록")
	h.set_tool("dig")
	ok(h.act_block(Vector3i(-3, 0, -3))["ok"])
	await _frames(2)
	ok(h.view.chunk_nodes.has(Vector3i(0, 0, 1)), "바뀐 덩어리를 그림")


func test_04_cut_and_clear_merge() -> void:
	var h := _home()
	h.set_tool("place")
	h.choose_block("glass")
	for x in 3:
		ok(h.act_block(Vector3i(20 + x * 20, 0, 30))["ok"], "유리 %d" % x)
	await _frames(2)
	h.view.rebuild_now()
	ok(h.view.clear_nodes.size() >= 1, "비침 겉면은 기둥마다 묶음")
	var n_clear_chunks := 0
	for c in h.view._clear_parts.keys():
		n_clear_chunks += 1
	ok(n_clear_chunks >= 3, "덩어리 3개의 비침 겉면이 %d개 기둥 메시로" % h.view.clear_nodes.size())
	ok(h.view.clear_nodes.size() < n_clear_chunks, "묶여서 메시 수가 줄어듦")
	h.choose_block("brick")
	for y in 4:
		h.act_block(Vector3i(8, y, 30))
	_press(h.ui, "위층 가리기 ▼")
	await _frames(1)
	ok(h.cut_level >= 0, "위층 가리기 켬")
	h.view.cut_y = 99999
	h.view.set_cut(1)
	h.view.rebuild_now()
	var m := LandMesher.build_chunk(h.session.land, Vector3i(0, 0, 1), 1)
	var vs: PackedVector3Array = m.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var top := -INF
	for v in vs:
		top = maxf(top, v.y)
	ok(top <= 2.0, "1층 위는 그리지 않음(가장 높은 꼭짓점 %.1f)" % top)
	h.cut_off()
	ok(h.cut_level < 0)


func test_05_shop_and_fly() -> void:
	var h := _home()
	_press(h.ui, "다 했어요")
	await _frames(2)
	ok(not h.block_mode and h.get_player().click_walk, "블록 짓기 끝")
	Progression.grant_coins(100)
	main._on_request_screen("build_shop")
	await _frames(2)
	var m = main.top_modal()
	ok(m is BuildShopPanel, "블록 가게 창")
	var coins := Game.coins()
	var glass := h.session.build.count("glass")
	ok(_find_button(m, "사기") != null)
	m._buy(Content.build_shop().filter(func(e): return e["id"] == "shop_glass")[0])
	eq(h.session.build.count("glass"), glass + 16, "유리 16개")
	eq(Game.coins(), coins - 12, "코인 12")
	m._buy(Content.build_shop().filter(func(e): return e["id"] == "shop_fly")[0])
	ok(h.session.build.fly_left() > 179.0, "날기 3분")
	_press(m, "닫기")
	await _frames(3)
	ok(_find_button(h.ui, "날기", false) != null, "날기 버튼")
	h.toggle_fly()
	ok(h.get_player().is_flying(), "날기 켬")
	h.message = "날고 있어요. 위로·아래로 버튼으로 높이를 바꿔요."
	h.ui.refresh()
	await _frames(3)
	# 날기 줄이 생겨도 패널이 아래 메뉴 줄(기본 화면 720 기준 아래 70)과 겹치지 않는다(W3 캡처에서 찾은 문제)
	var pr: Rect2 = h.ui._panel.get_global_rect()
	ok(pr.end.y <= 650.0, "내 땅 패널 아래 끝 %.0f ≤ 650" % pr.end.y)
	_press(h.ui, "위로")
	for i in 90:
		await tree.physics_frame
	ok(h.get_player().position.y > 3.0, "날아오름(%.1f)" % h.get_player().position.y)
	ok(h.session.build.fly_left() < 180.0, "날기 시간이 줄어듦")
	h.toggle_fly()
	for i in 120:
		await tree.physics_frame
	ok(h.get_player().position.y < 1.1, "내려옴(%.1f)" % h.get_player().position.y)


func test_06_far_view_and_portals() -> void:
	var h := _home()
	_press(h.ui, "멀리 보기")
	await _frames(1)
	ok(h.teleport_pick and h.rig.far_view, "멀리 보기")
	ok(h.teleport_to_cell(Vector3i(300, 0, -250)))
	h.toggle_fly() if h.get_player().is_flying() else null
	h.toggle_far_view()
	await tree.physics_frame
	var p: LandPlayer = h.get_player()
	ok(absf(p.position.x - 300.5) < 0.01 and absf(p.position.z + 249.5) < 0.01, "눌러 바로 감")
	eq(p.position.y, 0.0, "그 칸 땅 위")
	ok(not h.teleport_pick and not h.rig.far_view, "멀리 보기 끝")
	await _frames(3)
	ok(h.view.center_col == Vector2i(4, -4), "보는 곳도 따라감")
	h.enter_block_mode()
	h.choose_block("portal")
	ok(h.act_block(Vector3i(305, 0, -250))["ok"], "순간이동 문 1")
	h.go_home_spot()
	ok(h.act_block(Vector3i(3, 0, 8))["ok"], "순간이동 문 2(집 앞)")
	h.exit_block_mode()
	await _frames(2)
	eq(h._portal_root.get_child_count(), 2, "문 자리 2개")
	main._on_request_screen("portals:3,0,8")
	await _frames(2)
	var m = main.top_modal()
	ok(m is PortalPanel, "순간이동 문 창")
	ok(_find_button(m, "가기") != null, "다른 문 가기 버튼")
	_press(m, "가기")
	await _frames(3)
	await tree.physics_frame
	ok(absf(h.get_player().position.x - 305.5) < 0.01 and absf(h.get_player().position.y - 1.0) < 0.01, "다른 문 위로 감")
	h.go_home_spot()


func test_07_furniture_and_blocks_block_each_other() -> void:
	var h := _home()
	Game.add_item("furn_chair", 1)
	h.enter_build()
	h.choose_item("furn_chair")
	h.click_cell(Vector2i(2, 2))
	eq(String(Studio.entry_at("o:2,2").get("item", "")), "furn_chair", "의자 놓기")
	ok(h.session.land.blockers.has(Vector3i(-4, 0, -4)), "의자 칸은 막힘")
	h.exit_build()
	h.enter_block_mode()
	h.choose_block("brick")
	eq(h.act_block(Vector3i(-4, 0, -4))["reason"], "furniture", "가구 칸에 블록 못 놓음")
	h.set_tool("dig")
	eq(h.act_block(Vector3i(-4, -1, -4))["reason"], "furniture_floor", "가구 아래 못 팜")
	h.set_tool("place")
	ok(h.act_block(Vector3i(-2, 0, -2))["ok"], "빈 칸에 블록")
	h.exit_block_mode()
	Game.add_item("furn_chair", 1)
	h.enter_build()
	h.choose_item("furn_chair")
	h.click_cell(Vector2i(4, 4))
	ok(Studio.entry_at("o:4,4").is_empty(), "블록 있는 칸에는 가구 못 놓음")
	eq(h.message, "블록이 있는 칸이에요. 블록을 먼저 치워 주세요.")
	h.exit_build()


func test_08_camera_modes() -> void:
	var h := _home()
	for m in ["third", "first", "iso"]:
		Settings.camera_mode = m
		Settings.save_settings()
		await _frames(2)
		eq(h.rig.current_mode(), m, "보기 방식 " + m)
	Settings.camera_mode = "first"
	Settings.save_settings()
	await tree.physics_frame
	await tree.physics_frame
	ok(not h.get_player().avatar_node().visible, "내 눈으로 보기에서는 캐릭터를 숨김")
	eq(h.rig.camera.projection, Camera3D.PROJECTION_PERSPECTIVE)
	Settings.camera_mode = "iso"
	Settings.save_settings()
	await tree.physics_frame
	await tree.physics_frame
	ok(h.get_player().avatar_node().visible)


func test_09_save_and_reopen() -> void:
	var h := _home()
	var land_id := h.session.build.land_id()
	var brick := h.session.build.count("brick")
	main.regions.switch_to("town", "home")
	await _wait_idle(main.regions, "town")
	ok(Game.save_now())
	Game.unload()
	ok(Game.load_profile(1), "다시 열기")
	main.enter_town()
	await _frames(3)
	main.regions.switch_to("home", "")
	await _wait_idle(main.regions, "home")
	await _frames(2)
	var h2 := _home()
	ok(not h2.session.fresh, "처음 땅 아님")
	eq(h2.session.build.land_id(), land_id, "같은 땅")
	eq(h2.session.build.count("brick"), brick, "가방 그대로")
	var t := Content.block_types()
	eq(h2.session.land.get_block(Vector3i(10, 0, 20)), t.num_of("white"), "칠한 블록 그대로")
	eq(h2.session.land.get_block(Vector3i(305, 0, -250)), t.num_of("portal"), "먼 곳 블록도 그대로")
	eq(h2.session.land.get_block(Vector3i(12, -1, 20)), 0, "판 자리 그대로")
	eq(h2.session.build.portals().size(), 2, "순간이동 문 목록")


func test_10_profile_swap_leaves_land_alone() -> void:
	# 내 땅이 열린 채로 기록이 바뀌면(제목 화면·다른 프로필) 땅은 더 만지지 않는다(W3 캡처에서 찾은 오류).
	var h := _home()
	ok(h.land_live(), "지금 기록의 땅")
	var keep: GameState = Game.state
	Game.state = GameState.new()
	ok(not h.land_live(), "기록이 바뀌면 땅은 쉼")
	for i in 3:
		await tree.physics_frame   # 오류 없이 지나가야 한다
	EventBus.saving.emit()          # 다른 기록의 저장 신호에도 땅 파일을 쓰지 않는다
	Game.state = keep
	ok(h.land_live(), "원래 기록으로 돌아옴")


## 1×1이 아닌 단단한 가구 하나(돌리면 모양이 바뀌는 것)와 1×1 단단한 가구 하나
func _furn(want_rect: bool) -> String:
	for it in Content.items():
		var sp := HomeRules.spec(it)
		if sp.is_empty() or sp["layer"] != "o" or not sp["solid"] or sp["wall"]:
			continue
		var sz: Vector2i = sp["size"]
		if want_rect and sz.x != sz.y:
			return String(it["id"])
		if not want_rect and sz == Vector2i(1, 1):
			return String(it["id"])
	return ""


func test_11_review_furniture_vs_blocks() -> void:
	# W3 코드 리뷰: 가구 되돌리기·돌리기도 블록과 겹치지 않게, 가구가 캐릭터 칸을 차지하면 비켜 줌, 가린 층은 누를 수 없음
	var h := _home()
	var one := _furn(false)
	var rect := _furn(true)
	ok(one != "" and rect != "", "시험용 가구(%s, %s)" % [one, rect])
	Game.add_item(one, 2)
	Game.add_item(rect, 1)
	h.session.build.bag_for_write()["brick"] = 50
	# 1) 치운 가구 자리에 블록 → 되돌리기 안 됨
	eq(Studio.place(one, 3, 3, 0), "")
	await _frames(2)
	var key := HomeRules.key("o", 3, 3)
	ok(Studio.remove(key))
	await _frames(2)
	var lc := LandSession.plot_cell(3, 3)
	ok(h.session.place(Vector3i(lc.x, 0, lc.y), "brick")["ok"], "치운 자리에 블록")
	h.undo_pressed()
	ok(Studio.entry_at(key).is_empty(), "블록과 겹치는 가구는 되살리지 않음")
	ok(h.message.begins_with("되돌릴 수 없어요"), h.message)
	# 2) 돌리면 블록과 겹치는 가구 → 돌리지 않음
	var sp := HomeRules.spec(Content.item(rect))
	var sz: Vector2i = sp["size"]
	eq(Studio.place(rect, 7, 3, 0), "")
	await _frames(2)
	var rk := HomeRules.key("o", 7, 3)
	var rot_fp: Array = HomeRules.footprint(sp, 7, 3, 1)
	var cur_fp: Array = HomeRules.footprint(sp, 7, 3, 0)
	var extra: Vector2i = Vector2i(-1, -1)
	for c in rot_fp:
		if not cur_fp.has(c):
			extra = c
	ok(extra.x >= 0, "돌리면 새로 차지하는 칸(%s, 크기 %s)" % [extra, sz])
	var lx := LandSession.plot_cell(extra.x, extra.y)
	ok(h.session.place(Vector3i(lx.x, 0, lx.y), "brick")["ok"], "그 칸에 블록")
	h.selected_key = rk
	h.rotate_pressed()
	eq(int(Studio.entry_at(rk).get("rot", -1)), 0, "블록과 겹치면 돌리지 않음")
	h.selected_key = ""
	# 3) 캐릭터가 선 칸에 가구 → 캐릭터가 비켜 남
	var p: LandPlayer = h.get_player()
	var pc := LandSession.plot_cell(9, 9)
	p.teleport_local(Vector3(pc.x + 0.5, 0, pc.y + 0.5))
	await tree.physics_frame
	eq(Studio.place(one, 9, 9, 0), "")
	await _frames(3)
	ok(not p.motor.collides(p.motor.pos), "가구에 끼지 않음")
	# 4) 위층 가리기 높이는 캐릭터의 누르기에도
	h.enter_block_mode()
	h.cut_down()
	eq(p.cut_y, h.cut_level, "누르기도 가린 층 아래만")
	h.cut_off()
	eq(p.cut_y, LandTerrain.MAX_Y)
	h.exit_block_mode()
