extends "res://tests/test_case.gd"
## Q0(PLAN_Q §2, docs/quality/GATES.md): 화면 쪽 측정값. 마을에서 늘 보이는 버튼 수, 안내 대화 쪽 수.
## 문턱은 Q4가 merge될 때 켠다(그 전에는 값만 남긴다).

const GATES := {
	"town_hud_buttons": ["<=", 7, false],
	"tutorial_pages": ["<=", 3, false],
}

var tree: SceneTree
var main
var _old_repo
var _old_cfg := ""


func before_all() -> void:
	tree = Engine.get_main_loop()
	_old_repo = Game.repository
	Game.repository = JsonFileRepository.new("user://test_quality_gates")
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)
	_old_cfg = Settings.config_path
	Settings.config_path = "user://test_quality_gates_settings.cfg"
	main = load("res://scenes/main.tscn").instantiate()
	tree.root.add_child(main)
	await _frames(3)
	Game.new_profile(1, "재기", 1, {})
	Game.complete_tutorial()
	main.enter_town()
	await _frames(6)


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


## 마을 HUD에서 지금 보이는 버튼 수(접힌 판 안의 버튼은 안 보이므로 세지 않음)
static func visible_buttons(root: Node) -> int:
	var n := 0
	for b in root.find_children("*", "BaseButton", true, false):
		if (b as Control).is_visible_in_tree():
			n += 1
	return n


func _check(key: String, v: float) -> void:
	var g: Array = GATES[key]
	var pass_ := v <= float(g[1]) if String(g[0]) == "<=" else v >= float(g[1])
	print("  [품질] %s = %s (문턱 %s %s, %s)" % [key, str(v), g[0], str(g[1]), "켜짐" if g[2] else "기록만"])
	if bool(g[2]):
		ok(pass_, "%s = %s, 문턱 %s %s" % [key, str(v), g[0], str(g[1])])


func test_town_hud_buttons() -> void:
	ok(main.hud.visible, "마을 HUD가 보임")
	var n := visible_buttons(main.hud)
	ok(n > 0, "버튼을 셀 수 있음")
	_check("town_hud_buttons", n)


func test_tutorial_pages() -> void:
	_check("tutorial_pages", DialoguePanel.TUTORIAL.size())
