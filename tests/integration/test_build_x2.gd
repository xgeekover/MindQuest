extends "res://tests/test_case.gd"
## X2(Joon 2026-12-19): 키 설정·캐릭터가 블록을 들고 앞 칸에 쌓기(마인크래프트처럼)·멀리 짓기 설정.
## - 키: 기본값, 바꾸기(겹치면 서로 바꿈), 바꿀 수 없는 키, 처음대로, 저장 → 다시 읽기, 모험 키가 따라감.
##   메뉴를 여는 단축키(가방·진행·도감 등)는 여전히 없다.
## - 내 땅: 앞에 놓기(쌓아 올리기)·앞 파기, 손에 든 블록, 블록 고르기 키, 블록 짓기 켜고 끄기 키,
##   점프 키, 멀리 짓기 끄면 가까운 곳만(REACH칸), 켜면 먼 곳도.
## 실제 main.tscn 위에서 돈다(헤드리스: 노드·상태로 확인).

var tree: SceneTree
var main
var _old_repo
var _old_cfg := ""
var _old_reduce := false
var _old_far := false
var _old_keys := {}


func before_all() -> void:
	tree = Engine.get_main_loop()
	_old_repo = Game.repository
	Game.repository = JsonFileRepository.new("user://test_build_x2")
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)
	_old_cfg = Settings.config_path
	Settings.config_path = "user://test_build_x2_settings.cfg"
	_old_reduce = Settings.reduce_motion
	_old_far = Settings.far_build
	_old_keys = Settings.keys.duplicate()
	Settings.reduce_motion = true
	Settings.far_build = false
	Settings.reset_keys()
	main = load("res://scenes/main.tscn").instantiate()
	tree.root.add_child(main)
	await _frames(3)
	Game.new_profile(1, "키시험", 2, {})
	main.enter_town()
	await _frames(3)


func after_all() -> void:
	Settings.reduce_motion = _old_reduce
	Settings.far_build = _old_far
	Settings.keys = _old_keys
	Settings.apply_keys()
	main.queue_free()
	await _frames(2)
	Game.unload()
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)
	Game.repository = _old_repo
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Settings.config_path))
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


func _find_button(root: Node, text: String) -> Button:
	for b in _buttons(root):
		if (b as Button).text.begins_with(text):
			return b
	return null


func _key(code: int) -> InputEventKey:
	var ev := InputEventKey.new()
	ev.physical_keycode = code
	ev.pressed = true
	return ev


func _has_key(action: String, code: int) -> bool:
	for ev in InputMap.action_get_events(action):
		if ev is InputEventKey and (ev as InputEventKey).physical_keycode == code:
			return true
	return false


func _home() -> HomeRegion:
	return main.regions.current as HomeRegion


## 열린 땅 한가운데(평평한 풀밭, 집에서 먼 곳)에 세우고 +x 쪽을 보게 한다.
func _stand(h: HomeRegion, cell: Vector3i) -> LandPlayer:
	var p: LandPlayer = h.get_player()
	var y := h.session.land.top_y(cell.x, cell.z)
	p.teleport_local(Vector3(cell.x + 0.5, y, cell.z + 0.5))
	p.rotation.y = PI * 0.5   # sin = 1 → +x
	return p


