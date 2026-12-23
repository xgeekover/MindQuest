class_name SnowmanPanel
extends ModalPanel
## S4: 눈사람 꾸미기. 눈덩이 세 개(아래·가운데·위)의 크기를 고르고, 코인으로 산 소품(모자·목도리·단추)을 씌워
## 광장의 눈사람 자리에 세운다. 아래 ≥ 가운데 ≥ 위가 아니면 쓰러진다고 알려 주고 세우기를 막는다(크기 비교).
## 소품은 이 창에서 코인으로 산다(Progression.buy_item, 확률형 없음, ADR-005). 성별 구분 없음.

var town_id := "snow_town"
var design: Dictionary = {}
var _msg := ""


## 3.8.1: 미리 보기는 3D 무대(SnowStage)에 실제 눈사람 모형(SnowmanKit, 광장에 서는 것과 같은 모양)을 세운다.
## 끌면 돌아가고, 서지 못하는 크기면 비스듬히 기울어 흔들린다. 창을 다시 그려도 무대는 그대로 두고 모형만 바꾼다.
var stage: SnowStage
var _t := 0.0


func _ready() -> void:
	var saved := Game.state.towns.snowman(town_id) if Game.has_profile() else {}
	design = saved if not saved.is_empty() else SnowmanRules.default_design()
	title_text = "눈사람 꾸미기"
	accent = Color("#4FC3F7")
	panel_size = Vector2(1180, 660)
	super._ready()


func _build() -> void:
	var row := UiTheme.hbox(18)
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(row)
	var left := UiTheme.vbox(10)
	left.custom_minimum_size = Vector2(400, 0)
	row.add_child(left)
	if stage == null:
		stage = SnowStage.new()
		stage.name = "Stage"
		stage.custom_minimum_size = Vector2(400, 440)
		stage.size_flags_vertical = Control.SIZE_EXPAND_FILL
		stage.spin_mode = "sway"
		stage.set_yaw(-0.3)
	left.add_child(stage)
	refresh_model()
	left.add_child(UiTheme.label("끌어서 돌려 볼 수 있어요.", -6, "ink_soft"))
	var why := SnowmanRules.why_not(design["sizes"])
	var st := UiTheme.label(why if why != "" else "튼튼하게 섰어요!", -2, "warn" if why != "" else "success", "bold")
	st.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	left.add_child(st)
	var right := UiTheme.vbox(10)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# 큰 글자에서도 단추가 잘리지 않게 오른쪽은 위아래로 굴려 볼 수 있다
	var right_sc := UiTheme.scroll(right, 200)
	right_sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(right_sc)
	right.add_child(UiTheme.label(_tip(), -2, "ink_soft"))
	for i in [2, 1, 0]:
		var line := UiTheme.hbox(6)
		line.name = "Size_%d" % i
		line.add_child(UiTheme.label("%s 눈덩이" % SnowmanRules.PARTS[i], 0, "ink", "bold"))
		line.add_child(UiTheme.spacer())
		for s in 3:
			var cb := Callable(self, "_pick_size").bind(i, s)
			line.add_child(UiTheme.button(SnowmanRules.SIZE_NAMES[s], cb, -4) if int(design["sizes"][i]) == s
					else UiTheme.ghost_button(SnowmanRules.SIZE_NAMES[s], cb, -4))
		right.add_child(line)
	var coin := UiTheme.label("가진 코인: %d" % (Game.coins() if Game.has_profile() else 0), -2, "ink", "bold")
	right.add_child(coin)
	if _msg != "":
		right.add_child(UiTheme.label(_msg, -4, "primary", "bold"))
	for slot in ["hat", "scarf", "buttons"]:
		var opts := HFlowContainer.new()
		opts.name = "Slot_" + slot
		opts.add_theme_constant_override("h_separation", 6)
		opts.add_theme_constant_override("v_separation", 4)
		opts.add_child(UiTheme.label("%s " % SnowmanRules.SLOT_NAMES[slot], -2, "ink", "bold"))
		opts.add_child(UiTheme.button("없음", _wear.bind(slot, ""), -6) if String(design[slot]) == "" else UiTheme.ghost_button("없음", _wear.bind(slot, ""), -6))
		for it in items_for(slot):
			var iid := String(it["id"])
			var label := short_name(String(it["name"]))
			if not Game.has_item(iid):
				opts.add_child(UiTheme.ghost_button("%s · 코인 %d" % [label, int(it.get("price", 0))], _buy.bind(iid), -6))
			elif String(design[slot]) == iid:
				opts.add_child(UiTheme.button(label, _wear.bind(slot, iid), -6))
			else:
				opts.add_child(UiTheme.ghost_button(label, _wear.bind(slot, iid), -6))
		right.add_child(opts)
	right.add_child(UiTheme.spacer(0, 0, false))
	var act := UiTheme.hbox(12)
	right.add_child(act)
	act.add_child(UiTheme.spacer())
	var go := UiTheme.color_button("광장에 세우기", accent, _place, 2)
	go.name = "Place"
	go.disabled = not SnowmanRules.stands(design["sizes"])
	act.add_child(go)
	act.add_child(UiTheme.ghost_button("닫기", close, 2))


