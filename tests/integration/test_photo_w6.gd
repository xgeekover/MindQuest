extends "res://tests/test_case.gd"
## W6 내 땅 사진: 내 집 패널의 '사진 찍기' 버튼, 저장(24장 상한·보기만 하는 중), 작품 보관함 '사진' 칸(보기·두 번 확인 지우기),
## 사진 크게 보기 창, 슬롯 지우기 = 사진 폴더 지움. 실제 main.tscn 위에서 돈다.
## 헤드리스에서는 화면을 그리지 않으므로 '사진 찍기'는 "찍지 못했어요"로 끝나야 하고(멈추지 않음), 저장은 만든 그림으로 확인한다.
## 실제 화면 찍기는 xvfb 캡처(tools/capture_w6.gd)로 확인한다.

const DIR := "user://test_photo_w6"
var tree: SceneTree
var main
var _old_repo
var _old_cfg := ""
var _old_reduce := false


func before_all() -> void:
	HomeUi.more_open = true   # Q4: 2차 메뉴(작품 보관함·가게·멀리 보기·사진 등)는 "더 보기" 안
	tree = Engine.get_main_loop()
	_old_repo = Game.repository
	Game.repository = JsonFileRepository.new(DIR)
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)
	_old_cfg = Settings.config_path
	Settings.config_path = "user://test_photo_w6_settings.cfg"
	_old_reduce = Settings.reduce_motion
	Settings.reduce_motion = true
	main = load("res://scenes/main.tscn").instantiate()
	tree.root.add_child(main)
	await _frames(3)
	Game.new_profile(1, "사진시험", 2, {})
	main.enter_town()
	await _frames(3)


func after_all() -> void:
	HomeUi.more_open = false
	Settings.reduce_motion = _old_reduce
	main.queue_free()
	await _frames(2)
	Game.read_only = false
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


static func _img(col := Color(0.4, 0.7, 0.3)) -> Image:
	var img := Image.create(1280, 720, false, Image.FORMAT_RGBA8)
	img.fill(col)
	return img


func test_01_home_has_photo_button() -> void:
	main.regions.switch_to("home", "town")
	await _wait_idle(main.regions, "home")
	await _frames(2)
	ok(_home() != null, "내 집 지역")
	ok(_find_button(_home().ui, "사진 찍기") != null, "평소 패널에 '사진 찍기' 버튼")
	eq(Studio.photo_count(), 0, "처음엔 사진 없음")


func test_02_take_photo_headless_does_not_hang() -> void:
	var h := _home()
	var layers_before := 0
	for n in tree.root.find_children("*", "CanvasLayer", true, false):
		if (n as CanvasLayer).visible:
			layers_before += 1
	_press(h.ui, "사진 찍기")
	for i in 30:
		if not h.photo_busy:
			break
		await _frames(1)
	ok(not h.photo_busy, "찍기가 끝남(멈추지 않음)")
	await _frames(1)
	var layers_after := 0
	for n in tree.root.find_children("*", "CanvasLayer", true, false):
		if (n as CanvasLayer).visible:
			layers_after += 1
	eq(layers_after, layers_before, "숨긴 화면 층이 모두 돌아옴")
	ok(h.ui.visible, "내 집 패널 다시 보임")
	ok(h.message.contains("찍지 못했어요"), "그림을 그리지 않는 실행에서는 안내만: %s" % h.message)
	eq(Studio.photo_count(), 0, "아무것도 저장하지 않음")


func test_02b_layers_return_if_region_left_mid_photo() -> void:
	# 찍는 도중(숨긴 상태) 지역을 떠나도 화면 층이 모두 돌아와야 한다(W6 리뷰)
	var h := _home()
	var visible_before := 0
	for n in tree.root.find_children("*", "CanvasLayer", true, false):
		if (n as CanvasLayer).visible:
			visible_before += 1
	h._photo_hidden = h._hide_for_photo()
	h.photo_busy = true
	ok(h._photo_hidden.size() > 0, "숨긴 것이 있음")
	main.regions.switch_to("town", "home", true)
	await _wait_idle(main.regions, "town")
	await _frames(2)
	var hidden_left := 0
	for n in tree.root.find_children("*", "CanvasLayer", true, false):
		if not (n as CanvasLayer).visible and (n as CanvasLayer).layer == 5:
			hidden_left += 1
	eq(hidden_left, 0, "HUD·창 층이 다시 보임")
	ok(main.ui.visible, "메인 화면 층 보임")
	main.regions.switch_to("home", "town", true)
	await _wait_idle(main.regions, "home")
	await _frames(2)
	ok(not _home().photo_busy, "다시 들어오면 찍기 가능")


func test_03_save_photo_and_message() -> void:
	var r := Studio.save_photo(_img())
	ok(r["ok"], "저장: %s" % r["text"])
	eq(String(r["text"]), "사진을 찍었어요(1/24). 작품 보관함 '사진'에서 볼 수 있어요.")
	eq(Studio.photo_count(), 1)
	ok(Studio.photo_image(String(r["id"])) != null, "다시 읽힘")
	var main_save := FileAccess.get_file_as_string(Game.repository.path_for(1))
	ok(not main_save.contains(String(r["id"])), "메인 세이브에는 사진 목록을 두지 않음(2.2.0 오가기)")


