extends "res://tests/test_case.gd"
## Q5(PLAN_Q): 설계 과제 고르기(게시판·내 땅 더 보기) → 내 땅 블록 짓기의 "과제 확인" → 도감 카드.

var tree: SceneTree
var main
var _old_repo
var _old_cfg := ""
var _old_reduce := false


func before_all() -> void:
	HomeUi.more_open = true
	tree = Engine.get_main_loop()
	_old_repo = Game.repository
	Game.repository = JsonFileRepository.new("user://test_design_flow_q5")
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)
	_old_cfg = Settings.config_path
	Settings.config_path = "user://test_design_flow_q5_settings.cfg"
	_old_reduce = Settings.reduce_motion
	Settings.reduce_motion = true
	main = load("res://scenes/main.tscn").instantiate()
	tree.root.add_child(main)
	await _frames(3)
	Game.new_profile(1, "설계시험", 2, {})
	main.enter_town()
	await _frames(3)


func after_all() -> void:
	HomeUi.more_open = false
	Settings.reduce_motion = _old_reduce
	main.close_all_modals()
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


func _wait_idle(want: String) -> void:
	for i in 300:
		if not main.regions.busy and main.regions.current_id() == want:
			return
		await _frames(1)
	fail("전환이 끝나지 않음: " + main.regions.current_id())


func test_01_board_opens_design_tasks() -> void:
	main._on_request_screen("projects")
	await _frames(2)
	var board := main.top_modal() as ProjectPanel
	ok(board != null, "프로젝트 게시판")
	if board == null:
		return
	var b := board.find_child("DesignTasksButton", true, false) as Button
	ok(b != null, "게시판에 설계 과제 보기 버튼")
	if b == null:
		return
	b.pressed.emit()
	await _frames(2)
	var p := main.top_modal() as DesignTasksPanel
	ok(p != null, "설계 과제 창이 게시판 위에 열림")
	if p == null:
		return
	eq(p.find_children("Design_*", "", true, false).size(), 6, "과제 카드 6장")
	var card := p.find_child("Design_tower20", true, false)
	var choose := card.find_child("Choose", true, false) as Button
	choose.pressed.emit()
	await _frames(2)
	eq(Game.state.build.design_now(), "tower20", "탑 과제를 고름")
	main.close_all_modals()
	await _frames(2)


func test_02_check_in_land() -> void:
	main.world.player.global_position = TownWorld.HOME_GATE_POS + Vector3(-1.0, 0, 0)
	await tree.physics_frame
	main.world.home_gate.interact()
	await _wait_idle("home")
	await _frames(3)
	var h := main.regions.current as HomeRegion
	ok(h != null, "내 땅")
	if h == null:
		return
	ok(h.ui.find_child("DesignTasksButton", true, false) != null, "더 보기에 설계 과제 버튼")
	ok(h.ui.find_child("DesignCheck", true, false) == null, "블록 짓기 밖에서는 확인 버튼 없음")
	h.enter_block_mode()
	await _frames(2)
	var btn := h.ui.find_child("DesignCheck", true, false) as Button
	ok(btn != null, "블록 짓기에 과제 확인 버튼")
	if btn != null:
		ok(btn.text.contains("블록 20개로 탑"), "버튼에 과제 이름: " + btn.text)
	# 아직 아무것도 놓지 않음
	var r0: Dictionary = h.check_design()
	ok(not bool(r0["ok"]), "놓은 블록이 없으면 확인 안 됨")
	eq(Game.state.build.design_now(), "tower20", "틀려도 과제는 그대로")
	BuildBag.add(h.session.build.bag_for_write(), "white", 40)
	for y in 5:
		for x in 2:
			for z in 2:
				ok(bool(h.session.place(Vector3i(30 + x, y, 30 + z), "white")["ok"]), "놓기")
	ok(bool(h.session.place(Vector3i(40, 0, 40), "white")["ok"]), "하나 더 놓기")
	ok(h.session.undo(), "되돌리기")
	eq(h.session.last_placed, null, "되돌리면 마지막 자리를 비움")
	ok(bool(h.session.place(Vector3i(31, 5, 31), "white")["ok"]), "탑 위에 놓기")
	ok(h.session.undo(), "되돌리기")
	ok(not bool(h.check_design()["ok"]), "되돌린 뒤에는 다시 놓아야 셈")
	h.session.last_placed = Vector3i(31, 4, 31)
	eq(h.session.last_placed, Vector3i(31, 4, 31), "마지막에 놓은 자리")
	var r: Dictionary = h.check_design()
	ok(bool(r["ok"]), String(r["text"]))
	ok(Game.has_codex("cx_design_tower20"), "도감 카드를 받음")
	ok(Game.state.build.design_done().has("tower20"), "끝낸 과제로 적힘")
	eq(Game.state.build.design_now(), "", "끝내면 고른 과제가 비워짐")
	await _frames(2)
	ok(h.ui.find_child("DesignCheck", true, false) == null, "과제를 끝내면 확인 버튼이 사라짐")
	ok(h.message.contains("도감 카드"), "알림: " + h.message)
	h.exit_block_mode()
	await _frames(2)
