extends "res://tests/test_case.gd"
## X5(Joon 2026-12-20 Windows 사진 "캐릭터가 바라보는 방향으로 블록을 배치되지 않는 경우가 있어"): 정밀 들고 쌓기.
## - 보는 방향은 여덟 방향. 비스듬한 화면(45°)에서 W는 칸의 대각선이고, 앞 칸도 그 대각선 칸이다.
## - 블록 짓기 중: 방향 키를 짧게 누르면 제자리에서 돌기, 길게 누르면 걷기, 떼면 칸 가운데로 선다.
## - 블록을 들면 팔을 앞으로 내밀고, 놓으면 팔을 뻗는다.
## - 블록 짓기를 끄면 걷기는 X2와 같다(누르자마자 걷고, 칸 가운데로 끌려가지 않는다).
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
	Game.repository = JsonFileRepository.new("user://test_build_x5")
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)
	_old_cfg = Settings.config_path
	Settings.config_path = "user://test_build_x5_settings.cfg"
	_old_reduce = Settings.reduce_motion
	_old_far = Settings.far_build
	Settings.reduce_motion = false
	Settings.far_build = false
	Settings.reset_keys()
	main = load("res://scenes/main.tscn").instantiate()
	tree.root.add_child(main)
	await _frames(3)
	Game.new_profile(1, "정밀시험", 2, {})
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


func test_01_snap8() -> void:
	eq(LandPlayer.snap8(Vector3(1, 0, 0)), Vector2i(1, 0), "+x")
	eq(LandPlayer.snap8(Vector3(0, 0, -1)), Vector2i(0, -1), "-z")
	eq(LandPlayer.snap8(Vector3(0.7, 0, 0.72)), Vector2i(1, 1), "대각선 +x+z")
	eq(LandPlayer.snap8(Vector3(-0.71, 0, -0.7)), Vector2i(-1, -1), "대각선 -x-z")
	eq(LandPlayer.snap8(Vector3(1, 0, 0.3)), Vector2i(1, 0), "22.5°보다 작으면 곧은 방향")
	eq(LandPlayer.snap8(Vector3(1, 0, 0.5)), Vector2i(1, 1), "22.5°보다 크면 대각선")
	eq(LandPlayer.snap8_angle(PI * 0.5), Vector2i(1, 0), "몸 각도 90° → +x")
	eq(LandPlayer.snap8_angle(PI * 0.25), Vector2i(1, 1), "몸 각도 45° → 대각선")
	eq(LandPlayer.snap8(Vector3.ZERO), Vector2i(0, 1), "방향 없음 → 기본 +z")


func test_02_w_in_iso_view_is_the_diagonal_front_cell() -> void:
	# Joon의 사진: 비스듬한 화면에서 W를 눌러 위쪽을 보는데 앞 칸이 왼쪽 위로 어긋남
	var h := _home()
	ok(h != null, "내 집")
	var p := _stand(h, Vector3i(30, 0, 30))
	h.enter_block_mode()
	ok(p.grid_mode, "블록 짓기를 켜면 칸 걷기")
	var up := _screen_dir(h, "move_up")
	ok(up.x != 0 and up.y != 0, "기본 카메라에서 W는 칸의 대각선 %s" % str(up))
	Input.action_press("move_up")
	await _physics(3)
	Input.action_release("move_up")
	await _physics(2)
	eq(p.face8, up, "짧게 누르면 그쪽을 봄")
	eq(h.facing_dir(), Vector3i(up.x, 0, up.y), "앞 방향 = 보는 방향(대각선)")
	var c0 := p.cell()
	eq(h.front_place_target(), c0 + Vector3i(up.x, 0, up.y), "노란 상자는 바로 그 대각선 칸")
	_bag(h, "brick", 6)
	h.choose_block("brick")
	ok(h.place_front()["ok"], "앞에 놓기")
	eq(h.session.land.get_block(c0 + Vector3i(up.x, 0, up.y)), Content.block_types().num_of("brick"), "보는 쪽 대각선 칸에 놓임")
	ok(h.place_front()["ok"], "한 번 더")
	eq(h.session.land.get_block(c0 + Vector3i(up.x, 1, up.y)), Content.block_types().num_of("brick"), "그 위로 쌓임")
	# 몸도 그쪽을 보고 있다(그림과 놓이는 칸이 같음)
	await _physics(20)
	var body := Vector2(sin(p.rotation.y), cos(p.rotation.y))
	ok(body.dot(Vector2(up).normalized()) > 0.99, "몸이 앞 칸 쪽을 봄")
	h.exit_block_mode()
	ok(not p.grid_mode, "끄면 칸 걷기 끝")


