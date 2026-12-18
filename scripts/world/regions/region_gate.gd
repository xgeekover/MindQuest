class_name RegionGate
extends Node3D
## 지역을 잇는 문. 플레이어가 다가가 누르면 EventBus.region_travel_requested를 보낸다.

var gate_id := ""
var to_region := ""
var to_gate := ""
var label := ""
## 기둥 대신 쓸 모양(예: 마을의 '내 집' 오두막). 비어 있으면 기본 나무 기둥.
var custom_model: Node3D = null
## 닫힌 문 판정(E7). 이유 글을 돌려주는 Callable. ""이면 열림. 비어 있으면 늘 열림.
var lock_check: Callable
## 닫혀 있을 때 안내 버튼 글.
var locked_label := ""


func setup(id: String, region: String, arrive_gate: String, text: String) -> void:
	gate_id = id
	to_region = region
	to_gate = arrive_gate
	label = text
	name = "Gate_" + id
	add_to_group("interactable")


func _ready() -> void:
	if custom_model:
		add_child(custom_model)
		return
	var post := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(2.4, 2.6, 0.4)
	post.mesh = bm
	post.position = Vector3(0, 1.3, 0)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("#8d6e63")
	post.material_override = mat
	add_child(post)


func interact_point() -> Vector3:
	return global_position


func interact_radius() -> float:
	return 2.4


func lock_reason() -> String:
	return String(lock_check.call()) if lock_check.is_valid() else ""


func interact_info() -> Dictionary:
	var reason := lock_reason()
	if reason != "":
		return {"kind": "gate", "id": gate_id, "label": locked_label if locked_label != "" else label, "locked": true}
	return {"kind": "gate", "id": gate_id, "label": label}


func interact() -> void:
	var reason := lock_reason()
	if reason != "":
		EventBus.toast.emit(reason, "info")
		return
	EventBus.region_travel_requested.emit(to_region, to_gate)
