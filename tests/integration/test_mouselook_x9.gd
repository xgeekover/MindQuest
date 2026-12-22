extends "res://tests/test_case.gd"
## X9(Joon 2026-12-20 "대각선에 블록 넣기가 어려운 것 같아. 마인크래프트는 어떤 방식인가요? 마우스로 카메라 방향을
## 조절할 수도 있는 것 같은데… 마인크래프트의 사용자가 조작하는 것을 벤치마킹", "1번으로 진행해줘"):
## - 뒤에서·내 눈으로 보기: 화면을 누르면 마우스를 잡고(첫 누름은 잡기만), 버튼 없이 마우스로 둘러본다.
## - 화면 가운데 조준점이 가리키는 곳에 왼쪽 누르기 놓기·오른쪽 누르기 빼기. Esc·창 열기면 풀린다.
## - 위에서 보기는 그대로. 설정 "마우스로 바로 둘러보기"(기본 켬), 보기 바꾸기 키(처음 F5).
## 실제 main.tscn 위에서 돈다.

var tree: SceneTree
var main
var _old_repo
var _old_cfg := ""
var _old_cam := "iso"
var _old_look := true


func before_all() -> void:
	tree = Engine.get_main_loop()
	_old_repo = Game.repository
	Game.repository = JsonFileRepository.new("user://test_mouselook_x9")
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)
	_old_cfg = Settings.config_path
	Settings.config_path = "user://test_mouselook_x9_settings.cfg"
	_old_cam = Settings.camera_mode
	_old_look = Settings.mouse_look
	Settings.camera_mode = "iso"
	Settings.mouse_look = true
	Settings.reset_keys()
	main = load("res://scenes/main.tscn").instantiate()
	tree.root.add_child(main)
	await _frames(3)
	Game.new_profile(1, "둘러보기", 2, {})
	Game.complete_tutorial()
	main.enter_town()
	await _frames(3)
	main.close_all_modals()
	main.regions.switch_to("home", "from_town", true)
	await _wait_idle()
	await _frames(3)
	main.close_all_modals()


func after_all() -> void:
	var h := _home()
	if h and h.rig:
		h.rig.release()
	main.close_all_modals()
	if main.regions.current_id() != "town":
		main.regions.switch_to("town", "", true)
	main.queue_free()
	await _frames(2)
	Game.unload()
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)
	Game.repository = _old_repo
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Settings.config_path))
	Settings.config_path = _old_cfg
	Settings.camera_mode = _old_cam
	Settings.mouse_look = _old_look


func _frames(n: int = 1) -> void:
	for i in n:
		await tree.process_frame


func _phys(n: int = 1) -> void:
	for i in n:
		await tree.physics_frame


func _wait_idle() -> void:
	for i in 300:
		if not main.regions.busy:
			return
		await tree.process_frame


func _home() -> HomeRegion:
	return main.regions.current as HomeRegion


func _set_cam(m: String) -> void:
	Settings.camera_mode = m
	EventBus.settings_changed.emit()
	await _frames(2)


func _click(rig_or_region: Node, button: int, pressed: bool, pos: Vector2 = Vector2(100, 100)) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = button
	e.pressed = pressed
	e.position = pos
	rig_or_region._unhandled_input(e)


## 평평한 풀밭 한가운데, +z(앞)가 트인 곳에 서서 카메라를 북쪽으로 맞춘다.
func _stand_open(h: HomeRegion) -> void:
	var y := h.session.land.top_y(-6, 8)
	h.player.teleport_local(Vector3(-5.5, y, 8.5))
	await _phys(3)


func test_01_settings_and_key() -> void:
	ok(Settings.mouse_look, "기본: 마우스로 바로 둘러보기 켬")
	eq(Settings.default_key("key_view"), KEY_F5, "보기 바꾸기 기본 F5")
	var s = load("res://scripts/autoload/settings.gd").new()
	s.config_path = "user://test_mouselook_x9_cfg2.cfg"
	var cfg := ConfigFile.new()
	cfg.set_value("display", "camera_mode", "third")
	cfg.set_value("keys", "key_fly", KEY_V)
	cfg.save(s.config_path)
	s.load_settings()
	ok(s.mouse_look, "예전 설정 파일: 켬")
	eq(s.key_of("key_view"), KEY_F5, "예전 설정 파일에도 새 키")
	s.mouse_look = false
	s.save_settings()
	var s2 = load("res://scripts/autoload/settings.gd").new()
	s2.config_path = s.config_path
	s2.load_settings()
	ok(not s2.mouse_look, "끈 값이 저장됨")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(s.config_path))
	s.free()
	s2.free()