func test_03_tap_turns_hold_walks_release_centers() -> void:
	var h := _home()
	var p := _stand(h, Vector3i(40, 0, 40))
	h.enter_block_mode()
	await _physics(2)
	var start := p.position
	var right := _screen_dir(h, "move_right")
	# 짧게: 돌기만
	Input.action_press("move_right")
	await _physics(4)   # 4/60초 < 0.16초
	Input.action_release("move_right")
	await _physics(2)
	eq(p.face8, right, "짧게 누르면 오른쪽을 봄")
	ok(Vector2(p.position.x - start.x, p.position.z - start.z).length() < 0.05, "짧게 누르면 제자리")
	# 길게: 걷기
	Input.action_press("move_right")
	await _physics(30)
	Input.action_release("move_right")
	var moved := Vector2(p.position.x - start.x, p.position.z - start.z)
	ok(moved.length() > 1.0, "길게 누르면 걸음(%.2f칸)" % moved.length())
	ok(moved.normalized().dot(Vector2(right).normalized()) > 0.98, "보는 쪽으로 곧게 걸음")
	# 떼면 칸 가운데
	await _physics(40)
	var fx := p.position.x - floorf(p.position.x)
	var fz := p.position.z - floorf(p.position.z)
	ok(absf(fx - 0.5) < 0.03 and absf(fz - 0.5) < 0.03, "떼면 칸 가운데에 섬 (%.2f, %.2f)" % [fx, fz])
	h.exit_block_mode()


func test_04_edge_standing_slides_to_center() -> void:
	var h := _home()
	var p := _stand(h, Vector3i(36, 0, 44))
	h.enter_block_mode()
	var y := p.position.y
	p.teleport_local(Vector3(36.93, y, 44.08))   # 칸 가장자리
	await _physics(40)
	ok(absf(p.position.x - 36.5) < 0.03 and absf(p.position.z - 44.5) < 0.03, "가장자리에서 칸 가운데로 (%.2f, %.2f)" % [p.position.x, p.position.z])
	h.exit_block_mode()


func test_05_old_rotation_api_still_works() -> void:
	# 시험·도구가 몸 각도를 직접 정하면 그 방향을 따른다
	var h := _home()
	var p := _stand(h, Vector3i(44, 0, 36))
	h.enter_block_mode()
	p.rotation.y = PI * 0.5
	eq(h.facing_dir(), Vector3i(1, 0, 0), "몸 각도 90° → +x")
	await _physics(3)
	eq(h.facing_dir(), Vector3i(1, 0, 0), "물리 걸음 뒤에도 그대로")
	p.face_to(Vector2i(-1, 1))
	eq(h.facing_dir(), Vector3i(-1, 0, 1), "face_to 대각선")
	h.exit_block_mode()


