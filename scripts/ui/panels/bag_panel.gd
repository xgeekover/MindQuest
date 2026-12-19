class_name BagPanel
extends ModalPanel
## 가방: 색깔(피부·머리·옷), 입기(가진 모자·액세서리·신발·펫), 옷장 세트 3개, 펫 돌보기·성장,
## 탐험 도구, 가진 장식 목록. E6에서 액세서리·신발·세트·펫·도구 칸을 더했다.
## 색깔과 입기를 한 칸에 모으면 버튼이 많아 드로우콜이 300을 넘어서(R-15) 두 칸으로 나눴다.

## V2: "꾸미기"(머리·얼굴·옷 모양·피부, 무료)와 "입기"(가진 모자·장식 3칸·무늬·신발·펫)
const TABS := [["look", "꾸미기"], ["wear", "입기"], ["sets", "옷장 세트"], ["pet", "펫"], ["tools", "도구"], ["decor", "장식·가구"]]
## 미리보기를 함께 보여 주는 칸
const PREVIEW_TABS := ["look", "wear", "sets", "pet"]
## 입기 칸(키, 이름, 아이템 종류). 장식은 칸마다 그 칸에 맞는 장식만 보인다(V2, 장식 3칸).
const EQUIP_KINDS := [["hat", "모자", "hat"], ["acc_head", "머리 장식", "accessory"], ["acc_face", "얼굴 장식", "accessory"],
	["acc_body", "몸 장식", "accessory"], ["pattern", "옷 무늬", "pattern"], ["shoes", "신발", "shoes"], ["pet", "펫", "pet"]]

var tab := "look"
## 지도처럼 다른 창을 여는 곳(main). 없으면(테스트) 지도 버튼은 아무것도 하지 않는다.
var host: Node
var _msg := ""
var _jar_open := false
var preview: AvatarPreview
## 꾸미기 칸 안의 작은 칸(추천·머리·얼굴·옷·피부). 다시 그려도 유지한다.
var look_page := "presets"
var editor: LookEditor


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


## V2 꾸미기: 머리 모양·얼굴·옷 모양·피부·색(모두 무료). 고를 때마다 미리보기만 다시 그린다.
func _build_colors(v: VBoxContainer) -> void:
	editor = LookEditor.new()
	editor.page = look_page
	editor.get_look = Game.avatar
	editor.set_value = _set_look_value
	editor.on_changed = _look_changed
	editor.on_page = func(p: String):
		look_page = p
		editor.page = p
		editor.rebuild()
	v.add_child(editor)


func _set_look_value(key: String, value: String) -> void:
	if Character.can_wear(key, value):
		Game.set_avatar_value(key, value)


func _look_changed() -> void:
	Audio.play_sfx("pop")
	Game.mark_dirty()
	if editor:
		editor.rebuild()
	if preview:
		preview.refresh()


## X3(Joon 2026-12-19 "가방…물건 등도 시각적으로"): 칸마다 가진 물건을 그림 타일로 보여 주고 눌러서 입는다.
## (V2까지는 펼침 목록 하나였다: R-15 드로우콜. 타일 글씨·그림을 층(z)별로 모아 묶음이 타일 수만큼 늘지 않게 한다.)
const TILE := Vector2(112, 128)
const TILE_TEXT_Z := 1
const TILE_ICON_Z := 3


