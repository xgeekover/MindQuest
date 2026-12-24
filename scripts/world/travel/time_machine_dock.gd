class_name TimeMachineDock
extends Node3D
## J1 타임머신 정류장(PLAN_J §2). 기차역·잠수함 항구처럼 누르면 "어디로 갈까요?" 창이 열린다.
## - theme "meadow"(마인드 타운, 역사 박물관 뒤): 돌판 위에 타임머신이 서고, 뒤에 커다란 시계 아치와 숫자 돌이 둘러 있다.
##   쥐라기 마을이 아직 닫혀 있으면 타임머신은 잿빛이고 "닫힌 정류장" 팻말이 보인다. 누르면 EventBus.open_timeport.
## - theme "dino"(쥐라기 마을 정류장): 이끼 낀 돌판과 양치식물 둘레, 뒤에 돌 아치. 누르면 EventBus.open_station.
## +z 쪽이 마을 가운데를 본다.

const PAD_R := 3.4

var town_id := "town"
var theme := "meadow"
## 잠긴 팻말을 가까이에서만 보이게 할 그룹(마을은 TownWorld.NEAR_LABEL). 비면 늘 보인다.
var near_group := ""
var _tm: Dictionary = {}
var _tm_dim: Node3D
var _closed: Node3D
var _t := 0.0


func setup(p_town_id: String, p_theme: String) -> void:
	town_id = p_town_id
	theme = p_theme
	name = "TimePort_" + town_id
	add_to_group("interactable")


func _ready() -> void:
	if theme == "dino":
		_build_dino_pad()
	else:
		_build_meadow_pad()
	refresh()


## 타임머신으로 가는 마을 id(마인드 타운 정류장에서 갈 곳)
func target_town() -> String:
	if theme == "dino":
		return town_id
	for t in Content.towns():
		if TownTravel.travel_of(String(t["id"])) == "timemachine" and String(t.get("port", "")) == town_id:
			return String(t["id"])
	return ""


func _build_meadow_pad() -> void:
	var n := Node3D.new()
	n.add_child(MeshKit.cylinder(PAD_R, 0.22, Color("#b9b2a3"), Vector3(0, 0.11, 0), -1.0, 32))
	n.add_child(MeshKit.cylinder(PAD_R - 0.5, 0.06, Color("#d8d0bf"), Vector3(0, 0.24, 0), -1.0, 32))
	# 둘레 숫자 돌 열둘(시계처럼). 앞(+z, 마을 쪽) 두 개는 비워 걸어 들어오는 길을 둔다.
	for k in 12:
		var a := TAU * float(k) / 12.0
		var p := Vector3(sin(a), 0, -cos(a)) * (PAD_R + 0.25)
		if absf(p.x) < 1.2 and p.z > 0.0:
			continue
		n.add_child(MeshKit.box(Vector3(0.42, 0.5 if k % 3 == 0 else 0.32, 0.42), Color("#efe6d2") if k % 3 == 0 else Color("#cfc5b0"), p + Vector3(0, 0.25, 0)))
	# 뒤쪽 커다란 시계 아치(반원 띠 + 놋쇠 별)
	for k in 11:
		var am := PI * (float(k) + 0.5) / 11.0
		var seg := MeshKit.box(Vector3(0.36, 0.7, 0.42), TimeMachineKit.BRASS if k % 2 == 0 else Color("#c08a2e"), Vector3(cos(am) * 2.9, sin(am) * 2.9 + 0.4, -2.7))
		seg.rotation.z = am
		n.add_child(seg)
	n.add_child(MeshKit.sphere(0.3, Color("#ffe17a"), Vector3(0, 3.6, -2.7), 1.0, 10))
	add_child(BlockKit.bake_blocks(n))
	_place_machine(Vector3(0, 0.24, -0.2))
	var sign := MeshKit.name_tag("%s 타임머신 정류장" % String(Content.town(town_id).get("name", "")), 34, Color.WHITE, Color("#00796b"))
	sign.position = Vector3(-3.4, 3.6, 1.0)
	add_child(sign)
	_closed = Node3D.new()
	_closed.name = "Closed"
	var tw := Content.town(target_town())
	var u: Dictionary = tw.get("unlock", {})
	var need := String(Content.town(String(u.get("town", ""))).get("name", "앞 마을"))
	var cs := MeshKit.text3d("닫힌 정류장: %s 배움터를 모두 1단계로 밝히면 떠나요" % need, 24, Color.WHITE, Color("#37474f"))
	cs.position = Vector3(0, 4.4, 0)
	if near_group != "":
		cs.add_to_group(near_group)
	_closed.add_child(cs)
	add_child(_closed)
	MeshKit.static_box(self, Vector3(4.0, 2.6, 3.6), Vector3(0, 1.3, -0.4))


