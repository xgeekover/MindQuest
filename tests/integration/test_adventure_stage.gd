extends "res://tests/test_case.gd"
## 모험 모드 A1: 숨은 시험 스테이지 `adv_test` (T-A1-03·04·05). 실제 main.tscn에서 마을 ↔ 스테이지를 오간다.
## 화면 버튼(여러 손가락 터치), 녹화 입력으로 큰 등불까지 가기, 마을 HUD 숨김·복귀를 본다.

const FIXTURE := "res://tests/fixtures/adventure/adv_test_clear.inputs.json"

var tree: SceneTree
var main
var _old_repo
var _old_cfg := ""


func before_all() -> void:
	tree = Engine.get_main_loop()
	_old_repo = Game.repository
	Game.repository = JsonFileRepository.new("user://test_adventure")
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)
	_old_cfg = Settings.config_path
	Settings.config_path = "user://test_adventure_settings.cfg"
	main = load("res://scenes/main.tscn").instantiate()
	tree.root.add_child(main)
	await _frames(3)
	Game.new_profile(1, "모험시험", 2, {})
	main.enter_town()
	await _frames(3)


func after_all() -> void:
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


func _stage() -> StageRegion:
	return main.regions.current as StageRegion


func test_01_input_actions() -> void:
	for a in ["adv_left", "adv_right", "adv_jump"]:
		ok(InputMap.has_action(a), "모험 이동 동작: " + a)
	var keys := []
	for ev in InputMap.action_get_events("adv_jump"):
		if ev is InputEventKey:
			keys.append(ev.physical_keycode)
	ok(KEY_SPACE in keys and KEY_W in keys and KEY_UP in keys, "점프는 Space·W·↑")


func test_02_hidden_registration() -> void:
	var host: RegionHost = main.regions
	ok(host.has_region("adv_test"), "디버그 빌드에서 시험 스테이지 등록")
	ok(not ("adv_test" in host.region_ids()), "지역 목록(지도)에는 안 보임")
	ok("adv_test" in host.region_ids(true), "숨은 지역 목록에는 있음")


func test_03_enter_stage() -> void:
	var host: RegionHost = main.regions
	ok(host.switch_to("adv_test", "", true), "시험 스테이지로 전환")
	await _frames(3)
	var st := _stage()
	ok(st != null, "지금 지역이 StageRegion")
	if st == null:
		return
	ok(st.grid.is_valid(), "지도 정상")
	ok(st.cam.camera.current, "옆 카메라가 현재 카메라")
	ok(st.ui.visible and st.touch.visible, "화면 버튼 보임")
	ok(not main.hud.visible, "마을 HUD는 숨김")
	ok(st.terrain_parts() >= 4 and st.terrain_parts() <= 8, "지형은 종류별 MultiMesh %d개" % st.terrain_parts())
	for a in ["adv_left", "adv_right", "adv_jump"]:
		var b: Button = st.touch.buttons[a]
		ok(b.size.x >= 120 and b.size.y >= 120, "큰 화면 버튼 %s %s" % [a, str(b.size)])
		ok(st.touch.get_rect().encloses(b.get_rect()), "버튼이 화면 안: " + a)
	ok(st.player.motor.on_ground, "시작 자리에서 땅 위")
	eq(Game.state.world.region(), "town", "숨은 지역은 저장 위치를 바꾸지 않음")


## push_input은 창 좌표를 받는다(헤드리스 창은 64×64라 화면 좌표를 바꿔 준다).
func _win(p: Vector2) -> Vector2:
	return tree.root.get_final_transform() * p


func _touch(index: int, p: Vector2, pressed: bool) -> void:
	var ev := InputEventScreenTouch.new()
	ev.index = index
	ev.position = _win(p)
	ev.pressed = pressed
	tree.root.push_input(ev)


func test_04_multitouch_buttons() -> void:
	var st := _stage()
	if st == null:
		fail("스테이지 없음")
		return
	var tc := st.touch
	st.player.set_physics_process(false)   # 물리 걸음이 '새로 누름'을 먼저 가져가지 않게
	var right_c: Vector2 = tc.buttons["adv_right"].get_global_rect().get_center()
	var jump_c: Vector2 = tc.buttons["adv_jump"].get_global_rect().get_center()
	var left_c: Vector2 = tc.buttons["adv_left"].get_global_rect().get_center()
	_touch(0, right_c, true)
	_touch(1, jump_c, true)
	await _frames(1)
	ok(tc.is_held("adv_right") and tc.is_held("adv_jump"), "두 손가락: 달리며 점프")
	ok(tc.buttons["adv_right"].button_pressed, "눌린 모양")
	var bits := st.player.read_input_bits()
	ok(bits & PlatformerMotor.IN_RIGHT and bits & PlatformerMotor.IN_JUMP_PRESSED, "입력 비트에 오른쪽·새 점프 %d" % bits)
	var bits2 := st.player.read_input_bits()
	ok(not (bits2 & PlatformerMotor.IN_JUMP_PRESSED) and bits2 & PlatformerMotor.IN_JUMP_HELD, "계속 누르면 '누르고 있음'만")
	# 손가락 0을 ▶에서 ◀로 미끄러뜨림
	var drag := InputEventScreenDrag.new()
	drag.index = 0
	drag.position = _win(left_c)
	tree.root.push_input(drag)
	await _frames(1)
	ok(tc.is_held("adv_left") and not tc.is_held("adv_right"), "미끄러뜨리면 옆 버튼으로")
	_touch(1, jump_c, false)
	await _frames(1)
	ok(not tc.is_held("adv_jump") and tc.is_held("adv_left"), "한 손가락만 떼면 그 버튼만 풀림")
	_touch(0, left_c, false)
	await _frames(1)
	ok(not tc.is_held("adv_left"), "다 떼면 풀림")
	# 버튼 밖 터치는 무시
	_touch(2, Vector2(tc.size.x * 0.5, tc.size.y * 0.3), true)
	await _frames(1)
	ok(not tc.is_held("adv_left") and not tc.is_held("adv_right") and not tc.is_held("adv_jump"), "버튼 밖은 무시")
	_touch(2, Vector2(tc.size.x * 0.5, tc.size.y * 0.3), false)
	# 끄면 눌린 것도 풀림
	_touch(3, right_c, true)
	await _frames(1)
	st.set_input_enabled(false)
	ok(not tc.is_held("adv_right"), "입력을 끄면 버튼도 풀림")
	st.set_input_enabled(true)
	_touch(3, right_c, false)
	st.player.set_physics_process(true)


