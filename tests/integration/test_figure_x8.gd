extends "res://tests/test_case.gd"
## X8(Joon 2026-12-20 "미니 블록으로 캐릭터를 레고 블록처럼 만들고 친구로 같이 다니기", "탐험 시 도움",
## "도움 세 가지, 마을이나 숲에서도 따라다니기, 따라다니는 친구는 한 명, 교체는 내 작품 안에서만"):
## - 블록 친구 작품(12×8×18 칸, 16색) 저장 형식·검사·그림
## - 만들기 화면: 붙이기·빼기·양쪽 똑같이·되돌리기·가리키기·20개부터 완성·내보내기/불러오기
## - 작품 보관함에서만 "같이 다니기"(한 명), 지우면 혼자 다님, 마을에는 걸지 않음
## - 따라다니기(펫 반대쪽, 캐릭터와 비슷한 키), 마을·내 집·섬
## - 도움: 빛 조각 줍기(3칸 안), 흐림이 문제 친구 힌트(구역마다 한 번), 보스 방패(피하기마다 한 번), 설정으로 끄기
## 실제 main.tscn 위에서 차례로 돈다.

var tree: SceneTree
var main
var _old_repo
var _old_cfg := ""
var _old_reduce := false
var _fig_a := ""
var _fig_b := ""


func before_all() -> void:
	tree = Engine.get_main_loop()
	_old_repo = Game.repository
	Game.repository = JsonFileRepository.new("user://test_figure_x8")
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)
	_old_cfg = Settings.config_path
	Settings.config_path = "user://test_figure_x8_settings.cfg"
	_old_reduce = Settings.reduce_motion
	Settings.reduce_motion = true
	Settings.friend_shards = true
	Settings.friend_hint = true
	Settings.friend_shield = true
	main = load("res://scenes/main.tscn").instantiate()
	tree.root.add_child(main)
	await _frames(3)
	Game.new_profile(1, "블록친구", 2, {})
	Game.complete_tutorial()
	Game.state.adventure.open_world("w1")
	main.enter_town()
	await _frames(3)


func after_all() -> void:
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
	Settings.reduce_motion = _old_reduce
	Settings.friend_shards = true
	Settings.friend_hint = true
	Settings.friend_shield = true


func _frames(n: int = 1) -> void:
	for i in n:
		await tree.process_frame


func _phys(n: int = 1) -> void:
	for i in n:
		await tree.physics_frame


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


func _buttons(n: Node, out: Array = []) -> Array:
	if n is Button:
		out.append(n)
	for c in n.get_children():
		_buttons(c, out)
	return out


func _button(n: Node, text: String) -> Button:
	for b in _buttons(n):
		if (b as Button).text == text:
			return b
	return null


func _builder(band: int = 2):
	var info := Content.minigame("act_figure")
	var host := Control.new()
	host.size = Vector2(1180, 640)
	tree.root.add_child(host)
	var mg = load(String(info["script"])).new()
	mg.setup(info, band, 5)
	host.add_child(mg)
	return mg


# ---------------------------------------------------------------- 저장 형식

func test_01_codec_and_templates() -> void:
	ok("figure" in CreationCodec.KINDS, "작품 종류에 블록 친구")
	eq(CreationCodec.kind_for_activity("act_figure"), "figure")
	eq(String(CreationCodec.KIND_NAMES["figure"]), "블록 친구")
	ok(not Content.minigame("act_figure").is_empty(), "창작 공방 활동 act_figure")
	eq(String(Content.minigame("act_figure").get("facility", "")), "workshop")
	for t in FigureData.TEMPLATES:
		var c := FigureData.template(String(t))
		ok(FigureData.block_count(c) >= FigureData.MIN_BLOCKS, "%s 시작본은 완성할 만큼 블록 %d" % [t, FigureData.block_count(c)])
		var doc := FigureData.to_doc(c)
		eq(CreationCodec.validate(doc), [], "%s 검사 통과" % t)
		eq(String(doc["vox"]).length(), FigureData.COUNT)
		eq(FigureData.decode(String(doc["vox"])), c, "%s 왕복" % t)
		ok(CreationCodec.to_text(doc).length() < 4000, "파일이 작다 %d" % CreationCodec.to_text(doc).length())
	var good := FigureData.to_doc(FigureData.template("robot"))
	var bad := good.duplicate()
	bad["vox"] = String(good["vox"]).substr(1)
	ok(not CreationCodec.validate(bad).is_empty(), "길이가 틀리면 거부")
	bad = good.duplicate()
	bad["vox"] = "z" + String(good["vox"]).substr(1)
	ok(not CreationCodec.validate(bad).is_empty(), "모르는 글자 거부")
	bad = good.duplicate()
	bad["vox"] = ".".repeat(FigureData.COUNT)
	ok(not CreationCodec.validate(bad).is_empty(), "빈 친구 거부")
	bad = good.duplicate()
	bad["size"] = [12, 8, 99]
	ok(not CreationCodec.validate(bad).is_empty(), "판 크기가 틀리면 거부")
	bad = good.duplicate()
	bad["extra"] = 1
	ok(not CreationCodec.validate(bad).is_empty(), "모르는 칸 거부")
	bad = good.duplicate()
	bad["size"] = ["a", 8, 18]
	ok(not CreationCodec.validate(bad).is_empty(), "숫자가 아니어도 멈추지 않고 거부")
	# 예전 종류는 그대로 통과
	eq(CreationCodec.validate({"v": 1, "kind": "music", "rows": ["도"], "steps": 8, "notes": [[0, 1]]}), [])