func test_01_key_defaults_and_no_menu_shortcuts() -> void:
	eq(Settings.key_of("key_place"), KEY_F, "앞에 놓기 기본 F")
	eq(Settings.key_of("key_dig"), KEY_R, "앞 파기 기본 R")
	eq(Settings.key_of("key_jump"), KEY_SPACE, "점프 기본 스페이스 바")
	ok(_has_key("move_up", KEY_W) and _has_key("move_up", KEY_UP), "앞으로 걷기: W와 방향키")
	ok(_has_key("adv_jump", KEY_SPACE) and _has_key("adv_jump", KEY_W) and _has_key("adv_jump", KEY_UP), "모험 점프 기본 그대로")
	for a in ["interact", "cam_left", "cam_right", "zoom_in", "zoom_out", "menu", "open_bag", "open_progress", "open_codex"]:
		ok(not InputMap.has_action(a), "메뉴 단축키는 여전히 없음: " + a)
	# 기본 키가 서로 겹치지 않는다
	var seen := {}
	for d in Settings.KEY_DEFS:
		var k := Settings.key_of(String(d[0]))
		ok(not seen.has(k), "기본 키 겹침 없음: " + String(d[0]))
		seen[k] = true
	eq(Settings.key_text(KEY_SPACE), "스페이스 바", "키 이름 한글")
	eq(Settings.key_of("key_fly_down"), KEY_C, "날 때 아래로 기본 C(Shift는 고정 키 창 때문에 안 씀)")


func test_02_set_swap_reserved_reset_save_load() -> void:
	var r := Settings.set_key("key_place", KEY_H)
	ok(r["ok"] and String(r["swapped"]) == "", "앞에 놓기 → H")
	ok(_has_key("key_place", KEY_H) and not _has_key("key_place", KEY_F), "입력 지도도 H로 바뀜")
	# 이미 쓰는 키를 고르면 서로 바꾼다
	r = Settings.set_key("key_dig", KEY_H)
	eq(String(r["swapped"]), "key_place", "겹치면 서로 바꿈")
	eq(Settings.key_of("key_dig"), KEY_H)
	eq(Settings.key_of("key_place"), KEY_R, "앞에 놓기는 파기의 옛 키로")
	# 바꿀 수 없는 키
	ok(not Settings.set_key("key_jump", KEY_ESCAPE)["ok"], "Esc는 못 씀")
	ok(not Settings.set_key("move_up", KEY_UP)["ok"], "방향키는 못 씀(늘 걷기)")
	ok(not Settings.set_key("no_such", KEY_K)["ok"], "없는 동작")
	ok(not Settings.set_key("key_fly_down", KEY_SHIFT)["ok"], "Shift는 못 씀")
	ok(not Settings.set_key("key_fly", KEY_META)["ok"], "Windows 로고 키는 못 씀")
	# 걷기 키를 바꾸면 모험 달리기도 따라간다
	Settings.set_key("move_left", KEY_J)
	ok(_has_key("adv_left", KEY_J) and _has_key("adv_left", KEY_LEFT) and not _has_key("adv_left", KEY_A), "모험 왼쪽도 J")
	# 저장 → 다시 읽기
	Settings.far_build = true
	Settings.save_settings()
	Settings.keys = {}
	Settings.far_build = false
	Settings.load_settings()
	Settings.apply_keys()
	eq(Settings.key_of("key_dig"), KEY_H, "저장한 키를 다시 읽음")
	eq(Settings.key_of("move_left"), KEY_J)
	ok(Settings.far_build, "멀리 짓기 저장")
	# 겹친 키가 적힌 파일은 모두 처음대로
	var cfg := ConfigFile.new()
	cfg.load(Settings.config_path)
	cfg.set_value("keys", "key_place", KEY_H)
	cfg.set_value("keys", "key_dig", KEY_H)
	cfg.save(Settings.config_path)
	Settings.load_settings()
	Settings.apply_keys()
	eq(Settings.key_of("key_place"), KEY_F, "겹친 파일 → 처음대로")
	cfg.set_value("keys", "key_place", "엉뚱한 값")
	cfg.set_value("keys", "key_dig", KEY_R)
	cfg.save(Settings.config_path)
	Settings.load_settings()
	Settings.apply_keys()
	eq(Settings.key_of("key_place"), KEY_F, "이상한 값 → 기본 키")
	# 처음대로
	Settings.set_key("key_place", KEY_H)
	Settings.reset_keys()
	eq(Settings.key_of("key_place"), KEY_F)
	ok(_has_key("adv_left", KEY_A), "처음대로: 모험 왼쪽 A")
	Settings.far_build = false
	Settings.save_settings()