func test_05_replay_reaches_goal_in_scene() -> void:
	var st := _stage()
	if st == null:
		fail("스테이지 없음")
		return
	var doc = JSON.parse_string(FileAccess.get_file_as_string(FIXTURE))
	ok(doc is Dictionary, "녹화 파일")
	if not (doc is Dictionary):
		return
	st.on_enter()
	st.set_input_enabled(false)   # 물리 걸음이 끼어들지 않게 직접 돌린다
	st.player.motor.assist = false
	st.player.recording = true
	st.player.recorded = PackedInt32Array()
	var frames := InputReplay.decode(doc["inputs"])
	for b in frames:
		st.player.step_once(b)
	ok(st.goal_reached, "녹화 입력으로 큰 등불 도착(장면 안)")
	eq(st.player.recorded, frames, "녹화가 넣은 입력과 같음")
	var p := st.player.position
	ok(absf(p.x - st.player.motor.pos.x) < 0.0001 and absf(p.y - st.player.motor.pos.y) < 0.0001, "노드 위치 = 모터 위치")
	await _frames(2)
	ok(st.cam.position.x > st.cam.view_width() * 0.5 - 0.01, "카메라가 따라옴(지도 끝 안쪽)")
	ok(st.cam.position.x <= st.grid.width - st.cam.view_width() * 0.5 + 0.01, "카메라가 지도 오른쪽 끝을 넘지 않음")
	st.player.recording = false
	st.set_input_enabled(true)


func test_05b_fall_message_fades() -> void:
	var st := _stage()
	if st == null:
		fail("스테이지 없음")
		return
	st.on_enter()
	st.set_input_enabled(false)
	eq(st.status_text(), "시험 스테이지", "들어오면 스테이지 이름")
	eq(st.player.motor.last_safe, st.spawn_feet, "다시 들어오면 마지막 발판도 시작 자리")
	st.player.motor.assist = false
	var ledge := st.grid.cell_to_feet(14, 8)   # 1칸 계단 끝
	st.player.motor.last_safe = ledge
	st.player.respawn(st.grid.cell_to_feet(15, 9))   # 2칸 낭떠러지 위
	var fell := false
	for i in 120:
		st.player.step_once(0)
		if st.status_text().begins_with("앗, 떨어졌어요"):
			fell = true
			break
	ok(fell, "떨어지면 안내 문구")
	ok(st.player.motor.pos.distance_to(ledge) < 0.01, "직전 발판으로 돌아옴 %s" % str(st.player.motor.pos))
	st._process(1.0)
	ok(st.status_text().begins_with("앗, 떨어졌어요"), "1초 뒤에도 보임")
	st._process(2.1)
	eq(st.status_text(), "시험 스테이지", "3초 뒤 스테이지 이름으로 돌아감")
	st.say("큰 등불에 닿았어요!")
	st._process(10.0)
	eq(st.status_text(), "큰 등불에 닿았어요!", "도착 안내는 계속 보임")
	st.on_enter()
	st.set_input_enabled(true)


func test_06_exit_to_town() -> void:
	var st := _stage()
	if st == null:
		fail("스테이지 없음")
		return
	Settings.reduce_motion = true
	st.touch.exit_button.pressed.emit()
	for i in 60:
		if not main.regions.busy and main.regions.current_id() == "town":
			break
		await _frames(1)
	Settings.reduce_motion = false
	eq(main.regions.current_id(), "town", "마을로 돌아옴")
	await _frames(2)
	ok(main.hud.visible, "마을 HUD 다시 보임")
	ok(main.world.rig.camera.current, "마을 카메라로 돌아옴")


func test_07_debug_launch_option() -> void:
	ok(not main.adv_test_on_enter, "시험 실행에서는 꺼져 있음")
	main.adv_test_on_enter = true
	Settings.reduce_motion = true
	main.enter_town()
	for i in 60:
		if not main.regions.busy and main.regions.current_id() == "adv_test":
			break
		await _frames(1)
	eq(main.regions.current_id(), "adv_test", "켜면 마을에 들어오자마자 시험 스테이지로")
	ok(not main.adv_test_on_enter, "한 번만")
	main.regions.switch_to("town", "", true)
	await _frames(3)
	Settings.reduce_motion = false
	eq(main.regions.current_id(), "town", "마을로 돌아옴")
	ok(main.hud.visible, "HUD 보임")
