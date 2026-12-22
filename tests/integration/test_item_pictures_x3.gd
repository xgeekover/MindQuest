extends "res://tests/test_case.gd"
## X3(Joon 2026-12-19 "가방, 상점의 물건 등도 시각적으로 표현되도록"): 물건 그림.
## - 모든 물건·블록이 그림 칸(ItemIcon)을 만들 수 있고, 2D 그림(ItemArt)이 모든 종류·모델을 그린다.
## - 빈 그림 감지(투명·한 가지 색)와 "화면 밖 그리기 고장" 판단.
## - 가방(입기 타일·펫·도구·장식)·상점·블록 가게·블록 짓기 패널에 그림이 들어간다.
## 실제 main.tscn 위에서 돈다(헤드리스: 3D 그림은 만들지 않고 2D 그림으로 대신한다).

var tree: SceneTree
var main
var _old_repo
var _old_cfg := ""


func before_all() -> void:
	tree = Engine.get_main_loop()
	_old_repo = Game.repository
	Game.repository = JsonFileRepository.new("user://test_item_x3")
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)
	_old_cfg = Settings.config_path
	Settings.config_path = "user://test_item_x3_settings.cfg"
	main = load("res://scenes/main.tscn").instantiate()
	tree.root.add_child(main)
	await _frames(3)
	Game.new_profile(1, "그림시험", 2, {})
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


func _icons(root: Node) -> Array:
	return root.find_children("*", "ItemIcon", true, false)


func test_01_every_item_and_block_has_art() -> void:
	var holder := Control.new()
	holder.size = Vector2(1200, 800)
	tree.root.add_child(holder)
	var n := 0
	for it in Content.items():
		var ic := ItemIcon.for_item(it, 64)
		holder.add_child(ic)
		var spec := ic.art_spec()
		eq(String(spec["kind"]), String(it["kind"]), "그림 종류: " + String(it["id"]))
		n += 1
	for b in Content.build_blocks():
		var ic := ItemIcon.for_block(String(b["id"]), 48)
		holder.add_child(ic)
		eq(String(ic.art_spec()["kind"]), "block", "블록 그림: " + String(b["id"]))
		n += 1
	holder.add_child(ItemIcon.for_art("fly"))
	holder.add_child(ItemIcon.for_art("none"))
	ok(n > 100, "물건·블록 그림 칸 %d개" % n)
	await _frames(2)   # _draw가 모든 종류·모델에서 오류 없이 돈다
	ok(holder.get_child_count() == n + 2, "모두 트리에 남음")
	holder.queue_free()
	await _frames(1)


func test_02_blank_detection() -> void:
	var clear := Image.create_empty(64, 64, false, Image.FORMAT_RGBA8)
	ok(ItemThumbStudio.is_blank(clear), "투명 그림은 빈 그림")
	var flat := Image.create_empty(64, 64, false, Image.FORMAT_RGBA8)
	flat.fill(Color("#87ceeb"))
	ok(ItemThumbStudio.is_blank(flat), "한 가지 색(하늘색)만 칠한 그림도 빈 그림")
	var real := Image.create_empty(64, 64, false, Image.FORMAT_RGBA8)
	real.fill_rect(Rect2i(10, 10, 40, 20), Color("#e53935"))
	real.fill_rect(Rect2i(10, 30, 40, 20), Color("#1e88e5"))
	ok(not ItemThumbStudio.is_blank(real), "두 색이 있는 그림은 진짜 그림")
	# 처음 몇 장이 모두 비면 고장으로 보고 3D 그림을 더 만들지 않는다
	var ok0 := ItemThumbStudio._ok_count
	var bl0 := ItemThumbStudio._blank_count
	ItemThumbStudio._ok_count = 0
	ItemThumbStudio._blank_count = ItemThumbStudio.BROKEN_AFTER
	ok(ItemThumbStudio.render_broken(), "빈 그림만 %d장이면 고장" % ItemThumbStudio.BROKEN_AFTER)
	ok(not ItemThumbStudio.can_render(), "고장이면 그리지 않음")
	ItemThumbStudio._ok_count = 1
	ok(not ItemThumbStudio.render_broken(), "한 장이라도 되면 고장 아님")
	ItemThumbStudio._ok_count = ok0
	ItemThumbStudio._blank_count = bl0


