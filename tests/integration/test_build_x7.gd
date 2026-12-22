extends "res://tests/test_case.gd"
## X7(Joon 2026-12-20 "구름다리나 문", "마우스 오버 후 왼쪽 클릭이 블록 쌓기, 우측 클릭이 블록 빼기, Z키가 되돌리기",
## "너무 멀어요 같은 문구는 토스트팝업처럼", "블록 선택 창은 타일, 블록 아이콘 밑에 잔디(64)"):
## - 앞에 놓을 높이 고르기(자동·발 아래·발·머리·머리 위), 키(T·G)와 화면 버튼
## - 블록 짓기 중 가장자리 멈추기(두 칸 넘게 떨어지는 곳), 한 칸 내려가기·점프는 그대로
## - 마우스 왼쪽 놓기·오른쪽 빼기(끌면 둘러보기), 되돌리기 키
## - 경고·알림은 화면 아래에 잠깐(패널 안 글 없음), 블록은 타일 "이름(개수)"
## - 새 키가 생겨도 예전 설정 파일의 바꾼 키는 그대로
## 실제 main.tscn 위에서 돈다.

var tree: SceneTree
var main
var _old_repo
var _old_cfg := ""
var _old_reduce := false
var _old_far := false


func before_all() -> void:
	tree = Engine.get_main_loop()
	_old_repo = Game.repository
	Game.repository = JsonFileRepository.new("user://test_build_x7")
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)
	_old_cfg = Settings.config_path
	Settings.config_path = "user://test_build_x7_settings.cfg"
	_old_reduce = Settings.reduce_motion
	_old_far = Settings.far_build
	Settings.reduce_motion = false
	Settings.far_build = false
	Settings.reset_keys()
	main = load("res://scenes/main.tscn").instantiate()
	tree.root.add_child(main)
	await _frames(3)
	Game.new_profile(1, "쉬운짓기", 2, {})
	main.enter_town()
	await _frames(3)
	main.world.player.global_position = TownWorld.HOME_GATE_POS + Vector3(-1.0, 0, 0)
	await tree.physics_frame
	main.world.home_gate.interact()
	await _wait_idle(main.regions, "home")
	await _frames(3)


func after_all() -> void:
	for a in ["move_up", "move_down", "move_left", "move_right"]:
		Input.action_release(a)
	Settings.reduce_motion = _old_reduce
	Settings.far_build = _old_far
	main.queue_free()
	await _frames(2)
	Game.unload()
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)
	Game.repository = _old_repo
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Settings.config_path))
	Settings.config_path = _old_cfg


func after_each() -> void:
	for a in ["move_up", "move_down", "move_left", "move_right"]:
		Input.action_release(a)
	Settings.reduce_motion = false


func _frames(n: int = 1) -> void:
	for i in n:
		await tree.process_frame


func _physics(n: int) -> void:
	for i in n:
		await tree.physics_frame


func _wait_idle(host: RegionHost, want: String) -> void:
	for i in 300:
		if not host.busy and host.current_id() == want:
			return
		await _frames(1)
	fail("전환이 끝나지 않음: " + host.current_id())


func _home() -> HomeRegion:
	return main.regions.current as HomeRegion


## 열린 땅(평평한 풀밭)의 칸 가운데에 세운다.
func _stand(h: HomeRegion, cell: Vector3i) -> LandPlayer:
	var p: LandPlayer = h.get_player()
	var y := h.session.land.top_y(cell.x, cell.z)
	p.teleport_local(Vector3(cell.x + 0.5, y, cell.z + 0.5))
	return p


## 이 화면 방향 키가 가리키는 땅 방향(카메라 돌림 반영)
func _screen_dir(h: HomeRegion, action: String) -> Vector2i:
	var v := {"move_up": Vector2(0, -1), "move_down": Vector2(0, 1), "move_left": Vector2(-1, 0), "move_right": Vector2(1, 0)}[action] as Vector2
	return LandPlayer.snap8(Vector3(v.x, 0, v.y).rotated(Vector3.UP, h.rig.yaw_radians()))