func test_03_settings_panel_rebind() -> void:
	main.open_menu("settings")
	await _frames(3)
	var sp = main.top_modal()
	ok(sp is SettingsPanel, "설정 창")
	# Y3: 멀리 짓기는 짓기 탭, 키 설정은 조작 탭
	sp.set_tab("build")
	await _frames(2)
	var cbs: Array = sp.find_children("*", "CheckBox", true, false)
	var far: CheckBox = null
	for c in cbs:
		if (c as CheckBox).text.begins_with("멀리 짓기"):
			far = c
	ok(far != null and not far.button_pressed, "멀리 짓기 상자(꺼짐)")
	sp.set_tab("control")
	await _frames(2)
	ok(_find_button(sp, "F") != null, "앞에 놓기 키 버튼(F)")
	ok(sp.find_child("Key_key_place", true, false) != null, "키 줄")
	sp.start_key_wait("key_place")
	await _frames(2)
	eq(sp.waiting_action, "key_place", "누를 키 기다림")
	ok(_find_button(sp, "누를 키를 기다려요") != null, "기다림 표시")
	ok(sp.take_key(KEY_ESCAPE) and sp.waiting_action == "", "Esc는 그만")
	eq(Settings.key_of("key_place"), KEY_F, "그만하면 그대로")
	sp.start_key_wait("key_place")
	ok(sp.take_key(KEY_UP), "방향키는 받되")
	eq(sp.waiting_action, "key_place", "못 쓰는 키면 계속 기다림")
	ok(sp.take_key(KEY_H), "H를 누름")
	await _frames(2)
	eq(Settings.key_of("key_place"), KEY_H, "창에서 바꾼 키")
	ok(_find_button(sp, "H") != null, "버튼 글자도 H")
	sp.reset_keys()
	await _frames(2)
	eq(Settings.key_of("key_place"), KEY_F, "키를 처음대로 버튼")
	main.top_modal().request_close()
	await _frames(3)


func test_04_enter_home_and_front_place_dig() -> void:
	main.world.player.global_position = TownWorld.HOME_GATE_POS + Vector3(-1.0, 0, 0)
	await tree.physics_frame
	main.world.home_gate.interact()
	await _wait_idle(main.regions, "home")
	await _frames(3)
	var h := _home()
	ok(h != null, "내 집")
	ok(_find_button(h.ui, "블록 짓기 (B)") != null, "블록 짓기 버튼에 키")
	var p := _stand(h, Vector3i(30, 0, 30))
	await tree.physics_frame
	var c0 := p.cell()
	eq(h.facing_dir(), Vector3i(1, 0, 0), "보는 방향 +x")
	h.choose_block("brick")
	var before := h.session.build.count("brick")
	var types := Content.block_types()
	# 블록 짓기가 꺼져 있어도 앞에 놓기 키가 켠다
	ok(not h.block_mode)
	ok(h.handle_key(_key(KEY_F)), "F 처리")
	ok(h.block_mode, "앞에 놓기가 블록 짓기를 켬")
	var front := c0 + Vector3i(1, 0, 0)
	eq(h.session.land.get_block(front), types.num_of("brick"), "앞 칸(발 높이)에 벽돌")
	eq(h.session.build.count("brick"), before - 1, "가방에서 하나")
	h.handle_key(_key(KEY_F))
	eq(h.session.land.get_block(front + Vector3i(0, 1, 0)), types.num_of("brick"), "다시 누르면 위로 쌓음")
	h.handle_key(_key(KEY_F))
	eq(h.session.land.get_block(front + Vector3i(0, 2, 0)), types.num_of("brick"), "세 칸째")
	eq(h.front_place_target(), null, "앞이 꽉 막힘")
	ok(not h.place_front()["ok"] and h.message.begins_with("앞이 꽉"), "막히면 알려 줌")
	# 앞 파기: 머리 높이부터
	ok(h.handle_key(_key(KEY_R)), "R 처리")
	eq(h.session.land.get_block(front + Vector3i(0, 1, 0)), BlockTypes.AIR, "머리 높이 먼저 팜")
	h.handle_key(_key(KEY_R))
	eq(h.session.land.get_block(front), BlockTypes.AIR, "다음은 발 높이")
	eq(h.session.build.count("brick"), before - 1, "판 블록은 가방으로(위 칸 하나는 남음)")
	h.handle_key(_key(KEY_R))
	ok(h.session.land.get_block(front + Vector3i(0, -1, 0)) == BlockTypes.AIR, "다음은 발 아래 땅")
	# 구덩이는 앞에 놓기가 먼저 메운다
	h.choose_block("brick")
	h.handle_key(_key(KEY_F))
	eq(h.session.land.get_block(front + Vector3i(0, -1, 0)), types.num_of("brick"), "구덩이부터 메움")
	# 캐릭터 자리에는 놓지 않는다
	ok(not h._player_cells().has(h.front_place_target()), "앞 칸은 캐릭터 자리가 아님")


