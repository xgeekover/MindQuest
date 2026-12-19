class_name RequestBoard
extends Node3D
## 마을 게시판(E2). 누르면 마을 정보 창(마을 발전도·주민·부탁)을 연다.
## 상시 HUD 버튼을 늘리지 않고 마을 안의 물건으로 새 화면에 들어가게 한다(확장 GDD §11).

var _mark: Label3D
var _t := 0.0


func setup(pos: Vector3) -> void:
	name = "RequestBoard"
	position = pos
	var to_center := -pos
	to_center.y = 0
	rotation.y = atan2(to_center.x, to_center.z)   # 게시판 앞면이 광장을 본다
	add_to_group("interactable")


func _ready() -> void:
	var n := Node3D.new()
	for x in [-1.1, 1.1]:
		n.add_child(MeshKit.box(Vector3(0.18, 2.2, 0.18), Color("#8d6e4f"), Vector3(x, 1.1, 0)))
	n.add_child(MeshKit.box(Vector3(2.6, 1.5, 0.12), Color("#a1785a"), Vector3(0, 1.55, 0)))
	n.add_child(MeshKit.box(Vector3(2.4, 1.3, 0.04), Color("#e8d5b0"), Vector3(0, 1.55, 0.07)))
	n.add_child(MeshKit.prism(Vector3(2.9, 0.45, 0.6), Color("#6d4c41"), Vector3(0, 2.5, 0)))
	var notes := [Color("#fff59d"), Color("#b3e5fc"), Color("#f8bbd0"), Color("#c8e6c9")]
	for i in notes.size():
		n.add_child(MeshKit.box(Vector3(0.45, 0.5, 0.02), notes[i], Vector3(-0.8 + i * 0.53, 1.55 + (0.12 if i % 2 == 0 else -0.12), 0.1)))
	add_child(BlockKit.bake_blocks(n))
	MeshKit.static_box(self, Vector3(2.6, 2.2, 0.4), Vector3(0, 1.1, 0))
	var label := MeshKit.text3d("마을 게시판", 40, Color.WHITE, Color("#4e342e"))
	label.add_to_group(TownWorld.NEAR_LABEL)
	label.position = Vector3(0, 3.1, 0)
	add_child(label)
	_mark = MeshKit.text3d("!", 64, Color("#ffd54f"), Color("#2b2b3a"))
	_mark.position = Vector3(0, 3.7, 0)
	add_child(_mark)
	refresh()


## 해결해서 보상을 기다리는 부탁이 있으면 ★, 아직 남은 부탁이 있으면 !, 없으면 숨긴다.
func refresh() -> void:
	if _mark == null:
		return
	var mark := ""
	for e in TownLife.request_list():
		if e["claimed"]:
			continue
		if e["done"]:
			mark = "★"
			break
		mark = "!"
	_mark.text = mark
	_mark.visible = mark != ""


func _process(delta: float) -> void:
	_t += delta
	if _mark and _mark.visible and not Settings.reduce_motion:
		_mark.position.y = 3.7 + sin(_t * 3.0) * 0.1


func interact_point() -> Vector3:
	return global_position + global_transform.basis.z * 1.0


func interact_radius() -> float:
	return 2.4


func interact_info() -> Dictionary:
	return {"kind": "board", "id": "town", "label": "마을 게시판 보기"}


func interact() -> void:
	EventBus.request_screen.emit("town")