func _bag(h: HomeRegion, id: String, n: int) -> void:
	var bag := h.session.build.bag_for_write()
	bag[id] = int(bag.get(id, 0)) + n
	h.build_state_changed.emit()


## 화면 위 점(블록 칸 가운데 윗면 가까이)
func _screen_of(h: HomeRegion, c: Vector3i, face: Vector3 = Vector3(0, 0.5, 0)) -> Vector2:
	return h.rig.camera.unproject_position(h.to_global(Vector3(c) + Vector3(0.5, 0.5, 0.5) + face * 0.98))


func _mouse(h: HomeRegion, btn: int, pressed: bool, pos: Vector2) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = btn
	e.pressed = pressed
	e.position = pos
	h._unhandled_input(e)


func _notices(h: HomeRegion) -> Array:
	var got: Array = []
	h.build_notice.connect(func(t, k): got.append([t, k]))
	return got


func test_01_level_choose_and_keys() -> void:
	var h := _home()
	var p := _stand(h, Vector3i(40, 0, 40))
	h.enter_block_mode()
	_bag(h, "brick", 30)
	h.choose_block("brick")
	await _physics(4)
	eq(h.place_level, null, "처음은 자동")
	eq(h.level_text(), "자동")
	var c0 := p.cell()
	var f := h.facing_dir()
	eq(h.front_place_target(), c0 + f, "자동: 발 높이 빈 칸(발 아래는 땅)")
	h.level_up()
	eq(h.place_level, 1, "자동에서 올리면 머리 높이")
	eq(h.front_place_target(), c0 + f + Vector3i(0, 1, 0), "머리 높이 칸")
	ok(h.place_front()["ok"], "머리 높이에 놓기")
	eq(h.session.land.get_block(c0 + f + Vector3i.UP), Content.block_types().num_of("brick"), "공중(머리 높이)에 놓임")
	eq(h.session.land.get_block(c0 + f), 0, "그 아래 발 높이는 비어 있음(문 자리)")
	var got := _notices(h)
	ok(not h.place_front()["ok"], "같은 높이 또 놓기는 안 됨")
	ok(got.size() == 1 and String(got[0][1]) == "warn" and String(got[0][0]).contains("머리 높이"), "경고 알림 %s" % str(got))
	h.level_up()
	h.level_up()
	h.level_up()
	eq(h.place_level, 2, "머리 위에서 멈춤")
	h.level_auto()
	h.level_down()
	eq(h.place_level, -1, "자동에서 내리면 발 아래")
	h.level_down()
	eq(h.place_level, -1, "발 아래에서 멈춤")
	ok(h.front_place_target() == null, "발 아래는 땅이라 못 놓음")
	h.level_auto()
	# 키(기본 T·G)
	eq(Settings.key_of("key_level_up"), KEY_T)
	eq(Settings.key_of("key_level_down"), KEY_G)
	var e := InputEventKey.new()
	e.physical_keycode = KEY_T
	e.pressed = true
	ok(h.handle_key(e), "높이 올리기 키")
	eq(h.place_level, 1)
	e.physical_keycode = KEY_G
	ok(h.handle_key(e), "높이 내리기 키")
	eq(h.place_level, 0, "발 높이")
	h.level_auto()
	# 파기도 그 높이
	h.level_up()
	eq(h.front_dig_target(), c0 + f + Vector3i.UP, "머리 높이 블록 파기")
	ok(h.dig_front()["ok"])
	h.level_auto()


func test_02_door_lintel_with_keys() -> void:
	# 문: 기둥 두 개(높이 3) 사이 위 칸에 가로대
	var h := _home()
	var p := _stand(h, Vector3i(46, 0, 40))
	h.enter_block_mode()
	_bag(h, "brick", 30)
	h.choose_block("brick")
	p.face_to(Vector2i(1, 0))
	await _physics(4)
	var c0 := p.cell()
	var t := Content.block_types().num_of("brick")
	for dz in [-1, 1]:
		for y in 3:
			h.session.land.set_block(c0 + Vector3i(1, y, dz), t)
	h.level_up()
	h.level_up()
	eq(h.level_text(), "머리 위")
	ok(h.place_front()["ok"], "가로대")
	eq(h.session.land.get_block(c0 + Vector3i(1, 2, 0)), t, "문 위 가운데 칸")
	eq(h.session.land.get_block(c0 + Vector3i(1, 0, 0)), 0, "문 자리 발 높이 비어 있음")
	eq(h.session.land.get_block(c0 + Vector3i(1, 1, 0)), 0, "문 자리 머리 높이 비어 있음")
	h.level_auto()


