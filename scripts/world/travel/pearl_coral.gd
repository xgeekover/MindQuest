class_name PearlCoral
extends Node3D
## O2: 바닷속 마을 광장 가운데의 진주 산호. 불빛 등급(0~3)에 따라 산호 등이 다시 켜진다.
## 0 꺼진 잿빛 등 일곱 · 1 두 개 · 2 다섯 개 · 3 일곱 개 모두 + 가운데 큰 진주가 빛나고 거품 반짝이(움직임 줄이기면 반짝이 없음).
## 커다란 조개(위 껍데기가 열린 채)와 그 둘레를 두른 산호 가지 등으로 만든 새 모양이다.

const LAMPS := ["#ef7a6d", "#f2a65a", "#ffd54f", "#7ed6a5", "#4fc3f7", "#7986cb", "#c47ad1"]
const LIT_BY_LEVEL := [0, 2, 5, 7]
const RING_R := 3.6

var level := -1
var _lamps: Node3D
var _pearl: MeshInstance3D
var _spark: CPUParticles3D


func _ready() -> void:
	name = "PearlCoral"
	var n := Node3D.new()
	var rn := Node3D.new()
	# 모래 둔덕과 큰 조개(아래 껍데기 + 비스듬히 열린 위 껍데기, 골 무늬). 둔덕과 아래 껍데기는 둥근 모양 그대로 굽는다.
	var mound := MeshKit.sphere(2.2, Color("#c9b48a"), Vector3(0, 0.0, 0), 0.0, 24)
	mound.scale = Vector3(1.3, 0.3, 1.3)
	rn.add_child(mound)
	var low := MeshKit.sphere(1.6, Color("#e9a98f"), Vector3(0, 0.55, 0), 0.0, 24)
	low.scale = Vector3(1.0, 0.38, 0.85)
	rn.add_child(low)
	add_child(MeshKit.bake(rn))
	for k in 7:
		var a := lerpf(-1.2, 1.2, float(k) / 6.0)
		var rib := MeshKit.box(Vector3(0.34, 1.7, 0.16), Color("#f3c9b5") if k % 2 == 0 else Color("#e9a98f"), Vector3(sin(a) * 0.9, 1.5 + cos(a) * 0.5, -0.75))
		rib.rotation.z = -a * 0.85
		rib.rotation.x = -0.45
		n.add_child(rib)
	add_child(BlockKit.bake_blocks(n))
	MeshKit.static_box(self, Vector3(3.0, 2.0, 2.6), Vector3(0, 1.0, 0))
	set_level(0)


func lit_count() -> int:
	return LIT_BY_LEVEL[clampi(level, 0, 3)]


func set_level(l: int) -> void:
	l = clampi(l, 0, 3)
	if l == level:
		return
	level = l
	if _lamps:
		_lamps.queue_free()
	if _pearl:
		_pearl.queue_free()
	var n := Node3D.new()
	var lit := lit_count()
	for i in LAMPS.size():
		var a := TAU * float(i) / float(LAMPS.size()) + PI / 2.0
		var p := Vector3(cos(a) * RING_R, 0, sin(a) * RING_R)
		var on := i < lit
		var stem := Color("#c47a6d") if on else Color("#7d8a90")
		n.add_child(MeshKit.cylinder(0.16, 1.3, stem, p + Vector3(0, 0.65, 0), 0.1, 8))
		for q in [Vector3(0.35, 1.0, 0), Vector3(-0.3, 1.15, 0.1)]:
			n.add_child(MeshKit.cylinder(0.08, 0.5, stem, p + q, 0.06, 6))
		var bulb := Color(LAMPS[i]) if on else Color("#8a969c")
		n.add_child(MeshKit.sphere(0.34, bulb, p + Vector3(0, 1.5, 0), 0.9 if on else 0.0, 10))
	_lamps = BlockKit.bake_blocks(n)
	_lamps.name = "Lamps"
	add_child(_lamps)
	_pearl = MeshKit.sphere(0.55, Color("#fff8f0") if l >= 3 else (Color("#e8e2da") if l >= 1 else Color("#a3aab0")), Vector3(0, 1.0, 0.1), [0.0, 0.25, 0.5, 1.4][l], 16)
	_pearl.name = "Pearl"
	add_child(_pearl)
	if _spark:
		_spark.queue_free()
		_spark = null
	if l >= 3 and not Settings.reduce_motion:
		_spark = CPUParticles3D.new()
		_spark.name = "Sparkle"
		_spark.amount = 24
		_spark.lifetime = 2.4
		_spark.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
		_spark.emission_sphere_radius = RING_R
		_spark.position = Vector3(0, 1.4, 0)
		_spark.direction = Vector3(0, 1, 0)
		_spark.gravity = Vector3(0, 0.5, 0)
		_spark.initial_velocity_min = 0.2
		_spark.initial_velocity_max = 0.6
		var q := QuadMesh.new()
		q.size = Vector2(0.14, 0.14)
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		m.albedo_color = Color("#e6fbff")
		m.emission_enabled = true
		m.emission = Color("#bff3ff")
		m.emission_energy_multiplier = 2.0
		q.material = m
		_spark.mesh = q
		add_child(_spark)