func test_03_bag_wear_tiles() -> void:
	for iid in ["hat_cap", "hat_crown", "pet_puppy", "pet_kitty", "shoes_boot", "acc_glasses"]:
		Game.add_item(iid, 1)
	main.open_menu("bag")
	await _frames(2)
	var bag: BagPanel = main.top_modal()
	bag._set_tab("wear")
	await _frames(2)
	var hats: Node = bag.find_child("Pick_hat", true, false)
	ok(hats != null, "모자 타일 줄")
	eq(hats.get_child_count(), 3, "없음 + 모자 2개")
	ok(hats.get_child(0).name == "Wear_hat_none", "첫 타일은 없음")
	for t in hats.get_children():
		eq(_icons(t).size(), 1, "타일마다 그림 하나: " + String(t.name))
	var cap: Button = bag.find_child("Wear_hat_hat_cap", true, false)
	ok(cap != null, "캡 모자 타일")
	cap.pressed.emit()
	await _frames(2)
	eq(String(Game.avatar().get("hat", "")), "hat_cap", "타일을 누르면 바로 씀")
	bag = main.top_modal()
	var cap2: Button = bag.find_child("Wear_hat_hat_cap", true, false)
	ok(cap2 != null and cap2.find_children("*", "Label", true, false).size() == 1, "이름 글씨")
	(bag.find_child("Wear_hat_none", true, false) as Button).pressed.emit()
	await _frames(2)
	eq(String(Game.avatar().get("hat", "")), "none", "없음 타일로 벗기")
	ok(bag.find_child("Wear_acc_face_acc_glasses", true, false) != null, "얼굴 장식 칸에 안경")
	ok(bag.find_child("Wear_acc_head_acc_glasses", true, false) == null, "머리 장식 칸에는 안경 없음")


func test_04_bag_pet_tools_decor() -> void:
	var bag: BagPanel = main.top_modal()
	bag._set_tab("pet")
	await _frames(2)
	var pets: Node = bag.find_child("OwnedPets", true, false)
	ok(pets != null and pets.get_child_count() == 2, "가진 펫 타일 2개")
	(bag.find_child("Pet_pet_kitty", true, false) as Button).pressed.emit()
	await _frames(2)
	eq(String(Game.avatar().get("pet", "")), "pet_kitty", "펫 타일로 데리고 다니기")
	bag = main.top_modal()
	bag._set_tab("tools")
	await _frames(2)
	for t in ["tool_magnifier", "tool_map", "tool_jar", "tool_cloud_boots", "tool_lantern", "tool_vine_gloves"]:
		var ic: Node = bag.find_child("ToolIcon_" + t, true, false)
		ok(ic is ItemIcon, "도구 그림: " + t)
		if ic:
			ok((ic as Control).modulate.a < 0.5, "없는 도구는 흐리게: " + t)
	var txt := ""
	for l in bag.find_children("*", "Label", true, false):
		txt += (l as Label).text + "\n"
	ok(txt.contains("셈셈 들판 보스와 친구가 되면 받아요."), "모험 도구 받는 곳")
	Game.add_item("decor_bench", 2)
	Game.add_item("furn_bed", 1)
	bag._set_tab("decor")
	await _frames(2)
	var grid: Node = bag.find_child("DecorGrid", true, false)
	ok(grid != null and grid.get_child_count() == 2, "장식·가구 그림 카드 2장")
	var bench: Node = bag.find_child("Decor_decor_bench", true, false)
	ok(bench != null and _icons(bench).size() == 1, "벤치 카드 그림")
	main.top_modal().request_close()
	await _frames(3)


func test_05_shop_cards_have_pictures() -> void:
	main.open_menu("shop")
	await _frames(2)
	var shop: ShopPanel = main.top_modal()
	for k in ShopPanel.KINDS:
		shop._set_kind(String(k[0]))
		await _frames(1)
		var want := 0
		for it in Content.items():
			if String(it["kind"]) in ShopPanel.GROUPS.get(String(k[0]), [String(k[0])]):
				want += 1
		eq(_icons(shop).size(), want, "상점 %s 칸: 카드마다 그림" % String(k[1]))
	shop.request_close()
	await _frames(3)