func _build_wear(v: VBoxContainer) -> void:
	var av := Game.avatar()
	var look := AvatarLook.resolve(av, BlockAvatarBuilder.legacy_slot(av))
	for kind in EQUIP_KINDS:
		var k := String(kind[0])
		var item_kind := String(kind[2])
		var owned: Array = []
		for it in Content.items():
			if it["kind"] == item_kind and Game.has_item(String(it["id"])) \
					and (item_kind != "accessory" or Character.can_wear(k, String(it["id"]))):
				owned.append(it)
		var head := UiTheme.hbox(10)
		v.add_child(head)
		head.add_child(UiTheme.label(String(kind[1]), 0, "ink", "bold"))
		if owned.is_empty():
			head.add_child(UiTheme.label("상점에서 %s 살 수 있어요." % Josa.eul(String(kind[1])), -4, "ink_soft"))
			continue
		var cur := String(look.get(k, av.get(k, "none")))
		var flow := HFlowContainer.new()
		flow.name = "Pick_" + k
		flow.add_theme_constant_override("h_separation", 8)
		flow.add_theme_constant_override("v_separation", 8)
		v.add_child(flow)
		flow.add_child(_tile("없음", null, cur == "none", _equip.bind(k, "none"), "Wear_%s_none" % k))
		for it in owned:
			var iid := String(it["id"])
			var label := String(it["name"])
			if k == "pet":
				label += "\n" + PetRules.stage_name(Character.pet_stage(iid))
			flow.add_child(_tile(label, it, cur == iid, _equip.bind(k, iid), "Wear_%s_%s" % [k, iid]))


## 그림 + 이름 타일 버튼. 고른 것은 채운 버튼으로 보인다. it이 null이면 "없음" 그림.
func _tile(text: String, it, selected: bool, cb: Callable, node_name: String = "") -> Button:
	var b := UiTheme.button("", cb, -4) if selected else UiTheme.ghost_button("", cb, -4)
	b.custom_minimum_size = TILE
	b.tooltip_text = text.replace("\n", " ")
	if node_name != "":
		b.name = node_name
	var col := UiTheme.vbox(2)
	col.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	col.offset_top = 6
	col.offset_bottom = -4
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	b.add_child(col)
	var ic: ItemIcon = ItemIcon.for_art("none", 72) if it == null else ItemIcon.for_item(it, 72)
	ic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	ic.z_index = TILE_ICON_Z
	col.add_child(ic)
	var l := UiTheme.label(text, -6, "ink" if not selected else "primary_ink", "bold" if selected else "body")
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(TILE.x - 10, 0)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.z_index = TILE_TEXT_Z
	col.add_child(l)
	return b


func _equip(key: String, value: String) -> void:
	if key in ["acc_head", "acc_face", "acc_body"]:
		# 옛 장식 한 칸(accessory)에서 새 장식 3칸으로 옮긴다: 지금 보이는 칸 값을 적고 옛 칸은 비운다.
		var look := AvatarLook.resolve(Game.avatar(), BlockAvatarBuilder.legacy_slot(Game.avatar()))
		for s in ["acc_head", "acc_face", "acc_body"]:
			Game.set_avatar_value(s, String(look[s]))
		Game.set_avatar_value("accessory", "none")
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
	if s.has("hair_style"):
		parts.append(AvatarLook.name_of(String(s["hair_style"])))
		var one := String(s.get("onepiece", "none"))
		parts.append(AvatarLook.name_of(one) if one != "none" else "%s·%s" % [AvatarLook.name_of(String(s.get("top_style", "tee"))), AvatarLook.name_of(String(s.get("bottom_style", "pants")))])
	for k in [["hat", "모자"], ["accessory", "장식"], ["acc_head", "머리 장식"], ["acc_face", "얼굴 장식"], ["acc_body", "몸 장식"], ["shoes", "신발"]]:
		var v := String(s.get(String(k[0]), "none"))
		if v == "none" and String(k[0]) != "hat":
			continue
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
		var l := UiTheme.label("지금 데리고 다니는 펫이 없어요. 입기 칸이나 아래 가진 펫에서 고르거나, 상점에서 데려올 수 있어요.", 0, "ink_soft")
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
	# 가진 펫 모두(X3: 그림 타일, 누르면 그 펫을 데리고 다닌다)
	var pets: Array = []
	for it in Content.items():
		if String(it["kind"]) == "pet" and Game.has_item(String(it["id"])):
			pets.append(it)
	if pets.size() > 0:
		v.add_child(UiTheme.label("가진 펫 (누르면 데리고 다녀요)", 0, "ink", "bold"))
		var flow := HFlowContainer.new()
		flow.name = "OwnedPets"
		flow.add_theme_constant_override("h_separation", 8)
		flow.add_theme_constant_override("v_separation", 8)
		v.add_child(flow)
		for it in pets:
			var iid := String(it["id"])
			flow.add_child(_tile("%s\n%s" % [it["name"], PetRules.stage_name(Character.pet_stage(iid))], it, iid == pid,
				_equip.bind("pet", iid), "Pet_" + iid))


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


