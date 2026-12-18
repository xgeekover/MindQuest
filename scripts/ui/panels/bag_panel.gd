class_name BagPanel
extends ModalPanel
## 가방: 색깔(피부·머리·옷), 입기(가진 모자·액세서리·신발·펫), 옷장 세트 3개, 펫 돌보기·성장,
## 탐험 도구, 가진 장식 목록. E6에서 액세서리·신발·세트·펫·도구 칸을 더했다.
## 색깔과 입기를 한 칸에 모으면 버튼이 많아 드로우콜이 300을 넘어서(R-15) 두 칸으로 나눴다.

const TABS := [["look", "색깔"], ["wear", "입기"], ["sets", "옷장 세트"], ["pet", "펫"], ["tools", "도구"], ["decor", "장식·가구"]]
## 미리보기를 함께 보여 주는 칸
const PREVIEW_TABS := ["look", "wear", "sets", "pet"]
const EQUIP_KINDS := [["hat", "모자"], ["accessory", "액세서리"], ["shoes", "신발"], ["pet", "펫"]]

var tab := "look"
## 지도처럼 다른 창을 여는 곳(main). 없으면(테스트) 지도 버튼은 아무것도 하지 않는다.
var host: Node
var _msg := ""
var _jar_open := false
var preview: AvatarPreview


func _ready() -> void:
	title_text = "가방"
	freeze_world = true
	super._ready()


func _build() -> void:
	var tabs := UiTheme.hbox(8)
	body.add_child(tabs)
	for t in TABS:
		var id := String(t[0])
		var b := UiTheme.button(String(t[1]), _set_tab.bind(id)) if tab == id else UiTheme.ghost_button(String(t[1]), _set_tab.bind(id))
		tabs.add_child(b)
	if _msg != "":
		body.add_child(UiTheme.label(_msg, -2, "primary", "bold"))
	var content := UiTheme.vbox(10)
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if tab in PREVIEW_TABS:
		# 왼쪽에 미리보기, 오른쪽에 고르는 칸
		var row := UiTheme.hbox(14)
		body.add_child(row)
		preview = AvatarPreview.new()
		row.add_child(preview)
		var sc := UiTheme.scroll(content, 400)
		sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(sc)
	else:
		preview = null
		body.add_child(UiTheme.scroll(content, 420))
	match tab:
		"look":
			_build_colors(content)
		"wear":
			_build_wear(content)
		"sets":
			_build_sets(content)
		"pet":
			_build_pet(content)
		"tools":
			_build_tools(content)
		_:
			_build_decor(content)


func _set_tab(t: String) -> void:
	tab = t
	_msg = ""
	rebuild()


func _build_colors(v: VBoxContainer) -> void:
	var av := Game.avatar()
	_color_row(v, "피부", "skin", AvatarBuilder.SKINS, av)
	_color_row(v, "머리", "hair", Character.color_choices("hair"), av)
	_color_row(v, "옷", "outfit", Character.color_choices("outfit"), av)


## 칸마다 고르기 상자 하나로 보여 준다. 가진 물건이 늘어도 버튼이 늘지 않아 화면 그리기 부담이
## 일정하다(R-15: 물건마다 버튼을 두면 드로우콜이 300을 넘었다).
func _build_wear(v: VBoxContainer) -> void:
	var av := Game.avatar()
	for kind in EQUIP_KINDS:
		var k := String(kind[0])
		var row := UiTheme.hbox(10)
		v.add_child(row)
		var name_l := UiTheme.label(String(kind[1]), 0, "ink", "bold")
		name_l.custom_minimum_size = Vector2(90, 0)
		row.add_child(name_l)
		var ids: Array = ["none"]
		var names: Array = ["없음"]
		for it in Content.items():
			if it["kind"] == k and Game.has_item(String(it["id"])):
				ids.append(String(it["id"]))
				var label := String(it["name"])
				if k == "pet":
					label += " · " + PetRules.stage_name(Character.pet_stage(String(it["id"])))
				names.append(label)
		if ids.size() == 1:
			row.add_child(UiTheme.label("상점에서 %s 살 수 있어요." % Josa.eul(String(kind[1])), -4, "ink_soft"))
			continue
		var pick := OptionButton.new()
		pick.name = "Pick_" + k
		pick.custom_minimum_size = Vector2(260, UiTheme.min_button_height())
		pick.add_theme_font_size_override("font_size", UiTheme.body_size() - 2)
		pick.tooltip_text = "%s 고르기" % String(kind[1])
		for i in names.size():
			pick.add_item(String(names[i]), i)
		var cur := String(av.get(k, "none"))
		pick.select(maxi(0, ids.find(cur)))
		pick.get_popup().add_theme_font_size_override("font_size", UiTheme.body_size())
		pick.item_selected.connect(func(idx: int): _equip(k, String(ids[idx])))
		row.add_child(pick)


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


