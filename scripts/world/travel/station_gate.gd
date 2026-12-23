class_name StationGate
extends Node3D
## S1: 마을 기차역(ADR-026). 승강장 가운데에서 누르면 "어디로 갈까요?" 창이 열린다(EventBus.open_station).
## - 선로 가운데가 원점, 승강장은 +z 쪽(마을 쪽)이다. 마을에 놓을 때 +z가 마을 가운데를 보게 돌린다.
## - 갈 수 있는 마을이 없으면 기차는 회색으로 멈춰 있고 "멈춘 기차" 팻말이 보인다(창은 열려 닫힌 까닭을 보여 준다).
## - 선로 위로는 걸어 들어가지 못한다(보이지 않는 벽).

const TRACK_LEN := 30.0
## 세워 둔 기차 자리(선로 원점 기준, 기관차 가운데)
const PARKED_X := 6.0

var town_id := "town"
var theme := "meadow"
## 잠긴 팻말을 가까이에서만 보이게 할 그룹(마을은 TownWorld.NEAR_LABEL). 비면 늘 보인다.
var near_group := ""
var _train: Node3D
var _active := false
var _closed_sign: Label3D
## 닫힘 팻말을 담는 노드. 팻말 자체는 가까이 보이기 그룹이 켜고 끄므로 이 노드로 숨긴다.
var _closed: Node3D
var _steam: CPUParticles3D
## C1: 구름 마을이 열리면 선로 건너편에 매어 둔 열기구(눌러도 같은 "어디로 갈까요?" 창)
var _balloon: Node3D
const BALLOON_POS := Vector3(-11.5, 0, -4.2)


func setup(p_town_id: String, p_theme: String) -> void:
	town_id = p_town_id
	theme = p_theme
	name = "Station_" + town_id
	add_to_group("interactable")


func _ready() -> void:
	add_child(TrainKit.build_track(TRACK_LEN, theme))
	add_child(TrainKit.build_station(theme))
	var tw := Content.town(town_id)
	var sign := MeshKit.text3d("%s 역" % String(tw.get("name", "")), 34, Color("#3e2723"), Color("#fff8e1"))
	sign.position = TrainKit.sign_pos()
	add_child(sign)
	var zc := TrainKit.PLATFORM_EDGE + TrainKit.PLATFORM_DEPTH * 0.5
	_closed_sign = MeshKit.text3d("멈춘 기차: 여섯 배움터를 모두 1단계로 밝히면 달려요", 24, Color.WHITE, Color("#5d4037"))
	_closed_sign.position = Vector3(PARKED_X, 3.6, 0.0)
	if near_group != "":
		_closed_sign.add_to_group(near_group)
	_closed = Node3D.new()
	_closed.name = "Closed"
	_closed.add_child(_closed_sign)
	add_child(_closed)
	# 선로 쪽 보이지 않는 벽(승강장 가장자리부터 선로 끝까지)
	MeshKit.static_box(self, Vector3(TRACK_LEN + 2.0, 2.0, 2.6), Vector3(0, 1.0, 0))
	for px in [-3.0, 3.0]:
		for pz in [zc - 0.6, zc + 1.3]:
			MeshKit.static_box(self, Vector3(0.3, 2.5, 0.3), Vector3(px, 1.25, pz))
	refresh()


## 갈 수 있는 마을이 생기거나 없어지면 기차 색과 팻말을 바꾼다.
func refresh() -> void:
	var on := TownTravel.any_trip_open(town_id)
	if _train != null and on == _active:
		_refresh_balloon()
		return
	_active = on
	if _train:
		_train.queue_free()
	var t := TrainKit.build_train(on)
	_train = t["root"]
	_train.position = Vector3(PARKED_X, 0, 0)
	add_child(_train)
	if _steam:
		_steam.queue_free()
		_steam = null
	if on and not Settings.reduce_motion:
		_steam = TrainKit.steam(t["chimney"])
		_steam.local_coords = true
		_steam.amount = 6
		_steam.lifetime = 2.0
		_steam.initial_velocity_min = 0.4
		_steam.initial_velocity_max = 0.7
		_train.add_child(_steam)
	if _closed:
		_closed.visible = not on
	_refresh_balloon()


func _refresh_balloon() -> void:
	var want := town_id != "cloud_town" and not Content.town("cloud_town").is_empty() and TownTravel.is_open("cloud_town")
	if want and _balloon == null:
		_balloon = Node3D.new()
		_balloon.name = "ParkedBalloon"
		_balloon.position = BALLOON_POS
		# 3.10.1: 그 마을 모습의 받침(나무·눈·사암 데크와 풍선 기둥) 위에 열기구를 맨다
		var pad := Node3D.new()
		BalloonRideRegion.build_ground_pad(pad, Vector3(0, -0.12, 0), theme)
		var baked := BlockKit.bake_blocks(pad)
		baked.scale = Vector3(0.62, 0.62, 0.62)
		_balloon.add_child(baked)
		var bal: Node3D = BalloonKit.build([], 0.7)["root"]
		bal.position = Vector3(0, 0.2, 0)
		_balloon.add_child(bal)
		add_child(_balloon)
	elif not want and _balloon != null:
		_balloon.queue_free()
		_balloon = null


func has_balloon() -> bool:
	return _balloon != null


func is_active() -> bool:
	return _active


func interact_point() -> Vector3:
	return global_transform * Vector3(0, 0, TrainKit.PLATFORM_EDGE + TrainKit.PLATFORM_DEPTH * 0.5)


func interact_radius() -> float:
	return 3.2


func interact_info() -> Dictionary:
	return {"kind": "station", "id": town_id, "label": "기차역: 어디로 갈까요?" if _active else "기차역 (기차가 멈춰 있어요)"}


func interact() -> void:
	EventBus.open_station.emit(town_id)