## X3: 모험 도구도 그림과 함께(어디서 받는지는 보스 세계 이름으로)
static func _adv_tool_where(iid: String) -> String:
	for w in Content.adv_worlds():
		if String(w.get("reward_tool", "")) == iid:
			return "%s 보스와 친구가 되면 받아요." % String(w.get("title", ""))
	return "모험에서 받을 수 있어요."


func _build_tools(v: VBoxContainer) -> void:
	v.add_child(UiTheme.label("도구는 퀘스트와 모험으로 받아요. 팔지 않고 잃어버리지도 않아요.", -2, "ink_soft"))
	var ids: Array = Character.TOOL_IDS.duplicate()
	for t in [Adventure.BOOTS, Adventure.LANTERN, Adventure.GLOVES]:
		if not Content.item(t).is_empty():
			ids.append(t)
	for iid in ids:
		var it := Content.item(String(iid))
		if it.is_empty():
			continue
		var have := Character.has_tool(String(iid))
		var card := UiTheme.card("bg2", 12)
		v.add_child(card)
		var line := UiTheme.hbox(12)
		card.add_child(line)
		var ic := ItemIcon.for_item(it, 76)
		ic.name = "ToolIcon_" + String(iid)
		ic.modulate = Color(1, 1, 1, 1.0 if have else 0.35)   # 없는 도구는 흐리게
		line.add_child(ic)
		var col := UiTheme.vbox(6)
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line.add_child(col)
		col.add_child(UiTheme.label(String(it["name"]) + ("" if have else " (아직 없어요)"), 2, "ink" if have else "ink_soft", "bold"))
		var where := String(TOOL_WHERE.get(iid, "")) if TOOL_WHERE.has(iid) else _adv_tool_where(String(iid))
		var d := UiTheme.label(String(it.get("desc", "")) if have else where, -2, "ink_soft")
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
	var grid := GridContainer.new()
	grid.name = "DecorGrid"
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	var any := false
	for it in Content.items():
		if not String(it["kind"]) in ["decor", "furniture", "floor"]:
			continue
		var iid := String(it["id"])
		var qty := Game.item_qty(iid)
		if qty <= 0:
			continue
		any = true
		# X3: 그림 카드(그림·이름·가진 수·놓은 수)
		var card := UiTheme.card("bg2", 10)
		card.name = "Decor_" + iid
		card.custom_minimum_size = Vector2(196, 0)
		var col := UiTheme.vbox(4)
		card.add_child(col)
		var ic := ItemIcon.for_item(it, 88)
		ic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		ic.z_index = TILE_ICON_Z
		col.add_child(ic)
		var n := UiTheme.label(String(it["name"]), -2, "ink", "bold")
		n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		n.z_index = TILE_TEXT_Z
		col.add_child(n)
		var q := UiTheme.label("%d개 · 놓은 것 %d" % [qty, Game.placed_count(iid)], -4, "ink_soft")
		q.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		q.z_index = TILE_TEXT_Z
		col.add_child(q)
		grid.add_child(card)
	if not any:
		v.add_child(UiTheme.label("아직 장식이나 가구가 없어요. 상점에서 사면 마을의 둥근 자리나 내 집에 놓을 수 있어요.", 0, "ink_soft"))
	else:
		v.add_child(grid)
		var tip := UiTheme.label("장식은 광장 둘레의 둥근 자리에, 가구·바닥은 내 집에서 '꾸미기'를 눌러 놓아요. 장식은 내 집에도 놓을 수 있어요.", -2, "ink_soft")
		tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		v.add_child(tip)
