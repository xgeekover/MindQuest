class_name EggNest
extends Node3D
## J2: 쥐라기 마을 광장 가운데의 커다란 알 둥지(PLAN_J §3). 생기 등급(0~3)에 따라 화산재에 덮여 잠든 알들이 따뜻하게 깨어난다.
## 0 잿빛 알 일곱 · 1 두 개 · 2 다섯 개 · 3 일곱 개 모두 + 가운데 큰 알이 금빛으로 빛나고 반짝이(움직임 줄이기면 반짝이 없음).
## 나뭇가지를 둥글게 엮은 둥지와 둘레 양치식물 잎으로 만든 새 모양이다.

const EGGS := ["#7cc576", "#f2a65a", "#64b5f6", "#ffd54f", "#ba68c8", "#4db6ac", "#ef7a6d"]
const LIT_BY_LEVEL := [0, 2, 5, 7]
const RING_R := 2.2

var level := -1
var _eggs: Node3D
var _big: Node3D
var _spark: CPUParticles3D


func _ready() -> void:
	name = "EggNest"
	var n := Node3D.new()
	# 흙 둔덕 + 나뭇가지 둥지(가지를 비스듬히 둘러 엮는다)
	var mound := MeshKit.sphere(3.6, Color("#9b7b55"), Vector3(0, -0.6, 0), 0.0, 20)
	mound.scale = Vector3(1.0, 0.32, 1.0)
	n.add_child(mound)
	for k in 30:
		var a := TAU * float(k) / 30.0
		var r := 3.05 + 0.25 * float(k % 3)
		var stick := MeshKit.box(Vector3(0.22, 0.2, 1.9), Color("#8d6e4f").lerp(Color("#6d4c35"), float(k % 4) / 3.0), Vector3(cos(a) * r, 0.42 + 0.14 * float(k % 2), sin(a) * r))
		stick.rotation.y = -a + 0.55
		stick.rotation.z = 0.25 * float(k % 2 * 2 - 1)
		n.add_child(stick)
	for k in 10:   # 둥지 안쪽 부드러운 잎
		var a2 := TAU * float(k) / 10.0
		var leaf := MeshKit.box(Vector3(0.5, 0.06, 1.5), Color("#8cbf5b").lerp(Color("#6fa24a"), float(k % 2)), Vector3(cos(a2) * 1.7, 0.22, sin(a2) * 1.7))
		leaf.rotation.y = -a2
		n.add_child(leaf)
	add_child(BlockKit.bake_blocks(n))
	MeshKit.static_box(self, Vector3(6.6, 1.4, 6.6), Vector3(0, 0.7, 0))
	set_level(0)


func lit_count() -> int:
	return LIT_BY_LEVEL[clampi(level, 0, 3)]


func set_level(l: int) -> void:
	l = clampi(l, 0, 3)
	if l == level:
		return
	level = l
	if _eggs:
		_eggs.queue_free()
	if _big:
		_big.queue_free()
	var holder := Node3D.new()
	holder.name = "Eggs"
	var lit := lit_count()
	for i in EGGS.size():
		var a := TAU * float(i) / float(EGGS.size()) + PI / 2.0
		var p := Vector3(cos(a) * RING_R, 0.28, sin(a) * RING_R)
		var on := i < lit
		var e := DinoKit.egg(Color(EGGS[i]) if on else Color("#8e8a86"), 0.42)
		e.position = p
		e.rotation.y = a
		if not on:   # 잠든 알은 잿빛으로 어둡게
			_tint(e, Color("#9b9690"))
		else:
			_glow(e, Color(EGGS[i]), 0.25)
		holder.add_child(e)
	_eggs = holder
	add_child(_eggs)
	var big := DinoKit.egg(Color("#ffb300") if l >= 3 else Color("#a29d97"), 0.75)
	big.name = "BigEgg"
	big.position = Vector3(0, 0.22, 0)
	if l >= 3:
		_glow(big, Color("#ffd54f"), 0.6)
	elif l == 0:
		_tint(big, Color("#a5a09a"))
	_big = big
	add_child(_big)
	if _spark:
		_spark.queue_free()
		_spark = null
	if l >= 3 and not Settings.reduce_motion:
		_spark = CPUParticles3D.new()
		_spark.name = "Sparkle"
		_spark.amount = 22
		_spark.lifetime = 2.4
		_spark.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
		_spark.emission_sphere_radius = RING_R + 0.6
		_spark.position = Vector3(0, 1.2, 0)
		_spark.direction = Vector3(0, 1, 0)
		_spark.gravity = Vector3(0, 0.45, 0)
		_spark.initial_velocity_min = 0.2
		_spark.initial_velocity_max = 0.6
		var q := QuadMesh.new()
		q.size = Vector2(0.14, 0.14)
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		m.albedo_color = Color("#fff3c4")
		q.material = m
		_spark.mesh = q
		add_child(_spark)


## 굽은 알 모형의 재질에 색을 덮는다(잠든 알은 잿빛)
static func _tint(node: Node3D, col: Color) -> void:
	for mi in node.find_children("*", "MeshInstance3D", true, false):
		var m := StandardMaterial3D.new()
		m.albedo_color = col
		m.roughness = 0.95
		(mi as MeshInstance3D).material_override = m


## 깨어난 알은 무늬 색이 은은하게 빛난다(굽은 정점 색은 그대로 두고 빛만 더한다)
static func _glow(node: Node3D, col: Color, energy: float) -> void:
	for mi in node.find_children("*", "MeshInstance3D", true, false):
		var base := (mi as MeshInstance3D).material_override as StandardMaterial3D
		var m := StandardMaterial3D.new() if base == null else base.duplicate() as StandardMaterial3D
		m.vertex_color_use_as_albedo = true
		m.vertex_color_is_srgb = true
		m.emission_enabled = true
		m.emission = col
		m.emission_energy_multiplier = energy
		(mi as MeshInstance3D).material_override = m
