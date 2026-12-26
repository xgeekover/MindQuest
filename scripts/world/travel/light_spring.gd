class_name LightSpring
extends Node3D
## U2: 땅속 마을 광장 가운데의 빛샘(PLAN_U §3). 빛 등급(0~3)에 따라 돌가루에 막힌 마른 샘이 다시 솟는다.
## 0 마르고 잿빛 · 1 아래 그릇에 물, 수정 둘 · 2 그릇 셋에 물이 흘러넘치고 수정 넷 · 3 가운데 큰 수정이 빛나고 물이 높이 솟음(반짝이).
## 세 겹 돌 그릇 위에 여섯모 수정이 선 새 모양이다.

const RINGS := [[3.3, 0.55], [2.05, 1.25], [1.1, 1.95]]   # 그릇 [반지름, 물 높이]
const LIT_BY_LEVEL := [0, 2, 4, 6]

var level := -1
var _parts: Node3D


func _ready() -> void:
	name = "LightSpring"
	MeshKit.static_box(self, Vector3(5.6, 2.4, 5.6), Vector3(0, 1.2, 0))
	set_level(0)


func lit_count() -> int:
	return LIT_BY_LEVEL[clampi(level, 0, 3)]


func set_level(l: int) -> void:
	l = clampi(l, 0, 3)
	if l == level:
		return
	level = l
	if _parts:
		_parts.queue_free()
	_parts = Node3D.new()
	_parts.name = "Parts"
	add_child(_parts)
	var n := Node3D.new()
	var dry := l == 0
	var stone := Color("#9a919d") if dry else Color("#c9b8c9")
	var trim := Color("#8a8290") if dry else Color("#9a7fb8")
	for i in RINGS.size():
		var r: float = RINGS[i][0]
		var y: float = RINGS[i][1]
		n.add_child(MeshKit.cylinder(r * 0.8, y, stone.darkened(0.12), Vector3(0, y * 0.5 - 0.08, 0), r * 0.94, 28))
		n.add_child(MeshKit.torus(r - 0.2, r + 0.14, stone, Vector3(0, y, 0)))
		n.add_child(MeshKit.cylinder(r - 0.1, 0.05, stone.darkened(0.3), Vector3(0, y - 0.12, 0), -1.0, 28))
		var beads := 14 - 4 * i
		for k in beads:   # 그릇 테의 작은 돌 구슬
			var a := TAU * float(k) / float(beads)
			n.add_child(MeshKit.sphere(0.1, trim, Vector3(cos(a) * (r + 0.1), y + 0.06, sin(a) * (r + 0.1)), 0.0 if dry else 0.15, 8))
	# 둘레 수정 여섯: 켜진 만큼 빛난다
	for k in 6:
		var a2 := TAU * float(k) / 6.0 + PI / 6.0
		var on := k < lit_count()
		var col: Color = CaveKit.GEMS[k % 5] if on else Color("#a39aa8")
		CaveKit.crystals(n, Vector3(cos(a2) * 2.68, 0.5, sin(a2) * 2.68), 0.62, col, 0.75 if on else 0.0, k + 40, 4)
	# 가운데 큰 수정
	var core := Color("#a99fb0") if dry else Color("#8fdcf2").lerp(Color("#c9a4ff"), 0.35)
	CaveKit.crystal(n, Vector3(0, 1.8, 0), Vector3.UP, 2.3 if l < 3 else 2.7, 0.44, core, [0.0, 0.25, 0.55, 1.1][l])
	for k in 5:
		var a3 := TAU * float(k) / 5.0
		CaveKit.crystal(n, Vector3(cos(a3) * 0.3, 1.85, sin(a3) * 0.3), Vector3(cos(a3) * 0.55, 1, sin(a3) * 0.55), 1.15, 0.2, core.lightened(0.15 if k % 2 == 0 else 0.0), [0.0, 0.2, 0.5, 1.0][l])
	if dry:
		for k in 8:   # 물길을 막은 돌무더기
			var a4 := TAU * float(k) / 8.0
			CaveKit.rock(n, Vector3(cos(a4) * 2.55, 0.42, sin(a4) * 2.55), 0.3 + 0.08 * float(k % 3), Color("#8c8492"))
	_parts.add_child(CaveKit.bake(n))
	for i in l:   # 물이 찬 그릇
		var r2: float = RINGS[i][0]
		_parts.add_child(CaveKit.water_disc(r2 - 0.14, Vector3(0, float(RINGS[i][1]) - 0.03, 0), CaveKit.WATER, 0.25 + 0.15 * float(l), 0.88))
	if l >= 1:
		_ring_channel()
	if l >= 2:
		_falls(l)
	if l >= 3 and not Settings.reduce_motion:
		_parts.add_child(_fountain())
	_parts.add_child(CaveKit.light_pools([[Vector3.ZERO, [2.0, 6.0, 8.0, 10.5][l], Color(0.45, 0.8, 1.0, [0.0, 0.16, 0.2, 0.24][l])]], 0.05))


## 광장 둘레 물길 고리(걸어서 건널 수 있는 얕은 물)
func _ring_channel() -> void:
	var tm := TorusMesh.new()
	tm.inner_radius = 4.75
	tm.outer_radius = 5.35
	tm.rings = 48
	tm.ring_segments = 8
	var mi := MeshInstance3D.new()
	mi.name = "Channel"
	mi.mesh = tm
	mi.scale = Vector3(1, 0.12, 1)
	mi.position = Vector3(0, 0.0, 0)
	var m := StandardMaterial3D.new()
	m.albedo_color = Color("#66d3ea")
	m.roughness = 0.15
	m.emission_enabled = true
	m.emission = Color("#48bfe0")
	m.emission_energy_multiplier = 0.35
	mi.material_override = m
	_parts.add_child(mi)


## 그릇에서 넘쳐 흐르는 물줄기 여덟(위 그릇 → 아래 그릇)
func _falls(l: int) -> void:
	var n := Node3D.new()
	for i in range(1, l):
		var r: float = RINGS[i][0]
		var y0: float = RINGS[i][1]
		var y1: float = RINGS[i - 1][1]
		for k in 8:
			var a := TAU * float(k) / 8.0 + 0.2 * float(i)
			var d := Vector3(cos(a), 0, sin(a))
			DinoKit.seg(n, d * (r + 0.1) + Vector3(0, y0 + 0.02, 0), d * (r + 0.34) + Vector3(0, y1 - 0.05, 0), 0.07, 0.1, Color("#b9f0fb"), 6)
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).material_override = MeshKit.mat(Color("#b9f0fb"), 0.6)
	_parts.add_child(CaveKit.bake(n))


## 가운데에서 솟아 흩어지는 물방울과 빛 알갱이
func _fountain() -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.name = "Fountain"
	p.amount = 46
	p.lifetime = 1.5
	p.position = Vector3(0, 4.3, 0)
	p.direction = Vector3(0, 1, 0)
	p.spread = 24.0
	p.gravity = Vector3(0, -6.0, 0)
	p.initial_velocity_min = 2.4
	p.initial_velocity_max = 3.6
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.2
	var sm := SphereMesh.new()
	sm.radius = 0.07
	sm.height = 0.14
	sm.radial_segments = 6
	sm.rings = 3
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color("#d4f7ff")
	sm.material = m
	p.mesh = sm
	return p
