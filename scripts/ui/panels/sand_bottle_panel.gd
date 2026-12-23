class_name SandBottlePanel
extends ModalPanel
## D3: 모래 병 쌓기(PLAN_D §4). 유리병에 색모래 여덟 칸을 하나씩 부어 무늬를 만들고, 다 채우면 광장 선반에 놓는다.
## 채운 칸을 "8칸 중 몇 칸 = 8분의 몇"으로, 색마다 차지한 몫을 분수로 보여 준다(분수 감각). 5~6학년은 약분한 꼴도.
## 3D 무대(SnowStage 사막 테마) 위에 실제 병 모형(SandBottleKit, 광장 선반과 같은 모양)을 세운다. 끌면 돈다.
## 코인·결제 없음. 저장: towns.<마을>.bottle, 처음 놓으면 퀘스트 깃발 desert_town_bottle.

var town_id := "desert_town"
var layers: Array = []
var stage: SnowStage
var _pour := 1.0
var _msg := ""


func _ready() -> void:
	layers = Game.state.towns.bottle(town_id) if Game.has_profile() else []
	title_text = "모래 병 쌓기"
	accent = Color("#FF8A65")
	panel_size = Vector2(1180, 660)
	super._ready()


func _band() -> int:
	return Game.band() if Game.has_profile() else 1


func _build() -> void:
	var row := UiTheme.hbox(18)
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(row)
	var left := UiTheme.vbox(8)
	left.custom_minimum_size = Vector2(420, 0)
	row.add_child(left)
	if stage == null:
		stage = SnowStage.new(false, true, "desert")
		stage.name = "Stage"
		stage.custom_minimum_size = Vector2(420, 460)
		stage.size_flags_vertical = Control.SIZE_EXPAND_FILL
		stage.spin_mode = "sway"
		stage.set_yaw(-0.25)
		stage.set_view(Vector3(0, 1.3, 0), 5.0, 0.9, 36.0)
	left.add_child(stage)
	refresh_model()
	left.add_child(UiTheme.label("끌어서 돌려 볼 수 있어요.", -6, "ink_soft"))
	var right := UiTheme.vbox(10)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var right_sc := UiTheme.scroll(right, 200)
	right_sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(right_sc)
	var tip := UiTheme.label(_tip(), -2, "ink_soft")
	tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	right.add_child(tip)
	var fill := UiTheme.label(SandBottleRules.fill_text(layers, _band()), 2, "ink", "bold")
	fill.name = "Fill"
	fill.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	right.add_child(fill)
	right.add_child(_bar())
	if _band() >= 2 and not layers.is_empty():
		var parts: Array = []
		for cc in SandBottleRules.color_counts(layers):
			parts.append("%s %s" % [SandBottleRules.NAMES[int(cc[0])], SandBottleRules.fraction_text(int(cc[1]), _band())])
		var per := UiTheme.label(" · ".join(parts), -2, "ink")
		per.name = "PerColor"
		per.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		right.add_child(per)
	if _msg != "":
		right.add_child(UiTheme.label(_msg, -2, "primary", "bold"))
	right.add_child(UiTheme.label("모래 붓기", 0, "ink", "bold"))
	var grid := GridContainer.new()
	grid.name = "Colors"
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	right.add_child(grid)
	for i in SandBottleRules.NAMES.size():
		var b := UiTheme.color_button(SandBottleRules.NAMES[i], SandBottleRules.color_of(i), pour.bind(i), -2)
		b.name = "Color_%d" % i
		b.custom_minimum_size = Vector2(118, 0)
		b.disabled = SandBottleRules.is_full(layers)
		grid.add_child(b)
	var act := UiTheme.hbox(10)
	right.add_child(act)
	var undo := UiTheme.ghost_button("한 칸 덜기", take_one, -2)
	undo.name = "Undo"
	undo.disabled = layers.is_empty()
	act.add_child(undo)
	var clear := UiTheme.ghost_button("모두 비우기", empty, -2)
	clear.name = "Empty"
	clear.disabled = layers.is_empty()
	act.add_child(clear)
	right.add_child(UiTheme.spacer(0, 0, false))
	var act2 := UiTheme.hbox(12)
	right.add_child(act2)
	act2.add_child(UiTheme.spacer())
	var go := UiTheme.color_button("광장 선반에 놓기", accent, place, 2)
	go.name = "Place"
	go.disabled = not SandBottleRules.is_full(layers)
	act2.add_child(go)
	act2.add_child(UiTheme.ghost_button("닫기", close, 2))


## 여덟 칸 막대(채운 칸은 그 색, 빈 칸은 테두리만)
func _bar() -> Control:
	var h := UiTheme.hbox(4)
	h.name = "Bar"
	for i in SandBottleRules.LAYERS:
		var cr := ColorRect.new()
		cr.custom_minimum_size = Vector2(40, 26)
		cr.color = SandBottleRules.color_of(int(layers[i])) if i < layers.size() else UiTheme.c("bg2")
		cr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		h.add_child(cr)
	return h


func rebuild() -> void:
	if stage and stage.get_parent():
		stage.get_parent().remove_child(stage)
	super.rebuild()


func _exit_tree() -> void:
	if stage and not stage.is_inside_tree() and is_instance_valid(stage):
		stage.queue_free()


func refresh_model() -> void:
	if stage:
		stage.set_model(SandBottleKit.build(layers, _pour))


func _process(delta: float) -> void:
	if _pour < 1.0:
		_pour = minf(1.0, _pour + delta * 2.5)
		refresh_model()


func _tip() -> String:
	match _band():
		1: return "색을 눌러 병에 모래를 한 칸씩 부어요. 여덟 칸을 모두 채우면 광장 선반에 놓을 수 있어요."
		2: return "병은 똑같은 여덟 칸이에요. 한 칸은 전체의 8분의 1이에요. 색마다 몇 칸인지 분수로 말해 볼까요?"
	return "같은 크기로 나눈 몇 칸을 분수로 나타내요. 8분의 4처럼 약분할 수 있는 분수도 찾아보세요."


## 색 한 칸 붓기
func pour(color: int) -> void:
	if SandBottleRules.is_full(layers):
		return
	layers.append(color)
	_msg = ""
	_pour = 1.0 if Settings.reduce_motion else 0.0
	Audio.play_sfx("click")
	rebuild()
	if stage and stage.is_inside_tree():
		stage.burst(Vector3(0, SandBottleKit.top_y(layers.size()) + 0.2, 0), SandBottleRules.color_of(color), 16)


func take_one() -> void:
	if layers.is_empty():
		return
	layers.pop_back()
	_msg = ""
	_pour = 1.0
	rebuild()


func empty() -> void:
	layers.clear()
	_msg = ""
	_pour = 1.0
	rebuild()


func place() -> void:
	if not SandBottleRules.is_full(layers) or not Game.has_profile():
		return
	Game.state.towns.set_bottle(town_id, layers)
	Game.add_stat("sand_bottles")
	Game.mark_dirty()
	TownTravel.mark(town_id, "bottle")
	Game.save_now()
	EventBus.toast.emit("광장 선반에 모래 병을 놓았어요!", "info")
	EventBus.town_play_changed.emit(town_id, "bottle")
	close()