func test_04_read_only_and_limit() -> void:
	Game.read_only = true
	ok(Studio.photo_block_reason().contains("보기만"), "보기만 하는 중")
	ok(not Studio.save_photo(_img())["ok"], "보기만 하는 중에는 저장 안 함")
	ok(not Studio.delete_photo(String(Studio.photo_ids()[0])), "보기만 하는 중에는 지우지 않음")
	_home().take_photo()
	await _frames(1)
	ok(_home().message.contains("보기만"), "버튼을 눌러도 안내만: %s" % _home().message)
	Game.read_only = false
	var ps: PhotoStore = Studio.photo_store()
	var t0 := 1_800_000_000
	while Studio.photo_count() < PhotoStore.MAX:
		t0 += 1
		ok(ps.save(1, _img(Color(randf(), 0.5, 0.5)), t0)["ok"])
	ok(Studio.photo_block_reason().contains("가득"), "24장이면 안내")
	var r := Studio.save_photo(_img())
	ok(not r["ok"] and String(r["text"]).contains("가득"), "더 저장하지 않음: %s" % r["text"])
	_home().take_photo()
	await _frames(1)
	ok(_home().message.contains("가득"), "버튼 안내: %s" % _home().message)
	# 21장 지워 3장만 남긴다(다음 시험이 빠르게)
	for id in Studio.photo_ids().slice(3):
		ok(Studio.delete_photo(String(id)))
	eq(Studio.photo_count(), 3)


func test_05_creations_photo_tab_view_delete() -> void:
	main._on_request_screen("creations")
	await _frames(2)
	var m = main.top_modal()
	ok(m is CreationsPanel, "보관함 창")
	ok(_find_button(m, "사진 3/24") != null, "'사진 3/24' 칸")
	_press(m, "사진 3/24")
	await _frames(2)
	eq(m.kind, "photo")
	var sees := []
	for b in _buttons(m):
		if b.text == "보기":
			sees.append(b)
	eq(sees.size(), 3, "사진 카드 3장")
	ok(_find_button(m, "마을에 걸기") == null, "사진은 마을에 걸지 않음")
	ok(_find_button(m, "이름 바꾸기") == null, "사진은 이름을 바꾸지 않음")
	(sees[0] as Button).pressed.emit()
	await _frames(2)
	var v = main.top_modal()
	ok(v is PhotoViewPanel, "사진 크게 보기 창")
	ok(String(v.title_text).ends_with("사진"), "제목: %s" % v.title_text)
	_press(v, "닫기")
	await _frames(3)
	ok(main.top_modal() == m, "보관함으로 돌아옴")
	var first := String(Studio.photo_ids()[0])
	_press(m, "지우기")
	await _frames(2)
	ok(_find_button(m, "그만두기") != null, "두 번 확인")
	eq(Studio.photo_count(), 3, "첫 번째 누름에는 안 지움")
	var del: Button = null
	for b in _buttons(m):
		if b.text == "지우기" and b.get_parent().get_child_count() == 2 and _find_button(b.get_parent(), "그만두기") != null:
			del = b
	ok(del != null, "확인 줄의 지우기")
	if del:
		del.pressed.emit()
	await _frames(2)
	eq(Studio.photo_count(), 2, "지움")
	ok(not first in Studio.photo_ids(), "고른 사진이 지워짐")
	ok(_find_button(m, "사진 2/24") != null, "칸 숫자 갱신")
	_press(m, "닫기")
	await _frames(3)


func test_06_broken_photo_card() -> void:
	var ps: PhotoStore = Studio.photo_store()
	var f := FileAccess.open(ps.path_for(1, "p20261219_000001_0"), FileAccess.WRITE)
	f.store_string("broken")
	f.close()
	main._on_request_screen("creations")
	await _frames(2)
	var m = main.top_modal()
	m._set_kind("photo")
	await _frames(2)
	var found := false
	for n in m.find_children("*", "Label", true, false):
		if (n as Label).text == "열 수 없는 사진":
			found = true
	ok(found, "망가진 사진 카드")
	m.request_close()
	await _frames(3)
	ok(Studio.delete_photo("p20261219_000001_0"), "망가진 사진 지우기")


func test_08_delete_slot_removes_photos() -> void:
	var dir: String = Studio.photo_store().dir_for(1)
	ok(DirAccess.dir_exists_absolute(dir))
	main.regions.switch_to("town", "home")
	await _wait_idle(main.regions, "town")
	Game.unload()
	Game.repository.delete_slot(1)
	ok(not DirAccess.dir_exists_absolute(dir), "슬롯 지우기 = 사진 폴더 지움")


func test_09_new_character_does_not_see_old_photos() -> void:
	# 2.2.0에서 슬롯 2를 지우면 photos/가 남는다(2.2.0은 이 폴더를 모름). 그 자리에 새 캐릭터를 만든 경우.
	var ps := PhotoStore.new(DIR)
	ok(ps.save(2, _img(), 1_800_000_000, "lOldLand")["ok"], "옛 캐릭터 사진")
	ok(Game.new_profile(2, "새친구", 2, {}), "슬롯 2 새 캐릭터")
	eq(Studio.photo_ids(), [], "땅을 열기 전: 옛 사진이 안 보임")
	ok(DirAccess.dir_exists_absolute(ps.dir_for(2)), "옮기지 않음")
	Game.state.build.start_land("lNewLand", {})
	eq(Studio.photo_ids(), [], "땅을 연 뒤: 옛 사진이 안 보임")
	ok(DirAccess.dir_exists_absolute(DIR + "/slot_2/photos.stale_1"), "옛 사진은 지우지 않고 옆으로 옮김")
	eq(Studio.photo_block_reason(), "", "새 캐릭터는 사진을 찍을 수 있음")
	Game.unload()
	Game.repository.delete_slot(2)
	ok(not DirAccess.dir_exists_absolute(DIR + "/slot_2/photos.stale_1"), "슬롯 지우기 때 옮겨 둔 폴더도 지움")