func test_03_edge_guard_stops_at_pit() -> void:
	var h := _home()
	var land := h.session.land
	var p := _stand(h, Vector3i(52, 0, 50))
	var y := int(floorf(p.position.y))
	# 앞(+x)에 깊이 3 구덩이
	for x in range(53, 56):
		for z in range(36, 66):   # 대각선으로 걸어도 돌아 나가지 못하게 넓게
			for d in range(1, 4):
				land.set_block(Vector3i(x, y - d, z), 0)
	h.view.rebuild_now()
	h.enter_block_mode()
	p.face_to(Vector2i(1, 0))
	p.edge_stops = 0
	var yaw := h.rig.yaw_radians()
	# 화면 키 중 +x에 가장 가까운 것을 누른다
	var best := "move_right"
	var bd := -2.0
	for a in ["move_up", "move_down", "move_left", "move_right"]:
		var d := _screen_dir(h, a)
		var dot := Vector2(d.x, d.y).normalized().dot(Vector2(1, 0))
		if dot > bd:
			bd = dot
			best = a
	Input.action_press(best)
	await _physics(90)
	Input.action_release(best)
	await _physics(10)
	ok(p.position.y > y - 0.2, "블록 짓기 중에는 구덩이에 안 떨어짐 (y %.2f)" % p.position.y)
	ok(p.edge_stops > 0, "가장자리에서 멈춤 %d" % p.edge_stops)
	ok(p.position.x < 53.0 + VoxelMotor.HALF + 0.05, "가장자리 (x %.2f)" % p.position.x)
	# 다리: 자동 높이로 앞에 놓으면 발 아래 높이(구덩이 위)
	_bag(h, "plank", 10)
	h.choose_block("plank")
	p.face_to(Vector2i(1, 0))
	await _physics(2)
	var fc = h.front_place_target()
	ok(fc != null and (fc as Vector3i).y == y - 1, "구덩이 위 발 아래 칸에 놓을 자리 %s" % str(fc))
	ok(h.place_front()["ok"], "다리 한 칸")
	# 블록 짓기를 끄면 예전처럼 떨어짐
	h.exit_block_mode()
	ok(not p.edge_guard, "끄면 가장자리 멈추기 끔")
	p.teleport_local(Vector3(52.5, y, 50.5))
	await _physics(2)
	p.walk_to(h.to_global(Vector3(54.5, y - 3, 48.5)))
	Input.action_press(best)
	await _physics(90)
	Input.action_release(best)
	await _physics(30)
	ok(p.position.y < y - 0.5, "블록 짓기 밖에서는 떨어짐 (y %.2f)" % p.position.y)
	p.forget_target()
	p.teleport_local(Vector3(48.5, y, 50.5))
	await _physics(3)


func test_04_one_step_down_still_ok() -> void:
	var h := _home()
	var land := h.session.land
	var p := _stand(h, Vector3i(60, 0, 60))
	var y := int(floorf(p.position.y))
	for x in range(61, 64):
		for z in range(58, 63):
			land.set_block(Vector3i(x, y - 1, z), 0)
	h.view.rebuild_now()
	ok(p.supported(Vector3(61.5, y, 60.5)), "한 칸 아래 땅이 있으면 디딜 곳")
	land.set_block(Vector3i(61, y - 2, 60), 0)
	land.set_block(Vector3i(61, y - 2, 59), 0)
	land.set_block(Vector3i(61, y - 2, 61), 0)
	ok(not p.supported(Vector3(61.5, y, 60.5)), "두 칸 넘게 비면 디딜 곳 없음")


