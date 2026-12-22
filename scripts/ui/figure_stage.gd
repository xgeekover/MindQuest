class_name FigureStage
extends SubViewportContainer
## X8 블록 친구를 3D로 천천히 돌려 보여 주는 작은 무대(작품 크게 보기).
## 마우스로 끌면 직접 돌린다. 움직임 줄이기가 켜져 있으면 저절로 돌지 않는다.

var _vp: SubViewport
var _pivot: Node3D
var _model: Node3D
var _cam: Camera3D
var _drag := false
var spin := 0.6


func _init() -> void:
	stretch = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	_vp = SubViewport.new()
	_vp.own_world_3d = true
	_vp.size = Vector2i(640, 430)
	_vp.msaa_3d = Viewport.MSAA_2X
	add_child(_vp)
	var world := Node3D.new()
	_vp.add_child(world)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color("#e3f1fa")
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color.WHITE
	e.ambient_light_energy = 0.55
	env.environment = e
	world.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.8, 0.5, 0)
	sun.light_energy = 0.9
	world.add_child(sun)
	var floor_mi := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 1.2
	cyl.bottom_radius = 1.2
	cyl.height = 0.06
	var fm := StandardMaterial3D.new()
	fm.albedo_color = Color("#b9c7d3")
	cyl.material = fm
	floor_mi.mesh = cyl
	floor_mi.position.y = -0.03
	world.add_child(floor_mi)
	_pivot = Node3D.new()
	world.add_child(_pivot)
	_cam = Camera3D.new()
	_cam.fov = 35.0
	_cam.position = Vector3(0, 1.45, 4.4)
	world.add_child(_cam)
	_cam.look_at_from_position(_cam.position, Vector3(0, 0.85, 0), Vector3.UP)
	gui_input.connect(_on_input)


func set_cells(cells: PackedByteArray) -> void:
	if _model:
		_model.queue_free()
	_model = FigureModel.build(cells)
	_pivot.add_child(_model)


func model() -> Node3D:
	return _model


func _process(delta: float) -> void:
	if not _drag and not Settings.reduce_motion:
		_pivot.rotation.y = wrapf(_pivot.rotation.y + delta * spin, -PI, PI)


func _on_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_drag = event.pressed
	elif event is InputEventMouseMotion and _drag:
		_pivot.rotation.y = wrapf(_pivot.rotation.y + event.relative.x * 0.01, -PI, PI)
