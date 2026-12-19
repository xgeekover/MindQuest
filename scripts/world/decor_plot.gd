class_name DecorPlot
extends Node3D
## 장식 자리. 비어 있으면 둥근 받침만 보이고, 가방에 있는 장식을 놓을 수 있다.

var index := 0
var _holder: Node3D
var _base: MeshInstance3D
var _item_id := ""
var _built := false


func setup(i: int, pos: Vector3) -> void:
	index = i
	position = pos
	name = "Plot_%d" % i
	add_to_group("interactable")


func _ready() -> void:
	_holder = Node3D.new()
	add_child(_holder)
	refresh()


func refresh() -> void:
	var id := ""
	if Game.has_profile():
		id = String(Game.decor().get(str(index), ""))
	if _built and id == _item_id:
		return
	_built = true
	_item_id = id
	UiTheme.clear(_holder)
	# V3: 받침과 장식을 한 덩어리로 굽는다(자리 하나 = 그리기 1번)
	var n := Node3D.new()
	n.add_child(MeshKit.cylinder(1.3, 0.12, Color("#e0d3bd"), Vector3(0, 0.06, 0), -1.0, 24))
	if id != "":
		var it := Content.item(id)
		if not it.is_empty():
			n.add_child(MeshKit._decor_parts(String(it["params"].get("model", ""))))
	_holder.add_child(BlockKit.bake_blocks(n))


func interact_point() -> Vector3:
	return global_position


func interact_radius() -> float:
	return 2.0


func interact_info() -> Dictionary:
	return {"kind": "plot", "id": str(index), "label": "장식 꾸미기" if _item_id == "" else "장식 바꾸기"}


func interact() -> void:
	EventBus.request_screen.emit("decor:%d" % index)
