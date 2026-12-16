class_name BagPanel
extends ModalPanel
## 가방: 꾸미기(피부·머리·옷 색, 가진 모자·옷·머리색·펫 장착)와 가진 장식 목록.

var tab := "look"


func _ready() -> void:
	title_text = "가방"
	super._ready()


func _build() -> void:
	var tabs := UiTheme.hbox(8)
	body.add_child(tabs)
	for t in [["look", "꾸미기"], ["decor", "장식"]]:
		var id := String(t[0])
		var b := UiTheme.button(String(t[1]), _set_tab.bind(id)) if tab == id else UiTheme.ghost_button(String(t[1]), _set_tab.bind(id))
		tabs.add_child(b)
	var content := UiTheme.vbox(10)
	body.add_child(UiTheme.scroll(content, 420))
	if tab == "look":
		_build_look(content)
	else:
		_build_decor(content)


func _set_tab(t: String) -> void:
	tab = t
	rebuild()


func _build_look(v: VBoxContainer) -> void:
	var av := Game.avatar()
	_color_row(v, "피부", "skin", AvatarBuilder.SKINS, av)
	var hairs: Array = AvatarBuilder.HAIRS.duplicate()
	var outfits: Array = AvatarBuilder.OUTFITS.duplicate()
	for it in Content.items():
		if Game.has_item(String(it["id"])):
			if it["kind"] == "hair":
				hairs.append(String(it["params"]["color"]))
			elif it["kind"] == "outfit":
				outfits.append(String(it["params"]["color"]))
	_color_row(v, "머리", "hair", hairs, av)
	_color_row(v, "옷", "outfit", outfits, av)
	for kind in [["hat", "모자"], ["pet", "펫"]]:
		var k := String(kind[0])
		v.add_child(UiTheme.label(String(kind[1]), 0, "ink", "bold"))
		var row := HFlowContainer.new()
		row.add_theme_constant_override("h_separation", 8)
		row.add_theme_constant_override("v_separation", 8)
		v.add_child(row)
		var cur := String(av.get(k, "none"))
		row.add_child(_equip_button("없음", cur == "none", func(): _equip(k, "none")))
		var owned := 0
		for it in Content.items():
			if it["kind"] == k and Game.has_item(String(it["id"])):
				owned += 1
				var iid := String(it["id"])
				row.add_child(_equip_button(String(it["name"]), cur == iid, func(): _equip(k, iid)))
		if owned == 0:
			row.add_child(UiTheme.label("상점에서 %s 살 수 있어요." % Josa.eul(String(kind[1])), -4, "ink_soft"))


func _equip_button(text: String, on: bool, cb: Callable) -> Button:
	var b := UiTheme.button(text + (" (착용 중)" if on else ""), cb, -2) if on else UiTheme.ghost_button(text, cb, -2)
	return b


func _color_row(v: VBoxContainer, title: String, key: String, colors: Array, av: Dictionary) -> void:
	v.add_child(UiTheme.label(title, 0, "ink", "bold"))
	var row := HFlowContainer.new()
	row.add_theme_constant_override("h_separation", 8)
	v.add_child(row)
	for col_s in colors:
		var col := Color(String(col_s))
		var sel := String(av.get(key, "")) == String(col_s)
		var b := Button.new()
		b.custom_minimum_size = Vector2(52, 52)
		b.tooltip_text = title
		b.text = "선택" if sel else ""
		b.add_theme_font_size_override("font_size", 12)
		b.add_theme_color_override("font_color", Color.WHITE if col.get_luminance() < 0.5 else Color.BLACK)
		b.add_theme_stylebox_override("normal", UiTheme.box(col, UiTheme.c("accent") if sel else UiTheme.c("border"), 26, 5 if sel else 2, 0))
		b.add_theme_stylebox_override("hover", UiTheme.box(col.lightened(0.1), UiTheme.c("accent"), 26, 4, 0))
		b.pressed.connect(func(): _equip(key, String(col_s)))
		row.add_child(b)


func _equip(key: String, value: String) -> void:
	Game.set_avatar_value(key, value)
	Audio.play_sfx("pop")
	rebuild()


func _build_decor(v: VBoxContainer) -> void:
	var any := false
	for it in Content.items():
		if it["kind"] != "decor":
			continue
		var iid := String(it["id"])
		var qty := Game.item_qty(iid)
		if qty <= 0:
			continue
		any = true
		var card := UiTheme.card("bg2", 10)
		var row := UiTheme.hbox(10)
		card.add_child(row)
		var l := UiTheme.label("%s  x%d (놓은 것 %d)" % [it["name"], qty, Game.placed_count(iid)], 0, "ink", "bold")
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(l)
		v.add_child(card)
	if not any:
		v.add_child(UiTheme.label("아직 장식이 없어요. 상점에서 장식을 사면 마을의 둥근 자리에 놓을 수 있어요.", 0, "ink_soft"))
	else:
		v.add_child(UiTheme.label("장식은 광장 둘레의 둥근 자리로 가서 E 키를 눌러 놓아요.", -2, "ink_soft"))