## 창을 다시 그릴 때 3D 무대는 지우지 않고 떼어 두었다가 다시 붙인다(돌린 각도·내리는 눈 유지).
func rebuild() -> void:
	if stage and stage.get_parent():
		stage.get_parent().remove_child(stage)
	super.rebuild()


func _exit_tree() -> void:
	if stage and not stage.is_inside_tree() and is_instance_valid(stage):
		stage.queue_free()


## 지금 디자인으로 3D 눈사람을 다시 세운다. 서지 못하면 기울어진다.
func refresh_model() -> void:
	if stage == null:
		return
	var holder := Node3D.new()
	holder.name = "Holder"
	var m := SnowmanKit.build(design)
	holder.add_child(m)
	stage.set_model(holder)
	# 눈사람 키에 맞춰 카메라를 당기거나 물린다(모자 몫 0.5 더함)
	var h := SnowmanKit.height_of(SnowmanRules.sanitize(design)["sizes"]) + 0.5
	stage.set_view(Vector3(0, h * 0.48, 0), h * 2.1 + 1.2, h * 0.18, 34.0)


func _process(delta: float) -> void:
	_t += delta
	var h := stage.model() if stage else null
	if h == null:
		return
	if SnowmanRules.stands(design["sizes"]):
		h.rotation.z = 0.0
	else:
		var w := 0.0 if Settings.reduce_motion else sin(_t * 5.0) * 0.05
		h.rotation.z = -0.22 + w


func _tip() -> String:
	match Game.band() if Game.has_profile() else 1:
		1: return "큰 눈덩이를 아래에, 작은 눈덩이를 위에 올려요. 크기를 비교해 보세요."
		2: return "아래 눈덩이가 가장 커야 무게를 받쳐 줄 수 있어요."
	return "무거운 것을 아래에 두면 무게 중심이 낮아져 잘 쓰러지지 않아요."


## 창 안에서는 "눈사람 " 앞말을 떼고 짧게 보여 준다.
static func short_name(n: String) -> String:
	return n.trim_prefix("눈사람 ")


static func items_for(slot: String) -> Array:
	var out: Array = []
	for it in Content.items():
		if String(it.get("kind", "")) == "snowman" and SnowmanRules.slot_of_model(String(it.get("params", {}).get("model", ""))) == slot:
			out.append(it)
	return out


func _pick_size(part: int, s: int) -> void:
	design["sizes"][part] = s
	_msg = ""
	Audio.play_sfx("click")
	rebuild()


func _wear(slot: String, iid: String) -> void:
	if iid != "" and not Game.has_item(iid):
		return
	design[slot] = iid
	_msg = ""
	Audio.play_sfx("click")
	rebuild()


func _buy(iid: String) -> void:
	var why := Progression.buy_item(iid)
	if why == "":
		var slot := SnowmanRules.slot_of_model(String(Content.item(iid).get("params", {}).get("model", "")))
		design[slot] = iid
		_msg = "%s 샀어요!" % Josa.eul(String(Content.item(iid).get("name", "")))
		Audio.play_sfx("coin")
	else:
		_msg = why
	rebuild()


func _place() -> void:
	if not SnowmanRules.stands(design["sizes"]) or not Game.has_profile():
		return
	Game.state.towns.set_snowman(town_id, design)
	Game.add_stat("snowmen")
	Game.mark_dirty()
	TownTravel.mark(town_id, "snowman")
	Game.save_now()
	EventBus.toast.emit("광장에 눈사람을 세웠어요!", "info")
	EventBus.snowman_changed.emit(town_id)
	close()