func test_02_iso_keeps_old_behaviour() -> void:
	var h := _home()
	await _set_cam("iso")
	ok(not h.rig.mouse_look_on(), "위에서 보기는 마우스 둘러보기 없음")
	_click(h.rig, MOUSE_BUTTON_LEFT, true)
	ok(not h.rig.captured, "위에서 보기에서 누르면 잡지 않음")
	var hint := h.rig.find_child("LookHint", true, false) as Label
	ok(hint != null and not hint.visible, "안내 글 없음")
	eq(h.rig.aim(Vector2(10, 20)), Vector2(10, 20), "가리킨 자리는 마우스 그대로")


func test_03_third_capture_and_look() -> void:
	var h := _home()
	await _stand_open(h)
	await _set_cam("third")
	ok(h.rig.mouse_look_on(), "뒤에서 보기: 마우스 둘러보기")
	var hint := h.rig.find_child("LookHint", true, false) as Label
	ok(hint.visible and hint.text.contains("누르면"), "잡기 전 안내: %s" % hint.text)
	var cross := h.rig.find_child("Crosshair", true, false) as Control
	ok(not cross.visible, "잡기 전에는 조준점 없음")
	_click(h.rig, MOUSE_BUTTON_LEFT, true)
	ok(h.rig.captured, "첫 누름: 마우스 잡기")
	ok(cross.visible, "조준점")
	ok(hint.text.contains("Esc"), "잡은 뒤 안내: %s" % hint.text)
	var yaw0: float = h.rig.yaw_deg
	var pitch0: float = h.rig.look_pitch
	var mv := InputEventMouseMotion.new()
	mv.relative = Vector2(50, -20)
	h.rig._unhandled_input(mv)
	ok(absf(h.rig.yaw_deg - yaw0) > 5.0, "버튼 없이 옆으로 돌기")
	ok(h.rig.look_pitch > pitch0, "위아래로 보기")
	var center: Vector2 = h.get_viewport().get_visible_rect().size * 0.5
	eq(h.rig.aim(Vector2(3, 4)), center, "가리킨 자리 = 화면 가운데")
	# 되돌려 놓기
	h.rig.yaw_deg = yaw0
	h.rig._yaw_current = yaw0
	h.rig.look_pitch = pitch0


func test_04_place_and_dig_at_crosshair() -> void:
	var h := _home()
	ok(h.rig.captured)
	var bag := h.session.build.bag_for_write()
	bag["brick"] = 20
	h.enter_block_mode()
	h.choose_block("brick")
	await _phys(3)
	h.rig._apply(1.0)
	var center: Vector2 = h.get_viewport().get_visible_rect().size * 0.5
	var tg = h.block_target(h.ray_at(center))
	ok(tg != null, "조준점이 땅을 가리킴")
	if tg == null:
		return
	ok(h.in_reach(tg), "손 닿는 곳 %s" % tg)
	var t := Content.block_types().num_of("brick")
	# 마우스 자리는 엉뚱한 곳이어도 조준점에 놓는다
	_click(h, MOUSE_BUTTON_LEFT, true, Vector2(5, 5))
	_click(h, MOUSE_BUTTON_LEFT, false, Vector2(5, 5))
	eq(h.session.land.get_block(tg), t, "왼쪽 누르기: 조준점에 놓기")
	h.rig._apply(1.0)
	var r := h.ray_at(center)
	ok(r["hit"] and r["cell"] == tg, "조준점이 놓은 블록을 가리킴")
	_click(h, MOUSE_BUTTON_RIGHT, true, Vector2(5, 5))
	eq(h.session.land.get_block(tg), 0, "오른쪽 누르기: 바로 빼기(끌기 아님)")
	_click(h, MOUSE_BUTTON_RIGHT, false, Vector2(5, 5))
	await _phys(2)
	ok(h._block_ghost.visible, "조준점 자리 표시")
	h.exit_block_mode()


