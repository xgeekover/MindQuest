class_name StoveTower
extends Node3D
## S2: 눈꽃 마을 광장의 큰 난로 탑. 온기 등급(0~3, S3)에 따라 불창이 밝아지고, 고드름이 녹고, 연기가 오른다.
## 0 꽁꽁(불 꺼짐·고드름) · 1 녹기 시작(작은 불) · 2 따뜻함(밝은 불·연기) · 3 눈꽃 축제(가장 밝은 불·불빛 고리).
## 블록 모양은 새로 만든 것이다(굴뚝 달린 둥근 무쇠 난로를 돌 받침 위에 올림).

var level := -1
var _glow: MeshInstance3D
var _glow_mat: StandardMaterial3D
var _icicles: Node3D
var _ring: Node3D
var _smoke: CPUParticles3D
var _light: OmniLight3D


func _ready() -> void:
	name = "StoveTower"
	var n := Node3D.new()
	var stone := Color("#9ea7b3")
	n.add_child(MeshKit.cylinder(2.3, 0.4, stone, Vector3(0, 0.2, 0), -1.0, 16))
	n.add_child(MeshKit.cylinder(1.9, 0.35, stone.lightened(0.1), Vector3(0, 0.55, 0), -1.0, 16))
	var iron := Color("#3b3b4a")
	n.add_child(MeshKit.cylinder(1.25, 2.0, iron, Vector3(0, 1.7, 0), 1.05, 16))
	n.add_child(MeshKit.cylinder(1.35, 0.18, Color("#c9a227"), Vector3(0, 0.8, 0), -1.0, 16))
	n.add_child(MeshKit.cylinder(1.15, 0.18, Color("#c9a227"), Vector3(0, 2.6, 0), -1.0, 16))
	n.add_child(MeshKit.cylinder(1.2, 0.5, iron.lightened(0.08), Vector3(0, 2.95, 0), 0.6, 16))
	n.add_child(MeshKit.cylinder(0.32, 2.2, iron, Vector3(0, 4.3, 0), -1.0, 10))
	n.add_child(MeshKit.cylinder(0.5, 0.3, iron.lightened(0.1), Vector3(0, 5.45, 0), -1.0, 10))
	# 네 방향 불창 틀
	for k in 4:
		var a := TAU * float(k) / 4.0 + PI / 4.0
		var d := Vector3(sin(a), 0, cos(a))
		var frame := MeshKit.box(Vector3(0.9, 0.9, 0.12), Color("#c9a227"), d * 1.18 + Vector3(0, 1.7, 0))
		frame.rotation.y = a
		n.add_child(frame)
	add_child(BlockKit.bake_blocks(n))
	# 불창(빛나는 판 네 장, 한 메시)
	var g := Node3D.new()
	for k in 4:
		var a := TAU * float(k) / 4.0 + PI / 4.0
		var d := Vector3(sin(a), 0, cos(a))
		var pane := MeshKit.box(Vector3(0.66, 0.66, 0.06), Color.WHITE, d * 1.25 + Vector3(0, 1.7, 0))
		pane.rotation.y = a
		g.add_child(pane)
	_glow = MeshKit.bake(g).get_child(0) as MeshInstance3D
	if _glow:
		_glow.get_parent().remove_child(_glow)
		_glow_mat = StandardMaterial3D.new()
		_glow_mat.emission_enabled = true
		_glow.material_override = _glow_mat
		add_child(_glow)
	# 고드름(0~1단계에 보임)
	var ic := Node3D.new()
	for k in 10:
		var a := TAU * float(k) / 10.0
		ic.add_child(MeshKit.cone(0.08, 0.45, Color("#dff3ff"), Vector3(sin(a) * 1.1, 2.45, cos(a) * 1.1), 6))
	_icicles = BlockKit.bake_blocks(ic)
	_icicles.rotation.x = PI
	_icicles.position.y = 4.9
	add_child(_icicles)
	# 축제 불빛 고리(3단계)
	var r := Node3D.new()
	for k in 12:
		var a := TAU * float(k) / 12.0
		var c: Color = [Color("#ff8a65"), Color("#ffd54f"), Color("#81d4fa"), Color("#aed581")][k % 4]
		r.add_child(MeshKit.sphere(0.16, c, Vector3(sin(a) * 2.05, 0.75, cos(a) * 2.05), 1.2, 8))
	_ring = BlockKit.bake_blocks(r)
	add_child(_ring)
	_light = OmniLight3D.new()
	_light.position = Vector3(0, 2.0, 0)
	_light.light_color = Color("#ffb74d")
	_light.omni_range = 9.0
	_light.shadow_enabled = false
	add_child(_light)
	set_level(0)


func set_level(lv: int) -> void:
	lv = clampi(lv, 0, 3)
	if lv == level:
		return
	level = lv
	var cols := [Color("#5d6b7a"), Color("#ff8a3d"), Color("#ffb13d"), Color("#ffd75e")]
	var energy := [0.0, 0.8, 1.6, 2.4]
	if _glow_mat:
		_glow_mat.albedo_color = cols[lv]
		_glow_mat.emission = cols[lv]
		_glow_mat.emission_energy_multiplier = energy[lv]
	_icicles.visible = lv <= 1
	_ring.visible = lv >= 3
	_light.visible = lv >= 1
	_light.light_energy = [0.0, 0.6, 1.0, 1.4][lv]
	if _smoke:
		_smoke.queue_free()
		_smoke = null
	if lv >= 2 and not Settings.reduce_motion:
		_smoke = TrainKit.steam(Vector3(0, 5.7, 0))
		_smoke.local_coords = true
		_smoke.amount = 8
		_smoke.lifetime = 2.6
		_smoke.initial_velocity_min = 0.5
		_smoke.initial_velocity_max = 0.9
		add_child(_smoke)


func lit() -> bool:
	return level >= 1