func test_02_model_size_and_faces() -> void:
	var c := FigureData.template("person")
	var m := FigureModel.mesh(c)
	ok(m != null, "메시")
	var box := m.get_aabb()
	ok(absf(box.size.y - FigureModel.TARGET_H) < 0.01, "키는 캐릭터와 같은 1.7 (%.2f)" % box.size.y)
	ok(absf(box.position.y) < 0.001, "발이 바닥(0)")
	ok(absf(box.position.x + box.size.x * 0.5) < 0.01 and absf(box.position.z + box.size.z * 0.5) < 0.01, "가운데가 원점")
	# 넓적한 모양은 가로가 1.5를 넘지 않는다
	var wide := FigureData.empty_cells()
	for x in FigureData.W:
		for z in FigureData.D:
			wide[FigureData.idx(x, 0, z)] = 4
			wide[FigureData.idx(x, 1, z)] = 4
	var wb := FigureModel.mesh(wide).get_aabb()
	ok(wb.size.x <= FigureModel.MAX_SPAN + 0.001, "넓은 모양은 가로가 너무 넓지 않게 (%.2f)" % wb.size.x)
	# 붙은 두 블록은 맞닿은 면을 그리지 않는다(면 10장 = 꼭짓점 60)
	var two := FigureData.empty_cells()
	two[FigureData.idx(3, 0, 3)] = 1
	two[FigureData.idx(4, 0, 3)] = 2
	var tm := FigureModel.mesh(two, 1.0, true)
	eq(tm.surface_get_array_len(0), 60, "맞닿은 면은 빼고 그림")
	eq(FigureModel.mesh(FigureData.empty_cells()), null, "빈 판은 메시 없음")
	var img := CreationRender.figure_image(FigureData.to_doc(c), Vector2i(225, 150))
	eq(img.get_size(), Vector2i(225, 150))
	var colored := 0
	var bg := Color("#e3f1fa")
	for y in range(0, 150, 3):
		for x in range(0, 225, 3):
			if not img.get_pixel(x, y).is_equal_approx(bg):
				colored += 1
	ok(colored > 150, "보관함 그림에 블록이 보임 (%d)" % colored)


# ---------------------------------------------------------------- 만들기 화면

func test_03_builder_add_remove_mirror_undo() -> void:
	var b = _builder()
	await _frames(2)
	eq(FigureData.block_count(b.cells), 0, "빈 판으로 시작")
	ok(b._done_btn.disabled, "블록이 모자라면 완성 단추가 꺼짐")
	b.set_color(10)
	ok(b.add_block(Vector3i(2, 0, 3)), "놓기")
	eq(b.cell_at(Vector3i(2, 0, 3)), 10, "고른 색(파랑)")
	ok(not b.add_block(Vector3i(2, 0, 3)), "같은 칸에 또 놓지 않음")
	ok(not b.add_block(Vector3i(12, 0, 0)), "판 밖은 안 됨")
	b.mirror = true
	ok(b.add_block(Vector3i(1, 0, 3)))
	eq(b.cell_at(Vector3i(10, 0, 3)), 10, "양쪽 똑같이: 반대쪽에도")
	ok(b.remove_block(Vector3i(1, 0, 3)))
	eq(b.cell_at(Vector3i(10, 0, 3)), 0, "빼기도 양쪽")
	b.mirror = false
	b.undo()
	eq(b.cell_at(Vector3i(1, 0, 3)), 10, "되돌리기")
	eq(b.cell_at(Vector3i(10, 0, 3)), 10)
	# 되돌리기 키
	var ev := InputEventKey.new()
	ev.physical_keycode = Settings.key_of("key_undo")
	ev.keycode = Settings.key_of("key_undo")
	ev.pressed = true
	b._unhandled_input(ev)
	eq(b.cell_at(Vector3i(1, 0, 3)), 0, "되돌리기 키(%s)" % Settings.key_text(Settings.key_of("key_undo")))
	b.clear_all()
	eq(FigureData.block_count(b.cells), 0, "모두 지우기")
	b.undo()
	ok(FigureData.block_count(b.cells) > 0, "모두 지우기도 되돌림")
	b.get_parent().queue_free()


