class_name TestRegion
extends RegionBase
## 시험용 빈 지역 (T-E1-11). 지역 전환 골격을 검사하려고만 둔다.
## 디버그 빌드에서만 등록되고 배포 빌드(export release)에는 나오지 않는다.
## 마을과 물리 충돌이 섞이지 않게 멀리 떨어진 자리에 짓는다.

const ORIGIN := Vector3(0, 0, 1000)
const SIZE := 24.0

var player: PlayerController
var rig: CameraRig
var gate: RegionGate


func _init() -> void:
	region_id = "test_empty"
	hidden = true
	name = "TestRegion"


func _ready() -> void:
	position = ORIGIN
	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(SIZE, SIZE)
	ground.mesh = pm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("#9ccc65")
	ground.material_override = mat
	add_child(ground)
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(SIZE, 0.2, SIZE)
	cs.shape = box
	cs.position = Vector3(0, -0.1, 0)
	body.add_child(cs)
	add_child(body)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 30, 0)
	add_child(sun)
	gate = RegionGate.new()
	gate.setup("to_town", "town", "test_empty", "마을로 돌아가기")
	gate.position = Vector3(0, 0, -SIZE * 0.5 + 2.0)
	add_child(gate)
	player = PlayerController.new()
	player.bounds_center = ORIGIN
	player.bounds_radius = SIZE * 0.5 - 1.0
	add_child(player)
	player.position = Vector3(0, 0, 4)
	rig = CameraRig.new()
	rig.target = player
	add_child(rig)
	player.rig = rig


func spawn_point(_gate: String = "") -> Vector3:
	return ORIGIN + Vector3(0, 0, 4)


func get_player() -> PlayerController:
	return player


func get_rig() -> CameraRig:
	return rig
