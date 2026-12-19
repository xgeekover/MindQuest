class_name CameraRig
extends Node3D
## 아이소메트릭(직교) 카메라. 대상(플레이어)을 부드럽게 따라간다.
## 회전(90도씩)과 확대는 HUD의 화면 버튼이 rotate_by/zoom_by를 부른다. 마우스 휠 확대도 된다.
## W3(OD-W01): allow_modes가 켜진 지역(내 땅)에서는 설정의 보기 방식을 따른다.
##   iso = 비스듬한 위(기본), third = 캐릭터 뒤(원근), first = 캐릭터 눈(원근, 캐릭터 숨김).
##   원근 보기에서는 마우스 오른쪽 단추를 누른 채 끌면 둘러본다(화면 회전 버튼도 그대로). 확대 버튼은 거리를 바꾼다.
##   far_view(멀리 보기)는 잠시 위에서 아주 넓게 본다(눌러 바로 가기, OD-W03).

const PITCH_DEG := -35.0
const DIST := 40.0
## V1(ADR-019, OD-V02 A): 캐릭터가 FHD에서 또렷하게 보이도록 더 가깝게. 2.1.0은 기본 20·최소 12·최대 34였다.
const ZOOM_DEFAULT := 14.0
const ZOOM_MIN := 8.0
const ZOOM_MAX := 30.0

var target: Node3D
var camera: Camera3D
var yaw_deg := 45.0
var _yaw_current := 45.0
var zoom := ZOOM_DEFAULT
var _zoom_current := ZOOM_DEFAULT
var input_enabled := true
## W3: 보기 방식을 바꿀 수 있는 지역인가(내 땅)
var allow_modes := false
var mode := "iso"
var far_view := false
const FAR_ZOOM := 64.0
const THIRD_DIST_MIN := 3.5
const THIRD_DIST_MAX := 14.0
const FIRST_EYE := 1.55
var third_dist := 7.0
var look_pitch := -22.0       # 원근 보기 위아래(도)
var _dragging := false


func _ready() -> void:
	camera = Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = zoom
	camera.near = 0.5
	camera.far = 200.0
	add_child(camera)
	camera.current = true
	_apply(1.0)


func _unhandled_input(event: InputEvent) -> void:
	if not input_enabled:
		return
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			zoom_by(-1.5)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			zoom_by(1.5)
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT:
		_dragging = event.pressed and current_mode() != "iso"
	elif event is InputEventMouseMotion and _dragging:
		yaw_deg = wrapf(yaw_deg - event.relative.x * 0.3, -180.0, 180.0)
		_yaw_current = yaw_deg
		tilt_by(-event.relative.y * 0.25)


## 지금 쓰는 보기 방식(멀리 보기 중에는 늘 위에서)
func current_mode() -> String:
	if far_view or not allow_modes:
		return "iso"
	return mode


func set_mode(m: String) -> void:
	mode = m if m in ["iso", "third", "first"] else "iso"
	look_pitch = -10.0 if mode == "first" else -22.0
	_apply(1.0)


## 원근 보기에서 위아래로 기울이기(도)
func tilt_by(deg: float) -> void:
	look_pitch = clampf(look_pitch + deg, -70.0, 45.0)


func set_far_view(on: bool) -> void:
	far_view = on
	_apply(1.0)


func rotate_by(deg: float) -> void:
	yaw_deg = wrapf(yaw_deg + deg, -180.0, 180.0)


func zoom_by(d: float) -> void:
	if current_mode() == "third":
		third_dist = clampf(third_dist + d * 0.5, THIRD_DIST_MIN, THIRD_DIST_MAX)
		return
	zoom = clampf(zoom + d, ZOOM_MIN, ZOOM_MAX)


## 화면 기준 이동 방향을 월드 방향으로 바꾸는 데 쓰는 현재 회전각(라디안)
func yaw_radians() -> float:
	return deg_to_rad(_yaw_current)


func _process(delta: float) -> void:
	var k := 1.0 if Settings.reduce_motion else clampf(delta * 6.0, 0.0, 1.0)
	_apply(k)


func _apply(k: float) -> void:
	var diff := wrapf(yaw_deg - _yaw_current, -180.0, 180.0)
	_yaw_current = wrapf(_yaw_current + diff * k, -180.0, 180.0)
	_zoom_current = lerpf(_zoom_current, zoom, k)
	if target and is_instance_valid(target):
		global_position = global_position.lerp(target.global_position, k) if k < 1.0 else target.global_position
	rotation_degrees = Vector3(0, _yaw_current, 0)
	if camera == null:
		return
	var m := current_mode()
	if m == "iso":
		camera.projection = Camera3D.PROJECTION_ORTHOGONAL
		camera.near = 0.5
		camera.far = 200.0 if not far_view else 400.0
		var pitch := deg_to_rad(PITCH_DEG)
		var dist := DIST if not far_view else 160.0
		camera.position = Vector3(0, -sin(pitch) * dist, cos(pitch) * dist)
		camera.rotation = Vector3(pitch, 0, 0)
		camera.size = _zoom_current if not far_view else FAR_ZOOM
		return
	camera.projection = Camera3D.PROJECTION_PERSPECTIVE
	camera.fov = 65.0
	camera.near = 0.1
	camera.far = 300.0
	var lp := deg_to_rad(look_pitch)
	if m == "first":
		camera.position = Vector3(0, FIRST_EYE, 0)
		camera.rotation = Vector3(lp, 0, 0)
	else:
		var head := Vector3(0, 1.4, 0)
		camera.position = head + Vector3(0, -sin(lp) * third_dist, cos(lp) * third_dist)
		camera.rotation = Vector3(lp, 0, 0)
