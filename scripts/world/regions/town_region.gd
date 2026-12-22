class_name TownRegion
extends RegionBase
## 1.x 마을(TownWorld)을 지역으로 감싼다. TownWorld의 동작은 바꾸지 않는다 (ADR-011 3항).
## 마을은 허브라서 다른 지역에 가 있는 동안에도 메모리에 남기고, 숨기고 멈춰 둔다.
## (돌아올 때 마을을 다시 짓지 않고, 마을이 받는 진행 시그널도 놓치지 않는다.)

var town: TownWorld


func _init(t: TownWorld = null) -> void:
	region_id = "town"
	name = "TownRegion"
	town = t if t else TownWorld.new()


func _ready() -> void:
	if town.get_parent() == null:
		add_child(town)


func spawn_point(gate: String = "") -> Vector3:
	if gate == "home":   # 내 집에서 나오면 오두막 문 앞에 선다(E5)
		return TownWorld.HOME_GATE_POS + Vector3(-2.2, 0, 0)
	if gate == MakerRegion.ID:   # 공방에서 돌아오면 공방 문 안쪽에 선다(M1)
		var m := TownWorld.MAKER_GATE_POS
		return m - Vector3(m.x, 0, m.z).normalized() * 2.6
	if gate == "from_adv":   # 모험 지도에서 돌아오면 모험 문 안쪽에 선다(A4)
		var a := TownWorld.ADV_GATE_POS
		return a - Vector3(a.x, 0, a.z).normalized() * 2.6
	if not Content.region(gate).is_empty():   # 탐험 지역에서 돌아오면 그 길 입구 안쪽에 선다(E7)
		var g := TownWorld.region_gate_pos(gate)
		return g - Vector3(g.x, 0, g.z).normalized() * 2.6
	return TownWorld.SPAWN


func get_player() -> PlayerController:
	return town.player


func get_rig() -> CameraRig:
	return town.rig


func set_input_enabled(on: bool) -> void:
	town.set_input_enabled(on)


func on_enter(gate: String = "") -> void:
	visible = true
	process_mode = Node.PROCESS_MODE_INHERIT
	town.refresh_all()
	super.on_enter(gate)


func on_exit() -> void:
	super.on_exit()
	visible = false
	process_mode = Node.PROCESS_MODE_DISABLED
