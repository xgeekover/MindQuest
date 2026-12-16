class_name ShopPanel
extends ModalPanel
## 상점: 게임 코인으로만 산다. 현금 결제·뽑기(확률형)·광고 없음(ADR-005). 가격과 받을 물건을 미리 보여 준다.

const KINDS := [["hat", "모자"], ["outfit", "옷"], ["hair", "머리색"], ["pet", "펫"], ["decor", "장식"]]
var kind := "hat"
var _msg := ""


func _ready() -> void:
	title_text = "상점"
	super._ready()


func _build() -> void:
	var tabs := UiTheme.hbox(8)
	body.add_child(tabs)
	for k in KINDS:
		var id := String(k[0])
		tabs.add_child(UiTheme.button(String(k[1]), _set_kind.bind(id)) if kind == id else UiTheme.ghost_button(String(k[1]), _set_kind.bind(id)))
	tabs.add_child(UiTheme.spacer())
	tabs.add_child(UiTheme.label("가진 코인: %d" % Game.coins(), 0, "ink", "bold"))
	if _msg != "":
		body.add_child(UiTheme.label(_msg, -2, "primary", "bold"))
	var grid := GridContainer.new()
	grid.columns = 3
	for it in Content.items():
		if String(it["kind"]) != kind:
			continue
		grid.add_child(_item_card(it))
	body.add_child(UiTheme.scroll(grid, 430))


func _item_card(it: Dictionary) -> Control:
	var iid := String(it["id"])
	var card := UiTheme.card("bg2", 12)
	card.custom_minimum_size = Vector2(320, 0)
	var v := UiTheme.vbox(6)
	card.add_child(v)
	var top := UiTheme.hbox(8)
	v.add_child(top)
	var col := Color(String(it.get("params", {}).get("color", "#bdbdbd")))
	top.add_child(UiTheme.badge(String(it["name"]).substr(0, 1), col, 44))
	top.add_child(UiTheme.label(String(it["name"]), 2, "ink", "bold"))
	var price := int(it.get("price", 0))
	var lvl := int(it.get("level", 1))
	v.add_child(UiTheme.label("%d 코인" % price + ("" if lvl <= 1 else " · 레벨 %d부터" % lvl), -2, "ink_soft"))
	var owned := Game.has_item(iid)
	if owned and kind != "decor":
		var b := UiTheme.ghost_button("가지고 있어요", Callable(), -2)
		b.disabled = true
		v.add_child(b)
	else:
		var label := "사기" if not owned else "하나 더 사기 (가진 것 %d)" % Game.item_qty(iid)
		var b := UiTheme.button(label, _buy.bind(iid), -2)
		b.disabled = Game.coins() < price or Game.level() < lvl
		v.add_child(b)
	return card


func _set_kind(k: String) -> void:
	kind = k
	_msg = ""
	rebuild()


func _buy(iid: String) -> void:
	var err := Progression.buy_item(iid)
	if err == "":
		var it := Content.item(iid)
		_msg = "%s 샀어요! %s" % [Josa.eul(String(it["name"])), "가방에서 착용해 보세요." if kind != "decor" else "마을의 둥근 자리에 놓아 보세요."]
		Audio.play_sfx("coin")
	else:
		_msg = err
		Audio.play_sfx("wrong")
	rebuild()
