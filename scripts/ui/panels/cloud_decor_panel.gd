class_name CloudDecorPanel
extends ModalPanel
## C3: 구름 마을 꾸미기 창. 꾸미기 자리 하나에 구름 소품을 골라 색과 방향을 정해 놓는다.
## 왼쪽은 3D 무대(SnowStage "cloud")에 마을에 설 모양 그대로(CloudDecorKit) 보여 주고, 끌면 돌려 볼 수 있다.
## 소품은 이 창에서 코인으로 한 번 사면 여러 자리에 놓을 수 있다(Progression.buy_item, 확률형 없음, ADR-005).
## "돌리기"는 한 번에 90°(직각)씩. 저장: towns.cloud_town.decor, 처음 놓으면 퀘스트 깃발 cloud_town_decor.
## O3: 바닷속 마을(town_id "sea_town")도 이 창을 쓴다. 소품·색·무대(SnowStage "sea")·글만 마을에 맞춰 바뀐다.

var town_id := "cloud_town"
var index := 0
var choice := {"item": "", "rot": 0, "color": 0}
var stage: SnowStage
var _msg := ""


func _ready() -> void:
	var saved: Dictionary = Game.state.towns.decor(town_id).get(str(index), {}) if Game.has_profile() else {}
	if not saved.is_empty() and CloudDecorCatalog.is_decor_id(String(saved["item"]), town_id):
		choice = saved.duplicate()
	else:
		for it in CloudDecorCatalog.items(town_id):
			if Game.has_profile() and Game.has_item(String(it["id"])):
				choice["item"] = String(it["id"])
				break
	title_text = "%s 꾸미기 · %d번 자리" % [String(Content.town(town_id).get("name", "구름 마을")), index + 1]
	accent = Color("#26A69A") if is_sea() else (Color("#7CB342") if is_dino() else (Color("#8E5BB5") if is_cave() else Color("#9575CD")))
	panel_size = Vector2(1180, 660)
	super._ready()


func is_sea() -> bool:
	return town_id == CloudDecorRules.SEA_TOWN


func is_dino() -> bool:
	return town_id == CloudDecorRules.DINO_TOWN


func is_cave() -> bool:
	return town_id == CloudDecorRules.CAVE_TOWN


func occupied() -> bool:
	return Game.has_profile() and Game.state.towns.decor(town_id).has(str(index))


func _build() -> void:
	var row := UiTheme.hbox(18)
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(row)
	var left := UiTheme.vbox(10)
	left.custom_minimum_size = Vector2(420, 0)
	row.add_child(left)
	if stage == null:
		stage = SnowStage.new(false, true, "sea" if is_sea() else ("dino" if is_dino() else ("cave" if is_cave() else "cloud")))
		stage.name = "Stage"
		stage.custom_minimum_size = Vector2(420, 400)
		stage.size_flags_vertical = Control.SIZE_EXPAND_FILL
		stage.spin_mode = "sway"
		stage.set_yaw(-0.35)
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
	right.add_child(UiTheme.label("가진 코인: %d" % (Game.coins() if Game.has_profile() else 0), -2, "ink", "bold"))
	if _msg != "":
		right.add_child(UiTheme.label(_msg, -4, "primary", "bold"))
	var items := HFlowContainer.new()
	items.name = "Items"
	items.add_theme_constant_override("h_separation", 8)
	items.add_theme_constant_override("v_separation", 8)
	right.add_child(UiTheme.label("소품", -2, "ink", "bold"))
	right.add_child(items)
	# 3.10.1: 소품 단추마다 그림(마을에 서는 3D 모형을 찍은 것)을 붙여 무엇을 사는지 보이게 한다
	_thumb_buttons.clear()
	for it in CloudDecorCatalog.items(town_id):
		var iid := String(it["id"])
		var nm := String(it.get("name", iid))
		var b: Button
		if not (Game.has_profile() and Game.has_item(iid)):
			b = UiTheme.ghost_button("%s · 코인 %d" % [nm, int(it.get("price", 0))], _buy.bind(iid), -6)
		elif String(choice["item"]) == iid:
			b = UiTheme.button("✓ " + nm, _pick.bind(iid), -6)
		else:
			b = UiTheme.ghost_button(nm, _pick.bind(iid), -6)
		b.name = "Item_" + iid
		b.add_theme_constant_override("icon_max_width", 34)
		_set_thumb(b, it)
		items.add_child(b)
	var cols := UiTheme.hbox(6)
	cols.name = "Colors"
	cols.add_child(UiTheme.label("색 ", -2, "ink", "bold"))
	# 3.10.1: 색 단추는 늘 제 색으로 칠하고, 고른 색에 ✓
	for i in CloudDecorRules.colors(town_id).size():
		var nm2 := String(CloudDecorRules.color_names(town_id)[i])
		var picked := int(choice["color"]) == i
		var b2 := UiTheme.color_button(("✓ " if picked else "") + nm2, CloudDecorRules.color_of(i, town_id), _color.bind(i), -6)
		b2.name = "Color_%d" % i
		if Settings.high_contrast:
			b2.icon = swatch(CloudDecorRules.color_of(i, town_id))   # 고대비 단추는 한 가지 모양이라 색 견본을 붙인다
		cols.add_child(b2)
	right.add_child(cols)
	var turn := UiTheme.hbox(10)
	turn.name = "Turn"
	turn.add_child(UiTheme.label("방향: %d°" % (90 * int(choice["rot"])), -2, "ink", "bold"))
	turn.add_child(UiTheme.ghost_button("90° 돌리기", _turn, -4))
	right.add_child(turn)
	# 놓기·치우기·닫기는 굴림 칸 밖, 창 맨 아래에 늘 보이게 둔다(큰 글자에서도 잘리지 않게)
	var act := UiTheme.hbox(12)
	act.name = "Actions"
	body.add_child(act)
	if occupied():
		var rm := UiTheme.ghost_button("치우기", _remove, 2)
		rm.name = "Remove"
		act.add_child(rm)
	act.add_child(UiTheme.spacer())
	var go := UiTheme.color_button("이 자리에 놓기", accent, _place, 2)
	go.name = "Place"
	go.disabled = String(choice["item"]) == "" or not (Game.has_profile() and Game.has_item(String(choice["item"])))
	act.add_child(go)
	act.add_child(UiTheme.ghost_button("닫기", close, 2))