func test_05_mouse_left_place_right_dig_drag_look() -> void:
	var h := _home()
	var p := _stand(h, Vector3i(70, 0, 70))
	h.rig.set_mode("iso")
	h.enter_block_mode()
	_bag(h, "brick", 20)
	h.choose_block("brick")
	await _physics(4)
	await _frames(2)
	var c0 := p.cell()
	var t := Content.block_types().num_of("brick")
	var cell := c0 + Vector3i(2, 0, 0)
	h.session.land.set_block(cell, t)
	h.view.rebuild_now()
	var before := h.session.build.count("brick")
	var pos := _screen_of(h, cell)
	var r := h.ray_at(pos)
	ok(r["hit"] and r["cell"] == cell, "그 블록 윗면을 가리킴 %s" % str(r))
	# 오른쪽 누르기 = 빼기
	_mouse(h, MOUSE_BUTTON_RIGHT, true, pos)
	_mouse(h, MOUSE_BUTTON_RIGHT, false, pos)
	eq(h.session.land.get_block(cell), 0, "오른쪽 누르기로 뺌")
	eq(h.session.build.count("brick"), before + 1, "가방으로")
	eq(h.tool, "place", "도구는 그대로 놓기")
	# 끌면 빼지 않음
	h.session.land.set_block(cell, t)
	h.view.rebuild_now()
	_mouse(h, MOUSE_BUTTON_RIGHT, true, pos)
	_mouse(h, MOUSE_BUTTON_RIGHT, false, pos + Vector2(40, 0))
	eq(h.session.land.get_block(cell), t, "끌면(둘러보기) 안 뺌")
	# 끌었다가 제자리로 돌아와 떼도 안 뺌(X7 리뷰)
	_mouse(h, MOUSE_BUTTON_RIGHT, true, pos)
	for dx in [30.0, -30.0]:
		var mv := InputEventMouseMotion.new()
		mv.position = pos + Vector2(dx, 0)
		mv.relative = Vector2(30, 0)
		h._unhandled_input(mv)
	_mouse(h, MOUSE_BUTTON_RIGHT, false, pos)
	eq(h.session.land.get_block(cell), t, "끌다 돌아와도 안 뺌")
	# 왼쪽 누르기 = 윗면 위에 놓기
	_mouse(h, MOUSE_BUTTON_LEFT, true, pos)
	_mouse(h, MOUSE_BUTTON_LEFT, false, pos)
	eq(h.session.land.get_block(cell + Vector3i.UP), t, "왼쪽 누르기로 위에 놓음")
	# 되돌리기 키
	var e := InputEventKey.new()
	e.physical_keycode = Settings.key_of("key_undo")
	e.pressed = true
	ok(h.handle_key(e), "되돌리기 키")
	eq(h.session.land.get_block(cell + Vector3i.UP), 0, "되돌림")
	# 가리키면 뺄 블록 표시
	var mm := InputEventMouseMotion.new()
	mm.position = pos
	h._unhandled_input(mm)
	ok(h._dig_ghost.visible and h._dig_ghost.position.distance_to(Vector3(cell) + Vector3(0.5, 0.5, 0.5)) < 0.01, "주황 표시: 오른쪽 누르면 빠질 블록")
	ok(h._block_ghost.visible, "초록 표시: 왼쪽 누르면 놓일 칸")
	h.exit_block_mode()
	ok(not h._dig_ghost.visible, "끄면 숨김")


func test_06_far_warning_is_a_notice() -> void:
	var h := _home()
	var p := _stand(h, Vector3i(80, 0, 80))
	h.enter_block_mode()
	await _physics(3)
	var far := p.cell() + Vector3i(9, -1, 0)
	var got := _notices(h)
	var r := h.dig_at(far)
	ok(not r["ok"], "멀면 못 뺌")
	ok(got.size() == 1 and String(got[0][0]) == HomeRegion.TOO_FAR_TEXT and String(got[0][1]) == "warn", "너무 멀어요 알림")
	eq(h.ui.notice_text(), HomeRegion.TOO_FAR_TEXT, "화면 아래 알림에 보임")
	# 패널 안에는 그 글이 없음
	var in_panel := false
	for l in h.ui._box.find_children("*", "Label", true, false):
		if (l as Label).text == HomeRegion.TOO_FAR_TEXT:
			in_panel = true
	ok(not in_panel, "블록 짓기 패널 안 글 아님")
	h.ui._process(HomeUi.NOTICE_SECS + 0.1)
	eq(h.ui.notice_text(), "", "잠시 뒤 사라짐")