func test_06_build_shop_and_block_panel() -> void:
	main.world.player.global_position = TownWorld.HOME_GATE_POS + Vector3(-1.0, 0, 0)
	await tree.physics_frame
	main.world.home_gate.interact()
	for i in 300:
		if not main.regions.busy and main.regions.current_id() == "home":
			break
		await _frames(1)
	await _frames(3)
	var h: HomeRegion = main.regions.current
	ok(h != null, "내 집")
	main._on_request_screen("build_shop")
	await _frames(2)
	var m = main.top_modal()
	ok(m is BuildShopPanel, "블록 가게")
	var entries := BuildShop.entries(Content.build_shop(), Content.block_types(), h.session.build.unlocked())
	eq(_icons(m).size(), entries.size(), "가게 카드마다 그림")
	ok(m.find_child("Shop_shop_fly", true, false) != null, "날기 카드")
	m.request_close()
	await _frames(3)
	h.enter_block_mode()
	await _frames(2)
	var blocks := 0
	for ic in _icons(h.ui):
		if (ic as ItemIcon).block_id != "":
			blocks += 1
	eq(blocks, h.bag_ids().size(), "블록 짓기 가방 줄: 블록마다 모양 그림")
	h.exit_block_mode()


func test_07_review_fixes() -> void:
	# 그림판은 MAX_PAGES장까지: 넘으면 모아 둔 그림을 버리고 새로 시작(이미 받은 그림은 그대로 쓸 수 있음)
	var pages0: Array = ItemThumbStudio._pages
	var cache0: Dictionary = ItemThumbStudio._cache
	ItemThumbStudio._pages = []
	ItemThumbStudio._cache = {"x": null}
	var img := Image.create_empty(ItemThumbStudio.SIZE, ItemThumbStudio.SIZE, false, Image.FORMAT_RGBA8)
	img.fill(Color(1, 0, 0, 1))
	var first: AtlasTexture = null
	var cells := ItemThumbStudio.PER_ROW * ItemThumbStudio.PER_ROW
	for i in cells * ItemThumbStudio.MAX_PAGES:
		var t: AtlasTexture = ItemThumbStudio._pack(img, false)
		if first == null:
			first = t
	eq(ItemThumbStudio.page_count(), ItemThumbStudio.MAX_PAGES, "그림판 %d장까지" % ItemThumbStudio.MAX_PAGES)
	ItemThumbStudio._pack(img, false)
	eq(ItemThumbStudio.page_count(), 1, "넘치면 새로 시작")
	ok(ItemThumbStudio._cache.is_empty(), "모아 둔 그림 목록도 비움")
	ok(first.atlas != null, "이미 받은 그림은 그대로")
	ItemThumbStudio.flush_pages()
	ok(ItemThumbStudio._dirty.is_empty(), "미룬 올리기를 한 번에")
	ItemThumbStudio._pages = pages0
	ItemThumbStudio._cache = cache0
	# 블록 짓기 가방 줄: 블록 그림을 눌러도 고른다
	var h: HomeRegion = main.regions.current
	h.enter_block_mode()
	await _frames(2)
	var ids: Array = h.bag_ids()
	var target := String(ids[ids.size() - 1])
	var hit: ItemIcon = null
	for ic in _icons(h.ui):
		if (ic as ItemIcon).block_id == target:
			hit = ic
	# X7: 블록은 타일(그림 + 이름(개수))이다. 그림은 눌림을 타일 버튼에 넘기고, 타일 전체가 눌린다.
	ok(hit != null and hit.mouse_filter == Control.MOUSE_FILTER_IGNORE, "블록 그림은 눌림을 타일에 넘김")
	var tile := hit.get_parent()
	while tile != null and not tile is Button:
		tile = tile.get_parent()
	ok(tile != null and String(tile.name) == "Tile_" + target, "그림이 든 타일")
	(tile as Button).pressed.emit()
	await _frames(1)
	eq(h.block_id, target, "그림(타일)을 눌러 블록 고르기")
	h.exit_block_mode()
	# 그림 없는 타일 그림(가방 입기)은 누름을 버튼에 넘긴다
	var plain := ItemIcon.for_item(Content.item("hat_cap"), 40)
	tree.root.add_child(plain)
	eq(plain.mouse_filter, Control.MOUSE_FILTER_IGNORE, "연결 없으면 누름을 지나가게")
	plain.queue_free()