func test_04_builder_pick_ray() -> void:
	var b = _builder()
	await _frames(2)
	# 위에서 바닥을 가리키면 바닥 칸에 붙일 자리
	var p: Dictionary = b.pick_ray(Vector3(5.5, 30, 4.5), Vector3.DOWN)
	eq(p["cell"], null)
	eq(p["add"], Vector3i(5, 0, 4), "빈 판: 바닥 칸")
	b.add_block(Vector3i(5, 0, 4))
	p = b.pick_ray(Vector3(5.5, 30, 4.5), Vector3.DOWN)
	eq(p["cell"], Vector3i(5, 0, 4), "블록을 가리킴")
	eq(p["add"], Vector3i(5, 1, 4), "윗면 → 위 칸")
	# 앞(+z)에서 수평으로 보면 앞면 → 앞 칸
	p = b.pick_ray(Vector3(5.5, 0.5, 30), Vector3(0, 0, -1))
	eq(p["cell"], Vector3i(5, 0, 4))
	eq(p["add"], Vector3i(5, 0, 5), "앞면 → 앞 칸")
	# 옆(+x)에서
	p = b.pick_ray(Vector3(30, 0.5, 4.5), Vector3(-1, 0, 0))
	eq(p["add"], Vector3i(6, 0, 4), "오른쪽 면 → 오른쪽 칸")
	# 판 안에서 비스듬히
	b.add_block(Vector3i(5, 1, 4))
	p = b.pick_ray(Vector3(5.5, 1.5, 10.0), Vector3(0, -0.05, -1).normalized())
	eq(p["cell"], Vector3i(5, 1, 4), "비스듬히 가리켜도 블록")
	# 화면 좌표로(카메라): 바닥 칸 (2, 0, 6)이 보이는 자리를 누르면 그 칸에 붙인다
	var vp_pt: Vector2 = b._cam.unproject_position(Vector3(2.5, 0.0, 6.5))
	var sp: Vector2 = vp_pt * b._view.size / Vector2(b._vp.size)
	var q: Dictionary = b.pick(sp)
	eq(q["add"], Vector3i(2, 0, 6), "화면에서 누른 바닥 칸")
	b.get_parent().queue_free()


func test_05_builder_mouse_buttons() -> void:
	var b = _builder()
	await _frames(3)
	b.load_template("robot")
	await _frames(1)
	var n0 := FigureData.block_count(b.cells)
	var sp: Vector2 = b._view.size * Vector2(0.5, 0.55)
	var target: Dictionary = b.pick(sp)
	ok(target["cell"] != null, "로봇 몸을 가리킴")
	# 오른쪽 짧게 누르기 = 빼기
	var down := InputEventMouseButton.new()
	down.button_index = MOUSE_BUTTON_RIGHT
	down.pressed = true
	down.position = sp
	b._on_view_input(down)
	var up := down.duplicate()
	up.pressed = false
	b._on_view_input(up)
	eq(FigureData.block_count(b.cells), n0 - 1, "오른쪽 클릭: 하나 빼기")
	# 오른쪽 끌기 = 돌려 보기(빼지 않음)
	var yaw0: float = b.yaw
	b._on_view_input(down)
	var mv := InputEventMouseMotion.new()
	mv.position = sp + Vector2(40, 0)
	mv.relative = Vector2(40, 0)
	b._on_view_input(mv)
	var up2 := up.duplicate()
	up2.position = sp + Vector2(40, 0)
	b._on_view_input(up2)
	eq(FigureData.block_count(b.cells), n0 - 1, "끌기는 빼지 않음")
	ok(absf(b.yaw - yaw0) > 0.1, "끌면 돌아감")
	# 왼쪽 클릭 = 붙이기
	var t2: Dictionary = b.pick(sp)
	var left := InputEventMouseButton.new()
	left.button_index = MOUSE_BUTTON_LEFT
	left.pressed = true
	left.position = sp
	var left_up := left.duplicate()
	left_up.pressed = false
	b._on_view_input(left)
	eq(FigureData.block_count(b.cells), n0 - 1, "왼쪽은 누르는 순간이 아니라 뗄 때 붙임")
	b._on_view_input(left_up)
	if t2["add"] != null:
		eq(FigureData.block_count(b.cells), n0, "왼쪽 클릭: 붙이기")
	else:
		ok(true)
	# 빼기 단추(터치)
	b.set_erase_mode(true)
	var t3: Dictionary = b.pick(sp)
	var before := FigureData.block_count(b.cells)
	b._on_view_input(left)
	b._on_view_input(left_up)
	if t3["cell"] != null:
		eq(FigureData.block_count(b.cells), before - 1, "빼기 단추: 왼쪽 클릭으로 빼기")
	b.set_color(3)
	ok(not b.erase_mode, "색을 고르면 쌓기로 돌아감")
	b.get_parent().queue_free()


func _lbtn(pos: Vector2, pressed: bool) -> InputEventMouseButton:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = pressed
	e.position = pos
	e.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
	return e


func _lmove(pos: Vector2, rel: Vector2, held: bool) -> InputEventMouseMotion:
	var e := InputEventMouseMotion.new()
	e.position = pos
	e.relative = rel
	e.button_mask = MOUSE_BUTTON_MASK_LEFT if held else 0
	return e


