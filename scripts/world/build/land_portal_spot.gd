class_name LandPortalSpot
extends Node3D
## 내 땅의 순간이동 문 위 자리(W3, OD-W03). 가까이 가서 누르면 다른 문 목록 창을 연다.

var cell := Vector3i.ZERO
var region: Node


func _ready() -> void:
	add_to_group("interactable")
	name = "Portal_%d_%d_%d" % [cell.x, cell.y, cell.z]


func interact_point() -> Vector3:
	return global_position


func interact_radius() -> float:
	return 1.6


func interact_info() -> Dictionary:
	return {"kind": "portal", "id": "%d,%d,%d" % [cell.x, cell.y, cell.z], "label": "순간이동 문 쓰기"}


func interact() -> void:
	EventBus.request_screen.emit("portals:%d,%d,%d" % [cell.x, cell.y, cell.z])
