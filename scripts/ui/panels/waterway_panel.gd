class_name WaterwayPanel
extends ModalPanel
## D3: 오아시스 물길 잇기(PLAN_D §4). 모래 판 위 돌 물길 조각을 눌러 90°씩 돌려 샘에서 야자나무까지 물을 잇는다.
## 판 셋(WaterwayRules.LEVELS), 앞 판을 깨야 다음 판이 열린다. 3D 무대(SnowStage 사막 테마) 위 WaterwayBoard.
## 저장: towns.<마을>.waterway(깬 판 수), 처음 깨면 퀘스트 깃발 desert_town_waterway. 시간 제한·벌점 없음.

var town_id := "desert_town"
var level := 0
var stage: SnowStage
var board: WaterwayBoard
var _msg := ""
var _done := false


func _ready() -> void:
	var cleared := Game.state.towns.waterway(town_id) if Game.has_profile() else 0
	level = mini(cleared, WaterwayRules.level_count() - 1)
	title_text = "오아시스 물길 잇기"
	accent = Color("#26A69A")
	panel_size = Vector2(1180, 660)
	super._ready()


func cleared() -> int:
	return Game.state.towns.waterway(town_id) if Game.has_profile() else 0


func _build() -> void:
	var row := UiTheme.hbox(18)
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(row)
	if stage == null:
		stage = SnowStage.new(false, false, "desert")   # 3.10.1: 모래 바닥 없이 진한 바탕만(판이 또렷하게)
		stage.name = "Stage"
		stage.custom_minimum_size = Vector2(720, 480)
		stage.size_flags_vertical = Control.SIZE_EXPAND_FILL
		stage.draggable = false
		stage.spin_mode = "none"
		stage.clicked.connect(_on_click)
		stage.set_backdrop(Color("#b98a57"))   # 3.10.1: 진한 모래색 바탕(판이 떠 보이게)
		_load_level()
	row.add_child(stage)
	var right := UiTheme.vbox(10)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var right_sc := UiTheme.scroll(right, 200)
	right_sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(right_sc)
	var lv := WaterwayRules.level(level)
	right.add_child(UiTheme.label("판 %d · %s" % [level + 1, String(lv["name"])], 2, "ink", "bold"))
	var tip := UiTheme.label(_tip(), -2, "ink_soft")
	tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	right.add_child(tip)
	var st := UiTheme.label(_status(), 0, "success" if _done else "ink", "bold")
	st.name = "Status"
	st.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	right.add_child(st)
	if _msg != "":
		right.add_child(UiTheme.label(_msg, -2, "primary", "bold"))
	var picks := HFlowContainer.new()
	picks.name = "Levels"
	picks.add_theme_constant_override("h_separation", 8)
	right.add_child(picks)
	for i in WaterwayRules.level_count():
		var b := UiTheme.button("판 %d" % (i + 1), pick.bind(i), -4) if i == level else UiTheme.ghost_button("판 %d" % (i + 1), pick.bind(i), -4)
		b.name = "Level_%d" % i
		b.disabled = i > cleared()
		picks.add_child(b)
	var act := UiTheme.hbox(10)
	right.add_child(act)
	act.add_child(UiTheme.ghost_button("처음부터", restart, -2))
	if _done and level + 1 < WaterwayRules.level_count():
		var nx := UiTheme.color_button("다음 판", accent, pick.bind(level + 1), -2)
		nx.name = "Next"
		act.add_child(nx)
	right.add_child(UiTheme.spacer(0, 0, false))
	var act2 := UiTheme.hbox(12)
	right.add_child(act2)
	act2.add_child(UiTheme.spacer())
	act2.add_child(UiTheme.ghost_button("닫기", close, 2))


func _status() -> String:
	if _done:
		return "물이 야자나무까지 흘렀어요!"
	var n := board.wet.size() if board else 0
	var mv := board.moves if board else 0
	if n == 0:
		return "아직 샘물이 첫 조각으로 들어가지 못했어요. 돌린 횟수 %d" % mv
	return "물이 %d칸까지 왔어요. 돌린 횟수 %d" % [n, mv]


func _tip() -> String:
	match Game.band() if Game.has_profile() else 1:
		1: return "돌 조각을 누르면 한 번에 한 칸씩 돌아가요. 샘의 물이 야자나무까지 가게 길을 이어 주세요."
		2: return "물은 서로 마주 보는 길로만 흘러요. 야자나무 쪽에서 거꾸로 길을 찾아보는 것도 좋아요."
	return "바위는 돌릴 수 없어요. 가장 적게 돌려서 물길을 이어 보세요. 한 조각은 네 번 돌리면 처음과 같아요."


func _load_level() -> void:
	if board:
		board.queue_free()
	board = WaterwayBoard.new()
	board.setup(WaterwayRules.level(level))
	stage.set_model(board)
	var w := float(WaterwayRules.level(level)["w"]) + 2.2
	stage.set_view(Vector3(0.3, 0, 0.25), w * 0.62 + 0.9, w * 0.8 + 0.9, 40.0)   # 3.10.1: 판을 크게(창의 거의 다)
	_done = false


func rebuild() -> void:
	if stage and stage.get_parent():
		stage.get_parent().remove_child(stage)
	super.rebuild()


func _exit_tree() -> void:
	if stage and not stage.is_inside_tree() and is_instance_valid(stage):
		stage.queue_free()


func _on_click(p: Vector2) -> void:
	if _done or board == null:
		return
	var c := board.cell_at(stage, p)
	if c.x >= 0:
		turn(c)


## 조각 하나 돌리기(시험에서도 부른다)
func turn(c: Vector2i) -> void:
	if _done or board == null:
		return
	if not board.rotate_at(c):
		_msg = "바위는 돌릴 수 없어요." if WaterwayRules.kind_at(board.lv, c) == "rock" else ""
		rebuild()
		return
	_msg = ""
	Audio.play_sfx("click")
	if board.solved():
		_win()
	rebuild()


func _win() -> void:
	_done = true
	stage.burst(board.palm_point(), Color("#a5f3a0"), 30)
	Audio.play_sfx("coin")
	if Game.has_profile():
		if level + 1 > cleared():
			Game.state.towns.set_waterway(town_id, level + 1)
			Game.add_stat("waterways")
		Game.mark_dirty()
		TownTravel.mark(town_id, "waterway")
		Game.save_now()
		EventBus.town_play_changed.emit(town_id, "waterway")


func pick(i: int) -> void:
	if i > cleared() or i < 0 or i >= WaterwayRules.level_count():
		return
	level = i
	_msg = ""
	_load_level()
	rebuild()


func restart() -> void:
	_msg = ""
	_load_level()
	rebuild()
