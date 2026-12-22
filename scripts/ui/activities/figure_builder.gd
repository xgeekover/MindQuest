extends MinigameBase
## 블록 친구 만들기(창작 활동, X8, Joon 2026-12-20): 작은 색 블록을 쌓아 같이 다닐 친구를 만든다.
## - 판: 가로 12 × 깊이 8 × 높이 18칸(FigureData). 색 16가지.
## - 마우스: 왼쪽 클릭 = 가리킨 면에 블록 붙이기, 오른쪽 클릭 = 가리킨 블록 빼기, 오른쪽 끌기 = 돌려 보기, 휠 = 크게·작게.
##   왼쪽 버튼도 끌면 어디서든 돌려 보기, 블록은 손을 뗄 때 붙인다(8px 안 움직였을 때만). 빈 곳을 두 번 누르면 처음 각도.
##   (Joon 2026-12-20 15:16 빈 곳 끌기, 16:11 "2번, 3번 추가"). 터치 한 손가락도 같다.
##   되돌리기 키(기본 Z)와 화면 버튼도 있다. 터치용으로 "빼기" 버튼과 돌리기·크기 버튼을 둔다.
## - 시작본: 사람·로봇·곰(우리 게임이 직접 만든 모양). "양쪽 똑같이"를 켜면 반대쪽에도 같이 놓인다.
## - 블록 20개부터 "완성!". 완성한 친구는 아이가 고를 때만 보관함에 저장한다(E5, ADR-012).

const RIGHT_DRAG_PX := 8.0
const LEFT_DRAG_PX := 8.0   # 왼쪽 버튼도 이만큼 움직이면 "끌기"(돌려 보기), 덜 움직이면 "누르기"(붙이기·빼기)
const START_YAW := 0.55
const START_PITCH := 0.38
const START_DIST := 35.0
const UNDO_MAX := 60
const ZOOM_MIN := 16.0
const ZOOM_MAX := 46.0

var cells := FigureData.empty_cells()
var color := 4              # 색 번호(1~16). 기본 빨강
var erase_mode := false     # 터치용: 왼쪽 클릭으로 빼기
var mirror := false
var yaw := START_YAW
var pitch := START_PITCH
var dist := START_DIST

var _undo: Array = []
var _view: SubViewportContainer
var _vp: SubViewport
var _cam: Camera3D
var _blocks: MeshInstance3D
var _ghost: MeshInstance3D
var _ghost_mat: StandardMaterial3D
var _outline: MeshInstance3D
var _count_lbl: Label
var _color_lbl: Label
var _done_btn: Button
var _mode_btns: Array = []
var _swatches: Array = []
var _rdown := false
var _rmoved := 0.0
var _ldown := false         # 왼쪽 버튼을 판 안에서 누른 채
var _lmoved := 0.0
var _ldrag := false         # 왼쪽으로 끌어 돌리는 중(LEFT_DRAG_PX 넘게 움직임)
var _hover_pos = null       # 마지막 마우스 위치(Vector2)


func _build() -> void:
	var m := MarginContainer.new()
	m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + side, 10)
	add_child(m)
	var row := UiTheme.hbox(12)
	m.add_child(row)
	_build_view(row)
	_build_side(row)
	_rebuild_mesh()
	_refresh()
	say("작은 블록을 쌓아서 같이 다닐 친구를 만들어 보세요.")


# ================================================================ 3D 판

