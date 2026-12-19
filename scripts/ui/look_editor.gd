class_name LookEditor
extends VBoxContainer
## 블록 캐릭터 꾸미기 칸(그래픽 개편 V2, docs/visual/02 §8). 가방의 "꾸미기"와 캐릭터 만들기에서 함께 쓴다.
## - 부품에 성별 구분이 없다. 머리 모양·얼굴·옷 모양·피부·기본 색은 모두 무료(OD-V04 A).
## - 단축키 없이 화면 버튼만 쓴다. 버튼은 최소 72px, 이름은 한글로 쓰고 고르면 읽어 주기로 이름을 말한다.
## - 값을 바꾸는 일은 부르는 쪽이 한다(set_value). 가방은 Game에, 캐릭터 만들기는 자기 사전에 쓴다.
## - 머리 모양·옷 모양·추천 모양 버튼 그림은 ItemThumbStudio가 고정 색으로 한 번 그려 캐시한다.

const PAGES := [["presets", "추천"], ["hair", "머리"], ["face", "얼굴"], ["clothes", "옷"], ["skin", "피부"]]
const THUMB_BASE := {"skin": "#e0ac83", "hair": "#4a3020", "outfit": "#5c6bc0", "bottom": "#3d4a66",
	"hat": "none", "pet": "none"}
const ICON_DIR := "res://assets/faces/icons/"
const BTN := Vector2(104, 112)
const SWATCH := 52

## 추천 모양 12개(피부는 바꾸지 않는다. 피부는 "피부" 칸에서 따로 고른다). 머리 모양·옷·얼굴이 고르게 섞이게 짰다.
const PRESETS := [
	{"name": "탐험가", "hair_style": "short", "hair": "#4a3020", "top_style": "hoodie", "outfit": "#26a69a", "bottom_style": "pants", "bottom": "#3d4a66", "onepiece": "none", "eyes": "round", "mouth": "smile", "face_marks": "blush"},
	{"name": "꽃잎", "hair_style": "long", "hair": "#1f1f1f", "top_style": "tee", "outfit": "#ff8fb1", "bottom_style": "skirt", "bottom": "#5c6bc0", "onepiece": "none", "eyes": "big", "mouth": "open", "face_marks": "blush,lashes"},
	{"name": "햇살", "hair_style": "pigtails", "hair": "#e8c35d", "top_style": "tee", "outfit": "#9c6ade", "onepiece": "dress", "eyes": "round", "mouth": "small", "face_marks": "blush,freckles,lashes"},
	{"name": "뽀글 친구", "hair_style": "puff", "hair": "#1f1f1f", "top_style": "tee", "outfit": "#f5c542", "bottom_style": "shorts", "bottom": "#26a69a", "onepiece": "none", "eyes": "smile", "mouth": "grin", "face_marks": "blush"},
	{"name": "운동왕", "hair_style": "ponytail", "hair": "#4a3020", "top_style": "hoodie", "outfit": "#e85d5d", "bottom_style": "shorts", "bottom": "#2b2b3a", "onepiece": "none", "eyes": "gentle", "mouth": "smile", "face_marks": "blush,lashes"},
	{"name": "도서관", "hair_style": "bob", "hair": "#c0392b", "top_style": "cardigan", "outfit": "#80deea", "bottom_style": "skirt", "bottom": "#795548", "onepiece": "none", "eyes": "round", "mouth": "smile", "face_marks": "blush,lashes"},
	{"name": "만두 머리", "hair_style": "buns", "hair": "#1f1f1f", "top_style": "collar", "outfit": "#f5f5f5", "bottom_style": "overalls", "bottom": "#1e88e5", "onepiece": "none", "eyes": "big", "mouth": "open", "face_marks": "blush"},
	{"name": "과학자", "hair_style": "side", "hair": "#6d4c41", "top_style": "collar", "outfit": "#5c6bc0", "bottom_style": "pants", "bottom": "#795548", "onepiece": "none", "eyes": "dot", "mouth": "oh", "face_marks": "blush"},
	{"name": "땋은 머리", "hair_style": "braids", "hair": "#6d4c41", "top_style": "tee", "outfit": "#4caf50", "bottom_style": "overalls", "bottom": "#ffd54f", "onepiece": "none", "eyes": "wink", "mouth": "side", "face_marks": "blush,freckles"},
	{"name": "곱슬 친구", "hair_style": "curly", "hair": "#1f1f1f", "top_style": "tee", "outfit": "#ff9f43", "bottom_style": "pants", "bottom": "#34405e", "onepiece": "none", "eyes": "round", "mouth": "grin", "face_marks": "blush"},
	{"name": "반묶음", "hair_style": "halfup", "hair": "#d08a3c", "top_style": "tee", "outfit": "#b39ddb", "onepiece": "jumpsuit", "eyes": "gentle", "mouth": "smile", "face_marks": "lashes"},
	{"name": "삐죽 머리", "hair_style": "spiky", "hair": "#1f1f1f", "top_style": "hoodie", "outfit": "#4f8ef7", "bottom_style": "shorts", "bottom": "#3d4a66", "onepiece": "none", "eyes": "big", "mouth": "open", "face_marks": "blush"},
]

