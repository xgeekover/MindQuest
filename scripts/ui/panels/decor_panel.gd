class_name DecorPanel
extends ModalPanel
## 장식 자리 하나에 가진 장식을 놓거나 치운다.

var plot := 0


func _ready() -> void:
	title_text = "장식 꾸미기 (%d번 자리)" % (plot + 1)
	panel_size = Vector2(820, 480)
	super._ready()


func _build() -> void:
	var cur := String(Game.decor().get(str(plot), ""))
	body.add_child(UiTheme.label("지금: %s" % (Content.item(cur).get("name", "") if cur != "" else "비어 있어요"), 0, "ink", "bold"))
	var flow := HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", 10)
	flow.add_theme_constant_override("v_separation", 10)
	var any := false
	for it in Content.items():
		if it["kind"] != "decor":
			continue
		var iid := String(it["id"])
		var qty := Game.item_qty(iid)
		if qty <= 0:
			continue
		any = true
		var free := qty - Game.placed_count(iid) + (1 if cur == iid else 0)
		var b := UiTheme.ghost_button("%s (남은 %d)" % [it["name"], maxi(free - (1 if cur == iid else 0), 0)], _place.bind(iid))
		b.disabled = free <= 0 or cur == iid
		flow.add_child(b)
	body.add_child(UiTheme.scroll(flow, 220))
	if not any:
		body.add_child(UiTheme.label("가진 장식이 없어요. 상점의 '장식' 칸에서 살 수 있어요.", -2, "ink_soft"))
	var row := UiTheme.hbox(12)
	body.add_child(row)
	if cur != "":
		row.add_child(UiTheme.ghost_button("치우기", _place.bind("")))
	row.add_child(UiTheme.spacer())
	row.add_child(UiTheme.button("완료", close))


func _place(iid: String) -> void:
	if Game.place_decor(plot, iid):
		Audio.play_sfx("pop")
		Game.save_now()
	rebuild()