func _build_view(row: HBoxContainer) -> void:
	# 3D 판 위 왼쪽 아래에 "빈 곳 두 번" 안내를 겹쳐 놓으려고 판을 상자에 담는다.
	var box := Control.new()
	box.name = "ViewBox"
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.add_child(box)
	_view = SubViewportContainer.new()
	_view.stretch = true
	_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_view.mouse_filter = Control.MOUSE_FILTER_STOP
	_view.gui_input.connect(_on_view_input)
	_view.mouse_exited.connect(func():
		# 판 밖으로 나가면 놓을 자리 표시만 숨긴다(창이 닫히는 중에 마우스 모양을 바꾸지 않게).
		_hover_pos = null
		if _ghost:
			_ghost.visible = false
			_outline.visible = false)

	box.add_child(_view)
	var hint := UiTheme.label("빈 곳을 두 번 누르면 처음 각도로 돌아와요", -6, "ink_soft")
	hint.name = "ResetHint"
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hint.autowrap_mode = TextServer.AUTOWRAP_OFF  # 한 줄로(줄 바꿈을 켜 두면 글자가 세로로 쌓임)
	box.add_child(hint)
	hint.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT, Control.PRESET_MODE_MINSIZE, 12)
	_vp = SubViewport.new()
	_vp.own_world_3d = true
	_vp.size = Vector2i(820, 640)
	_vp.msaa_3d = Viewport.MSAA_2X
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_view.add_child(_vp)
	var world := Node3D.new()
	_vp.add_child(world)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color("#dfeef7")
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(1, 1, 1)
	e.ambient_light_energy = 0.55
	env.environment = e
	world.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.9, 0.6, 0)
	sun.light_energy = 0.9
	world.add_child(sun)
	_cam = Camera3D.new()
	_cam.fov = 40.0
	world.add_child(_cam)
	world.add_child(_make_floor())
	_blocks = MeshInstance3D.new()
	world.add_child(_blocks)
	_ghost_mat = StandardMaterial3D.new()
	_ghost_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ghost_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var gm := BoxMesh.new()
	gm.size = Vector3.ONE * 1.02
	gm.material = _ghost_mat
	_ghost = MeshInstance3D.new()
	_ghost.mesh = gm
	_ghost.visible = false
	world.add_child(_ghost)
	_outline = MeshInstance3D.new()
	_outline.mesh = _cube_lines(Color("#e53935"))
	_outline.visible = false
	world.add_child(_outline)
	_place_camera()


## 바닥 판(가로 12 × 깊이 8)과 칸 줄, 앞쪽 표시, 높이 한계 테두리.
func _make_floor() -> Node3D:
	var root := Node3D.new()
	var plate := MeshInstance3D.new()
	var pm := BoxMesh.new()
	pm.size = Vector3(FigureData.W + 1.0, 0.3, FigureData.D + 2.4)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("#b9c7d3")
	pm.material = mat
	plate.mesh = pm
	plate.position = Vector3(FigureData.W * 0.5, -0.16, FigureData.D * 0.5 + 0.7)
	root.add_child(plate)
	var im := ImmediateMesh.new()
	var lm := StandardMaterial3D.new()
	lm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	lm.vertex_color_use_as_albedo = true
	im.surface_begin(Mesh.PRIMITIVE_LINES, lm)
	var grid_col := Color("#7d8fa0")
	for x in FigureData.W + 1:
		im.surface_set_color(grid_col)
		im.surface_add_vertex(Vector3(x, 0.01, 0))
		im.surface_add_vertex(Vector3(x, 0.01, FigureData.D))
	for z in FigureData.D + 1:
		im.surface_set_color(grid_col)
		im.surface_add_vertex(Vector3(0, 0.01, z))
		im.surface_add_vertex(Vector3(FigureData.W, 0.01, z))
	# 높이 한계(18칸) 테두리: 어디까지 쌓을 수 있는지 보이게
	var top := float(FigureData.H)
	var edge := Color(0.45, 0.55, 0.65, 0.55)
	for c in [Vector2(0, 0), Vector2(FigureData.W, 0), Vector2(0, FigureData.D), Vector2(FigureData.W, FigureData.D)]:
		im.surface_set_color(edge)
		im.surface_add_vertex(Vector3(c.x, 0, c.y))
		im.surface_add_vertex(Vector3(c.x, top, c.y))
	for pair in [[Vector2(0, 0), Vector2(FigureData.W, 0)], [Vector2(0, FigureData.D), Vector2(FigureData.W, FigureData.D)],
			[Vector2(0, 0), Vector2(0, FigureData.D)], [Vector2(FigureData.W, 0), Vector2(FigureData.W, FigureData.D)]]:
		im.surface_set_color(edge)
		im.surface_add_vertex(Vector3(pair[0].x, top, pair[0].y))
		im.surface_add_vertex(Vector3(pair[1].x, top, pair[1].y))
	im.surface_end()
	var lines := MeshInstance3D.new()
	lines.mesh = im
	root.add_child(lines)
	var front := Label3D.new()
	front.text = "앞"
	front.font = UiTheme.font("bold")
	front.font_size = 96
	front.pixel_size = 0.012
	front.modulate = Color("#2b2e36")
	front.outline_size = 0
	front.rotation = Vector3(-PI / 2, 0, 0)
	front.position = Vector3(FigureData.W * 0.5, 0.02, FigureData.D + 0.95)
	root.add_child(front)
	return root


