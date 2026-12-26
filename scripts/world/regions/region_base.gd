class_name RegionBase
extends Node3D
## 지역 하나 (ADR-011). RegionHost가 한 번에 하나를 활성으로 둔다.
## 하위 클래스는 플레이어·카메라를 직접 만들고 아래 함수를 채운다.

var region_id := ""
## 지역 목록에 보이지 않는 시험용 지역(배포 빌드에서는 등록하지 않는다).
var hidden := false


## 문(gate) id로 들어왔을 때 플레이어를 놓을 자리. 모르는 문이면 기본 스폰.
func spawn_point(_gate: String = "") -> Vector3:
	return Vector3.ZERO


func get_player() -> PlayerController:
	return null


func get_rig() -> CameraRig:
	return null


func set_input_enabled(on: bool) -> void:
	var p := get_player()
	if p:
		p.set_input_enabled(on)
	var r := get_rig()
	if r:
		r.input_enabled = on
		if not on:
			r.release()   # X9: 입력을 끄면 잡은 마우스도 푼다


## 전환 직후. 카메라를 이 지역 것으로 바꾼다.
func on_enter(gate: String = "") -> void:
	var p := get_player()
	if p:
		# HUD는 group "player"의 첫 노드를 쓴다. 활성 지역의 플레이어만 그룹에 둔다.
		p.add_to_group("player")
		p.global_position = spawn_point(gate)
		p.velocity = Vector3.ZERO
		p.forget_target()
	var r := get_rig()
	if r and r.camera:
		_snap_rig()
		r.camera.current = true


## 이어 하기(3.13.0): on_enter 뒤에 지난번 자리(지역 기준)로 옮긴다. 그 자리가 막혔으면 가까운 빈 곳에 선다.
## 걸을 수 있는 범위 밖이거나 빈 곳이 없으면 옮기지 않고(들어온 자리 그대로) false.
func resume_at(local: Vector3, face: float) -> bool:
	var p := get_player()
	if p == null or not p.is_inside_tree():
		return false
	var at := to_global(Vector3(local.x, clampf(local.y, 0.0, 3.0), local.z))
	# 가장자리에 붙어 서 있던 자리는 반올림으로 살짝 밖일 수 있다(걷기가 곧 안으로 당긴다)
	if Vector2(at.x - p.bounds_center.x, at.z - p.bounds_center.z).length() > p.bounds_radius + 0.1:
		return false
	var free = p.free_spot_near(at)
	if free == null:
		return false
	p.place_at(free, face)
	_snap_rig()
	return true


## 카메라를 플레이어 자리로 바로 옮긴다.
func _snap_rig() -> void:
	var r := get_rig()
	if r and get_player():
		r.global_position = get_player().global_position


## 떠나기 직전. 입력을 끈다.
func on_exit() -> void:
	set_input_enabled(false)
	var p := get_player()
	if p:
		p.remove_from_group("player")
		p.forget_target()


# ------------------------------------------------------------------ 미니맵(N1)

## 지역 지도에 그릴 것(MapCanvas 주석의 형식). 지도가 없는 지역은 빈 사전(작은 지도를 숨긴다).
func minimap_info() -> Dictionary:
	return {}


## 지도 위 내 자리: 지역 기준 땅 (x, z), 몸 각도(rotation.y), 이 지역에 있는가.
func minimap_player() -> Dictionary:
	var p := get_player()
	if p == null or not p.is_inside_tree():
		return {"pos": Vector2.ZERO, "face": 0.0, "here": false}
	var l := to_local(p.global_position)
	return {"pos": Vector2(l.x, l.z), "face": p.rotation.y, "here": true}


## 지도를 돌릴 각도 = 카메라 각도(화면 위쪽이 지도 위쪽).
func minimap_yaw() -> float:
	var r := get_rig()
	return r.yaw_radians() if r else deg_to_rad(45.0)
