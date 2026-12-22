class_name IslandEnemy
extends Node3D
## 섬의 흐림이(W4, docs/world3d/03 §4). 모습은 옆 시점 흐림이(AdvEnemy) 그대로, 움직임만 3D:
## 보통 흐림이는 정해진 두 점 사이를 천천히 오가고, 캐릭터가 가까이 오면 멈춰 기다린다(쫓아오지 않음).
## 큰 흐림이(문지기)는 울타리 틈에 서서 움직이지 않는다. 부모(섬) 기준 위치 = 땅 칸 좌표.

const SPEED := 1.2          # 칸/초
const WAIT_NEAR := 3.0      # 캐릭터가 이만큼 가까우면 멈춤
const TOUCH := 0.95         # 보통 흐림이와 닿는 거리(수평)
const GATE_TOUCH := 1.9     # 큰 흐림이 앞에 오면 문제
const LOOK_SCALE := 1.35

var enemy_id := ""
var role := EncounterRules.NORMAL
var zone := 0
var a := Vector3.ZERO
var b := Vector3.ZERO
var t := 0.0                # 0 = a, 1 = b
var dir := 1.0
var look: AdvEnemy


func setup(def: Dictionary, zone_index: int, kind: Dictionary) -> IslandEnemy:
	enemy_id = String(def.get("id", ""))
	role = String(kind.get("role", EncounterRules.NORMAL))
	zone = zone_index
	name = "IslandEnemy_" + enemy_id
	if role == EncounterRules.GATE:
		var at := IslandMap.v3(def.get("at"))
		a = Vector3(at.x + 0.5, at.y, at.z + 1.0)   # 두 칸 틈 가운데
		b = a
	else:
		var pa := IslandMap.v3(def.get("a"))
		var pb := IslandMap.v3(def.get("b"))
		a = Vector3(pa.x + 0.5, pa.y, pa.z + 0.5)
		b = Vector3(pb.x + 0.5, pb.y, pb.z + 0.5)
	position = a
	look = AdvEnemy.new().setup(enemy_id, role, Vector2.ZERO, String(kind.get("look", "")))
	look.scale = Vector3.ONE * LOOK_SCALE   # Q7(재검토): 섬에서 흐림이가 작고 벽에 가려 잘 안 보여 키운다(닿는 거리는 그대로)
	add_child(look)
	return self


## 1/60초 걸음. player_pos = 캐릭터 발(부모 기준). 움직임 줄이기에서도 걷는다(천천히, 흔들림만 멈춤).
func step(dt: float, player_pos: Vector3, active: bool) -> void:
	if role == EncounterRules.GATE or not active:
		return
	var flat := Vector2(player_pos.x - position.x, player_pos.z - position.z)
	if flat.length() < WAIT_NEAR and absf(player_pos.y - position.y) < 2.0:
		_face(Vector2(flat.x, flat.y))
		return
	var span := a.distance_to(b)
	if span < 0.01:
		return
	t += dir * SPEED * dt / span
	if t >= 1.0:
		t = 1.0
		dir = -1.0
	elif t <= 0.0:
		t = 0.0
		dir = 1.0
	position = a.lerp(b, t)
	var d := (b - a) * dir
	_face(Vector2(d.x, d.z))


func _face(d: Vector2) -> void:
	if d.length() > 0.01:
		rotation.y = atan2(d.x, d.y)


## 캐릭터 발이 닿았는지(수평 거리, 높이 차 1.5칸 안)
func touches(player_pos: Vector3) -> bool:
	var r := GATE_TOUCH if role == EncounterRules.GATE else TOUCH
	var flat := Vector2(player_pos.x - position.x, player_pos.z - position.z)
	return flat.length() < r and absf(player_pos.y - position.y) < 1.5


func reset_walk() -> void:
	t = 0.0
	dir = 1.0
	position = a


## 큰 흐림이: 이미 등불을 켠 구역에서는 틈 옆으로 비켜서 기다린다(W5 리뷰: 돌아가는 길을 막지 않게).
## 그래도 다가가 문제를 풀어야 그 판의 등불을 다시 켤 수 있다(IslandRegion.gate_open).
const ASIDE := Vector3(-2.5, 0, -3.0)


func set_aside(on: bool) -> void:
	if role == EncounterRules.GATE:
		position = a + ASIDE if on else a
