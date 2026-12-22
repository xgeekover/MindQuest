extends "res://tests/test_case.gd"
## E5 화면 스모크: 마을 → 내 집, 꾸미기 모드(놓기·돌리기·되돌리기·치우기), 작품 보관함(고르기 모드)·보기 창,
## 집 안 전시대 상호작용, 창작 활동 결과 화면의 '보관함에 저장', 마을 작품 게시판 갱신.
## 실제 main.tscn 위에서 돈다(헤드리스에서는 그림을 눈으로 보지 못하므로 노드·상태로 확인).

var tree: SceneTree
var main
var _old_repo
var _old_cfg := ""
var _old_reduce := false


func before_all() -> void:
	HomeUi.more_open = true   # Q4: 2차 메뉴(작품 보관함·가게·멀리 보기·사진 등)는 "더 보기" 안
	tree = Engine.get_main_loop()
	_old_repo = Game.repository
	Game.repository = JsonFileRepository.new("user://test_home_ui")
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)
	_old_cfg = Settings.config_path
	Settings.config_path = "user://test_home_ui_settings.cfg"
	_old_reduce = Settings.reduce_motion
	Settings.reduce_motion = true
	main = load("res://scenes/main.tscn").instantiate()
	tree.root.add_child(main)
	await _frames(3)
	Game.new_profile(1, "집시험", 2, {})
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


func _paint() -> Dictionary:
	return {"v": 1, "kind": "paint", "strokes": [{"c": "#e53935", "w": 8, "p": [100, 100, 500, 400, 900, 200]}]}


func _home() -> HomeRegion:
	return main.regions.current as HomeRegion


func test_01_town_has_home_gate_and_board() -> void:
	ok(main.world.home_gate != null, "마을에 내 집 문")
	ok(main.world.gallery_board != null, "마을에 작품 게시판")
	var info: Dictionary = main.world.home_gate.interact_info()
	eq(String(info.get("label", "")), "내 집에 들어가기", "문 안내 글")
	eq(String(main.world.gallery_board.interact_info().get("label", "")).is_empty(), false, "게시판 안내 글")


func test_02_enter_home() -> void:
	main.world.player.global_position = TownWorld.HOME_GATE_POS + Vector3(-1.0, 0, 0)
	await tree.physics_frame
	await _frames(3)
	eq(main.hud._hint_btn.text, "내 집에 들어가기", "문 앞 안내 버튼")
	main.world.home_gate.interact()
	await _wait_idle(main.regions, "home")
	ok(_home() != null, "내 집 지역")
	await _frames(2)
	var hint: String = main.hud._hint_btn.text if main.hud._hint_box.visible else ""
	ok(hint != "내 집에 들어가기", "마을 문 안내가 집 안에 남지 않음: '%s'" % hint)
	var p := _home().get_player()
	ok(p != null and p.input_enabled, "집 안에서 걸을 수 있음")
	var room := HomeRegion.room_of(p.global_position)
	ok(room.x > 0 and room.x < 12 and room.y > 0 and room.y < 12, "문 안쪽에서 시작: %s" % room)
	ok(_find_button(_home().ui, "집 꾸미기") != null, "집 꾸미기 버튼")
	ok(_find_button(_home().ui, "작품 보관함") != null, "작품 보관함 버튼")
	# Q4: 1차(짓기·꾸미기·마을로)만 늘 보이고 나머지는 더 보기 안
	HomeUi.more_open = false
	_home().ui.refresh()
	await _frames(1)
	ok(_find_button(_home().ui, "마을로 나가기") != null, "1차: 마을로 나가기")
	ok(_find_button(_home().ui, "작품 보관함") == null, "2차는 접혀서 안 보임")
	ok(_find_button(_home().ui, "더 보기", false) != null, "더 보기 버튼")
	_home().ui.toggle_more()
	await _frames(1)
	ok(_find_button(_home().ui, "작품 보관함") != null, "펼치면 보임")


func test_03_build_mode_place_rotate_undo_remove() -> void:
	var h := _home()
	Game.add_item("furn_chair", 2)
	Game.add_item("floor_wood", 3)
	_press(h.ui, "집 꾸미기")
	await _frames(2)
	ok(h.build_mode, "꾸미기 모드")
	ok(h.get_player().move_locked, "꾸미기 중에는 걷지 않음")
	ok(_find_button(h.ui, "다 했어요") != null, "끝내기 버튼")
	ok(_find_button(h.ui, String(Content.item("furn_chair")["name"]), false) != null, "가진 가구가 목록에 보임")
	h.choose_item("furn_chair")
	h.click_cell(Vector2i(2, 2))
	await _frames(2)
	eq(String(Studio.entry_at("o:2,2").get("item", "")), "furn_chair", "의자를 놓음")
	ok(h._furn.get_child_count() > 0, "가구 모양을 다시 만듦")
	h.choose_item("furn_chair")
	h.click_cell(Vector2i(2, 2))
	ok(h.message != "" and not h.message.begins_with("놓았어요"), "겹치면 안내: " + h.message)
	h.click_cell(Vector2i(6, 11))
	ok(Studio.entry_at("o:6,11").is_empty(), "문 앞은 막음")
	h.stop_placing()
	h.click_cell(Vector2i(2, 2))
	eq(h.selected_key, "o:2,2", "놓인 물건 고르기")
	h.rotate_pressed()
	eq(int(Studio.entry_at("o:2,2").get("rot", 0)), 1, "돌리기")
	h.undo_pressed()
	eq(int(Studio.entry_at("o:2,2").get("rot", 0)), 0, "되돌리기")
	h.click_cell(Vector2i(2, 2))
	h.remove_pressed()
	ok(Studio.entry_at("o:2,2").is_empty(), "치우기")
	h.undo_pressed()
	eq(String(Studio.entry_at("o:2,2").get("item", "")), "furn_chair", "치운 것 되돌리기")
	_press(h.ui, "다 했어요")
	await _frames(2)
	ok(not h.build_mode and not h.get_player().move_locked, "꾸미기 끝")


