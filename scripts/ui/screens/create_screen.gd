class_name CreateScreen
extends Control
## 캐릭터 만들기: 별명 → 학년군 → 모습. 개인정보는 받지 않는다(실명·생일·학교·연락처 없음, ADR-005).

signal created
signal back_pressed

const SUGGEST_A := ["반짝", "씩씩한", "용감한", "슬기로운", "꼬마", "날쌘", "똑똑", "포근한", "신나는", "푸른"]
const SUGGEST_B := ["별", "토끼", "고래", "탐험가", "다람쥐", "부엉이", "로켓", "새싹", "펭귄", "구름"]

var slot := 1
var step := 0
var nickname := ""
var band := 1
var avatar := {"skin": AvatarBuilder.SKINS[0], "hair": AvatarBuilder.HAIRS[0], "outfit": AvatarBuilder.OUTFITS[0], "hat": "none", "pet": "none"}
var _rng := RandomNumberGenerator.new()
var _name_edit: LineEdit
var _error: Label
var _preview_root: Node3D
var _preview_avatar: Node3D
## V2 꾸미기 칸(추천·머리·얼굴·옷·피부). 다시 그려도 유지한다.
var look_page := "presets"
var editor: LookEditor


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rng.randomize()
	rebuild()


func rebuild() -> void:
	UiTheme.clear(self)
	_preview_root = null
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	var p := UiTheme.panel(24)
	center.add_child(p)
	var v := UiTheme.vbox(14)
	v.custom_minimum_size = Vector2(900, 480)
	p.add_child(v)
	var head := UiTheme.hbox(12)
	v.add_child(head)
	var t := UiTheme.title(["별명 정하기", "학년 고르기", "모습 꾸미기"][step], 38)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(t)
	head.add_child(UiTheme.label("%d / 3단계" % (step + 1), 0, "ink_soft", "bold"))
	match step:
		0:
			_build_name(v)
		1:
			_build_band(v)
		2:
			_build_look(v)


func _nav(v: VBoxContainer, next_text: String, next_cb: Callable) -> Button:
	v.add_child(UiTheme.spacer(0, 0, false))
	var filler := Control.new()
	filler.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(filler)
	var row := UiTheme.hbox(12)
	v.add_child(row)
	row.add_child(UiTheme.ghost_button("뒤로", _back))
	row.add_child(UiTheme.spacer())
	var nb := UiTheme.button(next_text, next_cb, 2)
	nb.custom_minimum_size = Vector2(220, 60)
	row.add_child(nb)
	return nb


func _back() -> void:
	if step == 0:
		back_pressed.emit()
	else:
		step -= 1
		rebuild()


func _build_name(v: VBoxContainer) -> void:
	v.add_child(UiTheme.label("게임에서 부를 별명을 지어 주세요. 진짜 이름이나 전화번호, 학교 이름은 쓰지 않아요.", 0, "ink"))
	var row := UiTheme.hbox(12)
	v.add_child(row)
	_name_edit = LineEdit.new()
	_name_edit.placeholder_text = "예: 반짝별"
	_name_edit.max_length = NicknamePolicy.MAX_LEN
	_name_edit.text = nickname
	_name_edit.custom_minimum_size = Vector2(420, 60)
	_name_edit.add_theme_font_size_override("font_size", UiTheme.body_size() + 6)
	_name_edit.text_submitted.connect(func(_t): _next_from_name())
	row.add_child(_name_edit)
	row.add_child(UiTheme.ghost_button("별명 추천", _suggest))
	_error = UiTheme.label("", -2, "warn", "bold")
	v.add_child(_error)
	v.add_child(UiTheme.label("별명은 %d글자까지 쓸 수 있어요." % NicknamePolicy.MAX_LEN, -4, "ink_soft"))
	_nav(v, "다음", _next_from_name)
	UiTheme.focus_later(_name_edit)


func _suggest() -> void:
	var s := String(SUGGEST_A[_rng.randi_range(0, SUGGEST_A.size() - 1)]) + String(SUGGEST_B[_rng.randi_range(0, SUGGEST_B.size() - 1)])
	_name_edit.text = s.substr(0, NicknamePolicy.MAX_LEN)


func _next_from_name() -> void:
	var msg := NicknamePolicy.validate(_name_edit.text)
	if msg != "":
		_error.text = msg
		Audio.play_sfx("wrong")
		return
	nickname = _name_edit.text.strip_edges()
	step = 1
	rebuild()


