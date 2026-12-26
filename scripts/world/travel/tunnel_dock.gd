class_name TunnelDock
extends Node3D
## U1 지하철역(PLAN_U §2). 다른 정류장처럼 누르면 "어디로 갈까요?" 창이 열린다.
## - theme "meadow"(마인드 타운, 디지털 센터 뒤): 풀 덮인 언덕의 돌 터널 문에서 지하터널 열차가 코를 내밀고 있다.
##   땅속 마을이 아직 닫혀 있으면 열차는 잿빛이고 "닫힌 역" 팻말이 보인다. 누르면 EventBus.open_tunnelport.
## - theme "cave"(땅속 마을 역): 수정이 박힌 바위 언덕의 터널 문. 누르면 EventBus.open_station.
## +z 쪽이 마을 가운데를 본다.

var town_id := "town"
var theme := "meadow"
## 잠긴 팻말을 가까이에서만 보이게 할 그룹(마을은 TownWorld.NEAR_LABEL). 비면 늘 보인다.
var near_group := ""
var _train: Node3D
var _train_dim: Node3D
var _closed: Node3D
var _t := 0.0


func setup(p_town_id: String, p_theme: String) -> void:
	town_id = p_town_id
	theme = p_theme
	name = "TunnelPort_" + town_id
	add_to_group("interactable")


func _ready() -> void:
	_build()
	refresh()


## 지하터널 열차로 가는 마을 id(마인드 타운 역에서 갈 곳)
func target_town() -> String:
	if theme == "cave":
		return town_id
	for t in Content.towns():
		if TownTravel.travel_of(String(t["id"])) == "tunnel" and String(t.get("port", "")) == town_id:
			return String(t["id"])
	return ""


