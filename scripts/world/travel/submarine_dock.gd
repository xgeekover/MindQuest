class_name SubmarineDock
extends Node3D
## O1 잠수함 항구(PLAN_O §3). 기차역·열기구 정류장처럼 누르면 "어디로 갈까요?" 창이 열린다.
## - theme "meadow"(마인드 타운 항구): 작은 둥근 물웅덩이에 노란 잠수함이 떠 있고, 나무 잔교와 작은 등대가 선다.
##   바닷속 마을이 아직 닫혀 있으면 잠수함은 잿빛이고 "닫힌 항구" 팻말이 보인다. 누르면 EventBus.open_harbor.
## - theme "sea"(바닷속 마을 정류장): 산호 돌 판 위에 잠수함이 썰매 다리로 앉아 있고 조개 아치가 선다. 누르면 EventBus.open_station.
## +z 쪽이 마을 가운데를 본다. 물(웅덩이)에는 들어가지 못한다(보이지 않는 벽).

const POOL_R := 3.8
const POOL_C := Vector3(0, 0, -1.6)

var town_id := "town"
var theme := "meadow"
## 잠긴 팻말을 가까이에서만 보이게 할 그룹(마을은 TownWorld.NEAR_LABEL). 비면 늘 보인다.
var near_group := ""
var _sub: Node3D
var _sub_dim: Node3D
var _closed: Node3D
var _prop: Node3D
var _t := 0.0


func setup(p_town_id: String, p_theme: String) -> void:
	town_id = p_town_id
	theme = p_theme
	name = "Harbor_" + town_id
	add_to_group("interactable")


func _ready() -> void:
	if theme == "sea":
		_build_sea_pad()
	else:
		_build_pool()
	refresh()


## 바닷속 마을(잠수함으로 가는 마을) id. 마인드 타운 항구에서 갈 곳.
func target_town() -> String:
	if theme == "sea":
		return town_id
	for t in Content.towns():
		if String(t.get("port", "")) == town_id and String(t.get("travel", "")) == "submarine":
			return String(t["id"])
	return ""


func _build_pool() -> void:
	var n := Node3D.new()
	# 돌 테두리와 물
	n.add_child(MeshKit.cylinder(POOL_R + 0.5, 0.22, Color("#9e9a8f"), POOL_C + Vector3(0, 0.11, 0), -1.0, 32))
	var water := MeshKit.cylinder(POOL_R, 0.05, Color("#3f9fd0"), POOL_C + Vector3(0, 0.24, 0), -1.0, 32)
	water.material_override = MeshKit.mat(Color("#3f9fd0"), 0.05, 0.25)
	n.add_child(water)
	# 물결 무늬(옅은 띠 둘)
	for k in 2:
		n.add_child(MeshKit.cylinder(1.2 + 1.3 * float(k), 0.02, Color("#7cc6ea"), POOL_C + Vector3(1.6, 0.275, 1.0 - 0.8 * float(k)), -1.0, 20))
	# 나무 잔교(뭍에서 잠수함 옆까지)
	for k in 6:
		n.add_child(MeshKit.box(Vector3(1.6, 0.12, 0.5), Color("#a1785a").lerp(Color("#8d6e4f"), float(k % 2)), Vector3(2.4, 0.42, 1.6 - 0.55 * float(k))))
	for z in [1.6, -1.15]:
		for x in [1.65, 3.15]:
			n.add_child(MeshKit.box(Vector3(0.16, 0.7, 0.16), Color("#6d4c41"), Vector3(x, 0.3, z)))
	# 작은 등대(빨강·흰 줄무늬) + 빛
	var lh := Vector3(-3.6, 0, 1.2)
	for k in 4:
		n.add_child(MeshKit.cylinder(0.55 - 0.06 * float(k), 0.6, Color("#e53935") if k % 2 == 0 else Color("#fafafa"), lh + Vector3(0, 0.3 + 0.6 * float(k), 0), 0.5 - 0.06 * float(k), 14))
	n.add_child(MeshKit.cylinder(0.42, 0.5, Color("#fff8d0"), lh + Vector3(0, 2.65, 0), -1.0, 12, 1.2))
	n.add_child(MeshKit.cone(0.5, 0.5, Color("#c62828"), lh + Vector3(0, 3.15, 0), 12))
	# 부표 둘
	for bp in [POOL_C + Vector3(-2.2, 0.35, -1.6), POOL_C + Vector3(2.6, 0.35, -2.0)]:
		n.add_child(MeshKit.sphere(0.3, Color("#ff7043"), bp, 0.0, 10))
		n.add_child(MeshKit.box(Vector3(0.62, 0.08, 0.08), Color("#ffffff"), bp + Vector3(0, 0.05, 0)))
	add_child(BlockKit.bake_blocks(n))
	_place_sub(Vector3(-0.2, -0.45, POOL_C.z - 0.3))
	var sign := MeshKit.name_tag("%s 잠수함 항구" % String(Content.town(town_id).get("name", "")), 34, Color.WHITE, Color("#1f5f7a"))
	sign.position = Vector3(-3.6, 4.2, 1.2)
	add_child(sign)
	_closed = Node3D.new()
	_closed.name = "Closed"
	var tw := Content.town(target_town())
	var u: Dictionary = tw.get("unlock", {})
	var need := String(Content.town(String(u.get("town", ""))).get("name", "앞 마을"))
	var cs := MeshKit.text3d("닫힌 항구: %s 배움터를 모두 1단계로 밝히면 떠나요" % need, 24, Color.WHITE, Color("#37474f"))
	cs.position = Vector3(0, 3.9, POOL_C.z)
	if near_group != "":
		cs.add_to_group(near_group)
	_closed.add_child(cs)
	add_child(_closed)
	# 물 쪽 보이지 않는 벽(웅덩이 전체)
	MeshKit.static_box(self, Vector3(POOL_R * 2.0 + 1.0, 2.0, POOL_R * 2.0 - 0.6), POOL_C + Vector3(0, 1.0, -0.3))