func _cube_lines(col: Color) -> ImmediateMesh:
	var im := ImmediateMesh.new()
	var lm := StandardMaterial3D.new()
	lm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	lm.albedo_color = col
	lm.no_depth_test = true
	im.surface_begin(Mesh.PRIMITIVE_LINES, lm)
	var a := -0.03
	var b := 1.03
	var pts := [Vector3(a, a, a), Vector3(b, a, a), Vector3(b, a, b), Vector3(a, a, b),
		Vector3(a, b, a), Vector3(b, b, a), Vector3(b, b, b), Vector3(a, b, b)]
	for e in [[0, 1], [1, 2], [2, 3], [3, 0], [4, 5], [5, 6], [6, 7], [7, 4], [0, 4], [1, 5], [2, 6], [3, 7]]:
		im.surface_add_vertex(pts[e[0]])
		im.surface_add_vertex(pts[e[1]])
	im.surface_end()
	return im


func _target_center() -> Vector3:
	return Vector3(FigureData.W * 0.5, FigureData.H * 0.38, FigureData.D * 0.5 + 0.5)


func _place_camera() -> void:
	if _cam == null:
		return
	var t := _target_center()
	var off := Vector3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch)) * dist
	_cam.position = t + off
	_cam.look_at(t, Vector3.UP)


func rotate_view(d: float) -> void:
	yaw = wrapf(yaw + d, -PI, PI)
	_place_camera()
	_update_hover()


func tilt_view(d: float) -> void:
	pitch = clampf(pitch + d, -0.15, 1.25)
	_place_camera()
	_update_hover()


## 처음 보던 각도·거리로(빈 곳 두 번 누르기).
func reset_view() -> void:
	yaw = START_YAW
	pitch = START_PITCH
	dist = START_DIST
	_place_camera()
	_update_hover()


func zoom_view(d: float) -> void:
	dist = clampf(dist + d, ZOOM_MIN, ZOOM_MAX)
	_place_camera()
	_update_hover()


func _rebuild_mesh() -> void:
	if _blocks:
		_blocks.mesh = FigureModel.mesh(cells, 1.0, true)


# ================================================================ 옆 판