var page := "presets"
## (key: String, value: String) -> void. 값을 실제로 쓰는 쪽(다시 그리지 않는다).
var set_value: Callable
## () -> void. 한 번 고르기(추천 모양은 여러 값)가 끝난 뒤 한 번 부른다. 미리보기·화면을 다시 그린다.
var on_changed: Callable
## (page: String) -> void. 칸을 바꿨을 때 부르는 쪽이 기억하고 다시 그린다. 없으면 스스로 다시 그린다.
var on_page: Callable
## 지금 저장값(raw avatar)을 돌려준다.
var get_look: Callable
## 가방: 가진 상점 색도 보여 준다. 캐릭터 만들기: 무료 색만.
var include_owned_colors := true

var _rng := RandomNumberGenerator.new()
var _thumb_buttons := {}   # 그림 키 → 버튼 배열


func _ready() -> void:
	add_theme_constant_override("separation", 10)
	_rng.randomize()
	var st := ItemThumbStudio.studio(get_tree())
	if not st.thumb_ready.is_connected(_on_thumb):
		st.thumb_ready.connect(_on_thumb)
	_build()


func _look() -> Dictionary:
	var raw: Dictionary = get_look.call() if get_look.is_valid() else {}
	return AvatarLook.resolve(raw)


func rebuild() -> void:
	UiTheme.clear(self)
	_thumb_buttons.clear()
	_build()


func _build() -> void:
	var tabs := HFlowContainer.new()
	tabs.add_theme_constant_override("h_separation", 6)
	tabs.add_theme_constant_override("v_separation", 6)
	add_child(tabs)
	for pg in PAGES:
		var id := String(pg[0])
		var b := UiTheme.button(String(pg[1]), _set_page.bind(id), -2) if page == id else UiTheme.ghost_button(String(pg[1]), _set_page.bind(id), -2)
		b.name = "Page_" + id
		tabs.add_child(b)
	var look := _look()
	match page:
		"presets":
			_build_presets(look)
		"hair":
			_build_hair(look)
		"face":
			_build_face(look)
		"clothes":
			_build_clothes(look)
		_:
			_title("피부")
			_swatches("skin", AvatarLook.SKINS, String(look["skin"]))


func _set_page(p: String) -> void:
	page = p
	if on_page.is_valid():
		on_page.call(p)
	else:
		rebuild()


func _title(t: String) -> void:
	add_child(UiTheme.label(t, 0, "ink", "bold"))


func _flow() -> HFlowContainer:
	var f := HFlowContainer.new()
	f.add_theme_constant_override("h_separation", 8)
	f.add_theme_constant_override("v_separation", 8)
	add_child(f)
	return f


func _write(key: String, value: String) -> void:
	if set_value.is_valid():
		set_value.call(key, value)


func _commit(label: String = "") -> void:
	if label != "":
		Tts.speak(label)
	if on_changed.is_valid():
		on_changed.call()
	else:
		rebuild()


func _pick(key: String, value: String, label: String = "") -> void:
	_write(key, value)
	_commit(label)


## 그림 + 이름 버튼. 고른 것은 채운 버튼으로 보인다.
func _choice(parent: Control, text: String, selected: bool, cb: Callable, icon: Texture2D = null, thumb_key := "") -> Button:
	var b := UiTheme.button(text, cb, -4) if selected else UiTheme.ghost_button(text, cb, -4)
	b.custom_minimum_size = BTN
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
	b.expand_icon = true
	b.tooltip_text = text
	b.clip_text = false
	if icon:
		b.icon = icon
	elif thumb_key != "":
		var tex := ItemThumbStudio.cached_key(thumb_key)
		if tex:
			b.icon = tex
		else:
			if not _thumb_buttons.has(thumb_key):
				_thumb_buttons[thumb_key] = []
			_thumb_buttons[thumb_key].append(b)
	parent.add_child(b)
	return b


func _thumb(key: String, av: Dictionary, frame: String) -> String:
	var full := THUMB_BASE.duplicate()
	for k in av.keys():
		full[k] = av[k]
	ItemThumbStudio.studio(get_tree()).request_look(key, full, frame)
	return key