func _build_sea_pad() -> void:
	var n := Node3D.new()
	n.add_child(MeshKit.cylinder(4.2, 0.24, Color("#6f8790"), Vector3(0, 0.12, 0), -1.0, 28))
	n.add_child(MeshKit.cylinder(3.4, 0.06, Color("#9fb6bd"), Vector3(0, 0.27, 0), -1.0, 28))
	n.add_child(MeshKit.cylinder(2.2, 0.07, Color("#7fa0a8"), Vector3(0, 0.28, 0), -1.0, 28))
	# 둘레 조개·산호 기둥과 거품 등
	for k in 8:
		var a := TAU * float(k) / 8.0
		var p := Vector3(cos(a) * 3.9, 0, sin(a) * 3.9)
		if sin(a) > 0.6:   # 마을 쪽(+z) 가운데는 비운다(걸어 나오는 길)
			continue
		n.add_child(MeshKit.cylinder(0.14, 1.3, [Color("#ef7a6d"), Color("#f2a65a"), Color("#c47ad1")][k % 3], p + Vector3(0, 0.65, 0), 0.1, 8))
		n.add_child(MeshKit.sphere(0.22, Color("#dff7ff"), p + Vector3(0, 1.45, 0), 0.6, 8))
	# 뒤쪽 조개 아치
	for k in 9:
		var am := PI * (float(k) + 0.5) / 9.0
		var seg := MeshKit.box(Vector3(0.3, 0.75, 0.4), Color("#f3c9b5") if k % 2 == 0 else Color("#e9a98f"), Vector3(cos(am) * 3.0, sin(am) * 3.0 + 0.3, -2.6))
		seg.rotation.z = am
		n.add_child(seg)
	add_child(BlockKit.bake_blocks(n))
	_place_sub(Vector3(-0.2, 0.3, -0.6))
	var sign := MeshKit.name_tag("%s 잠수함 정류장" % String(Content.town(town_id).get("name", "")), 34, Color.WHITE, Color("#1f5f7a"))
	sign.position = Vector3(3.6, 3.4, 1.6)
	add_child(sign)
	MeshKit.static_box(self, Vector3(5.6, 2.6, 2.6), Vector3(0, 1.3, -0.6))


func _place_sub(p: Vector3) -> void:
	var b := SubmarineKit.build()
	_sub = b["root"]
	_prop = b["prop"]
	_sub.position = p
	add_child(_sub)
	var d := SubmarineKit.build(true)
	_sub_dim = d["root"]
	_sub_dim.name = "SubmarineDim"
	_sub_dim.position = p
	add_child(_sub_dim)


## 갈 수 있는지에 따라 잠수함 색과 닫힘 팻말을 바꾼다.
func refresh() -> void:
	var on := is_active()
	if _sub:
		_sub.visible = on
	if _sub_dim:
		_sub_dim.visible = not on
	if _closed:
		_closed.visible = not on


func is_active() -> bool:
	if theme == "sea":
		return TownTravel.any_trip_open(town_id, "submarine")
	var tt := target_town()
	return tt != "" and TownTravel.is_open(tt)


func _process(delta: float) -> void:
	_t += delta
	if Settings.reduce_motion or _sub == null or not _sub.visible:
		return
	if theme != "sea":
		_sub.position.y = -0.45 + sin(_t * 1.2) * 0.05
	if _prop:
		_prop.rotation.x += delta * 1.5


func interact_point() -> Vector3:
	return global_transform * Vector3(0, 0, 2.6)


func interact_radius() -> float:
	return 3.2


func interact_info() -> Dictionary:
	return {"kind": "station", "id": town_id, "label": "잠수함 항구: 어디로 갈까요?" if theme != "sea" else "잠수함 정류장: 어디로 갈까요?"}


func interact() -> void:
	if theme == "sea":
		EventBus.open_station.emit(town_id)
	else:
		EventBus.open_harbor.emit(town_id)