func _build_band(v: VBoxContainer) -> void:
	v.add_child(UiTheme.label("몇 학년인지 골라 주세요. 학년에 맞는 문제가 나와요. 나중에 설정에서 바꿀 수 있어요.", 0))
	var row := UiTheme.hbox(16)
	v.add_child(row)
	var first: Button = null
	for b in [1, 2, 3]:
		var label: String = ["1~2학년", "3~4학년", "5~6학년"][b - 1]
		var btn: Button
		if b == band:
			btn = UiTheme.button(label, _pick_band.bind(b), 8)
		else:
			btn = UiTheme.ghost_button(label, _pick_band.bind(b), 8)
		btn.custom_minimum_size = Vector2(0, 110)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(btn)
		if b == band:
			first = btn
	v.add_child(UiTheme.label("선택: %s" % ["1~2학년", "3~4학년", "5~6학년"][band - 1], 0, "primary", "bold"))
	_nav(v, "다음", _to_look)
	if first:
		UiTheme.focus_later(first)


func _to_look() -> void:
	step = 2
	rebuild()


func _pick_band(b: int) -> void:
	band = b
	rebuild()


func _build_look(v: VBoxContainer) -> void:
	var row := UiTheme.hbox(20)
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(row)
	var left := UiTheme.vbox(8)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(left)
	# V2: 머리 모양·얼굴·옷 모양·피부를 고른다. 모두 무료이고 성별 구분이 없다(docs/visual/02 §8).
	editor = LookEditor.new()
	editor.page = look_page
	editor.include_owned_colors = false
	editor.get_look = func() -> Dictionary: return avatar
	editor.set_value = func(k: String, val: String):
		if AvatarLook.can_choose(k, val) or (k in ["hair", "outfit"] and val in (AvatarLook.HAIRS + AvatarLook.OUTFITS)):
			avatar[k] = val
	editor.on_changed = _look_changed
	editor.on_page = func(p: String):
		look_page = p
		editor.page = p
		editor.rebuild()
	var sc := UiTheme.scroll(editor, 360)
	sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.add_child(sc)
	left.add_child(UiTheme.label("모자·장식·신발·펫은 마을 상점에서 코인으로 바꿀 수 있어요.", -4, "ink_soft"))
	row.add_child(_preview())
	_nav(v, "마을로 출발!", _finish)


func _look_changed() -> void:
	Audio.play_sfx("click")
	if editor:
		editor.rebuild()
	if _preview_root and is_instance_valid(_preview_root):
		var rot := 20.0
		if _preview_avatar and is_instance_valid(_preview_avatar):
			rot = _preview_avatar.rotation_degrees.y
			_preview_avatar.queue_free()
		_preview_avatar = AvatarBuilder.build(avatar)
		_preview_avatar.rotation_degrees = Vector3(0, rot, 0)
		_preview_root.add_child(_preview_avatar)


func _preview() -> Control:
	var svc := SubViewportContainer.new()
	svc.custom_minimum_size = Vector2(300, 320)
	svc.stretch = true
	var sv := SubViewport.new()
	sv.own_world_3d = true
	sv.transparent_bg = true
	sv.size = Vector2i(300, 320)
	svc.add_child(sv)
	_preview_root = Node3D.new()
	sv.add_child(_preview_root)
	var cam := Camera3D.new()
	cam.position = Vector3(0, 1.1, 3.2)
	cam.rotation_degrees = Vector3(-8, 0, 0)
	cam.fov = 40
	_preview_root.add_child(cam)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-40, 30, 0)
	_preview_root.add_child(light)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_CLEAR_COLOR
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color.WHITE
	env.environment.ambient_light_energy = 0.6
	_preview_root.add_child(env)
	_preview_avatar = AvatarBuilder.build(avatar)
	_preview_avatar.rotation_degrees = Vector3(0, 20, 0)
	_preview_root.add_child(_preview_avatar)
	return svc


func _process(delta: float) -> void:
	if _preview_avatar and is_instance_valid(_preview_avatar) and not Settings.reduce_motion:
		_preview_avatar.rotation.y += delta * 0.8


func _finish() -> void:
	if Game.new_profile(slot, nickname, band, avatar):
		created.emit()
	else:
		EventBus.toast.emit("저장하지 못했어요. 다시 눌러 주세요.", "warn")