func _build() -> void:
	var cave := theme == "cave"
	var n := Node3D.new()
	var rn := Node3D.new()
	# 언덕
	var earth := Color("#6f6077") if cave else Color("#a97f5c")
	var top := Color("#83719a") if cave else Color("#7cb75a")
	var hill := MeshKit.sphere(4.0, earth, Vector3(0, -0.5, -2.7), 0.0, 22)
	hill.scale = Vector3(1.12, 0.98, 0.86)
	rn.add_child(hill)
	var cap := MeshKit.sphere(3.95, top, Vector3(0, -0.1, -2.95), 0.0, 22)
	cap.scale = Vector3(1.09, 0.97, 0.84)
	rn.add_child(cap)
	TunnelKit.portal(n, Vector3(0, 0, 0.55), 0.0, Color("#b7a7c4") if cave else Color("#c9b59b"))
	TunnelKit.track(n, 4.4, Vector3(0, 0, 2.0), PI / 2.0)
	# 양옆 승강장 널과 등불
	var plat := Color("#a894b5") if cave else Color("#d9c2a0")
	for sx in [-1.0, 1.0]:
		n.add_child(MeshKit.box(Vector3(1.7, 0.3, 3.4), plat, Vector3(sx * 2.25, 0.15, 2.5)))
		n.add_child(MeshKit.box(Vector3(0.16, 0.04, 3.4), Color("#f6c445"), Vector3(sx * 1.48, 0.32, 2.5)))
		n.add_child(MeshKit.box(Vector3(1.7, 0.16, 0.5), plat.darkened(0.1), Vector3(sx * 2.25, 0.08, 4.4)))
		CaveKit.lamp_post(rn, Vector3(sx * 2.85, 0.3, 1.3), PI if sx > 0.0 else 0.0)
	n.add_child(MeshKit.box(Vector3(1.7, 0.36, 0.22), Color("#d9534f"), Vector3(0, 0.3, 4.2)))
	if cave:
		CaveKit.crystals(rn, Vector3(-3.4, 0.3, -0.6), 1.2, CaveKit.GEMS[0], 0.45, 3)
		CaveKit.crystals(rn, Vector3(3.5, 0.3, -0.8), 1.0, CaveKit.GEMS[1], 0.45, 4)
		CaveKit.crystals(rn, Vector3(1.2, 3.3, -2.4), 0.8, CaveKit.GEMS[2], 0.45, 5)
		CaveKit.mushroom_patch(rn, Vector3(-1.4, 3.3, -2.3), 0.8, CaveKit.CAPS[2])
	else:
		n.add_child(MeshKit.tree(Vector3(-1.7, 3.0, -3.6), 0.8, Color("#5aa653")))
		n.add_child(MeshKit.tree(Vector3(1.9, 2.8, -3.9), 0.65, Color("#6dbb63")))
		n.add_child(MeshKit.bush(Vector3(3.4, 1.3, -1.6), Color("#6dbb63")))
		n.add_child(MeshKit.bush(Vector3(-3.6, 1.1, -1.5), Color("#8bc34a")))
		CaveKit.crystals(rn, Vector3(-3.9, 0.0, 0.2), 0.62, CaveKit.GEMS[0], 0.3, 6)
		CaveKit.crystals(rn, Vector3(3.9, 0.0, 0.1), 0.55, CaveKit.GEMS[1], 0.3, 7)
	add_child(BlockKit.bake_blocks(n))
	add_child(CaveKit.bake(rn))
	_train = _nose_train(true)
	add_child(_train)
	if not cave:
		_train_dim = _nose_train(false)
		add_child(_train_dim)
	add_child(CaveKit.light_pools([[Vector3(-2.3, 0.3, 1.5), 1.7, Color(1.0, 0.8, 0.45, 0.4)], [Vector3(2.3, 0.3, 1.5), 1.7, Color(1.0, 0.8, 0.45, 0.4)]]))
	var sign := MeshKit.name_tag("%s 지하철역" % String(Content.town(town_id).get("name", "")), 34, Color.WHITE, Color("#7a4a86") if cave else Color("#8d5a2b"))
	sign.position = Vector3(0, 4.55 if cave else 4.3, 0.4)
	add_child(sign)
	if not cave:
		_closed = Node3D.new()
		_closed.name = "Closed"
		var u: Dictionary = Content.town(target_town()).get("unlock", {})
		var need := String(Content.town(String(u.get("town", ""))).get("name", "앞 마을"))
		var cs := MeshKit.text3d("닫힌 역: %s 배움터를 모두 1단계로 밝히면 떠나요" % need, 24, Color.WHITE, Color("#37474f"))
		cs.position = Vector3(0, 5.2, 0.4)
		if near_group != "":
			cs.add_to_group(near_group)
		_closed.add_child(cs)
		add_child(_closed)
	MeshKit.static_box(self, Vector3(8.0, 3.0, 5.2), Vector3(0, 1.5, -2.2))
	MeshKit.static_box(self, Vector3(6.2, 2.4, 3.9), Vector3(0, 1.2, 2.35))


## 터널에서 코를 내민 앞칸 하나(+z를 본다)
func _nose_train(active: bool) -> Node3D:
	var t: Dictionary = TunnelKit.build_train(active, 0)
	var root: Node3D = t["root"]
	root.name = "Train" if active else "TrainDim"
	root.rotation.y = -PI / 2.0
	root.position = Vector3(0, 0.12, 1.35)
	return root


## 갈 수 있는지에 따라 열차 색과 닫힘 팻말을 바꾼다.
func refresh() -> void:
	var on := is_active()
	if _train:
		_train.visible = on or theme == "cave"
	if _train_dim:
		_train_dim.visible = not on
	if _closed:
		_closed.visible = not on


func is_active() -> bool:
	if theme == "cave":
		return TownTravel.any_trip_open(town_id, "tunnel")
	var tt := target_town()
	return tt != "" and TownTravel.is_open(tt)


func _process(delta: float) -> void:
	if Settings.reduce_motion or _train == null or not _train.visible:
		return
	_t += delta
	_train.position.z = 1.35 + sin(_t * 0.9) * 0.05   # 떠날 준비를 하며 살짝 들썩인다


func interact_point() -> Vector3:
	return global_transform * Vector3(0, 0, 4.4)


func interact_radius() -> float:
	return 3.2


func interact_info() -> Dictionary:
	return {"kind": "station", "id": town_id, "label": "지하철역: 어디로 갈까요?"}


func interact() -> void:
	if theme == "cave":
		EventBus.open_station.emit(town_id)
	else:
		EventBus.open_tunnelport.emit(town_id)