## Joon 2026-12-20 15:16: 만들기 판이 아닌 빈 곳을 왼쪽으로 끌면 돌려 보기(터치 한 손가락도 같은 신호).
## 16:11 "2번, 3번 추가": 판·블록 위에서 끌어도 돌려 보기(블록은 끌지 않고 뗐을 때만), 빈 곳 두 번 누르면 처음 각도.
func test_05b_left_drag_on_empty_spot_turns_view() -> void:
	var b = _builder()
	await _frames(3)
	var sky: Vector2 = b._view.size * Vector2(0.04, 0.04)
	ok(b.is_empty_spot(b.pick(sky)), "왼쪽 위 구석은 빈 곳")
	var n0 := FigureData.block_count(b.cells)
	# 빈 곳 위에 마우스를 두면 네 방향 화살표 모양
	b._on_view_input(_lmove(sky, Vector2.ZERO, false))
	eq(b._view.mouse_default_cursor_shape, Control.CURSOR_MOVE, "빈 곳: 돌리기 모양 마우스")
	# 빈 곳 왼쪽 끌기 = 돌아감, 블록은 그대로
	var yaw0: float = b.yaw
	var pitch0: float = b.pitch
	b._on_view_input(_lbtn(sky, true))
	b._on_view_input(_lmove(sky + Vector2(60, 25), Vector2(60, 25), true))
	ok(absf(b.yaw - yaw0) > 0.3, "좌우로 돌아감")
	ok(absf(b.pitch - pitch0) > 0.1, "위아래로 기울어짐")
	eq(FigureData.block_count(b.cells), n0, "끌기는 블록을 놓지 않음")
	ok(not b._ghost.visible, "도는 중에는 놓을 자리 표시를 숨김")
	b._on_view_input(_lbtn(sky + Vector2(60, 25), false))
	ok(not b._ldrag, "손을 떼면 끌기 끝")
	var yaw1: float = b.yaw
	b._on_view_input(_lmove(sky, Vector2(-60, 0), false))
	eq(b.yaw, yaw1, "손을 뗀 뒤 움직임은 돌리지 않음")
	# 창 밖에서 손을 떼 떼기 신호가 없어도 끌기가 남지 않음
	b._on_view_input(_lbtn(sky, true))
	b._on_view_input(_lmove(sky, Vector2(50, 0), false))
	ok(not b._ldrag, "버튼이 안 눌린 움직임이 오면 끌기 끝")
	eq(b.yaw, yaw1, "그때는 돌리지 않음")
	# 만들기 판(바닥 칸)을 누르면 예전처럼 바로 붙이고, 끌어도 돌지 않음
	b.yaw = 0.55
	b.pitch = 0.38
	b._place_camera()
	await _frames(1)
	var vp_pt: Vector2 = b._cam.unproject_position(Vector3(2.5, 0.0, 6.5))
	var floor_sp: Vector2 = vp_pt * b._view.size / Vector2(b._vp.size)
	b._on_view_input(_lmove(floor_sp, Vector2.ZERO, false))
	eq(b._view.mouse_default_cursor_shape, Control.CURSOR_ARROW, "만들기 판 위: 보통 마우스")
	b._on_view_input(_lbtn(floor_sp, true))
	eq(FigureData.block_count(b.cells), n0, "누르는 순간에는 아직 안 붙임")
	b._on_view_input(_lmove(floor_sp + Vector2(3, 2), Vector2(3, 2), true))
	b._on_view_input(_lbtn(floor_sp + Vector2(3, 2), false))
	eq(FigureData.block_count(b.cells), n0 + 1, "조금(8px 안) 움직이고 떼면 붙이기")
	# 판에서 시작해도 끌면 돌아가고, 뗄 때 아무것도 붙이지 않음
	var yaw2: float = b.yaw
	b._on_view_input(_lbtn(floor_sp, true))
	b._on_view_input(_lmove(floor_sp + Vector2(60, 0), Vector2(60, 0), true))
	ok(absf(b.yaw - yaw2) > 0.3, "판에서 시작한 끌기도 돌아감")
	ok(not b._ghost.visible, "도는 중 놓을 자리 표시 숨김")
	b._on_view_input(_lbtn(floor_sp + Vector2(60, 0), false))
	eq(FigureData.block_count(b.cells), n0 + 1, "끌고 뗐을 때는 붙이지 않음")
	yaw2 = b.yaw
	# 빈 곳을 그냥 누르고 떼면 아무 일 없음
	b._on_view_input(_lbtn(sky, true))
	b._on_view_input(_lbtn(sky, false))
	eq(FigureData.block_count(b.cells), n0 + 1, "빈 곳 누르기: 아무것도 안 붙음")
	eq(b.yaw, yaw2, "빈 곳 누르기: 돌지 않음")
	# 빼기 모드에서는 블록이 없는 곳(빈 바닥 포함)이 빈 곳
	b.set_erase_mode(true)
	var vp2: Vector2 = b._cam.unproject_position(Vector3(9.5, 0.0, 1.5))
	var bare: Vector2 = vp2 * b._view.size / Vector2(b._vp.size)
	ok(b.is_empty_spot(b.pick(bare)), "빼기 모드: 블록 없는 바닥은 빈 곳")
	var n1 := FigureData.block_count(b.cells)
	b._on_view_input(_lbtn(bare, true))
	b._on_view_input(_lmove(bare + Vector2(-40, 0), Vector2(-40, 0), true))
	ok(absf(b.yaw - yaw2) > 0.2, "빼기 모드에서도 빈 곳을 끌면 돌아감")
	eq(FigureData.block_count(b.cells), n1, "아무것도 빼지 않음")
	b._on_view_input(_lbtn(bare, false))
	eq(FigureData.block_count(b.cells), n1, "끌고 뗐을 때도 빼지 않음")
	b.get_parent().queue_free()


func _dbl(pos: Vector2) -> InputEventMouseButton:
	var e := _lbtn(pos, true)
	e.double_click = true
	return e