func test_05_release_by_esc_and_modal() -> void:
	var h := _home()
	if not h.rig.captured:
		h.rig.capture()
	var esc := InputEventKey.new()
	esc.keycode = KEY_ESCAPE
	esc.pressed = true
	h.rig._input(esc)
	ok(not h.rig.captured, "Esc: 마우스 풀기")
	ok(not (h.rig.find_child("Crosshair", true, false) as Control).visible, "조준점 숨김")
	eq(h.rig.aim(Vector2(7, 8)), Vector2(7, 8), "풀면 마우스 자리")
	h.rig.capture()
	EventBus.ui_modal_changed.emit(true)
	ok(not h.rig.captured, "창이 열리면 풀림")
	EventBus.ui_modal_changed.emit(false)
	h.rig.capture()
	h.rig.set_far_view(true)
	ok(not h.rig.captured, "멀리 보기(위에서)면 풀림")
	h.rig.set_far_view(false)


func test_06_view_key_cycles_and_button() -> void:
	var h := _home()
	await _set_cam("iso")
	var vb := h.ui.find_child("ViewButton", true, false) as Button
	ok(vb != null and vb.text.begins_with("보기: 위에서"), "보기 버튼 %s" % (vb.text if vb else ""))
	var ev := InputEventKey.new()
	ev.keycode = KEY_F5
	ev.physical_keycode = KEY_F5
	ev.pressed = true
	h.rig._unhandled_input(ev)
	await _frames(2)
	eq(Settings.camera_mode, "third", "F5: 위에서 → 뒤에서")
	eq(h.rig.current_mode(), "third")
	vb = h.ui.find_child("ViewButton", true, false) as Button
	ok(vb.text.begins_with("보기: 뒤에서"), "버튼 글자 %s" % vb.text)
	vb.pressed.emit()
	await _frames(2)
	eq(Settings.camera_mode, "first", "버튼: 뒤에서 → 내 눈으로")
	ok(h.rig.mouse_look_on(), "내 눈으로도 마우스 둘러보기")
	h.rig.capture()
	h.rig.cycle_mode()
	await _frames(2)
	eq(Settings.camera_mode, "iso", "내 눈으로 → 위에서")
	ok(not h.rig.captured, "위에서로 바꾸면 풀림")


func test_07_setting_off_uses_right_drag() -> void:
	var h := _home()
	await _set_cam("third")
	Settings.mouse_look = false
	EventBus.settings_changed.emit()
	await _frames(1)
	ok(not h.rig.mouse_look_on(), "끄면 둘러보기 없음")
	_click(h.rig, MOUSE_BUTTON_LEFT, true)
	ok(not h.rig.captured, "누르면 잡지 않음")
	var yaw0: float = h.rig.yaw_deg
	_click(h.rig, MOUSE_BUTTON_RIGHT, true)
	var mv := InputEventMouseMotion.new()
	mv.relative = Vector2(40, 0)
	h.rig._unhandled_input(mv)
	_click(h.rig, MOUSE_BUTTON_RIGHT, false)
	ok(absf(h.rig.yaw_deg - yaw0) > 5.0, "예전처럼 오른쪽 끌어 둘러보기")
	Settings.mouse_look = true
	EventBus.settings_changed.emit()
	await _frames(1)


func test_08_click_walk_uses_crosshair() -> void:
	var h := _home()
	await _stand_open(h)
	await _set_cam("third")
	h.rig._apply(1.0)
	h.rig.capture()
	var center: Vector2 = h.get_viewport().get_visible_rect().size * 0.5
	var want = h.player._ground_point(center)
	ok(want != null, "조준점 아래 땅")
	h.player.click_walk = true
	h.player.input_enabled = true
	h.player.move_locked = false
	_click(h.player, MOUSE_BUTTON_LEFT, true, Vector2(3, 3))
	ok(h.player._move_target != null or not h.player._vpath.is_empty() or h.player._pending_interact != null, "누르면 조준점 쪽으로 걸어감")
	h.rig.release()
	await _set_cam("iso")