func _build_side(row: HBoxContainer) -> void:
	# 화면 기준 높이(720) 안에 "완성!"까지 들어가게 줄을 낮게 잡는다.
	var side := UiTheme.vbox(4)
	side.custom_minimum_size = Vector2(300, 0)
	row.add_child(side)
	var tip := UiTheme.label(_tip(), -6, "ink_soft")
	tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	side.add_child(tip)
	# 색 이름과 "양쪽 똑같이"를 한 줄에(글자 크게에서도 "완성!"이 판 안에 남게, 2026-12-20).
	var crow := UiTheme.hbox(6)
	side.add_child(crow)
	_color_lbl = UiTheme.label("", -4, "ink", "bold")
	_color_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	crow.add_child(_color_lbl)
	var mir := CheckBox.new()
	mir.name = "MirrorBox"
	mir.text = "양쪽 똑같이"
	mir.tooltip_text = "한쪽에 놓으면 반대쪽에도 같이 놓여요."
	mir.focus_mode = Control.FOCUS_NONE  # 색 단추처럼: 창을 열 때 처음 자리(포커스)를 가져가지 않게
	mir.add_theme_font_size_override("font_size", UiTheme.body_size() - 4)
	mir.toggled.connect(func(on: bool): mirror = on)
	crow.add_child(mir)
	var grid := GridContainer.new()
	grid.columns = 8
	grid.add_theme_constant_override("h_separation", 4)
	grid.add_theme_constant_override("v_separation", 4)
	side.add_child(grid)
	for i in FigureData.PALETTE.size():
		var b := Button.new()
		b.name = "Color%d" % (i + 1)
		b.custom_minimum_size = Vector2(32, 30)
		b.tooltip_text = String(FigureData.PALETTE_NAMES[i])
		b.focus_mode = Control.FOCUS_NONE
		b.pressed.connect(set_color.bind(i + 1))
		grid.add_child(b)
		_swatches.append(b)
	var modes := UiTheme.hbox(6)
	side.add_child(modes)
	for pair in [["쌓기", false], ["빼기", true]]:
		var mb := _small(String(pair[0]), set_erase_mode.bind(bool(pair[1])))
		mb.toggle_mode = true
		modes.add_child(mb)
		_mode_btns.append(mb)
	var temps := UiTheme.hbox(6)
	side.add_child(temps)
	var tl := UiTheme.label("시작 모양", -6, "ink_soft")
	temps.add_child(tl)
	for t in FigureData.TEMPLATES:
		temps.add_child(_small(String(FigureData.TEMPLATE_NAMES[t]), load_template.bind(String(t))))
	var tools := UiTheme.hbox(6)
	side.add_child(tools)
	tools.add_child(_small("되돌리기 (%s)" % Settings.key_text(Settings.key_of("key_undo")), undo))
	tools.add_child(_small("모두 지우기", clear_all))
	var view := UiTheme.hbox(4)
	side.add_child(view)
	for spec in [["◀", rotate_view.bind(-0.4)], ["▶", rotate_view.bind(0.4)], ["위", tilt_view.bind(0.2)],
			["아래", tilt_view.bind(-0.2)], ["크게", zoom_view.bind(-3.0)], ["작게", zoom_view.bind(3.0)]]:
		var vb := _small(String(spec[0]), spec[1])
		vb.custom_minimum_size.x = 0
		view.add_child(vb)
	_count_lbl = UiTheme.label("", -6, "ink_soft")
	_count_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	side.add_child(_count_lbl)
	side.add_child(UiTheme.spacer(0, 0, true))
	var fb := make_feedback_label()
	fb.add_theme_font_size_override("font_size", UiTheme.body_size() - 4)
	fb.custom_minimum_size = Vector2(0, 0)
	side.add_child(fb)
	_done_btn = UiTheme.button("완성!", _complete, 2)
	side.add_child(_done_btn)


func _small(text: String, cb: Callable) -> Button:
	var b := UiTheme.ghost_button(text, cb, -6)
	b.custom_minimum_size = Vector2(0, 38)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return b


## 안내는 두 줄로 짧게(글자 크게·1~2학년 큰 버튼에서도 "완성!"이 판 안에 남도록, 2026-12-20).
## "앞" 쪽은 바닥 글씨로, 좌우 대칭은 체크 상자 이름으로 알 수 있어 안내에서 뺐다.
func _tip() -> String:
	return "왼쪽 클릭 붙이기, 오른쪽 클릭 빼기\n끌면 돌려 보기"


func set_color(v: int) -> void:
	color = clampi(v, 1, FigureData.PALETTE.size())
	if erase_mode:
		set_erase_mode(false)
	_refresh()
	_update_hover()


func set_erase_mode(on: bool) -> void:
	erase_mode = on
	_refresh()
	_update_hover()


