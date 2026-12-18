class_name HomeDisplay
extends Node3D
## 내 집의 전시 가구(액자·음악 상자·영사기) 하나. 가까이 가서 누르면 작품을 보거나 듣는다.
## 아무것도 걸지 않았으면 작품 보관함을 열어 걸 작품을 고르게 한다(T-E5-05).

const LABELS := {
	"paint": ["그림 보기", "액자에 그림 걸기"],
	"music": ["노래 듣기", "음악 상자에 노래 넣기"],
	"flipbook": ["영상 보기", "영사기에 플립북 넣기"],
}

var key := ""
var kind := "paint"
var creation_id := ""
var region: Node


func _ready() -> void:
	add_to_group("interactable")


func interact_point() -> Vector3:
	return global_position


func interact_radius() -> float:
	return 1.9


func interact_info() -> Dictionary:
	var pair: Array = LABELS.get(kind, ["보기", "작품 걸기"])
	return {"kind": "display", "id": key, "label": String(pair[0] if _has_work() else pair[1])}


func _has_work() -> bool:
	return creation_id != "" and not Studio.entry(creation_id).is_empty()


func interact() -> void:
	if not _has_work():
		EventBus.request_screen.emit("creations_pick:" + key)
		return
	if kind == "music" and region and region.has_method("play_song"):
		region.play_song(creation_id)
		EventBus.toast.emit("노래를 들려줘요: %s" % Studio.title_of(Studio.entry(creation_id)), "info")
		return
	EventBus.request_screen.emit("creation:" + creation_id)