# ---------------------------------------------------------------- 옷장 세트 (E6)

func _build_sets(v: VBoxContainer) -> void:
	var tip := UiTheme.label("지금 모습을 세트에 담아 두면 언제든 한 번에 갈아입을 수 있어요. 펫은 세트에 들어가지 않아요.", -2, "ink_soft")
	tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(tip)
	var now := Character.look_now()
	for i in WardrobeSlice.SET_COUNT:
		var s := Character.get_set(i)
		var card := UiTheme.card("bg2", 12)
		v.add_child(card)
		var col := UiTheme.vbox(6)
		card.add_child(col)
		var head := UiTheme.hbox(10)
		col.add_child(head)
		head.add_child(UiTheme.label("세트 %d" % (i + 1), 2, "ink", "bold"))
		if not s.is_empty() and s == now:
			head.add_child(UiTheme.label("지금 입고 있어요", -2, "success", "bold"))
		col.add_child(UiTheme.label(_set_summary(s), -2, "ink_soft"))
		var row := UiTheme.hbox(8)
		col.add_child(row)
		row.add_child(UiTheme.ghost_button("지금 모습 담기" if s.is_empty() else "지금 모습으로 바꾸기", _save_set.bind(i), -2))
		var wear := UiTheme.button("입기", _wear_set.bind(i), -2)
		wear.disabled = s.is_empty() or s == now
		row.add_child(wear)


func _set_summary(s: Dictionary) -> String:
	if s.is_empty():
		return "비어 있어요."
	var parts: Array = []
	for k in [["hat", "모자"], ["accessory", "액세서리"], ["shoes", "신발"]]:
		var v := String(s.get(String(k[0]), "none"))
		parts.append("%s: %s" % [k[1], "없음" if v == "none" else String(Content.item(v).get("name", "없음"))])
	return " · ".join(parts)


func _save_set(i: int) -> void:
	if Character.save_set(i):
		_msg = "세트 %d에 지금 모습을 담았어요." % (i + 1)
		Audio.play_sfx("pop")
	rebuild()


func _wear_set(i: int) -> void:
	if Character.wear_set(i):
		_msg = "세트 %d로 갈아입었어요." % (i + 1)
		Audio.play_sfx("pop")
	rebuild()


# ---------------------------------------------------------------- 펫 (E6)

func _build_pet(v: VBoxContainer) -> void:
	var pid := Character.current_pet()
	if pid == "":
		var l := UiTheme.label("지금 데리고 다니는 펫이 없어요. 꾸미기에서 펫을 고르거나 상점에서 데려올 수 있어요.", 0, "ink_soft")
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		v.add_child(l)
	else:
		var it := Content.item(pid)
		var pr := Character.pet_progress(pid)
		v.add_child(UiTheme.label("%s · %s" % [it.get("name", ""), pr["name"]], 4, "ink", "bold"))
		if int(pr["to"]) >= 0:
			var bar := UiTheme.progress(int(pr["pts"]) - int(pr["from"]), int(pr["to"]) - int(pr["from"]))
			bar.custom_minimum_size = Vector2(420, 22)
			v.add_child(bar)
			v.add_child(UiTheme.label("다음 단계까지 성장 점수 %d / %d" % [int(pr["pts"]), int(pr["to"])], -2, "ink_soft"))
		else:
			v.add_child(UiTheme.label("다 자랐어요! 성장 점수 %d" % int(pr["pts"]), -2, "success", "bold"))
		v.add_child(UiTheme.label("함께 가 본 곳 %d곳 · 친밀도 %d / %d" % [int(pr["places"]), int(pr["affinity"]), PetRules.AFFINITY_MAX], -2, "ink_soft"))
		var how := UiTheme.label("펫을 데리고 공부하면 3점, 놀이·창작은 1점, 처음 가 보는 곳은 2점이 올라요. 며칠 쉬어도 줄지 않아요.", -2, "ink_soft")
		how.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		v.add_child(how)
		var row := UiTheme.hbox(8)
		v.add_child(row)
		for a in ["pat", "play", "treat"]:
			row.add_child(UiTheme.ghost_button(String(Character.CARE_TEXT[a]), _care.bind(a), -2))
		v.add_child(UiTheme.label("돌보기는 공짜예요. 친밀도만 오르고, 안 해도 괜찮아요.", -4, "ink_soft"))
	# 가진 펫 모두의 단계
	var others: Array = []
	for it in Content.items():
		if String(it["kind"]) == "pet" and Game.has_item(String(it["id"])):
			others.append("%s %s" % [it["name"], PetRules.stage_name(Character.pet_stage(String(it["id"])))])
	if others.size() > 0:
		var l2 := UiTheme.label("가진 펫: " + " · ".join(others), -2, "ink")
		l2.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		v.add_child(l2)