func _refresh() -> void:
	for i in _swatches.size():
		var col := Color(String(FigureData.PALETTE[i]))
		var on := i + 1 == color
		var bw := 4 if on else 2
		var border := UiTheme.c("accent") if on else Color("#9e9e9e")
		var b: Button = _swatches[i]
		b.add_theme_stylebox_override("normal", UiTheme.box(col, border, 16, bw, 0))
		b.add_theme_stylebox_override("hover", UiTheme.box(col, UiTheme.c("accent"), 16, 4, 0))
		b.add_theme_stylebox_override("pressed", UiTheme.box(col, UiTheme.c("accent"), 16, 4, 0))
	if _color_lbl:
		_color_lbl.text = "색: %s" % FigureData.PALETTE_NAMES[color - 1]
	for i in _mode_btns.size():
		(_mode_btns[i] as Button).set_pressed_no_signal((i == 1) == erase_mode)
	var n := FigureData.block_count(cells)
	if _count_lbl:
		if n < FigureData.MIN_BLOCKS:
			_count_lbl.text = "블록 %d개 (%d개부터 완성)" % [n, FigureData.MIN_BLOCKS]
		else:
			_count_lbl.text = "블록 %d개" % n
	if _done_btn:
		_done_btn.disabled = n < FigureData.MIN_BLOCKS


# ================================================================ 쌓기·빼기

func cell_at(c: Vector3i) -> int:
	return int(cells[FigureData.idx(c.x, c.y, c.z)]) if FigureData.inside(c.x, c.y, c.z) else 0


func _push_undo() -> void:
	_undo.append(cells.duplicate())
	while _undo.size() > UNDO_MAX:
		_undo.pop_front()


func can_undo() -> bool:
	return not _undo.is_empty()


## 칸 하나에 블록을 놓는다. 양쪽 똑같이가 켜져 있으면 반대쪽에도. 놓았으면 true.
func add_block(c: Vector3i, col: int = -1) -> bool:
	if not FigureData.inside(c.x, c.y, c.z) or cell_at(c) != 0:
		return false
	var v := color if col < 0 else col
	_push_undo()
	cells[FigureData.idx(c.x, c.y, c.z)] = v
	var m := _mirror_of(c)
	if mirror and m != c and cell_at(m) == 0:
		cells[FigureData.idx(m.x, m.y, m.z)] = v
	Audio.play_sfx("pop")
	_changed()
	return true


func remove_block(c: Vector3i) -> bool:
	if cell_at(c) == 0:
		return false
	_push_undo()
	cells[FigureData.idx(c.x, c.y, c.z)] = 0
	var m := _mirror_of(c)
	if mirror and m != c:
		cells[FigureData.idx(m.x, m.y, m.z)] = 0
	Audio.play_sfx("click")
	_changed()
	return true


func _mirror_of(c: Vector3i) -> Vector3i:
	return Vector3i(FigureData.W - 1 - c.x, c.y, c.z)


func undo() -> void:
	if _undo.is_empty():
		return
	cells = _undo.pop_back()
	_changed()


func clear_all() -> void:
	if FigureData.block_count(cells) == 0:
		return
	_push_undo()
	cells = FigureData.empty_cells()
	_changed()


func load_template(name: String) -> void:
	_push_undo()
	cells = FigureData.template(name)
	Audio.play_sfx("pop")
	_changed()


func _changed() -> void:
	_rebuild_mesh()
	_refresh()
	_update_hover()


# ================================================================ 가리키기

## 화면 위치(판 화면 안 좌표) → {cell: 가리킨 블록(없으면 null), add: 붙일 칸(없으면 null)}
func pick(screen_pos: Vector2) -> Dictionary:
	var out := {"cell": null, "add": null}
	if _cam == null or not _cam.is_inside_tree():
		return out
	var vp_pos := screen_pos
	if _view and _view.size.x > 0 and _view.size.y > 0:
		vp_pos = screen_pos * Vector2(_vp.size) / _view.size
	var o := _cam.project_ray_origin(vp_pos)
	var d := _cam.project_ray_normal(vp_pos)
	return pick_ray(o, d)


