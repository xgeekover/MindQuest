class_name CreateScreen
extends Control
## 캐릭터 만들기: 별명 → 학년(1~6, Q4 OD-Q02) → 모습. 개인정보는 받지 않는다(실명·생일·학교·연락처 없음, ADR-005).

signal created
signal back_pressed

const SUGGEST_A := ["반짝", "씩씩한", "용감한", "슬기로운", "꼬마", "날쌘", "똑똑", "포근한", "신나는", "푸른"]
const SUGGEST_B := ["별", "토끼", "고래", "탐험가", "다람쥐", "부엉이", "로켓", "새싹", "펭귄", "구름"]

var slot := 1
var step := 0
var nickname := ""
var band := 1
## Q4: 학년 1~6. 0이면 아직 안 고름. 학년군(band)은 학년에서 계산한다.
var grade := 0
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
	# Q4: 회색 "예:" 글자를 별명으로 알고 그냥 넘기다 오류가 나던 것을 없앤다. 추천 별명을 미리 채우고 전체 선택해 두어
	# 그대로 "다음"을 눌러도 되고, 바로 치면 바뀐다.
	_name_edit.placeholder_text = ""
	_name_edit.max_length = NicknamePolicy.MAX_LEN
	if nickname == "":
		nickname = suggestion()
	_name_edit.text = nickname
	_name_edit.select_all_on_focus = true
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


func suggestion() -> String:
	var s := String(SUGGEST_A[_rng.randi_range(0, SUGGEST_A.size() - 1)]) + String(SUGGEST_B[_rng.randi_range(0, SUGGEST_B.size() - 1)])
	return s.substr(0, NicknamePolicy.MAX_LEN)


func _suggest() -> void:
	_name_edit.text = suggestion()


func _next_from_name() -> void:
	var msg := NicknamePolicy.validate(_name_edit.text)
	if msg != "":
		_error.text = msg
		Audio.play_sfx("wrong")
		return
	nickname = _name_edit.text.strip_edges()
	step = 1
	rebuild()


## Q4(OD-Q02): 1~6학년 카드. 누르면 바로 다음 단계로 간다(클릭 하나 줄임).
func _build_band(v: VBoxContainer) -> void:
	v.add_child(UiTheme.label("몇 학년이에요? 누르면 바로 다음으로 가요. 나중에 설정에서 바꿀 수 있어요.", 0))
	var grid := GridContainer.new()
	grid.name = "GradeCards"
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 16)
	grid.add_theme_constant_override("v_separation", 16)
	v.add_child(grid)
	var first: Button = null
	for g in range(1, 7):
		var btn: Button
		if g == grade:
			btn = UiTheme.button("%d학년" % g, _pick_grade.bind(g), 10)
		else:
			btn = UiTheme.ghost_button("%d학년" % g, _pick_grade.bind(g), 10)
		btn.name = "Grade%d" % g
		btn.custom_minimum_size = Vector2(270, 96)
		grid.add_child(btn)
		if g == maxi(grade, 1):
			first = btn
	_nav(v, "다음", _to_look).disabled = grade == 0
	if first:
		UiTheme.focus_later(first)


func _to_look() -> void:
	step = 2
	rebuild()


func _pick_grade(g: int) -> void:
	grade = clampi(g, 1, 6)
	band = ProfileSlice.band_of_grade(grade)
	_to_look()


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
	left.add_child(UiTheme.label("모습은 나중에 언제든 바꿀 수 있어요. 지금은 그냥 출발해도 돼요.", -2, "primary", "bold"))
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
	if Game.new_profile(slot, nickname, band, avatar, grade):
		created.emit()
	else:
		EventBus.toast.emit("저장하지 못했어요. 다시 눌러 주세요.", "warn")