func test_07_block_tiles() -> void:
	var h := _home()
	h.enter_block_mode()
	_bag(h, "grass", 64 - h.session.build.count("grass"))
	await _frames(2)
	var grid := h.ui.find_child("BlockTiles", true, false) as GridContainer
	ok(grid != null and grid.columns == HomeUi.TILE_COLS, "타일 격자")
	eq(grid.get_child_count(), h.bag_ids().size(), "블록마다 타일")
	var tile := h.ui.find_child("Tile_grass", true, false) as Button
	ok(tile != null, "잔디 타일")
	if tile:
		var l := tile.find_child("TileText", true, false) as Label
		eq(l.text, "%s(64)" % HomeRegion._block_name("grass"), "그림 밑 글씨 이름(개수)")
		ok(tile.find_children("*", "ItemIcon", true, false).size() == 1, "블록 그림")
		tile.pressed.emit()
		eq(h.block_id, "grass", "타일 눌러 고름")
	h.exit_block_mode()


func test_08_level_buttons() -> void:
	var h := _home()
	h.enter_block_mode()
	await _frames(1)
	var auto := h.ui.find_child("LevelAuto", true, false) as Button
	ok(auto != null and auto.text == "자동" and auto.disabled, "가운데 버튼: 지금 높이(자동)")
	var up: Button = null
	for b in h.ui._box.find_children("*", "Button", true, false):
		if (b as Button).text.begins_with("▲ (") or (b as Button).text.begins_with("▲"):
			up = b
	ok(up != null and up.text.contains("(T)"), "올리기 버튼에 키")
	up.pressed.emit()
	await _frames(1)
	auto = h.ui.find_child("LevelAuto", true, false) as Button
	eq(auto.text, "머리 높이", "버튼 글자가 바뀜")
	auto.pressed.emit()
	eq(h.place_level, null, "가운데 버튼으로 자동")
	h.exit_block_mode()


func test_09_old_settings_keep_custom_keys() -> void:
	# 3.1.x 설정 파일: 앞에 놓기를 T로 바꿨고 새 키 줄은 없음
	var cfg := ConfigFile.new()
	for d in Settings.KEY_DEFS:
		if not String(d[0]) in ["key_level_up", "key_level_down"]:
			cfg.set_value("keys", String(d[0]), int(d[2]))
	cfg.set_value("keys", "key_place", KEY_T)
	cfg.set_value("keys", "key_dig", KEY_H)
	var path := "user://test_build_x7_old.cfg"
	cfg.save(path)
	var s = load("res://scripts/autoload/settings.gd").new()
	s.config_path = path
	s.load_settings()
	eq(s.key_of("key_place"), KEY_T, "바꾼 키 그대로")
	eq(s.key_of("key_dig"), KEY_H)
	eq(s.key_of("key_level_up"), 0, "겹치는 새 키는 없음")
	eq(s.key_of("key_level_down"), KEY_G, "안 겹치는 새 키는 기본")
	ok(s._keys_unique(), "겹침 없음")
	eq(Settings.key_text(0), "없음")
	# 저장하고 다시 읽어도 그대로(키 없음 0이 기본 키로 돌아가 겹치지 않게, X7 리뷰)
	s.save_settings()
	var s2 = load("res://scripts/autoload/settings.gd").new()
	s2.config_path = path
	s2.load_settings()
	eq(s2.key_of("key_place"), KEY_T, "다시 읽어도 바꾼 키 그대로")
	eq(s2.key_of("key_level_up"), 0, "다시 읽어도 키 없음")
	s2.free()
	s.free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func test_10_review_fixes() -> void:
	var h := _home()
	var land := h.session.land
	var p := _stand(h, Vector3i(90, 0, 90))
	var y := int(floorf(p.position.y))
	h.enter_block_mode()
	# 발밑 블록 하나 위에 서 있다가 그 블록이 없어지면 떨어진다(공중에 붙잡히지 않음)
	for x in range(88, 93):
		for z in range(88, 93):
			for d in range(1, 4):
				land.set_block(Vector3i(x, y - d, z), 0)
	land.set_block(Vector3i(90, y - 1, 90), Content.block_types().num_of("brick"))
	h.view.rebuild_now()
	p.teleport_local(Vector3(90.5, y, 90.5))
	await _physics(5)
	ok(absf(p.position.y - y) < 0.05, "블록 하나 위에 섬")
	land.set_block(Vector3i(90, y - 1, 90), 0)
	await _physics(40)
	ok(p.position.y < y - 0.5, "발밑이 없어지면 떨어짐 (y %.2f)" % p.position.y)
	# 끄면 높이는 다시 자동
	h.level_up()
	h.exit_block_mode()
	eq(h.place_level, null, "끄면 높이 자동")
	# 집 꾸미기 중에는 높이 키를 쓰지 않음
	var e := InputEventKey.new()
	e.physical_keycode = KEY_T
	e.pressed = true
	h.enter_build()
	ok(not h.handle_key(e), "집 꾸미기 중 높이 키 안 씀")
	ok(h.build_mode, "집 꾸미기 그대로")
	h.exit_build()
	p.teleport_local(Vector3(80.5, y, 80.5))
	await _physics(3)


