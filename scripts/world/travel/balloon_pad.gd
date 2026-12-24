class_name BalloonPad
extends Node3D
## C1: 열기구 정류장. 둥근 판 위에 열기구가 매여 있고, 판 앞에서 누르면 "어디로 갈까요?" 창이 열린다.
## - theme "cloud"(구름 마을, 기차역 대신): 연보라 구름 판. 누르면 EventBus.open_station(열기구는 마인드 타운에만 닿는다).
## - theme "meadow"(3.12.1, 마인드 타운 수학 회관 뒤 북쪽 바깥): 나무 데크와 풀빛 테두리, 둘레에 색 풍선 기둥.
##   구름 마을이 아직 닫혀 있으면 버너 불이 꺼져 있고 "닫힌 정류장" 팻말이 보인다. 누르면 EventBus.open_balloonport.
## 판의 +z 쪽이 마을 가운데를 보게 놓는다.

var town_id := "cloud_town"
var theme := "cloud"
## 잠긴 팻말을 가까이에서만 보이게 할 그룹(마을은 TownWorld.NEAR_LABEL). 비면 늘 보인다.
var near_group := ""
var _balloon: Node3D
var _flame: Node3D
var _closed: Node3D
var _t := 0.0


func setup(p_town_id: String, p_theme := "cloud") -> void:
	town_id = p_town_id
	theme = p_theme
	name = ("BalloonPort_" if theme == "meadow" else "Station_") + town_id
	add_to_group("interactable")


func _ready() -> void:
	if theme == "meadow":
		_build_meadow_pad()
	else:
		_build_cloud_pad()
	MeshKit.static_box(self, Vector3(1.8, 2.6, 1.8), Vector3(0, 1.3, -1.0))
	refresh()


func _build_cloud_pad() -> void:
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
	_place_balloon(Vector3(0, 0.3, -1.0))
	# 3.10.1: 알약 바탕 표지, 하늘 조종사(왼쪽)와 겹치지 않게 오른쪽에 둔다
	var sign := MeshKit.name_tag("%s 열기구 정류장" % String(Content.town(town_id).get("name", "")), 34, Color.WHITE, Color("#4a3a7a"))
	sign.position = Vector3(3.4, 3.2, 1.6)
	add_child(sign)


## 마인드 타운 열기구 정류장: 둥근 나무 데크(가운데 보라 고리), 풀빛 테두리, 둘레 풍선 기둥(앞 두 자리는 들어오는 길로 비움),
## 뒤쪽에 바람 자루 깃대.
func _build_meadow_pad() -> void:
	var n := Node3D.new()
	n.add_child(MeshKit.cylinder(4.4, 0.14, Color("#7cb342"), Vector3(0, 0.07, 0), -1.0, 28))
	n.add_child(MeshKit.cylinder(4.0, 0.26, Color("#c49a6c"), Vector3(0, 0.13, 0), -1.0, 28))
	for k in 6:   # 데크 널 줄
		n.add_child(MeshKit.box(Vector3(6.6 - absf(float(k) - 2.5) * 1.1, 0.04, 0.1), Color("#a87f55"), Vector3(0, 0.27, -2.6 + 1.04 * float(k))))
	n.add_child(MeshKit.cylinder(2.3, 0.05, Color("#9c88d4"), Vector3(0, 0.28, -0.6), -1.0, 24))
	n.add_child(MeshKit.cylinder(1.9, 0.06, Color("#c49a6c"), Vector3(0, 0.29, -0.6), -1.0, 24))
	for k in 8:
		var a := TAU * float(k) / 8.0 + PI / 8.0
		var p := Vector3(sin(a), 0, -cos(a)) * 3.8
		if absf(p.x) < 1.6 and p.z > 0.0:
			continue
		n.add_child(MeshKit.box(Vector3(0.14, 1.5, 0.14), Color("#ffffff"), p + Vector3(0, 0.75, 0)))
		n.add_child(MeshKit.sphere(0.24, Color(BalloonKit.COLORS[k % 6]), p + Vector3(0, 1.62, 0), 0.4, 8))
	# 바람 자루(줄무늬 원뿔)와 깃대
	n.add_child(MeshKit.box(Vector3(0.16, 4.2, 0.16), Color("#eceff1"), Vector3(-3.0, 2.1, -2.6)))
	for k in 3:
		var sock := MeshKit.cylinder(0.32 - 0.06 * float(k), 0.5, Color("#ff7043") if k % 2 == 0 else Color("#ffffff"), Vector3(-2.7 + 0.5 * float(k), 3.9, -2.6), 0.26 - 0.06 * float(k), 10)
		sock.rotation.z = PI / 2.0
		n.add_child(sock)
	add_child(BlockKit.bake_blocks(n))
	_place_balloon(Vector3(0, 0.3, -0.6))
	var sign := MeshKit.name_tag("%s 열기구 정류장" % String(Content.town(town_id).get("name", "")), 34, Color.WHITE, Color("#4a3a7a"))
	sign.position = Vector3(3.4, 3.4, 1.4)
	add_child(sign)
	_closed = Node3D.new()
	_closed.name = "Closed"
	var tw := Content.town(target_town())
	var u: Dictionary = tw.get("unlock", {})
	var need := String(Content.town(String(u.get("town", ""))).get("name", "앞 마을"))
	var cs := MeshKit.text3d("닫힌 정류장: %s 배움터를 모두 1단계로 밝히면 떠나요" % need, 24, Color.WHITE, Color("#37474f"))
	cs.position = Vector3(0, 8.4, 0)
	if near_group != "":
		cs.add_to_group(near_group)
	_closed.add_child(cs)
	add_child(_closed)


func _place_balloon(p: Vector3) -> void:
	var b := BalloonKit.build()
	_balloon = b["root"]
	_flame = b["flame"]
	_balloon.position = p
	add_child(_balloon)


## 열기구로 가는 마을 id(마인드 타운 정류장에서 갈 곳). 구름 마을 정류장이면 그 마을 자신.
func target_town() -> String:
	if theme != "meadow":
		return town_id
	var d := TownTravel.destinations(town_id, "balloon")
	return String(d[0]) if not d.is_empty() else ""


func refresh() -> void:
	var on := is_active()
	if _flame:
		_flame.visible = on
	if _closed:
		_closed.visible = not on


func is_active() -> bool:
	return TownTravel.any_trip_open(town_id, "balloon")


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
	if theme == "meadow":
		EventBus.open_balloonport.emit(town_id)
	else:
		EventBus.open_station.emit(town_id)
