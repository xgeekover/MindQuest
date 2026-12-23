extends "res://tests/test_case.gd"
## M6 공방 다듬기(docs/maker/PLAN_MAKER.md §9 M6): 도움말 카드, 만드는 판 위 띠가 오른쪽 판에 가리지 않음,
## 1~2학년도 누르기 쉬운 단추 크기(44픽셀 이상), 버전 3.3.0.

var tree: SceneTree
var main
var _old_repo
var _old_cfg := ""
var _old_reduce := false


func before_all() -> void:
	tree = Engine.get_main_loop()
	_old_repo = Game.repository
	Game.repository = JsonFileRepository.new("user://test_maker_m6")
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)
	_old_cfg = Settings.config_path
	Settings.config_path = "user://test_maker_m6_settings.cfg"
	_old_reduce = Settings.reduce_motion
	Settings.reduce_motion = true
	main = load("res://scenes/main.tscn").instantiate()
	tree.root.add_child(main)
	await _frames(3)
	Game.new_profile(1, "도움", 1, {})
	Game.complete_tutorial()
	Game.state.adventure.open_world("w1")
	Game.state.adventure.record_clear("w1_s1", {})
	main.enter_town()
	await _frames(3)


func after_all() -> void:
	var host: RegionHost = main.regions
	main.close_all_modals()
	if host.current_id() != "town":
		host.switch_to("town", "", true)
	main.queue_free()
	await _frames(2)
	Game.unload()
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)
	Game.repository = _old_repo
	Settings.config_path = _old_cfg
	Settings.reduce_motion = _old_reduce


func _frames(n: int = 1) -> void:
	for i in n:
		await tree.process_frame


func _wait_idle() -> void:
	for i in 240:
		if not main.regions.busy:
			return
		await tree.process_frame


func _mk() -> MakerRegion:
	return main.regions.current as MakerRegion


func _find(n: Node, nm: String) -> Node:
	return n.find_child(nm, true, false)


func _small_buttons(n: Node) -> Array:
	var out: Array = []
	for b in n.find_children("*", "Button", true, false):
		var bt := b as Button
		if bt.is_visible_in_tree() and bt.size.y < 44.0:
			out.append("%s %s %.0f" % [bt.name, bt.text, bt.size.y])
	return out


func test_01_list_help_and_buttons() -> void:
	await _wait_idle()
	main.regions.switch_to(MakerRegion.ID, "from_town", true)
	await _frames(3)
	await _wait_idle()
	var r := _mk()
	await _frames(2)
	eq(_small_buttons(r.ui), [], "목록 단추 모두 44픽셀 이상")
	(_find(r.ui, "MakerHelpButton") as Button).pressed.emit()
	await _frames(1)
	ok(r.ui.help_open(), "도움말 열림")
	var text := ""
	for l in _find(r.ui, "MakerHelp").find_children("*", "Label", true, false):
		text += (l as Label).text
	for h in MakerUi.HELP:
		ok(text.contains(String(h[0])), "도움말 카드: " + String(h[0]))
	(_find(r.ui, "MakerHelpClose") as Button).pressed.emit()
	await _frames(1)
	ok(not r.ui.help_open(), "도움말 닫힘")


func test_02_edit_top_bar() -> void:
	var r := _mk()
	eq(r.create_and_open(2, MakerCatalog.GROUND_FLAT, 0, [10, 10, 1]), "")
	await _frames(3)
	var top := _find(r.ui, "MakerTop") as Control
	var side := _find(r.ui, "MakerBlocks") as Control
	ok(top.get_global_rect().end.x <= side.get_global_rect().position.x + 1.0,
		"위 띠(%.0f)가 오른쪽 판(%.0f)에 가리지 않음" % [top.get_global_rect().end.x, side.get_global_rect().position.x])
	ok(not (_find(r.ui, "MakerTitle") as Label).text.contains("큰 섬"), "제목은 섬 이름(크기는 목록에)")
	eq(_small_buttons(_find(r.ui, "MakerTop")), [], "위 띠 단추 44픽셀 이상")
	eq(_small_buttons(_find(r.ui, "MakerBlocks")), [], "블록 판 단추 44픽셀 이상")
	(_find(r.ui, "MakerHelpButton") as Button).pressed.emit()
	await _frames(1)
	ok(r.ui.help_open())
	r.ui.hide_help()
	await _frames(1)


func test_03_version() -> void:
	eq(String(ProjectSettings.get_setting("application/config/version")), "3.10.0", "버전 3.10.0")