func test_05_held_block_and_cycle() -> void:
	var h := _home()
	if not h.block_mode:
		h.enter_block_mode()
	h.choose_block("brick")
	await tree.physics_frame
	await tree.physics_frame
	eq(h.held_block_id(), "brick", "손에 벽돌")
	var arm: Node3D = h.get_player().avatar_node().get_node_or_null("Body/ArmR")
	ok(arm != null and arm.get_node_or_null("HeldBlock") != null, "오른손에 블록 모형")
	var ids: Array = h.bag_ids()
	ok(ids.size() >= 2, "가방 블록 두 가지 이상")
	var i := ids.find("brick")
	h.handle_key(_key(KEY_E))
	eq(h.block_id, String(ids[(i + 1) % ids.size()]), "E: 다음 블록")
	h.handle_key(_key(KEY_Q))
	eq(h.block_id, "brick", "Q: 이전 블록")
	h.set_tool("dig")
	await tree.physics_frame
	eq(h.held_block_id(), "", "파기 도구에서는 손이 빔")
	h.set_tool("place")
	await tree.physics_frame
	ok(h._front_ghost.visible, "앞 칸 표시")
	h.handle_key(_key(KEY_B))
	ok(not h.block_mode, "B: 블록 짓기 끄기")
	await tree.physics_frame
	eq(h.held_block_id(), "", "끄면 손이 빔")
	ok(not h._front_ghost.visible, "끄면 앞 칸 표시도 숨김")
	ok(arm.get_node_or_null("HeldBlock") == null or arm.get_node("HeldBlock").is_queued_for_deletion(), "블록 모형 치움")


func test_06_reach_and_far_build() -> void:
	var h := _home()
	var p := _stand(h, Vector3i(30, 0, 30))
	await tree.physics_frame
	var c := p.cell()
	Settings.far_build = false
	ok(h.in_reach(c + Vector3i(3, 0, 0)), "3칸 앞은 닿음")
	ok(h.in_reach(c + Vector3i(0, 0, 4)), "4칸 옆도 닿음")
	ok(not h.in_reach(c + Vector3i(9, 0, 0)), "9칸 앞은 못 닿음")
	ok(not h.in_reach(c + Vector3i(40, 0, 40)), "먼 곳은 못 닿음")
	Settings.far_build = true
	ok(h.in_reach(c + Vector3i(40, 0, 40)), "멀리 짓기 켜면 먼 곳도")
	Settings.far_build = false
	h.enter_block_mode()
	h._too_far()
	eq(h.message, HomeRegion.TOO_FAR_TEXT, "너무 멀면 알려 줌")
	ok(h.message.find("멀리 짓기") >= 0, "설정 이름을 알려 줌")


