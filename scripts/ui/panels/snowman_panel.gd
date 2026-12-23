class_name SnowmanPanel
extends ModalPanel
## S4: 눈사람 꾸미기. 눈덩이 세 개(아래·가운데·위)의 크기를 고르고, 코인으로 산 소품(모자·목도리·단추)을 씌워
## 광장의 눈사람 자리에 세운다. 아래 ≥ 가운데 ≥ 위가 아니면 쓰러진다고 알려 주고 세우기를 막는다(크기 비교).
## 소품은 이 창에서 코인으로 산다(Progression.buy_item, 확률형 없음, ADR-005). 성별 구분 없음.

var town_id := "snow_town"
var design: Dictionary = {}
var _msg := ""


## 미리 보기(옆모습 2D). 크기와 소품 색만 그린다.
class Preview extends Control:
	var design: Dictionary = {}

	func _draw() -> void:
		var d := SnowmanRules.sanitize(design)
		var sizes: Array = d["sizes"]
		var unit := size.y / 6.2
		var base := Vector2(size.x * 0.5, size.y - 18.0)
		draw_rect(Rect2(0, size.y - 18.0, size.x, 18.0), Color("#e3f2fd"))
		var y := base.y
		var tilt := 0.0 if SnowmanRules.stands(sizes) else 18.0
		var centers: Array = []
		var radii: Array = []
		for i in 3:
			var r: float = SnowmanRules.RADIUS[int(sizes[i])] * unit * 1.6
			var cy := y - r * 0.92
			var cx := base.x + tilt * float(i) * float(i)
			draw_circle(Vector2(cx, cy), r, Color("#fbfdff"))
			draw_arc(Vector2(cx, cy), r, 0, TAU, 40, Color("#90a4ae"), 2.0)
			centers.append(Vector2(cx, cy))
			radii.append(r)
			y = cy - r * 0.88
		var head: Vector2 = centers[2]
		var hr: float = radii[2]
		for ex in [-0.32, 0.32]:
			draw_circle(head + Vector2(ex * hr, -hr * 0.2), hr * 0.1, Color("#2b2b3a"))
		draw_colored_polygon(PackedVector2Array([head + Vector2(-hr * 0.08, 0), head + Vector2(hr * 0.65, hr * 0.08), head + Vector2(-hr * 0.08, hr * 0.16)]), Color("#ff8a3d"))
		var btn := SnowmanKit.item_part(String(d["buttons"]))
		var mid: Vector2 = centers[1]
		var mr: float = radii[1]
		for k in 3:
			draw_circle(mid + Vector2(0, -mr * 0.45 + mr * 0.42 * float(k)), mr * 0.08, btn.get("color", Color("#2b2b3a")))
		var scarf := SnowmanKit.item_part(String(d["scarf"]))
		if not scarf.is_empty():
			var ny := (head.y + hr * 0.85 + mid.y - mr * 0.85) * 0.5
			draw_rect(Rect2(head.x - hr * 0.95, ny - hr * 0.16, hr * 1.9, hr * 0.32), scarf["color"])
			draw_rect(Rect2(head.x + hr * 0.3, ny, hr * 0.3, hr * 0.8), scarf["color"])
		var hat := SnowmanKit.item_part(String(d["hat"]))
		if not hat.is_empty():
			var top := head.y - hr * 0.8
			match String(hat["model"]):
				"hat_bucket":
					draw_rect(Rect2(head.x - hr * 0.55, top - hr * 0.7, hr * 1.1, hr * 0.8), hat["color"])
				"hat_flower":
					for k in 5:
						draw_circle(Vector2(head.x - hr * 0.6 + hr * 0.3 * float(k), top + hr * 0.05), hr * 0.16, hat["color"] if k % 2 == 0 else Color("#f48fb1"))
				_:
					draw_circle(Vector2(head.x, top - hr * 0.05), hr * 0.62, hat["color"])
					draw_rect(Rect2(head.x - hr * 0.8, top + hr * 0.1, hr * 1.6, hr * 0.26), Color(hat["color"]).lightened(0.35))
					draw_circle(Vector2(head.x, top - hr * 0.7), hr * 0.2, Color.WHITE)


var _preview: Preview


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
	left.custom_minimum_size = Vector2(380, 0)
	row.add_child(left)
	_preview = Preview.new()
	_preview.design = design
	_preview.custom_minimum_size = Vector2(380, 440)
	left.add_child(_preview)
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