func _build_dino_pad() -> void:
	var n := Node3D.new()
	n.add_child(MeshKit.cylinder(PAD_R + 0.6, 0.24, Color("#8f8576"), Vector3(0, 0.12, 0), -1.0, 28))
	n.add_child(MeshKit.cylinder(PAD_R - 0.2, 0.06, Color("#a69c8a"), Vector3(0, 0.27, 0), -1.0, 28))
	# 이끼 얼룩과 둘레 바위
	for k in 9:
		var a := TAU * float(k) / 9.0
		var p := Vector3(sin(a), 0, -cos(a)) * (PAD_R + 0.5)
		if absf(p.x) < 1.4 and p.z > 0.0:
			continue
		var rk := MeshKit.sphere(0.45, Color("#7d746a").lerp(Color("#6f8a52"), float(k % 2) * 0.5), p + Vector3(0, 0.2, 0), 0.0, 10)
		rk.scale = Vector3(1.3, 0.7, 1.1)
		n.add_child(rk)
	# 뒤쪽 돌 아치(굵은 돌기둥 둘 + 위 판돌)
	for x in [-2.4, 2.4]:
		n.add_child(MeshKit.box(Vector3(0.9, 3.2, 0.9), Color("#9b8f7d"), Vector3(x, 1.6, -2.6)))
		n.add_child(MeshKit.box(Vector3(1.1, 0.3, 1.1), Color("#6f8a52"), Vector3(x, 3.3, -2.6)))
	n.add_child(MeshKit.box(Vector3(6.0, 0.7, 1.0), Color("#a89c88"), Vector3(0, 3.55, -2.6)))
	n.add_child(MeshKit.sphere(0.32, Color("#ffe17a"), Vector3(0, 4.15, -2.6), 1.0, 10))
	add_child(BlockKit.bake_blocks(n))
	_place_machine(Vector3(0, 0.27, -0.2))
	var sign := MeshKit.name_tag("%s 타임머신 정류장" % String(Content.town(town_id).get("name", "")), 34, Color.WHITE, Color("#00796b"))
	sign.position = Vector3(3.8, 3.4, 1.4)
	add_child(sign)
	MeshKit.static_box(self, Vector3(4.0, 2.6, 3.6), Vector3(0, 1.3, -0.4))


func _place_machine(p: Vector3) -> void:
	_tm = TimeMachineKit.build()
	var root: Node3D = _tm["root"]
	root.position = p
	add_child(root)
	var d := TimeMachineKit.build(true)
	_tm_dim = d["root"]
	_tm_dim.name = "TimeMachineDim"
	_tm_dim.position = p
	add_child(_tm_dim)


## 갈 수 있는지에 따라 타임머신 색과 닫힘 팻말을 바꾼다.
func refresh() -> void:
	var on := is_active()
	if not _tm.is_empty():
		(_tm["root"] as Node3D).visible = on
	if _tm_dim:
		_tm_dim.visible = not on
	if _closed:
		_closed.visible = not on


func is_active() -> bool:
	if theme == "dino":
		return TownTravel.any_trip_open(town_id, "timemachine")
	var tt := target_town()
	return tt != "" and TownTravel.is_open(tt)


func _process(delta: float) -> void:
	_t += delta
	if Settings.reduce_motion or _tm.is_empty() or not (_tm["root"] as Node3D).visible:
		return
	TimeMachineKit.spin(_tm, delta, 0.6)


func interact_point() -> Vector3:
	return global_transform * Vector3(0, 0, 2.8)


func interact_radius() -> float:
	return 3.2


func interact_info() -> Dictionary:
	return {"kind": "station", "id": town_id, "label": "타임머신 정류장: 어디로 갈까요?"}


func interact() -> void:
	if theme == "dino":
		EventBus.open_station.emit(town_id)
	else:
		EventBus.open_timeport.emit(town_id)