func test_07_jump_key_and_buttons() -> void:
	var h := _home()
	var p := _stand(h, Vector3i(30, 0, 34))
	h.exit_block_mode()
	await tree.physics_frame
	var y0 := p.position.y
	Input.action_press("key_jump")
	var top := y0
	for i in 20:
		await tree.physics_frame
		top = maxf(top, p.position.y)
	Input.action_release("key_jump")
	ok(top > y0 + 0.3, "점프 키로 뜀(%.2f → %.2f)" % [y0, top])
	for i in 60:
		await tree.physics_frame
	h.enter_block_mode()
	await _frames(2)
	ok(_find_button(h.ui, "앞에 놓기 (F)") != null and _find_button(h.ui, "앞 파기 (R)") != null, "앞에 놓기·앞 파기 버튼(키 표시)")
	var b := _find_button(h.ui, "앞에 놓기")
	eq(b.focus_mode, Control.FOCUS_NONE, "패널 버튼은 키보드 초점을 받지 않음(스페이스 바 겹침 막기)")
	# 키를 바꾸면 버튼 글자도 바뀐다
	Settings.set_key("key_place", KEY_H)
	h.ui.refresh()
	ok(_find_button(h.ui, "앞에 놓기 (H)") != null, "버튼 글자가 새 키")
	var before := h.session.build.count(h.block_id)
	ok(not h.handle_key(_key(KEY_F)), "옛 키 F는 이제 아무 일 없음")
	ok(h.handle_key(_key(KEY_H)), "새 키 G로 놓기")
	ok(h.session.build.count(h.block_id) < before or h.message != "", "H로 놓음")
	Settings.reset_keys()
	h.exit_block_mode()


func test_08_review_fixes() -> void:
	var h := _home()
	var p := _stand(h, Vector3i(30, 0, 40))
	await tree.physics_frame
	var c := p.cell()
	Settings.far_build = false
	# 끌어 채우기: 두 끝이 닿아도 상자 모서리가 멀면 안 됨
	ok(h.in_reach(c + Vector3i(3, 0, 0)) and h.in_reach(c + Vector3i(0, 0, 3)), "두 끝은 닿음")
	ok(h.box_in_reach(c + Vector3i(1, 0, 0), c + Vector3i(2, 0, 1)), "작은 상자는 닿음")
	ok(not h.box_in_reach(c + Vector3i(4, 0, -4), c + Vector3i(-4, 0, 4)), "모서리가 먼 큰 상자는 못 닿음")
	# 위층 가리기로 숨긴 칸은 키로 놓지 않는다
	h.enter_block_mode()
	h.choose_block("brick")
	var front := c + Vector3i(1, 0, 0)
	h.place_front()
	h.cut_level = c.y + 1
	eq(h.front_place_target(), null, "숨긴 층 위로는 안 쌓음")
	eq(h.front_dig_target(), front, "숨긴 층은 건너뛰고 발 높이 블록")
	h.cut_off()
	# 집 꾸미기 중에는 멀리 보기·날기 키를 쓰지 않는다
	h.exit_block_mode()
	h.enter_build()
	ok(h.build_mode)
	ok(not h.handle_key(_key(KEY_M)), "꾸미기 중 M은 무시")
	ok(not h.teleport_pick, "멀리 보기 안 켜짐")
	h.exit_build()
	# 블록 짓기·꾸미기 밖에서는 되돌리기 키가 땅을 되돌리지 않는다
	var n := h.session.land.get_block(front)
	ok(h.handle_key(_key(KEY_Z)), "Z 처리")
	eq(h.session.land.get_block(front), n, "평소에는 되돌리지 않음")
	# 섬·화면 아래 메뉴 버튼도 키보드 초점을 받지 않는다
	var menu_b: Button = null
	for b in _buttons(main.hud):
		if (b as Button).text == "가방":
			menu_b = b
	ok(menu_b != null and menu_b.focus_mode == Control.FOCUS_NONE, "메뉴 버튼 초점 없음")
