class_name AvatarPreview
extends VBoxContainer
## 옷장 미리보기(E6, R-15): 내 캐릭터와 펫을 작은 3D 화면에 보여 준다.
## 그림은 한 번만 그리고(UPDATE_ONCE, TextureRect로 보여 줌) 돌리기 버튼을 누를 때만 다시 그린다. 그래서 창을 열어 둬도
## 매 프레임 3D를 그리지 않는다. 움직임 줄이기와 상관없이 저절로 돌지 않는다.

const VIEW_SIZE := Vector2i(220, 290)
var _vp: SubViewport
var _pivot: Node3D


func _ready() -> void:
	add_theme_constant_override("separation", 6)
	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override("panel", UiTheme.box(UiTheme.c("bg"), UiTheme.c("border"), 16, 2, 4))
	add_child(frame)
	# SubViewportContainer는 화면에 들어올 때 SubViewport를 '항상 그리기'로 바꿔 버린다.
	# 그래서 TextureRect로 그림만 보여 주고 SubViewport는 한 번만 그리게 둔다(R-15).
	var shown := TextureRect.new()
	shown.custom_minimum_size = Vector2(VIEW_SIZE)
	shown.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shown.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	frame.add_child(shown)
	_vp = SubViewport.new()
	_vp.size = VIEW_SIZE
	_vp.transparent_bg = true
	_vp.own_world_3d = true
	_vp.msaa_3d = Viewport.MSAA_4X
	_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	shown.add_child(_vp)
	shown.texture = _vp.get_texture()
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-45, 30, 0)
	sun.light_energy = 1.1
	_vp.add_child(sun)
	var cam := Camera3D.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color.WHITE
	env.ambient_light_energy = 0.55
	cam.environment = env
	cam.fov = 34.0
	# 캐릭터와 오른쪽 펫(어른 펫은 더 크다)이 모두 들어오게 가운데를 조금 오른쪽에 둔다.
	cam.position = Vector3(0.35, 1.15, 4.4)
	_vp.add_child(cam)
	cam.look_at(Vector3(0.35, 0.78, 0), Vector3.UP)
	_pivot = Node3D.new()
	_vp.add_child(_pivot)
	var row := UiTheme.hbox(6)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	add_child(row)
	row.add_child(UiTheme.ghost_button("왼쪽으로 돌리기", func(): turn(-45.0), -4))
	row.add_child(UiTheme.ghost_button("오른쪽으로 돌리기", func(): turn(45.0), -4))
	refresh()


## 지금 모습으로 다시 만든다.
func refresh() -> void:
	if _pivot == null:
		return
	for ch in _pivot.get_children():
		ch.queue_free()
	var av := Game.avatar() if Game.has_profile() else {}
	var body := AvatarBuilder.build(av)
	_pivot.add_child(body)
	var pid := Character.current_pet()
	if pid != "":
		var pet := AvatarBuilder.pet_model(pid, Character.pet_stage(pid))
		if pet:
			pet.position = Vector3(0.72, 0, 0.3)
			pet.rotation_degrees = Vector3(0, -25, 0)
			_pivot.add_child(pet)
	_redraw()


func turn(deg: float) -> void:
	_pivot.rotation_degrees.y = fposmod(_pivot.rotation_degrees.y + deg, 360.0)
	_redraw()


func _redraw() -> void:
	if _vp:
		_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