func _care(action: String) -> void:
	_msg = Character.care(action)
	Audio.play_sfx("pop")
	rebuild()


# ---------------------------------------------------------------- 탐험 도구 (E6)

const TOOL_WHERE := {
	"tool_magnifier": "과학 연구소의 새싹 박사에게 받을 수 있어요(과학 연구소 1단계 복구 뒤).",
	"tool_map": "역사 박물관의 시간 큐레이터에게 받을 수 있어요(역사 박물관 1단계 복구 뒤).",
	"tool_jar": "하람이와 친해지면(하트 1개) 하람이에게 받을 수 있어요.",
}


func _build_tools(v: VBoxContainer) -> void:
	v.add_child(UiTheme.label("도구는 퀘스트로 받아요. 팔지 않고 잃어버리지도 않아요.", -2, "ink_soft"))
	for iid in Character.TOOL_IDS:
		var it := Content.item(String(iid))
		if it.is_empty():
			continue
		var have := Character.has_tool(String(iid))
		var card := UiTheme.card("bg2", 12)
		v.add_child(card)
		var col := UiTheme.vbox(6)
		card.add_child(col)
		col.add_child(UiTheme.label(String(it["name"]) + ("" if have else " (아직 없어요)"), 2, "ink" if have else "ink_soft", "bold"))
		var d := UiTheme.label(String(it.get("desc", "")) if have else String(TOOL_WHERE.get(iid, "")), -2, "ink_soft")
		d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		col.add_child(d)
		if not have:
			continue
		match String(iid):
			"tool_map":
				col.add_child(UiTheme.button("지도 펼치기", _open_map, -2))
			"tool_jar":
				col.add_child(UiTheme.ghost_button("채집통 닫기" if _jar_open else "채집통 열어 보기", _toggle_jar, -2))
				if _jar_open:
					for row in Character.jar_summary():
						col.add_child(UiTheme.label("%s: 도감 카드 %d / %d" % [row["name"], int(row["have"]), int(row["total"])], -2, "ink"))
			"tool_magnifier":
				# E7: 탐험 지역에 들고 가면 숨은 표식이 보인다. 지역별로 찾은 탐험 카드 수를 보여 준다.
				if Content.regions().is_empty():
					col.add_child(UiTheme.label("탐험 지역이 생기면 쓸 수 있어요.", -2, "ink"))
				for r in Content.regions():
					var rid := String(r["id"])
					var txt := "%s: 탐험 카드 %d / %d" % [r.get("name", rid), Explore.found_count(rid), Explore.marker_total(rid)]
					if not Explore.is_open(rid):
						txt = "%s: 아직 닫힌 길이에요" % r.get("name", rid)
					col.add_child(UiTheme.label(txt, -2, "ink"))


## 지도를 펴는 동안 가방 창은 숨긴다. 두 창을 겹쳐 그리면 드로우콜이 300을 넘는다(R-15).
func _open_map() -> void:
	if host and host.has_method("open_modal"):
		var m: ModalPanel = host.open_modal(MapPanel.new())
		visible = false
		m.closed.connect(func():
			if is_instance_valid(self):
				visible = true)


func _toggle_jar() -> void:
	_jar_open = not _jar_open
	rebuild()


# ---------------------------------------------------------------- 장식·가구

func _build_decor(v: VBoxContainer) -> void:
	var any := false
	for it in Content.items():
		if not String(it["kind"]) in ["decor", "furniture", "floor"]:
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
		v.add_child(UiTheme.label("아직 장식이나 가구가 없어요. 상점에서 사면 마을의 둥근 자리나 내 집에 놓을 수 있어요.", 0, "ink_soft"))
	else:
		v.add_child(UiTheme.label("장식은 광장 둘레의 둥근 자리에, 가구·바닥은 내 집에서 '꾸미기'를 눌러 놓아요. 장식은 내 집에도 놓을 수 있어요.", -2, "ink_soft"))