## 창을 다시 그릴 때 3D 무대는 지우지 않고 떼어 두었다가 다시 붙인다(돌린 각도 유지).
func rebuild() -> void:
	if stage and stage.get_parent():
		stage.get_parent().remove_child(stage)
	super.rebuild()


func _exit_tree() -> void:
	if stage and not stage.is_inside_tree() and is_instance_valid(stage):
		stage.queue_free()


func refresh_model() -> void:
	if stage == null:
		return
	var holder := Node3D.new()
	holder.name = "Holder"
	var iid := String(choice["item"])
	if iid != "" and CloudDecorCatalog.is_decor_id(iid, town_id):
		var m := CloudDecorKit.build(CloudDecorCatalog.model_of(iid), CloudDecorRules.color_of(int(choice["color"]), town_id))
		m.rotation.y = PI / 2.0 * float(int(choice["rot"]))
		holder.add_child(m)
	stage.set_model(holder)
	# 3.10.1: 소품 크기에 맞춰 카메라를 당긴다(작은 소품이 한쪽에 작게 보이지 않게)
	var box := model_bounds(holder)
	var h := maxf(box.size.y, 1.0)
	var span := maxf(maxf(box.size.x, box.size.z), h)
	stage.set_view(Vector3(0, box.position.y + h * 0.5, 0), span * 1.7 + 1.0, span * 0.4 + 0.4, 34.0)


## 모형 전체를 감싸는 상자(빈 모형이면 높이 2짜리 기본 상자)
static func model_bounds(root: Node3D) -> AABB:
	var box := AABB()
	var first := true
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.mesh == null:
			continue
		var a: AABB = root.global_transform.affine_inverse() * m.global_transform * m.get_aabb() if m.is_inside_tree() else _local_xf(root, m) * m.get_aabb()
		box = a if first else box.merge(a)
		first = false
	return box if not first else AABB(Vector3(-1, 0, -1), Vector3(2, 2, 2))


static func _local_xf(root: Node3D, n: Node3D) -> Transform3D:
	var t := Transform3D.IDENTITY
	var cur: Node = n
	while cur and cur != root:
		if cur is Node3D:
			t = (cur as Node3D).transform * t
		cur = cur.get_parent()
	return t