func test_06_carry_pose_and_reach() -> void:
	var h := _home()
	var p := _stand(h, Vector3i(48, 0, 48))
	_bag(h, "brick", 4)
	h.enter_block_mode()
	h.choose_block("brick")
	await _physics(3)
	ok(p.carrying, "블록을 들고 있음")
	var arm := p.avatar_node().get_node_or_null("Body/ArmR") as Node3D
	ok(arm != null, "오른팔")
	if arm:
		ok(absf(arm.rotation.x - (-1.1)) < 0.05, "팔을 앞으로 내밈(%.2f)" % arm.rotation.x)
	p.face_to(Vector2i(1, 0))
	ok(h.place_front()["ok"], "앞에 놓기")
	await _physics(1)
	await _frames(1)
	if arm:
		ok(arm.rotation.x < -1.2, "놓을 때 팔을 더 뻗음(%.2f)" % arm.rotation.x)
	await _physics(30)
	await _frames(30)
	if arm:
		ok(absf(arm.rotation.x - (-1.1)) < 0.05, "다시 들고 있는 자세")
	# 파기 도구로 바꾸면 내려놓음
	h.set_tool("dig")
	h._update_held()
	await _frames(2)
	ok(not p.carrying, "파기 중에는 들지 않음")
	# 움직임 줄이기: 뻗는 동작 없이 들고만 있음
	Settings.reduce_motion = true
	h.set_tool("place")
	h._update_held()
	p.face_to(Vector2i(0, 1))
	h.place_front()
	# 팔 자세는 물리 걸음(_animate)에서 바뀐다. 화면 걸음만 기다리면 물리 걸음이 한 번도 안 돌 때가 있어
	# 전체 시험에서 가끔 실패했다(2026-12-20) → 물리 걸음을 기다린다.
	await _physics(2)
	await _frames(1)
	if arm:
		ok(absf(arm.rotation.x - (-1.1)) < 0.05, "움직임 줄이기면 팔을 뻗지 않음(%.2f)" % arm.rotation.x)
	h.exit_block_mode()
	await _frames(2)
	ok(not p.carrying, "블록 짓기를 끄면 들지 않음")


func test_07_walking_outside_block_mode_unchanged() -> void:
	var h := _home()
	var p := _stand(h, Vector3i(52, 0, 40))
	ok(not h.block_mode and not p.grid_mode, "블록 짓기 꺼짐")
	var start := p.position
	Input.action_press("move_right")
	await _physics(4)
	Input.action_release("move_right")
	ok(Vector2(p.position.x - start.x, p.position.z - start.z).length() > 0.05, "짧게 눌러도 바로 걸음(X2와 같음)")
	var after := p.position
	await _physics(20)
	ok(Vector2(p.position.x - after.x, p.position.z - after.z).length() < 0.02, "칸 가운데로 끌려가지 않음")


func test_08_release_at_ledge_does_not_fall() -> void:
	# 리뷰: 구덩이 가장자리에서 키를 떼면 몸 가운데가 구덩이 위라 가운데로 미끄러져 떨어졌다
	var h := _home()
	var p := _stand(h, Vector3i(60, 0, 60))
	var y := p.position.y
	var floor_y := floori(y + 0.01) - 1
	# x=61 칸에 두 칸 깊이 구덩이
	h.session.land.set_block(Vector3i(61, floor_y, 60), BlockTypes.AIR)
	h.session.land.set_block(Vector3i(61, floor_y - 1, 60), BlockTypes.AIR)
	h.enter_block_mode()
	p.teleport_local(Vector3(61.08, y, 60.5))   # 몸은 60칸 땅에 걸치고, 가운데는 구덩이 위
	await _physics(40)
	ok(absf(p.position.y - y) < 0.01, "떨어지지 않음 (y %.2f → %.2f)" % [y, p.position.y])
	ok(absf(p.position.x - 60.5) < 0.03, "디딘 칸 가운데로 물러섬 (x %.2f)" % p.position.x)
	# 그 자리에서 구덩이 쪽을 보고 앞에 놓기 → 구덩이부터 메움
	p.face_to(Vector2i(1, 0))
	_bag(h, "brick", 4)
	h.choose_block("brick")
	eq(h.front_place_target(), Vector3i(61, floor_y, 60), "앞 칸은 구덩이(발 아래 높이)")
	h.exit_block_mode()


func test_09_first_person_keeps_free_walk() -> void:
	# 리뷰: 내 눈으로 보기에서는 몸이 안 보이므로 짧게 눌러도 바로 걷고, 카메라 방향 그대로 걷는다
	var h := _home()
	var p := _stand(h, Vector3i(64, 0, 52))
	var old_mode := h.rig.current_mode()
	h.rig.set_mode("first")
	eq(h.rig.current_mode(), "first", "내 눈으로 보기")
	h.enter_block_mode()
	var start := p.position
	Input.action_press("move_up")
	await _physics(4)
	Input.action_release("move_up")
	ok(Vector2(p.position.x - start.x, p.position.z - start.z).length() > 0.05, "1인칭은 짧게 눌러도 걸음")
	h.exit_block_mode()
	h.rig.set_mode(old_mode)
