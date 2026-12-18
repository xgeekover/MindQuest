class_name SideCamera
extends Node3D
## 모험 스테이지 카메라 (T-A1-04). 옆에서 조금 위를 내려다보는 고정 시점(직교).
## 주인공을 따라가되 바라보는 쪽을 더 보여 주고, 지도 밖(왼쪽·오른쪽 끝, 너무 아래)은 덜 보이게 막는다.
## 좌표는 스테이지 칸 좌표(1칸 = 1m). "움직임 줄이기"면 부드럽게 따라가지 않고 바로 맞춘다.

const VIEW_H := 11.0         # 화면 세로에 보이는 칸 수
const PITCH_DEG := -9.0
const DIST := 30.0
const LOOK_AHEAD := 2.2
const BODY_CENTER := 1.6     # 발에서 화면 가운데까지 높이

var camera: Camera3D
var stage_size := Vector2(40, 12)
var focus := Vector2.ZERO
var _ahead := 0.0


func _ready() -> void:
	name = "SideCamera"
	camera = Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.keep_aspect = Camera3D.KEEP_HEIGHT
	camera.size = VIEW_H
	camera.near = 1.0
	camera.far = 80.0
	camera.rotation_degrees = Vector3(PITCH_DEG, 0, 0)
	camera.position = Vector3(0, -sin(deg_to_rad(PITCH_DEG)) * DIST, cos(deg_to_rad(PITCH_DEG)) * DIST)
	add_child(camera)


func view_width() -> float:
	var vp := get_viewport()
	var aspect := 16.0 / 9.0
	if vp:
		var s := vp.get_visible_rect().size
		if s.y > 0:
			aspect = s.x / s.y
	return VIEW_H * aspect


## 주인공 발 위치를 따라간다. snap이면 바로 맞춘다.
func follow(feet: Vector2, facing: int, delta: float, snap: bool = false) -> void:
	var want_ahead := LOOK_AHEAD * float(facing)
	var instant := snap or Settings.reduce_motion
	_ahead = want_ahead if instant else move_toward(_ahead, want_ahead, delta * 3.0)
	var target := clamp_focus(Vector2(feet.x + _ahead, feet.y + BODY_CENTER))
	if instant:
		focus = target
	else:
		var t := clampf(delta * 6.0, 0.0, 1.0)
		focus = Vector2(lerpf(focus.x, target.x, t), lerpf(focus.y, target.y, clampf(delta * 4.0, 0.0, 1.0)))
	position = Vector3(focus.x, focus.y, 0)


## 화면이 지도 밖을 많이 비추지 않게 한다. 아래는 낭떠러지가 조금 보이도록 반 칸 여유를 둔다.
func clamp_focus(f: Vector2) -> Vector2:
	var hw := view_width() * 0.5
	var hh := VIEW_H * 0.5
	var x := f.x
	if stage_size.x <= hw * 2.0:
		x = stage_size.x * 0.5
	else:
		x = clampf(x, hw, stage_size.x - hw)
	var y := clampf(f.y, hh - 0.5, maxf(hh - 0.5, stage_size.y - hh + 1.0))
	return Vector2(x, y)