func _tip() -> String:
	if is_sea():
		match Game.band() if Game.has_profile() else 1:
			1: return "마음에 드는 바닷속 소품을 골라 마을을 꾸며요. 색과 방향도 바꿀 수 있어요."
			2: return "돌리기를 한 번 누르면 직각(90°)만큼 돌아가요. 두 번 누르면 몇 도일까요?"
		return "90°씩 네 번 돌리면 360°, 한 바퀴예요. 소품이 진주 산호를 보게 방향을 맞춰 보세요."
	if is_dino():
		match Game.band() if Game.has_profile() else 1:
			1: return "마음에 드는 공룡 소품을 골라 마을을 꾸며요. 색과 방향도 바꿀 수 있어요."
			2: return "돌리기를 한 번 누르면 직각(90°)만큼 돌아가요. 세 번 누르면 몇 도일까요?"
		return "90°씩 네 번 돌리면 360°, 한 바퀴예요. 소품이 알 둥지를 보게 방향을 맞춰 보세요."
	if is_cave():
		match Game.band() if Game.has_profile() else 1:
			1: return "마음에 드는 땅속 소품을 골라 마을을 꾸며요. 색과 방향도 바꿀 수 있어요."
			2: return "돌리기를 한 번 누르면 직각(90°)만큼 돌아가요. 두 번 누르면 몇 도일까요?"
		return "90°씩 네 번 돌리면 360°, 한 바퀴예요. 소품이 빛샘을 보게 방향을 맞춰 보세요."
	match Game.band() if Game.has_profile() else 1:
		1: return "마음에 드는 구름 소품을 골라 마을을 꾸며요. 색과 방향도 바꿀 수 있어요."
		2: return "돌리기를 한 번 누르면 직각(90°)만큼 돌아가요. 몇 번 누르면 한 바퀴일까요?"
	return "90°씩 네 번 돌리면 360°, 한 바퀴예요. 소품이 광장을 보게 방향을 맞춰 보세요."


func _pick(iid: String) -> void:
	choice["item"] = iid
	_msg = ""
	Audio.play_sfx("click")
	rebuild()


func _color(i: int) -> void:
	choice["color"] = i
	Audio.play_sfx("click")
	rebuild()


func _turn() -> void:
	choice["rot"] = (int(choice["rot"]) + 1) % 4
	Audio.play_sfx("click")
	rebuild()


func _buy(iid: String) -> void:
	var why := Progression.buy_item(iid)
	if why == "":
		choice["item"] = iid
		_msg = "%s 샀어요!" % Josa.eul(String(Content.item(iid).get("name", "")))
		Audio.play_sfx("coin")
	else:
		_msg = why
	rebuild()


func _place() -> void:
	var iid := String(choice["item"])
	if not Game.has_profile() or iid == "" or not Game.has_item(iid):
		return
	Game.state.towns.set_decor_slot(town_id, index, choice)
	# 꾸민 자리 수가 가장 많았던 때를 센다(같은 자리에 놓았다 치우기를 되풀이해도 늘지 않음)
	var stat := town_id.trim_suffix("_town") + "_decor"   # cloud_decor·sea_decor
	if Game.state.towns.decor(town_id).size() > Game.stat(stat):
		Game.add_stat(stat)
	Game.mark_dirty()
	TownTravel.mark(town_id, "decor")
	Game.save_now()
	EventBus.toast.emit("%s 놓았어요!" % Josa.eul(String(Content.item(iid).get("name", ""))), "info")
	EventBus.town_play_changed.emit(town_id, "decor")
	Audio.play_sfx("arrive")
	close()


func _remove() -> void:
	if not Game.has_profile():
		return
	Game.state.towns.set_decor_slot(town_id, index, {})
	Game.mark_dirty()
	Game.save_now()
	EventBus.toast.emit("소품을 치웠어요.", "info")
	EventBus.town_play_changed.emit(town_id, "decor")
	close()


var _thumb_buttons := {}   # 그림 열쇠 → 단추


func _set_thumb(b: Button, it: Dictionary) -> void:
	var key := ItemThumbStudio.key_for(it)
	var tex := ItemThumbStudio.cached(it)
	if tex:
		b.icon = tex
		return
	if not (is_inside_tree() and ItemThumbStudio.can_render()) or ItemThumbStudio.failed(key):
		return
	_thumb_buttons[key] = b
	var st := ItemThumbStudio.studio(get_tree())
	if not st.thumb_ready.is_connected(_on_thumb):
		st.thumb_ready.connect(_on_thumb)
	st.request(it)


func _on_thumb(key: String, tex: Texture2D) -> void:
	var b: Button = _thumb_buttons.get(key, null)
	if b and is_instance_valid(b):
		b.icon = tex
	_thumb_buttons.erase(key)


## 작은 색 견본 그림(고대비 색 단추용)
static func swatch(col: Color) -> Texture2D:
	var img := Image.create(18, 18, false, Image.FORMAT_RGBA8)
	img.fill(Color("#111111"))
	img.fill_rect(Rect2i(2, 2, 14, 14), col)
	return ImageTexture.create_from_image(img)
