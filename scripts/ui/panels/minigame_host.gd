class_name MinigameHost
extends ModalPanel
## 미니게임·활동을 띄우고 결과(점수·보상)를 보여 준다. 보상은 Learning.record_minigame / record_creation.

var minigame_id := ""
var _info: Dictionary
var _game: MinigameBase
var _result: Dictionary = {}
var _color := Color("#3B6FE0")


func _ready() -> void:
	_info = Content.minigame(minigame_id)
	var f := Content.facility(String(_info.get("facility", "")))
	_color = Color(String(f.get("color", "#3B6FE0")))
	accent = _color
	title_text = String(_info.get("name", "미니게임"))
	panel_size = Vector2(1180, 660)
	super._ready()


func close() -> void:
	Tts.stop()
	super.close()


func _build() -> void:
	if not _result.is_empty():
		_build_result()
		return
	body.add_child(UiTheme.label(String(_info.get("desc", "")), -2, "ink_soft"))
	var holder := Control.new()
	holder.size_flags_vertical = Control.SIZE_EXPAND_FILL
	holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	holder.custom_minimum_size = Vector2(1100, 540)
	holder.clip_contents = true
	body.add_child(holder)
	var script: Script = load(String(_info.get("script", "")))
	if script == null:
		body.add_child(UiTheme.label("이 놀이를 불러오지 못했어요.", 0, "warn"))
		return
	_game = script.new()
	_game.setup(_info, Game.band())
	_game.finished.connect(_on_finished)
	_game.created.connect(_on_created)
	holder.add_child(_game)


func _on_finished(score: int, max_score: int) -> void:
	_result = Learning.record_minigame(minigame_id, score, max_score)
	_result["kind"] = "minigame"
	_show_result_later()


func _on_created() -> void:
	_result = Learning.record_creation(minigame_id)
	_result["kind"] = "creation"
	_show_result_later()


func _show_result_later() -> void:
	await get_tree().create_timer(0.8 if not Settings.reduce_motion else 0.1).timeout
	if is_inside_tree():
		rebuild()


func _build_result() -> void:
	var center := CenterContainer.new()
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(center)
	var v := UiTheme.vbox(14)
	v.custom_minimum_size = Vector2(640, 0)
	center.add_child(v)
	var head: Label
	if String(_result.get("kind", "")) == "creation":
		head = UiTheme.title("멋진 작품이 완성됐어요!", 44)
	else:
		head = UiTheme.title("%d점 / %d점" % [int(_result.get("score", 0)), int(_result.get("max", 0))], 48)
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(head)
	if _result.get("new_best", false):
		var nb := UiTheme.label("최고 기록이에요!", 4, "success", "bold")
		nb.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(nb)
	var g := UiTheme.label("EXP +%d · 코인 +%d" % [int(_result.get("exp", 0)), int(_result.get("coins", 0))], 2)
	g.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(g)
	var row := UiTheme.hbox(16)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(row)
	row.add_child(UiTheme.color_button("다시 하기", _color, func():
		_result = {}
		rebuild(), 2))
	row.add_child(UiTheme.ghost_button("시설로 돌아가기", close, 2))
	Audio.play_sfx("coin")