## 빈 곳을 두 번 누르면 처음 보던 각도·거리. 블록 위 두 번 누르기는 붙이기 두 번(각도는 그대로).
func test_05d_double_click_empty_resets_view() -> void:
	var b = _builder()
	await _frames(3)
	var sky: Vector2 = b._view.size * Vector2(0.04, 0.04)
	b.rotate_view(1.2)
	b.tilt_view(0.4)
	b.zoom_view(6.0)
	ok(absf(b.yaw - b.START_YAW) > 0.5, "돌려 둠")
	b._on_view_input(_lbtn(sky, true))
	b._on_view_input(_lbtn(sky, false))
	ok(absf(b.yaw - b.START_YAW) > 0.5, "한 번 누르기로는 그대로")
	b._on_view_input(_dbl(sky))
	eq(b.yaw, b.START_YAW, "두 번 누르기: 처음 좌우 각도")
	eq(b.pitch, b.START_PITCH, "처음 위아래 각도")
	eq(b.dist, b.START_DIST, "처음 거리")
	ok(not b._ldown and not b._ldrag, "두 번째 누름은 끌기로 세지 않음")
	b._on_view_input(_lmove(sky + Vector2(50, 0), Vector2(50, 0), true))
	eq(b.yaw, b.START_YAW, "두 번 누른 뒤 움직여도 돌지 않음")
	b._on_view_input(_lbtn(sky + Vector2(50, 0), false))
	# 블록 칸 위에서 두 번 누르기는 처음 각도로 가지 않음
	b.rotate_view(0.8)
	var yaw1: float = b.yaw
	var vp_pt: Vector2 = b._cam.unproject_position(Vector3(2.5, 0.0, 6.5))
	var floor_sp: Vector2 = vp_pt * b._view.size / Vector2(b._vp.size)
	var n0 := FigureData.block_count(b.cells)
	b._on_view_input(_lbtn(floor_sp, true))
	b._on_view_input(_lbtn(floor_sp, false))
	b._on_view_input(_dbl(floor_sp))
	b._on_view_input(_lbtn(floor_sp, false))
	eq(b.yaw, yaw1, "판 위 두 번 누르기: 각도 그대로")
	eq(FigureData.block_count(b.cells), n0 + 2, "판 위 두 번 누르기: 두 개 붙임")
	b.get_parent().queue_free()


## 안내 글이 두 줄이 되어도 1~2학년(큰 버튼)·글자 크게에서 "완성!"이 화면 안에 남는다(실제 창으로 연다).
func test_05c_side_panel_fits_with_new_tip() -> void:
	var old_band := Game.band()
	var old_font := Settings.font_scale_index
	for combo in [[1, 0], [1, 2], [2, 2], [3, 2]]:
		Game.set_band(int(combo[0]))
		Settings.font_scale_index = int(combo[1])
		EventBus.settings_changed.emit()
		var mh := MinigameHost.new()
		mh.minigame_id = "act_figure"
		main.open_modal(mh)
		await _frames(6)
		var g = mh._game
		ok(g._tip().contains("끌면 돌려 보기"), "안내 글에 끌어 돌리기")
		var hint: Label = g.find_child("ResetHint", true, false)
		ok(hint != null and hint.visible and hint.text.contains("두 번"), "판 위 두 번 누르기 안내")
		if hint:
			var vr: Rect2 = g._view.get_global_rect()
			ok(vr.encloses(hint.get_global_rect()), "안내가 3D 판 안: %s" % hint.get_global_rect())
			ok(hint.size.x > hint.size.y * 4.0, "안내는 가로 한 줄: %s" % hint.size)
		var done_r: Rect2 = g._done_btn.get_global_rect()
		var game_r: Rect2 = g.get_global_rect()
		ok(done_r.end.y <= game_r.end.y + 1.0, "학년 %d·글자 %d: 완성 단추 아래 %.0f ≤ %.0f" % [combo[0], combo[1], done_r.end.y, game_r.end.y])
		ok(g._view.size.y >= 300.0, "만들기 판 높이 %.0f" % g._view.size.y)
		main.close_all_modals()
		await _frames(3)
	Game.set_band(old_band)
	Settings.font_scale_index = old_font
	EventBus.settings_changed.emit()


func test_06_builder_complete_export_load() -> void:
	var b = _builder(1)
	await _frames(2)
	var made := [false]
	b.created.connect(func(): made[0] = true)
	for i in 5:
		b.add_block(Vector3i(i, 0, 0))
	b._complete()
	ok(not made[0], "20개 전에는 완성 안 됨")
	b.load_template("bear")
	ok(not b._done_btn.disabled)
	var doc: Dictionary = b.export_data()
	eq(CreationCodec.validate(doc), [], "내보낸 친구 검사 통과")
	b._complete()
	ok(made[0], "완성")
	var c = _builder(3)
	await _frames(2)
	ok(c.load_data(doc), "불러오기")
	eq(c.export_data(), doc, "다시 내보내면 같다")
	ok(not c.load_data({"v": 1, "kind": "paint", "strokes": []}), "다른 종류는 거부")
	b.get_parent().queue_free()
	c.get_parent().queue_free()


# ---------------------------------------------------------------- 보관함·같이 다니기

