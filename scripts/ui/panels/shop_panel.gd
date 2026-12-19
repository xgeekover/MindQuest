class_name ShopPanel
extends ModalPanel
## 상점: 게임 코인으로만 산다. 현금 결제·뽑기(확률형)·광고 없음(ADR-005). 가격과 받을 물건을 미리 보여 준다.

const KINDS := [["hat", "모자"], ["outfit", "옷"], ["hair", "머리색"], ["gear", "소품·신발"], ["pet", "펫"], ["decor", "장식"],
		["furniture", "가구"], ["floor", "바닥"]]
## 한 칸에 여러 종류를 함께 보여 주는 칸(E6: 탭 수를 늘리지 않으려고 액세서리·신발을 한 칸에).
const GROUPS := {"gear": ["accessory", "shoes"], "outfit": ["outfit", "pattern"]}   # V2: 옷 칸에 옷 무늬도
const TEXT_Z_BODY := 1
const TEXT_Z_BOLD := 2
const THUMB_Z := 3
var kind := "hat"
var _msg := ""


func _ready() -> void:
	title_text = "상점"
	freeze_world = true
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
		if not String(it["kind"]) in GROUPS.get(kind, [kind]):
			continue
		grid.add_child(_item_card(it))
	body.add_child(UiTheme.scroll(grid, 430))


func _item_card(it: Dictionary) -> Control:
	var iid := String(it["id"])
	var card := UiTheme.card("bg2", 12)
	card.custom_minimum_size = Vector2(320, 0)
	var v := UiTheme.vbox(6)
	card.add_child(v)
	var top := UiTheme.hbox(10)
	v.add_child(top)
	var col := Color(String(it.get("params", {}).get("color", "#bdbdbd")))
	top.add_child(_preview(it, col))
	var info := UiTheme.vbox(4)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(info)
	# 드로우콜 묶기(R-15): 카드마다 상자·그림·굵은 글씨·보통 글씨가 번갈아 그려지면 그릴 때마다 묶음이 끊긴다.
	# 이름·가격 글씨를 같은 층(z)끼리 모아 마지막에 그리면 카드 수와 상관없이 글씨 묶음이 2개로 준다.
	var name_l := UiTheme.label(String(it["name"]), 2, "ink", "bold")
	name_l.z_index = TEXT_Z_BOLD
	info.add_child(name_l)
	var price := int(it.get("price", 0))
	var lvl := int(it.get("level", 1))
	var price_l := UiTheme.label("%d 코인" % price + ("" if lvl <= 1 else " · 레벨 %d부터" % lvl), -2, "ink_soft")
	price_l.z_index = TEXT_Z_BODY
	info.add_child(price_l)
	if it.has("desc"):
		var d := UiTheme.label(String(it["desc"]), -4, "ink_soft")
		d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		d.z_index = TEXT_Z_BODY
		info.add_child(d)
	var owned := Game.has_item(iid)
	var stack := kind in Progression.STACKABLE_KINDS
	var locked := Progression.locked_reason(it)
	if owned and not stack:
		var b := UiTheme.ghost_button("가지고 있어요", Callable(), -2)
		b.disabled = true
		v.add_child(b)
	elif locked != "":
		var b := UiTheme.ghost_button("아직 잠겨 있어요", Callable(), -2)
		b.disabled = true
		v.add_child(b)
	else:
		var row := UiTheme.hbox(6)
		v.add_child(row)
		var label := "사기" if not owned else "하나 더 사기 (가진 것 %d)" % Game.item_qty(iid)
		var b := UiTheme.button(label, _buy.bind(iid, 1), -2)
		b.disabled = Game.coins() < price or Game.level() < lvl
		row.add_child(b)
		if kind == "floor":
			var b10 := UiTheme.ghost_button("10개 사기 (%d 코인)" % (price * 10), _buy.bind(iid, 10), -4)
			b10.disabled = Game.coins() < price * 10 or Game.level() < lvl
			row.add_child(b10)
	return card


## 아이템 미리보기 그림(실제 게임 모델). 그림을 만들 수 없는 환경이면 예전처럼 글자 동그라미.
func _preview(it: Dictionary, col: Color) -> Control:
	if not ItemThumbStudio.can_render():
		return UiTheme.badge(String(it["name"]).substr(0, 1), col, 44)
	var holder := PanelContainer.new()
	holder.add_theme_stylebox_override("panel", UiTheme.box(UiTheme.c("bg"), col.darkened(0.1), 16, 2, 0))
	holder.custom_minimum_size = Vector2(84, 84)
	holder.tooltip_text = String(it["name"])
	# 그림이 준비되기 전 잠깐은 첫 글자를 보여 준다(빈 칸이 보이지 않게)
	var letter := UiTheme.label(String(it["name"]).substr(0, 1), 8, "ink_soft", "title")
	letter.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	letter.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	holder.add_child(letter)
	var t := Thumb.new()
	t.z_index = THUMB_Z   # 그림도 따로 모으면 상자·버튼 바탕이 카드끼리 한 묶음으로 그려진다
	t.placeholder = letter
	t.setup(it)
	holder.add_child(t)
	return holder


class Thumb extends TextureRect:
	var key := ""
	var placeholder: Control

	func setup(it: Dictionary) -> void:
		expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		custom_minimum_size = Vector2(80, 80)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		key = ItemThumbStudio.key_for(it)
		texture = ItemThumbStudio.cached(it)
		if texture and placeholder:
			placeholder.visible = false
		if texture == null:
			var st := ItemThumbStudio.studio(Engine.get_main_loop() as SceneTree)
			st.thumb_ready.connect(_on_ready)
			st.request(it)

	func _on_ready(k: String, tex: Texture2D) -> void:
		if k == key:
			texture = tex
			if placeholder and is_instance_valid(placeholder):
				placeholder.visible = false


func _set_kind(k: String) -> void:
	kind = k
	_msg = ""
	rebuild()


func _buy(iid: String, qty: int = 1) -> void:
	var err := Progression.buy_item(iid, qty)
	if err == "":
		var it := Content.item(iid)
		var where := "가방에서 착용해 보세요."
		if kind == "decor":
			where = "마을의 둥근 자리나 내 집에 놓아 보세요."
		elif kind in ["furniture", "floor"]:
			where = "내 집에서 '꾸미기'를 눌러 놓아 보세요."
		_msg = "%s %s샀어요! %s" % [Josa.eul(String(it["name"])), "" if qty == 1 else "%d개 " % qty, where]
		Audio.play_sfx("coin")
	else:
		_msg = err
		Audio.play_sfx("wrong")
	rebuild()