## 판 좌표의 빛줄기로 가리키기(칸을 하나씩 따라가는 DDA).
func pick_ray(o: Vector3, dir: Vector3) -> Dictionary:
	var out := {"cell": null, "add": null}
	var d := dir.normalized()
	if d == Vector3.ZERO:
		return out
	var box := AABB(Vector3.ZERO, Vector3(FigureData.W, FigureData.H, FigureData.D))
	var t0 := 0.0
	if not box.has_point(o):
		var hit = box.intersects_ray(o, d)
		if hit != null:
			t0 = (Vector3(hit) - o).length() + 0.0005
		else:
			t0 = -1.0
	if t0 >= 0.0:
		var p := o + d * t0
		var c := Vector3i(clampi(floori(p.x), 0, FigureData.W - 1), clampi(floori(p.y), 0, FigureData.H - 1), clampi(floori(p.z), 0, FigureData.D - 1))
		var step := Vector3i(1 if d.x > 0 else -1, 1 if d.y > 0 else -1, 1 if d.z > 0 else -1)
		var tmax := Vector3.ZERO
		var tdelta := Vector3.ZERO
		for a in 3:
			var da := d[a]
			if absf(da) < 0.000001:
				tmax[a] = INF
				tdelta[a] = INF
			else:
				var edge := float(c[a] + (1 if da > 0 else 0))
				tmax[a] = (edge - p[a]) / da
				tdelta[a] = absf(1.0 / da)
		var normal := Vector3i.ZERO
		# 처음 칸의 들어온 면: 상자 밖에서 왔으면 가장 가까운 면
		if not box.has_point(o):
			var q := p - d * 0.0005
			if q.y <= 0.001:
				normal = Vector3i(0, -1, 0)
			elif q.y >= FigureData.H - 0.001:
				normal = Vector3i(0, 1, 0)
			elif q.x <= 0.001:
				normal = Vector3i(-1, 0, 0)
			elif q.x >= FigureData.W - 0.001:
				normal = Vector3i(1, 0, 0)
			elif q.z <= 0.001:
				normal = Vector3i(0, 0, -1)
			else:
				normal = Vector3i(0, 0, 1)
		for _i in FigureData.W + FigureData.H + FigureData.D + 3:
			if not FigureData.inside(c.x, c.y, c.z):
				break
			if cell_at(c) != 0:
				out["cell"] = c
				var a := c + normal
				if normal != Vector3i.ZERO and FigureData.inside(a.x, a.y, a.z) and cell_at(a) == 0:
					out["add"] = a
				return out
			var ax := 0
			if tmax.y < tmax[ax]:
				ax = 1
			if tmax.z < tmax[ax]:
				ax = 2
			c[ax] += step[ax]
			tmax[ax] += tdelta[ax]
			normal = Vector3i.ZERO
			normal[ax] = -step[ax]
	# 블록을 못 만났으면 바닥(y=0)에 놓기
	if d.y < -0.0001:
		var t := -o.y / d.y
		if t > 0.0:
			var g := o + d * t
			var fc := Vector3i(floori(g.x), 0, floori(g.z))
			if FigureData.inside(fc.x, 0, fc.z) and cell_at(fc) == 0:
				out["add"] = fc
	return out


## 누르면 아무 일도 없는 자리인가(쌓기: 붙일 칸 없음, 빼기: 가리킨 블록 없음). 두 번 누르면 처음 각도, 마우스 모양도 이것으로.
func is_empty_spot(p: Dictionary) -> bool:
	return p["cell"] == null if erase_mode else p["add"] == null


func _orbit(rel: Vector2) -> void:
	yaw = wrapf(yaw - rel.x * 0.01, -PI, PI)
	pitch = clampf(pitch + rel.y * 0.008, -0.15, 1.25)
	_place_camera()


func _update_hover() -> void:
	if _ghost == null:
		return
	if _hover_pos == null or _ldrag or _rdown and _rmoved >= RIGHT_DRAG_PX:
		_ghost.visible = false
		_outline.visible = false
		_set_cursor(_ldrag or _rdown and _rmoved >= RIGHT_DRAG_PX)
		return
	var p := pick(_hover_pos)
	_set_cursor(is_empty_spot(p))
	if erase_mode:
		_ghost.visible = false
		_outline.visible = p["cell"] != null
		if p["cell"] != null:
			_outline.position = Vector3(p["cell"])
		return
	_outline.visible = false
	_ghost.visible = p["add"] != null
	if p["add"] != null:
		_ghost.position = Vector3(p["add"]) + Vector3.ONE * 0.5
		var c := FigureData.color_of(color)
		_ghost_mat.albedo_color = Color(c.r, c.g, c.b, 0.5)