func test_07_save_and_choose_companion_only_in_storage() -> void:
	var ra := Studio.save_creation("figure", FigureData.to_doc(FigureData.template("person")), "")
	ok(ra["ok"], "보관함에 저장 %s" % ra["message"])
	_fig_a = String(ra["id"])
	eq(Studio.title_of(Studio.entry(_fig_a)), "블록 친구 1", "기본 이름")
	var rb := Studio.save_creation("figure", FigureData.to_doc(FigureData.template("robot")), "로봇이")
	_fig_b = String(rb["id"])
	eq(Studio.companion_id(), "", "고르기 전에는 혼자")
	ok(not Studio.can_hang_in_town(_fig_a), "블록 친구는 마을 게시판에 걸지 않음")
	main.close_all_modals()
	var p := CreationsPanel.new()
	p.kind = "figure"
	main.open_modal(p)
	await _frames(2)
	ok(_button(p, "마을에 걸기") == null, "마을에 걸기 단추 없음")
	var go := _buttons(p).filter(func(x): return (x as Button).text == "같이 다니기")
	eq(go.size(), 2, "작품마다 같이 다니기")
	(go[0] as Button).pressed.emit()
	await _frames(2)
	eq(Studio.companion_id(), _fig_a, "첫 친구가 같이 다님")
	ok(p._msg.contains("같이 다녀요"), "알림 %s" % p._msg)
	ok(_button(p, "혼자 다니기") != null, "같이 다니는 친구는 혼자 다니기 단추")
	go = _buttons(p).filter(func(x): return (x as Button).text == "같이 다니기")
	eq(go.size(), 1)
	(go[0] as Button).pressed.emit()
	await _frames(2)
	eq(Studio.companion_id(), _fig_b, "다른 친구를 고르면 바뀜(한 명만)")
	eq(Game.state.studio.companion(), _fig_b, "세이브에 한 명")
	main.close_all_modals()
	await _frames(1)


func test_08_follows_in_town_beside_player() -> void:
	await _go("town", "")
	var pl: PlayerController = main.world.player
	var f := pl.friend_node()
	ok(f != null, "마을에서 같이 다님")
	if f == null:
		return
	var mi := f.get_node("Mesh") as MeshInstance3D
	var h := mi.get_aabb().size.y
	ok(absf(h - 1.7) < 0.05, "캐릭터와 비슷한 키 %.2f" % h)
	pl.global_position = Vector3(2, 0, 2)
	pl.rotation.y = 0.0
	for i in 120:
		pl._animate(1.0 / 60.0, 0.0)
	var rel := f.global_position - pl.global_position
	ok(rel.z < -0.5, "뒤에서 따라옴 %s" % rel)
	ok(rel.x < -0.5, "펫 반대쪽(왼쪽) %s" % rel)
	# 멀리 순간이동하면 바로 옆으로
	pl.global_position = Vector3(20, 0, -10)
	pl._animate(1.0 / 60.0, 0.0)
	ok(f.global_position.distance_to(pl.global_position) < 4.0, "멀어지면 데려옴")
	# 혼자 다니기
	Studio.set_companion("")
	await _frames(2)
	ok(pl.friend_node() == null, "혼자 다니기면 없어짐")
	Studio.set_companion(_fig_a)
	await _frames(2)
	ok(pl.friend_node() != null, "다시 고르면 나타남")


func test_09_follows_at_home_without_help() -> void:
	await _go("home", "from_town")
	var h := main.regions.current as HomeRegion
	ok(h != null and h.player.friend_node() != null, "내 집에도 초대돼서 같이 있음")


func test_10_delete_companion_goes_alone() -> void:
	var r := Studio.save_creation("figure", FigureData.to_doc(FigureData.template("bear")), "곰")
	var id := String(r["id"])
	Studio.set_companion(id)
	eq(Studio.companion_id(), id)
	ok(Studio.delete_creation(id), "지우기")
	eq(Studio.companion_id(), "", "지운 친구는 같이 다니지 않음")
	eq(Game.state.studio.companion(), "", "세이브에서도 비움")
	ok(not Studio.set_companion("paint_001"), "블록 친구가 아닌 것은 고를 수 없음")
	Studio.set_companion(_fig_a)
	# 보관함 크게 보기는 3D 무대
	var v := CreationViewPanel.new()
	v.creation_id = _fig_a
	main.open_modal(v)
	await _frames(2)
	ok(v.find_child("FigureStage", true, false) != null, "크게 보기: 3D로 돌려 보기")
	main.close_all_modals()
	await _frames(1)


# ---------------------------------------------------------------- 탐험 도움

func _isl() -> IslandRegion:
	return main.regions.current as IslandRegion