func _on_thumb(key: String, tex: Texture2D) -> void:
	for b in _thumb_buttons.get(key, []):
		if is_instance_valid(b):
			(b as Button).icon = tex


func _swatches(key: String, colors: Array, current: String) -> void:
	var row := _flow()
	for i in colors.size():
		var col_s := String(colors[i])
		var col := Color(col_s)
		var sel := current.to_lower() == col_s.to_lower()
		var b := Button.new()
		b.name = "Color_%s_%d" % [key, i]
		var sw := maxi(SWATCH, UiTheme.min_button_height())   # 1~2학년은 64px
		b.custom_minimum_size = Vector2(sw, sw)
		b.focus_mode = Control.FOCUS_ALL
		b.tooltip_text = "%d번 색" % (i + 1)
		b.text = "선택" if sel else ""
		b.add_theme_font_size_override("font_size", 12)
		b.add_theme_color_override("font_color", Color.WHITE if col.get_luminance() < 0.5 else Color.BLACK)
		var sb := UiTheme.box(col, UiTheme.c("accent") if sel else UiTheme.c("border"), 26, 5 if sel else 2, 0)
		b.add_theme_stylebox_override("normal", sb)
		b.add_theme_stylebox_override("hover", UiTheme.box(col.lightened(0.1), UiTheme.c("accent"), 26, 4, 0))
		b.add_theme_stylebox_override("pressed", sb)
		b.pressed.connect(func():
			Audio.play_sfx("click")
			_pick(key, col_s, "%d번 색" % (i + 1)))
		row.add_child(b)


func _colors(key: String) -> Array:
	if include_owned_colors and (key == "hair" or key == "outfit"):
		return Character.color_choices(key)
	match key:
		"hair":
			return AvatarLook.HAIRS
		"outfit":
			return AvatarLook.OUTFITS
	return []


# ---------------------------------------------------------------- 칸별

func _build_presets(look: Dictionary) -> void:
	var tip := UiTheme.label("마음에 드는 모양을 고르면 머리·얼굴·옷이 한 번에 바뀌어요. 피부색은 그대로예요.", -2, "ink_soft")
	tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(tip)
	var row := _flow()
	for i in PRESETS.size():
		var p: Dictionary = PRESETS[i]
		var same := true
		for k in ["hair_style", "top_style", "onepiece", "eyes"]:
			if String(look.get(k, "")) != String(p.get(k, AvatarLook.DEFAULTS.get(k, ""))):
				same = false
		var av := p.duplicate()
		av.erase("name")
		var key := _thumb("look|preset|%d" % i, av, "body")
		var b := _choice(row, String(p["name"]), same, apply_preset.bind(i), null, key)
		b.name = "Preset_%d" % i
	var rnd := UiTheme.ghost_button("무작위로 섞기", randomize_look, -2)
	rnd.name = "Random"
	add_child(rnd)


## 추천 모양 i번을 입힌다(무료 부품과 기본 색만 바꾼다).
func apply_preset(i: int) -> void:
	var p: Dictionary = PRESETS[clampi(i, 0, PRESETS.size() - 1)]
	for k in ["hair_style", "hair", "eyes", "mouth", "face_marks", "top_style", "outfit", "bottom_style", "bottom", "onepiece"]:
		if p.has(k):
			_write(k, String(p[k]))
	_commit(String(p["name"]))


## 무료 부품을 고르게 섞는다(피부·아이템은 그대로).
func randomize_look() -> void:
	var pick := func(arr: Array) -> String: return String(arr[_rng.randi_range(0, arr.size() - 1)])
	_write("hair_style", pick.call(AvatarLook.HAIR_STYLES))
	_write("hair", pick.call(AvatarLook.HAIRS.slice(0, 7)))
	_write("eyes", pick.call(AvatarLook.EYES))
	_write("brows", pick.call(AvatarLook.BROWS))
	_write("mouth", pick.call(AvatarLook.MOUTHS))
	_write("eye_color", pick.call(AvatarLook.EYE_COLORS))
	var marks: Array = ["blush"] if _rng.randf() < 0.8 else []
	if _rng.randf() < 0.5:
		marks.append("lashes")
	if _rng.randf() < 0.25:
		marks.append("freckles")
	_write("face_marks", ",".join(PackedStringArray(marks)))
	_write("top_style", pick.call(AvatarLook.TOP_STYLES))
	_write("outfit", pick.call(AvatarLook.OUTFITS))
	_write("onepiece", "none" if _rng.randf() < 0.75 else pick.call(["dress", "jumpsuit"]))
	_write("bottom_style", pick.call(AvatarLook.BOTTOM_STYLES))
	_write("bottom", pick.call(AvatarLook.BOTTOMS))
	_commit("무작위로 섞었어요")