## 빈 곳 위나 돌리는 중에는 네 방향 화살표 모양 마우스 → "여기를 끌면 돌아가요"를 알린다.
func _set_cursor(turn: bool) -> void:
	if _view == null or not _view.is_inside_tree():
		return
	var shape := Control.CURSOR_MOVE if turn else Control.CURSOR_ARROW
	if _view.mouse_default_cursor_shape != shape:
		_view.mouse_default_cursor_shape = shape


func _on_view_input(event: InputEvent) -> void:
	if done:
		return
	if event is InputEventMouseMotion:
		_hover_pos = event.position
		# 창 밖에서 손을 떼 떼기 신호를 못 받은 경우에도 누름·끌기가 남지 않게 한다(아무것도 붙이지 않음).
		if _ldown and not (event.button_mask & MOUSE_BUTTON_MASK_LEFT):
			_ldown = false
			_ldrag = false
		if _ldown:
			_lmoved += event.relative.length()
			if _lmoved >= LEFT_DRAG_PX:
				_ldrag = true
			if _ldrag:
				_orbit(event.relative)
		elif _rdown:
			_rmoved += event.relative.length()
			if _rmoved >= RIGHT_DRAG_PX:
				_orbit(event.relative)
		_update_hover()
	elif event is InputEventMouseButton:
		_hover_pos = event.position
		match event.button_index:
			MOUSE_BUTTON_LEFT:
				if event.pressed:
					if event.double_click and is_empty_spot(pick(event.position)):
						# 빈 곳 두 번 누르기 = 처음 각도. 이 누름은 끌기로 세지 않는다.
						_ldown = false
						_ldrag = false
						reset_view()
						_view.accept_event()
						return
					_ldown = true
					_lmoved = 0.0
					_ldrag = false
				elif _ldown:
					_ldown = false
					var was_drag := _ldrag
					_ldrag = false
					if not was_drag:
						# 끌지 않고 뗐을 때만 붙이기·빼기(돌리려다 잘못 놓지 않게)
						var p := pick(event.position)
						if not is_empty_spot(p):
							if erase_mode:
								remove_block(p["cell"])
							else:
								add_block(p["add"])
				_update_hover()
			MOUSE_BUTTON_RIGHT:
				if event.pressed:
					_rdown = true
					_rmoved = 0.0
				elif _rdown:
					_rdown = false
					if _rmoved < RIGHT_DRAG_PX:
						var p := pick(event.position)
						if p["cell"] != null:
							remove_block(p["cell"])
					_update_hover()
			MOUSE_BUTTON_WHEEL_UP:
				if event.pressed:
					zoom_view(-1.5)
			MOUSE_BUTTON_WHEEL_DOWN:
				if event.pressed:
					zoom_view(1.5)
		_view.accept_event()


func _unhandled_input(event: InputEvent) -> void:
	if done or not is_visible_in_tree():
		return
	if event.is_action_pressed("key_undo"):
		undo()
		get_viewport().set_input_as_handled()


# ================================================================ 완성·저장

func _complete() -> void:
	if FigureData.block_count(cells) < FigureData.MIN_BLOCKS:
		show_feedback(false, "블록을 %d개 이상 쌓아 보세요." % FigureData.MIN_BLOCKS)
		return
	show_feedback(true, "블록 친구가 완성됐어요!")
	finish_creation()


func export_data() -> Dictionary:
	return FigureData.to_doc(cells)


func load_data(doc: Dictionary) -> bool:
	if not CreationCodec.validate(doc).is_empty() or String(doc.get("kind", "")) != "figure":
		return false
	cells = FigureData.decode(String(doc.get("vox", "")))
	_undo.clear()
	_changed()
	return true


func auto_play_for_test() -> void:
	load_template("person")
	_complete()