func test_11_island_friend_picks_shard() -> void:
	await _go(AdventureMapRegion.ID, "from_town")
	ok((main.regions.current as AdventureMapRegion).enter_island("isl_w1"))
	await _frames(3)
	await _wait_idle()
	main.close_all_modals()
	await _phys(2)
	var r := _isl()
	ok(r != null and r.player.friend_node() != null, "섬에서도 같이 다님")
	var target: Dictionary = {}
	for s in r._shard_xf:
		if int(s["zone"]) == r.zone_cur and not Adventure.run.shards.has(s["id"]):
			target = s
			break
	ok(not target.is_empty(), "주울 빛 조각")
	var sp: Vector3 = target["pos"]
	var foot := sp - Vector3(0, 0.6, 0)
	# 끄면 줍지 않음
	Settings.friend_shards = false
	r.player.teleport_local(foot + Vector3(2.2, 0, 0))
	r._friend_cool = 0.0
	for i in 40:
		r._friend_fetch(1.0 / 60.0, r.player.position)
		r.player._animate(1.0 / 60.0, 0.0)
	ok(not Adventure.run.shards.has(target["id"]), "설정을 끄면 줍지 않음")
	Settings.friend_shards = true
	var got0: int = Adventure.run.shards_got()
	for i in 240:
		r._friend_fetch(1.0 / 60.0, r.player.position)
		r.player._animate(1.0 / 60.0, 0.0)
		if Adventure.run.shards.has(target["id"]):
			break
	ok(Adventure.run.shards.has(target["id"]), "친구가 3칸 안의 빛 조각을 주워 옴")
	eq(Adventure.run.shards_got(), got0 + 1)
	ok(r.message.contains("친구"), "알림 %s" % r.message)
	# 3칸보다 멀면 줍지 않음
	var far: Dictionary = {}
	for s in r._shard_xf:
		if int(s["zone"]) == r.zone_cur and not Adventure.run.shards.has(s["id"]):
			far = s
			break
	if not far.is_empty():
		var fp: Vector3 = (far["pos"] as Vector3) - Vector3(0, 0.6, 0)
		r.player.teleport_local(fp + Vector3(0, 0, 4.5))
		r._friend_cool = 0.0
		var free_cells := 0
		for i in 60:
			r._friend_fetch(1.0 / 60.0, r.player.position)
			r.player._animate(1.0 / 60.0, 0.0)
		ok(not Adventure.run.shards.has(far["id"]), "3칸보다 먼 조각은 직접")


func test_12_friend_hint_once_per_zone() -> void:
	var r := _isl()
	var eid := ""
	for id in Adventure.run.enemies:
		var st: Dictionary = Adventure.run.enemies[id]
		if (r.enemies[id] as IslandEnemy).zone == r.zone_cur and EncounterRules.triggers(st):
			eid = String(id)
			break
	ok(eid != "", "만날 흐림이")
	if eid == "":
		return
	var card := r.start_encounter(eid)
	await _frames(2)
	ok(card.friend_btn != null, "친구 힌트 단추")
	var q: Dictionary = card.quiz.q
	var wrong0: int = card.quiz.wrong_choices_left().size()
	var hints0: int = card.quiz.hints_shown
	ok(card.use_friend_hint(), "친구 힌트 쓰기")
	if String(q.get("type", "")) == "choice" and wrong0 > 1:
		eq(card.quiz.wrong_choices_left().size(), wrong0 - 1, "틀린 보기 하나가 지워짐")
		eq(card.quiz.extra_hints, 1, "힌트 하나 쓴 것으로 셈")
		eq(card.quiz.hints_shown, hints0, "힌트 목록은 그대로(다음에 누르면 힌트 1부터)")
		var hl: Array = q.get("hints", [])
		if hl.size() > hints0:
			card.quiz.show_hint(false)
			eq(card.quiz.hints_shown, hints0 + 1, "힌트 보기는 첫 힌트부터")
			ok(card.quiz.hint_btn.text.begins_with("힌트 보기 (%d/" % (hints0 + 1)), card.quiz.hint_btn.text)
		var got := [-1]
		card.quiz.submitted.connect(func(_a, h, _m): got[0] = h)
		var want: int = card.quiz.hints_shown + 1
		card.answer_with(q.get("answer"))
		eq(got[0], want, "채점에 넘기는 힌트 수 = 연 힌트 + 친구 힌트")
	else:
		eq(card.quiz.hints_shown, hints0 + 1, "보기가 없으면 힌트 하나 열기")
	ok(card.friend_btn.disabled, "한 번만")
	ok(not card.use_friend_hint(), "두 번은 안 됨")
	var answer_i = q.get("answer")
	card.answer_with(answer_i)
	await _frames(1)
	card.confirm()
	if card.is_inside_tree():
		card.close()
	await _frames(2)
	# 같은 구역의 다른 흐림이: 단추 없음
	var eid2 := ""
	for id in Adventure.run.enemies:
		var st: Dictionary = Adventure.run.enemies[id]
		if String(id) != eid and (r.enemies[id] as IslandEnemy).zone == r.zone_cur and EncounterRules.triggers(st):
			eid2 = String(id)
			break
	if eid2 != "":
		r.encounter = null
		var c2 := r.start_encounter(eid2)
		await _frames(2)
		ok(c2.friend_btn == null, "같은 구역에서는 한 번만")
		c2.close()
		await _frames(2)
		r.encounter = null
	# 다음 구역이면 다시
	ok(not r.friend_hint_zones.has(r.zone_cur + 1), "다른 구역은 아직 안 씀")
	r.set_input_enabled(true)