func _build_hair(look: Dictionary) -> void:
	_title("머리 모양")
	var row := _flow()
	for hs in AvatarLook.HAIR_STYLES:
		var key := _thumb("look|hair|" + String(hs), {"hair_style": hs}, "head")
		var b := _choice(row, AvatarLook.name_of(hs), String(look["hair_style"]) == hs,
			_pick.bind("hair_style", String(hs), AvatarLook.name_of(hs)), null, key)
		b.name = "Hair_" + String(hs)
	_title("머리색")
	_swatches("hair", _colors("hair"), String(look["hair"]))


func _icon(part: String) -> Texture2D:
	var path := ICON_DIR + part + ".png"
	return load(path) if ResourceLoader.exists(path) else null


func _build_face(look: Dictionary) -> void:
	for grp in [["눈", "eyes", AvatarLook.EYES], ["눈썹", "brows", AvatarLook.BROWS], ["입", "mouth", AvatarLook.MOUTHS]]:
		_title(String(grp[0]))
		var row := _flow()
		var key := String(grp[1])
		for id in grp[2]:
			var nm := AvatarLook.name_of(id)
			var b := _choice(row, nm, String(look[key]) == id, _pick.bind(key, String(id), nm), _icon("%s_%s" % [key, id]))
			b.name = "Face_%s_%s" % [key, id]
	_title("눈 색")
	_swatches("eye_color", AvatarLook.EYE_COLORS, String(look["eye_color"]))
	_title("얼굴 표시")
	var row2 := _flow()
	var marks := AvatarLook.marks_of(String(look["face_marks"]))
	for m in AvatarLook.FACE_MARKS:
		var on: bool = m in marks
		var nm := AvatarLook.name_of(m)
		var b := UiTheme.button(nm + " 켜짐", _toggle_mark.bind(m), -2) if on else UiTheme.ghost_button(nm + " 꺼짐", _toggle_mark.bind(m), -2)
		b.name = "Mark_" + m
		b.custom_minimum_size = Vector2(150, UiTheme.min_button_height())
		row2.add_child(b)


func _toggle_mark(m: String) -> void:
	var marks := AvatarLook.marks_of(String(_look()["face_marks"]))
	var on: bool = m in marks
	if on:
		marks.erase(m)
	else:
		marks.append(m)
	var ordered := AvatarLook.marks_of(",".join(PackedStringArray(marks)))
	_pick("face_marks", ",".join(PackedStringArray(ordered)), "%s %s" % [AvatarLook.name_of(m), "꺼짐" if on else "켜짐"])


func _build_clothes(look: Dictionary) -> void:
	var one := String(look["onepiece"])
	_title("윗옷")
	var row := _flow()
	for ts in AvatarLook.TOP_STYLES:
		var key := _thumb("look|top|" + String(ts), {"top_style": ts}, "upper")
		var b := _choice(row, AvatarLook.name_of(ts), String(look["top_style"]) == ts and one == "none",
			_wear_top.bind(String(ts)), null, key)
		b.name = "Top_" + String(ts)
	_title("아래옷")
	var row2 := _flow()
	for bs in AvatarLook.BOTTOM_STYLES:
		var key2 := _thumb("look|bottom|" + String(bs), {"bottom_style": bs}, "lower")
		var b2 := _choice(row2, AvatarLook.name_of(bs), String(look["bottom_style"]) == bs and one == "none",
			_wear_bottom.bind(String(bs)), null, key2)
		b2.name = "Bottom_" + String(bs)
	_title("원피스")
	var row3 := _flow()
	for op in AvatarLook.ONEPIECES:
		var key3 := _thumb("look|one|" + String(op), {"onepiece": op}, "upper")
		var nm := "따로 입기" if op == "none" else AvatarLook.name_of(op)
		var b3 := _choice(row3, nm, one == op, _pick.bind("onepiece", String(op), nm), null, key3)
		b3.name = "One_" + String(op)
	_title("옷 색" if one != "none" else "윗옷 색")
	_swatches("outfit", _colors("outfit"), String(look["outfit"]))
	if one == "none":
		_title("아래옷 색")
		_swatches("bottom", AvatarLook.BOTTOMS, String(look["bottom"]))


## 윗옷이나 아래옷을 고르면 원피스는 벗는다(따로 입기).
func _wear_top(ts: String) -> void:
	_write("onepiece", "none")
	_pick("top_style", ts, AvatarLook.name_of(ts))


func _wear_bottom(bs: String) -> void:
	_write("onepiece", "none")
	_pick("bottom_style", bs, AvatarLook.name_of(bs))
