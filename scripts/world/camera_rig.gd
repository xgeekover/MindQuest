class_name CameraRig
extends Node3D
## 아이소메트릭(직교) 카메라. 대상(플레이어)을 부드럽게 따라간다.
## 회전(90도씩)과 확대는 HUD의 화면 버튼이 rotate_by/zoom_by를 부른다. 마우스 휠 확대도 된다.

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


func rotate_by(deg: float) -> void:
	yaw_deg = wrapf(yaw_deg + deg, -180.0, 180.0)


func zoom_by(d: float) -> void:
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
	if camera:
		var pitch := deg_to_rad(PITCH_DEG)
		camera.position = Vector3(0, -sin(pitch) * DIST, cos(pitch) * DIST)
		camera.rotation = Vector3(pitch, 0, 0)
		camera.size = _zoom_current