func test_12b_fetch_cancel_and_zone_change() -> void:
	var r := _isl()
	var tgt: Dictionary = {}
	for s in r._shard_xf:
		if int(s["zone"]) == r.zone_cur and not Adventure.run.shards.has(s["id"]):
			tgt = s
			break
	if tgt.is_empty():
		ok(true)
		return
	var foot: Vector3 = (tgt["pos"] as Vector3) - Vector3(0, 0.6, 0)
	r.set_physics_process(false)    # 섬 걸음이 스스로 다시 달려가지 않게
	r.player.teleport_local(foot + Vector3(2.2, 0, 0))
	r._friend_cool = 0.0
	r._friend_fetch(0.016, r.player.position)
	ok(r._friend_shard >= 0 and r.player.friend_busy(), "달려가기 시작")
	# 달리는 사이 친구를 바꾸면 달리기가 취소되고, 다음에 다시 주울 수 있다
	Studio.set_companion(_fig_b)
	await _frames(1)
	ok(not r.player.friend_busy(), "친구가 바뀌면 달리기 취소")
	r._friend_fetch(0.016, r.player.position)
	ok(r._friend_shard >= 0, "다시 달려감(멈춰 있지 않음)")
	# 달리는 사이 구역이 바뀌면 줍지 않는다
	var z0 := r.zone_cur
	r.zone_cur = z0 + 1
	for i in 120:
		r.player._animate(1.0 / 60.0, 0.0)
		if not r.player.friend_busy():
			break
	r.zone_cur = z0
	ok(not Adventure.run.shards.has(tgt["id"]), "구역을 넘었으면 다른 구역 기록에 넣지 않음")
	eq(r._friend_shard, -1)
	r.set_physics_process(true)
	Studio.set_companion(_fig_a)
	await _frames(1)


func test_12c_broken_friend_gives_no_help() -> void:
	var r := _isl()
	var rb := Studio.save_creation("figure", FigureData.to_doc(FigureData.template("bear")), "망가질 곰")
	var id := String(rb["id"])
	Studio.set_companion(id)
	await _frames(1)
	ok(FriendHelp.has_friend(), "열리는 동안은 도움")
	# 파일을 망가뜨린다
	var path: String = Game.repository.creation_store().path_for(Game.slot, id)
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string("{망가짐")
	f.close()
	EventBus.creations_changed.emit()
	eq(Studio.companion_id(), "", "망가진 친구는 같이 다니지 않음")
	ok(not FriendHelp.has_friend(), "도움도 없음")
	var b0 := r.player.friend_node() != null
	r.player._rebuild_friend()
	ok(r.player.friend_node() == null, "망가진 친구는 보이지 않음 (전에 %s)" % b0)
	Studio.delete_creation(id)
	Studio.set_companion(_fig_a)
	await _frames(1)


func test_13_boss_shield_once_per_dodge() -> void:
	var r := _isl()
	var host := main.regions as RegionHost
	host.switch_to(IslandBossRegion.region_for(r.region_id), "from_island", true)
	await _frames(3)
	await _wait_idle()
	main.close_all_modals()
	var b := main.regions.current as IslandBossRegion
	ok(b != null)
	b.manual(true)
	b.start_fight()
	ok(b.player.friend_node() != null, "보스 마당에도 같이")
	eq(b.shield_left, 1, "피하기마다 방패 하나")
	var hearts0: int = Adventure.run.hearts
	eq(b.on_hit(), "shield", "첫 안개 공은 친구가 막음")
	eq(Adventure.run.hearts, hearts0, "하트 그대로")
	ok(b.message.contains("친구"), "알림 %s" % b.message)
	eq(b.on_hit(), "hurt", "두 번째는 맞음")
	eq(Adventure.run.hearts, hearts0 - 1)
	b._start_dodge()
	eq(b.shield_left, 1, "다음 피하기에 다시 하나")
	Settings.friend_shield = false
	b._start_dodge()
	eq(b.shield_left, 0, "설정을 끄면 없음")
	Settings.friend_shield = true
	Studio.set_companion("")
	b._start_dodge()
	eq(b.shield_left, 0, "같이 다니는 친구가 없으면 없음")
	Studio.set_companion(_fig_a)
	b.manual(false)


# ---------------------------------------------------------------- 설정·세이브

func test_14_settings_and_old_files() -> void:
	var s = load("res://scripts/autoload/settings.gd").new()
	s.config_path = "user://test_figure_x8_cfg2.cfg"
	var cfg := ConfigFile.new()
	cfg.set_value("explore", "guide_arrow", true)
	cfg.save(s.config_path)
	s.load_settings()
	ok(s.friend_shards and s.friend_hint and s.friend_shield, "예전 설정 파일: 도움은 모두 켬")
	s.friend_hint = false
	s.save_settings()
	var s2 = load("res://scripts/autoload/settings.gd").new()
	s2.config_path = s.config_path
	s2.load_settings()
	ok(not s2.friend_hint and s2.friend_shards, "끈 도움이 저장됨")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(s.config_path))
	s.free()
	s2.free()
	# 예전 세이브: companion 칸이 없으면 혼자, 형식이 틀려도 혼자
	var st := Game.state.studio
	var keep := st.companion()
	st.set_companion("")
	eq(st.companion(), "")
	Game.state.section("studio")["companion"] = 42
	eq(st.companion(), "", "숫자면 무시")
	st.set_companion(keep)