## Joon 2026-12-20 14:29 Windows 사진 "우측 나온 선택하는 팝업창의 크기가 너무 커서 밑에까지 자리를 차지":
## 1~2학년(큰 버튼)·글자 크게에서도 블록 짓기 패널이 아래 메뉴 줄 위에서 끝난다(날기 줄·위층 숨김 글 포함).
func test_11_block_panel_fits_above_bottom_menu() -> void:
	var h := _home()
	var old_band := Game.band()
	var old_font := Settings.font_scale_index
	var old_fly: float = h.session.build.fly_left()
	h.session.build.set_fly_left(153.0)
	for id in ["dirt", "plank", "stone", "brick", "glass", "grass"]:
		_bag(h, id, 10)
	for combo in [[1, 1], [1, 2], [2, 2], [3, 0]]:
		Game.set_band(int(combo[0]))
		Settings.font_scale_index = int(combo[1])
		EventBus.settings_changed.emit()
		h.enter_block_mode()
		h.cut_down()
		await _frames(4)
		var r: Rect2 = h.ui._panel.get_global_rect()
		var vh: float = h.ui._panel.get_viewport_rect().size.y
		ok(r.end.y <= vh - HomeUi.BOTTOM_KEEP + 1.0, "학년 %d·글자 %d: 패널 아래 %.0f ≤ %.0f" % [combo[0], combo[1], r.end.y, vh - HomeUi.BOTTOM_KEEP])
		ok(h.ui.find_child("ActRow", true, false) != null, "앞에 놓기·앞 파기 줄")
		for b in h.ui._box.find_children("*", "Button", true, false):
			var bt := b as Button
			if bt.text != "" and bt.get_parent().name != "LevelRow" and not String(bt.name).begins_with("Tile_"):
				ok(bt.get_minimum_size().x <= bt.size.x + 1.0, "버튼 글자가 잘리지 않음: %s" % bt.text)
		h.cut_up()
		h.exit_block_mode()
		await _frames(3)
		# 평소 패널(X9 보기 버튼 포함)도 아래 메뉴 줄 위에서 끝난다
		var r2: Rect2 = h.ui._panel.get_global_rect()
		ok(r2.end.y <= vh - HomeUi.BOTTOM_KEEP + 1.0, "평소 패널 학년 %d·글자 %d: %.0f" % [combo[0], combo[1], r2.end.y])
	Game.set_band(old_band)
	Settings.font_scale_index = old_font
	EventBus.settings_changed.emit()
	h.session.build.set_fly_left(old_fly)
