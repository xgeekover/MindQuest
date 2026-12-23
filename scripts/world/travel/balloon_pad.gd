class_name BalloonPad
extends Node3D
## C1: 구름 마을 열기구 정류장(기차역 대신). 연보라 둥근 판 위에 열기구가 매여 있고,
## 판 가운데에서 누르면 "어디로 갈까요?" 창이 열린다(EventBus.open_station, StationGate와 같은 길).
## 판의 +z 쪽이 마을 가운데를 보게 놓는다.

var town_id := "cloud_town"
var theme := "cloud"
var _balloon: Node3D
var _flame: Node3D
var _t := 0.0


func setup(p_town_id: String) -> void:
	town_id = p_town_id
	name = "Station_" + town_id
	add_to_group("interactable")


func _ready() -> void:
	var n := Node3D.new()
	# 3.10.1 보완: 판 안쪽(#ede7f6)이 마을 빛에서 흰색으로 넘쳐 보여서 한 단계 진한 연보라로, 테두리와 안쪽 띠로 판 모양이 보이게
	n.add_child(MeshKit.cylinder(4.2, 0.24, Color("#a996d6"), Vector3(0, 0.12, 0), -1.0, 28))
	n.add_child(MeshKit.cylinder(3.4, 0.06, Color("#d3c6ee"), Vector3(0, 0.27, 0), -1.0, 28))
	n.add_child(MeshKit.cylinder(2.3, 0.07, Color("#c4b4e8"), Vector3(0, 0.275, 0), -1.0, 28))
	n.add_child(MeshKit.cylinder(2.1, 0.08, Color("#d3c6ee"), Vector3(0, 0.28, 0), -1.0, 28))
	for k in 8:
		var a := TAU * float(k) / 8.0
		n.add_child(MeshKit.box(Vector3(0.12, 1.2, 0.12), Color("#ffffff"), Vector3(cos(a) * 3.9, 0.6, sin(a) * 3.9)))
		n.add_child(MeshKit.sphere(0.2, Color(BalloonKit.COLORS[k % 6]), Vector3(cos(a) * 3.9, 1.3, sin(a) * 3.9), 0.4, 8))
	add_child(BlockKit.bake_blocks(n))
	var b := BalloonKit.build()
	_balloon = b["root"]
	_flame = b["flame"]
	_balloon.position = Vector3(0, 0.3, -1.0)
	add_child(_balloon)
	# 3.10.1: 알약 바탕 표지, 하늘 조종사(왼쪽)와 겹치지 않게 오른쪽에 둔다
	var sign := MeshKit.name_tag("%s 열기구 정류장" % String(Content.town(town_id).get("name", "")), 34, Color.WHITE, Color("#4a3a7a"))
	sign.position = Vector3(3.4, 3.2, 1.6)
	add_child(sign)
	MeshKit.static_box(self, Vector3(1.8, 2.6, 1.8), Vector3(0, 1.3, -1.0))
	refresh()


func refresh() -> void:
	if _flame:
		_flame.visible = TownTravel.any_trip_open(town_id)


func is_active() -> bool:
	return TownTravel.any_trip_open(town_id)


func _process(delta: float) -> void:
	_t += delta
	if _balloon and not Settings.reduce_motion:
		_balloon.position.y = 0.3 + sin(_t * 1.1) * 0.08


func interact_point() -> Vector3:
	return global_transform * Vector3(0, 0, 2.6)


func interact_radius() -> float:
	return 3.2


func interact_info() -> Dictionary:
	return {"kind": "station", "id": town_id, "label": "열기구 정류장: 어디로 갈까요?"}


func interact() -> void:
	EventBus.open_station.emit(town_id)