func test_09_island_has_mouse_look() -> void:
	await _set_cam("third")
	main.regions.switch_to(AdventureMapRegion.ID, "from_home", true)
	await _wait_idle()
	await _frames(2)
	main.close_all_modals()
	Game.state.adventure.open_world("w1")
	ok((main.regions.current as AdventureMapRegion).enter_island("isl_w1"))
	await _wait_idle()
	await _frames(3)
	main.close_all_modals()
	var r := main.regions.current as IslandRegion
	ok(r != null and r.rig.mouse_look_on(), "탐험 섬 뒤에서 보기에도 마우스 둘러보기")
	ok(r.rig.capture(), "섬에서 잡기")
	var rig := r.rig
	r.set_input_enabled(false)
	ok(not rig.captured, "입력을 끄면(전환 중) 풀림")
	r.set_input_enabled(true)
	rig.capture()
	main.regions.switch_to("town", "", true)
	await _wait_idle()
	await _frames(2)
	ok(not is_instance_valid(rig) or not rig.captured, "지역을 나가면 마우스가 풀림")
	await _set_cam("iso")



func test_10_real_input_order_first_click_only_captures() -> void:
	main.regions.switch_to("home", "from_town", true)
	await _wait_idle()
	await _frames(3)
	main.close_all_modals()
	var h := _home()
	await _stand_open(h)
	await _set_cam("third")
	var bag := h.session.build.bag_for_write()
	bag["brick"] = 20
	h.enter_block_mode()
	h.choose_block("brick")
	h.rig.release()
	await _frames(2)
	var left0 := int(h.session.build.count("brick"))
	var center: Vector2 = h.get_viewport().get_visible_rect().size * 0.5
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = true
	e.position = center
	e.global_position = center
	h.get_viewport().push_input(e)
	var up := e.duplicate()
	up.pressed = false
	h.get_viewport().push_input(up)
	await _frames(2)
	ok(h.rig.captured, "진짜 입력 순서: 첫 누름은 잡기")
	eq(int(h.session.build.count("brick")), left0, "첫 누름으로는 놓지 않음")
	# 잡은 뒤 누르면 하나만 놓고, 누른 채 시점이 돌아도 끌어 채우지 않는다
	h.rig._apply(1.0)
	var tg = h.block_target(h.ray_at(center))
	h.get_viewport().push_input(e.duplicate())
	var mv := InputEventMouseMotion.new()
	mv.relative = Vector2(120, 0)
	mv.screen_relative = Vector2(120, 0)
	h.get_viewport().push_input(mv)
	h.get_viewport().push_input(up.duplicate())
	await _frames(2)
	if tg != null and h.in_reach(tg):
		eq(int(h.session.build.count("brick")), left0 - 1, "한 칸만 놓음(끌어 채우기 없음)")
	h.exit_block_mode()
	h.rig.release()


func test_11_third_ray_starts_at_eye() -> void:
	var h := _home()
	await _stand_open(h)
	await _set_cam("third")
	h.rig._apply(1.0)
	h.rig.capture()
	# 캐릭터와 카메라 사이(등 뒤 2칸)에 벽
	var land := h.session.land
	var cam_dir := (h.to_local(h.rig.camera.global_position) - h.player.position)
	cam_dir.y = 0
	cam_dir = cam_dir.normalized()
	var t := Content.block_types().num_of("stone")
	var wall: Array = []
	for k in [1.6, 2.4]:
		for side in [-1.0, 0.0, 1.0]:
			for dy in 4:
				var q: Vector3 = h.player.position + cam_dir * k + Vector3(-cam_dir.z, 0, cam_dir.x) * side
				var c := Vector3i(floori(q.x), floori(h.player.position.y) + dy, floori(q.z))
				if land.get_block(c) == 0:
					land.set_block(c, t)
					wall.append(c)
	h.view.rebuild_now()
	var center: Vector2 = h.get_viewport().get_visible_rect().size * 0.5
	var r := h.ray_at(center)
	ok(not (r.get("hit", false) and (r["cell"] in wall)), "조준 광선이 등 뒤 벽에 맞지 않음 %s" % str(r.get("cell")))
	h.rig.release()
	var r2 := h.ray_at(center)
	ok(r2.get("hit", false) and r2["cell"] in wall, "풀었을 때(카메라에서)는 벽이 먼저 맞음(비교용)")
	for c in wall:
		land.set_block(c, 0)
	h.view.rebuild_now()
	await _set_cam("iso")