func test_04_display_pick_view_and_music() -> void:
	var h := _home()
	ok(Studio.save_creation("paint", _paint(), "빨간 선")["ok"], "그림 저장")
	ok(Studio.save_creation("music", {"v": 1, "kind": "music", "rows": ["도", "미"], "steps": 8,
			"notes": [[0, 0], [1, 2]]}, "")["ok"], "노래 저장")
	Game.add_item("furn_frame", 1)
	Game.add_item("furn_musicbox", 1)
	eq(Studio.place("furn_frame", 9, 0, 0), "", "벽 액자")
	eq(Studio.place("furn_musicbox", 9, 3, 0), "", "음악 상자")
	await _frames(2)
	eq(h._displays.get_child_count(), 2, "전시대 2개")
	var frame: HomeDisplay = null
	var box: HomeDisplay = null
	for d in h._displays.get_children():
		if d.kind == "paint":
			frame = d
		elif d.kind == "music":
			box = d
	ok(frame != null and box != null, "액자와 음악 상자 전시대")
	var frame_key := frame.key
	frame.interact()
	await _frames(2)
	var m = main.top_modal()
	ok(m is CreationsPanel and m.pick_key == frame.key, "빈 액자 → 고르기 창")
	ok(not h._input_on, "창이 열리면 집 조작 멈춤")
	m._pick("paint_001")
	await _frames(3)
	ok(main.top_modal() == null, "고르면 창 닫힘")
	eq(String(Studio.entry_at(frame_key).get("show", "")), "paint_001", "액자에 걸림")
	await _frames(2)
	for d in h._displays.get_children():
		if d.kind == "paint":
			frame = d
	frame.interact()
	await _frames(2)
	m = main.top_modal()
	ok(m is CreationViewPanel and m.creation_id == "paint_001", "걸린 그림 → 보기 창")
	_press(m, "닫기")
	await _frames(3)
	ok(Studio.set_display("o:9,3", "music_001"), "음악 상자에 노래")
	await _frames(2)
	for d in h._displays.get_children():
		if d.kind == "music":
			box = d
	box.interact()
	await _frames(2)
	ok(main.top_modal() == null, "노래는 창 없이 바로 들려줌")
	ok(h._song_player != null and h._song_player.playing, "음악 상자가 오르골 소리로 노래를 돌림")
	h._song_player.stop()


func test_05_creations_panel_tabs_rename_delete() -> void:
	main._on_request_screen("creations")
	await _frames(2)
	var m = main.top_modal()
	ok(m is CreationsPanel and m.pick_key == "", "보관함 창")
	ok(_find_button(m, "그림", false) != null, "종류 탭")
	ok(_find_button(m, "보기") != null, "보기 버튼")
	ok(_find_button(m, "마을에 걸기") != null, "마을에 걸기 버튼")
	_press(m, "마을에 걸기")
	await _frames(2)
	ok(Studio.in_gallery("paint_001"), "마을 게시판에 걸림")
	_press(m, "지우기")
	await _frames(2)
	ok(_find_button(m, "그만두기") != null, "두 번 확인(지우기·그만두기)")
	ok(Studio.entry("paint_001").size() > 0, "첫 번째 누름에는 안 지움")
	m._cancel_delete()
	await _frames(1)
	_press(m, "닫기")
	await _frames(3)
	ok(main.top_modal() == null, "보관함 닫힘")


func test_06_activity_result_saves_to_box() -> void:
	var before := Studio.count("paint")
	var host := MinigameHost.new()
	host.minigame_id = "act_paint"
	main.open_modal(host)
	await _frames(3)
	ok(host._game != null and host._game.has_method("export_data"), "그림판")
	host._game.load_data(_paint())
	host._game.created.emit()
	await tree.create_timer(0.3).timeout
	await _frames(2)
	ok(_find_button(host, "보관함에 저장") != null, "결과 화면에 저장 버튼")
	_press(host, "보관함에 저장")
	await _frames(2)
	eq(Studio.count("paint"), before + 1, "보관함에 들어감")
	ok(host._save_msg.begins_with("보관함에 저장했어요"), "저장 안내: " + host._save_msg)
	host.close()
	await _frames(3)


func test_07_back_to_town_board_shows_work() -> void:
	main.regions.switch_to("town", "home")
	await _wait_idle(main.regions, "town")
	await _frames(2)
	var board: GalleryBoard = main.world.gallery_board
	var shown := 0
	for q in board._pics:
		if q.visible:
			shown += 1
	eq(shown, Studio.gallery_ids().size(), "게시판에 걸린 수만큼 그림")
	ok(shown >= 1, "그림이 하나 이상")
	ok(not board._empty.visible, "빈 안내 숨김")
