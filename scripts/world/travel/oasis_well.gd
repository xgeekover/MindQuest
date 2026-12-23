class_name OasisWell
extends Node3D
## D2: 사막 마을 광장의 오아시스 샘. 물길 등급(0~3)에 따라 샘물이 차오른다.
## 0 메마름(모래에 덮인 돌 우물) · 1 물이 고임 · 2 물줄기가 솟고 둘레에 풀 · 3 오아시스 축제(높은 물줄기·꽃·물빛).
## 블록 모양은 새로 만든 것이다(둥근 돌 우물 + 위에 물그릇 세 단).

var level := -1
var _water: MeshInstance3D
var _water_mat: StandardMaterial3D
var _sand: Node3D
var _green: Node3D
var _spray: CPUParticles3D
var _bowl_water: Node3D


func _ready() -> void:
	name = "OasisWell"
	var n := Node3D.new()
	var stone := Color("#c9a77c")
	n.add_child(MeshKit.cylinder(2.6, 0.45, stone, Vector3(0, 0.22, 0), -1.0, 18))
	n.add_child(MeshKit.cylinder(2.2, 0.5, stone.lightened(0.12), Vector3(0, 0.6, 0), -1.0, 18))
	n.add_child(MeshKit.cylinder(1.85, 0.2, Color("#7a5a3a"), Vector3(0, 0.86, 0), -1.0, 18))
	# 가운데 기둥과 물그릇 세 단
	n.add_child(MeshKit.cylinder(0.32, 2.6, stone.darkened(0.05), Vector3(0, 1.9, 0), 0.24, 10))
	n.add_child(MeshKit.cylinder(1.1, 0.22, stone, Vector3(0, 1.75, 0), 0.8, 14))
	n.add_child(MeshKit.cylinder(0.7, 0.2, stone, Vector3(0, 2.65, 0), 0.5, 14))
	n.add_child(MeshKit.sphere(0.28, Color("#26a69a"), Vector3(0, 3.35, 0), 0.0, 10))
	# 둘레 무늬 타일(청록·주황)
	for k in 12:
		var a := TAU * float(k) / 12.0
		var t := MeshKit.box(Vector3(0.55, 0.32, 0.08), Color("#26a69a") if k % 2 == 0 else Color("#ef8a3a"), Vector3(sin(a), 0, cos(a)) * 2.21 + Vector3(0, 0.6, 0))
		t.rotation.y = a
		n.add_child(t)
	add_child(BlockKit.bake_blocks(n))
	# 우물 물(높이가 등급마다 오른다)
	_water = MeshInstance3D.new()
	_water.mesh = MeshKit.cylinder_mesh(1.82, 0.1, -1.0, 24)
	_water_mat = StandardMaterial3D.new()
	_water_mat.albedo_color = Color(0.25, 0.7, 0.85, 0.85)
	_water_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_water_mat.roughness = 0.05
	_water_mat.metallic = 0.2
	_water_mat.emission_enabled = true
	_water_mat.emission = Color("#7fe3f0")
	_water_mat.emission_energy_multiplier = 0.15
	_water.material_override = _water_mat
	add_child(_water)
	set_level(0)


func set_level(l: int) -> void:
	l = clampi(l, 0, 3)
	if l == level:
		return
	level = l
	_water.visible = l >= 1
	_water.position.y = [0.4, 0.62, 0.78, 0.84][l]
	_water_mat.emission_energy_multiplier = [0.1, 0.15, 0.3, 0.55][l]
	if _sand:
		_sand.queue_free()
		_sand = null
	if l == 0:
		var s := Node3D.new()
		var sm := MeshKit.sphere(1.6, Color("#e2c28a"), Vector3(0, 0.55, 0), 0.0, 14)
		sm.scale = Vector3(1.1, 0.3, 1.1)
		s.add_child(sm)
		for k in 3:
			var a := TAU * float(k) / 3.0 + 0.4
			var d := MeshKit.sphere(0.6, Color("#e8c992"), Vector3(sin(a) * 2.6, 0.2, cos(a) * 2.6), 0.0, 10)
			d.scale = Vector3(1.6, 0.45, 1.2)
			s.add_child(d)
		_sand = BlockKit.bake_blocks(s)
		add_child(_sand)
	if _bowl_water:
		_bowl_water.queue_free()
		_bowl_water = null
	if l >= 2:
		var b := Node3D.new()
		b.add_child(MeshKit.cylinder(0.95, 0.06, Color("#6fd3e6"), Vector3(0, 1.84, 0), -1.0, 14, 0.4))
		b.add_child(MeshKit.cylinder(0.55, 0.06, Color("#6fd3e6"), Vector3(0, 2.73, 0), -1.0, 14, 0.4))
		_bowl_water = b
		add_child(b)
	if _green:
		_green.queue_free()
		_green = null
	if l >= 2:
		var g := Node3D.new()
		for k in 10:
			var a := TAU * float(k) / 10.0
			g.add_child(MeshKit.cone(0.22, 0.5, Color("#66bb6a"), Vector3(sin(a), 0, cos(a)) * 2.9 + Vector3(0, 0.25, 0), 6))
		if l >= 3:
			for k in 12:
				var a2 := TAU * float(k) / 12.0 + 0.13
				var c: Color = [Color("#ff8a65"), Color("#ffd54f"), Color("#f48fb1")][k % 3]
				g.add_child(MeshKit.sphere(0.14, c, Vector3(sin(a2), 0, cos(a2)) * 3.25 + Vector3(0, 0.3, 0), 0.3, 6))
		_green = BlockKit.bake_blocks(g)
		add_child(_green)
	if _spray:
		_spray.queue_free()
		_spray = null
	if l >= 2 and not Settings.reduce_motion:
		_spray = _make_spray(l)
		add_child(_spray)


## 물줄기: 꼭대기에서 솟아 아래 그릇으로 떨어지는 물방울(입자 한 묶음)
static func _make_spray(l: int) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.name = "Spray"
	var m := SphereMesh.new()
	m.radius = 0.06
	m.height = 0.12
	m.radial_segments = 6
	m.rings = 3
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.7, 0.92, 1.0, 0.85)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.material = mat
	p.mesh = m
	p.amount = 40 if l >= 3 else 24
	p.lifetime = 1.3
	p.position = Vector3(0, 3.4, 0)
	p.direction = Vector3(0, 1, 0)
	p.spread = 25.0
	p.initial_velocity_min = 1.6 if l >= 3 else 1.0
	p.initial_velocity_max = 2.4 if l >= 3 else 1.5
	p.gravity = Vector3(0, -5.5, 0)
	return p
