class_name BuildShopPanel
extends ModalPanel
## 내 땅 블록 가게(W3, OD-W13 A). 공부로 번 코인으로 기본 블록 묶음·순간이동 문·날기 시간을 산다.
## 진짜 돈·뽑기 없음. 산 것은 바로 가방(build.bag)에 들어간다. W4·W5: 섬·보스로 연 블록도 판다(OD-W14 A).

var region: HomeRegion
var _msg := ""


func _ready() -> void:
	title_text = "블록 가게"
	panel_size = Vector2(900, 620)
	super._ready()


func _build() -> void:
	var top := UiTheme.hbox(12)
	top.add_child(UiTheme.label("가진 코인 %d" % Game.coins(), 0, "ink", "bold"))
	if _msg != "":
		top.add_child(UiTheme.label(_msg, -2, "primary", "bold"))
	body.add_child(top)
	# X3: 그림 카드 격자(블록은 정육면체 그림, 날기는 날개 그림)
	var grid := GridContainer.new()
	grid.name = "ShopGrid"
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	body.add_child(UiTheme.scroll(grid, 430))
	for e in BuildShop.entries(Content.build_shop(), Content.block_types(), region.session.build.unlocked()):
		grid.add_child(_card(e))
	body.add_child(UiTheme.label("코인은 배움터에서 문제를 풀면 받아요. 산 블록은 가방에 들어가요.", -4, "ink_soft"))


const TEXT_Z := 1
const ICON_Z := 3


func _card(e: Dictionary) -> Control:
	var is_block := String(e.get("kind", "")) == "blocks"
	var card := UiTheme.card("bg2", 10)
	card.custom_minimum_size = Vector2(272, 0)
	card.name = "Shop_" + String(e.get("id", "fly"))
	var row := UiTheme.hbox(10)
	card.add_child(row)
	var ic := ItemIcon.for_block(String(e["block"]), 72) if is_block else ItemIcon.for_art("fly", 72)
	ic.z_index = ICON_Z
	row.add_child(ic)
	var col := UiTheme.vbox(4)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(col)
	var n := UiTheme.label(shop_name(e), -2, "ink", "bold")
	n.z_index = TEXT_Z
	col.add_child(n)
	var have := ("가방에 %d개" % region.session.build.count(String(e["block"]))) if is_block \
		else ("남은 날기 %s" % time_text(region.session.build.fly_left()))
	var info := UiTheme.label("%d코인 · %s" % [int(e["price"]), have], -4, "ink_soft")
	info.z_index = TEXT_Z
	col.add_child(info)
	var b := UiTheme.button("사기", _buy.bind(e), -4)
	b.disabled = Game.coins() < int(e["price"]) or region.session.read_only
	col.add_child(b)
	return card


static func shop_name(e: Dictionary) -> String:
	if String(e.get("kind", "")) == "fly":
		return String(e.get("name", "날기"))
	var bname := String(Content.block_types().def(String(e.get("block", ""))).get("name", ""))
	return "%s %d개" % [bname, int(e.get("count", 1))]


static func time_text(sec: float) -> String:
	var s := int(ceilf(sec))
	return "%d분 %02d초" % [s / 60, s % 60]


func _buy(e: Dictionary) -> void:
	var r := region.session.buy(e, Progression.spend_coins)
	if r["ok"]:
		Audio.play_sfx("coin")
		_msg = "%s을(를) 샀어요." % shop_name(e)
		Game.mark_dirty()
		region.build_state_changed.emit()
	else:
		Audio.play_sfx("wrong")
		_msg = LandSession.reason_text(String(r["reason"]))
	rebuild()
