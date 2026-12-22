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
		r.global_position = p.global_position if p else r.global_position
		r.camera.current = true


## 떠나기 직전. 입력을 끈다.
func on_exit() -> void:
	set_input_enabled(false)
	var p := get_player()
	if p:
		p.remove_from_group("player")
		p.forget_target()
