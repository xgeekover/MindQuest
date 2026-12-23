class_name JarRig
extends Node3D
## D3 물항아리 연주 3D 틀(PLAN_D §4). 나무 받침 위에 유리 물항아리 여덟 개(도~높은 도)가 줄지어 있다.
## 물이 많이 든 항아리일수록 낮은 소리(도가 가장 많고 높은 도가 가장 적음). 입구 띠 색으로 음을 구별한다.
## strike(i): 그 항아리 물이 환하게 빛나고, 물결이 일고, 항아리가 살짝 흔들리며 나무 채가 톡 친다(IcicleRig와 같은 함수).
## 움직임 줄이기면 빛만 난다. 외부 파일 없이 코드로 만든다.

const COUNT := 8
const SPACING := 0.66
const JAR_R := 0.25
const JAR_H := 0.86
const BENCH_Y := 0.62
const BANDS := ["#e57373", "#ffb74d", "#ffe066", "#81c784", "#4fc3f7", "#5c6bc0", "#ba68c8", "#f06292"]

var lit: Array = []
var _swing: Array = []
var _jars: Array = []
var _water: Array = []
var _mats: Array = []
var _mallet: Node3D
var _mallet_t := 0.0
var _mallet_i := -1
var _t := 0.0
var labels: Array = []


func _init() -> void:
	name = "JarRig"
	lit.resize(COUNT)
	lit.fill(0.0)
	_swing.resize(COUNT)
	_swing.fill(0.0)


func _ready() -> void:
	_build_bench()
	var glass := _glass_mat()
	for i in COUNT:
		var j := Node3D.new()
		j.name = "Jar_%d" % i
		j.position = Vector3(x_of(i), BENCH_Y, 0)
		add_child(j)
		_build_jar(j, i, glass)
		_jars.append(j)
		var tag := MeshKit.name_tag(String(IciclePanel.NOTES[i]), 26)
		tag.position = Vector3(x_of(i), BENCH_Y - 0.32 - (0.26 if i % 2 == 1 else 0.0), 0.42)
		add_child(tag)
		labels.append(tag)
	_mallet = _build_mallet()
	_mallet.visible = false
	add_child(_mallet)


static func x_of(i: int) -> float:
	return (float(i) - float(COUNT - 1) * 0.5) * SPACING


## 물 높이 비율: 도 0.86 → 높은 도 0.23 (많을수록 낮은 소리)
static func level_of(i: int) -> float:
	return 0.86 - 0.09 * float(i)


static func water_h(i: int) -> float:
	return (JAR_H - 0.12) * level_of(i)


func tip_of(i: int) -> Vector3:
	return global_transform * Vector3(x_of(i), BENCH_Y + 0.08 + water_h(i), 0)


func _build_bench() -> void:
	var f := Node3D.new()
	var wood := Color("#a1714a")
	var half := float(COUNT) * SPACING * 0.5 + 0.25
	f.add_child(MeshKit.box(Vector3(half * 2.0, 0.12, 0.7), wood, Vector3(0, BENCH_Y - 0.06, 0)))
	f.add_child(MeshKit.box(Vector3(half * 2.0, 0.04, 0.72), wood.darkened(0.15), Vector3(0, BENCH_Y - 0.14, 0)))
	for x in [-half + 0.2, half - 0.2]:
		for z in [-0.24, 0.24]:
			f.add_child(MeshKit.box(Vector3(0.12, BENCH_Y - 0.12, 0.12), wood.darkened(0.1), Vector3(x, (BENCH_Y - 0.12) * 0.5, z)))
	# 받침 앞 무늬 천
	for k in int(half * 2.0 / 0.4):
		var c := Color("#26a69a") if k % 2 == 0 else Color("#ffb74d")
		f.add_child(MeshKit.box(Vector3(0.38, 0.1, 0.02), c, Vector3(-half + 0.2 + 0.4 * float(k), BENCH_Y - 0.1, 0.37)))
	var baked := MeshKit.bake(f)
	baked.name = "Bench"
	add_child(baked)


func _build_jar(j: Node3D, i: int, glass: StandardMaterial3D) -> void:
	# 유리 몸통(아래가 불룩) + 어깨 + 목 + 색 띠 입술
	var parts := [
		[MeshKit.cylinder_mesh(JAR_R, JAR_H * 0.62, JAR_R * 0.82, 20), Vector3(0, JAR_H * 0.31, 0)],
		[MeshKit.cylinder_mesh(JAR_R, JAR_H * 0.22, JAR_R * 0.62, 20), Vector3(0, JAR_H * 0.73, 0)],
		[MeshKit.cylinder_mesh(JAR_R * 0.55, JAR_H * 0.16, JAR_R * 0.55, 16), Vector3(0, JAR_H * 0.92, 0)],
	]
	for pt in parts:
		var mi := MeshInstance3D.new()
		mi.mesh = pt[0]
		mi.position = pt[1]
		mi.material_override = glass
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		j.add_child(mi)
	j.add_child(MeshKit.cylinder(JAR_R * 0.6, 0.06, Color(BANDS[i]), Vector3(0, JAR_H + 0.02, 0), -1.0, 16))
	j.add_child(MeshKit.cylinder(JAR_R * 0.9, 0.04, Color("#8d6e63"), Vector3(0, 0.02, 0), -1.0, 16))
	# 물(속이 보이게 유리보다 조금 작게, 높이 = 음)
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.13, 0.55, 0.85, 0.92)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.roughness = 0.05
	m.emission_enabled = true
	m.emission = Color("#7fdcff")
	m.emission_energy_multiplier = 0.12
	_mats.append(m)
	var h := water_h(i)
	var top_r := lerpf(JAR_R - 0.035, JAR_R * 0.82 - 0.03, clampf(h / (JAR_H * 0.62), 0.0, 1.0))
	var wm := MeshInstance3D.new()
	wm.name = "Water"
	wm.mesh = MeshKit.cylinder_mesh(JAR_R - 0.035, h, top_r, 18)
	wm.position = Vector3(0, 0.04 + h * 0.5, 0)
	wm.material_override = m
	j.add_child(wm)
	_water.append(wm)


func _glass_mat() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.9, 0.97, 1.0, 0.13)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.roughness = 0.04
	m.metallic_specular = 1.0
	m.rim_enabled = true
	m.rim = 0.35
	m.rim_tint = 0.5
	return m


func _build_mallet() -> Node3D:
	var n := Node3D.new()
	n.name = "Mallet"
	var handle := MeshKit.cylinder(0.022, 0.6, Color("#a1887f"), Vector3(0, 0.3, 0), -1.0, 6)
	n.add_child(handle)
	n.add_child(MeshKit.sphere(0.075, Color("#ffca28"), Vector3.ZERO, 0.0, 10))
	return n


## 항아리 하나를 친다.
func strike(i: int) -> void:
	if i < 0 or i >= COUNT:
		return
	lit[i] = 1.0
	if not Settings.reduce_motion and is_inside_tree():
		_swing[i] = 1.0
		_mallet_i = i
		_mallet_t = 0.0
		_mallet.visible = true


func _process(delta: float) -> void:
	_t += delta
	for i in COUNT:
		if lit[i] > 0.0:
			lit[i] = maxf(0.0, lit[i] - delta * 1.5)
		var l := float(lit[i])
		var m: StandardMaterial3D = _mats[i]
		m.emission_energy_multiplier = 0.12 + l * 1.6
		m.emission = Color("#7fdcff").lerp(Color("#fff2b3"), l * 0.5)
		var j: Node3D = _jars[i]
		var wm: MeshInstance3D = _water[i]
		if _swing[i] > 0.0:
			_swing[i] = maxf(0.0, _swing[i] - delta * 1.8)
			var s := float(_swing[i])
			j.rotation.z = sin(_t * 26.0) * 0.06 * s
			wm.scale = Vector3(1.0 + sin(_t * 30.0) * 0.04 * s, 1.0, 1.0 - sin(_t * 30.0) * 0.04 * s)
		else:
			j.rotation.z = 0.0
			wm.scale = Vector3.ONE
	if _mallet_i >= 0:
		_mallet_t += delta
		var target := Vector3(x_of(_mallet_i), BENCH_Y + JAR_H * 0.45, JAR_R + 0.07)
		var k := clampf(_mallet_t / 0.32, 0.0, 1.0)
		var away := 0.35 * absf(1.0 - 2.0 * k)
		_mallet.position = target + Vector3(0.0, 0.0, away)
		_mallet.rotation.x = 0.5
		if _mallet_t > 0.5:
			_mallet.visible = false
			_mallet_i = -1


## 화면 클릭 → 항아리 번호. 없으면 -1.
func index_at(stage: SnowStage, p: Vector2) -> int:
	var best := -1
	var best_d := INF
	var x0 := stage.screen_of(global_transform * Vector3(x_of(0), BENCH_Y, 0)).x
	var x1 := stage.screen_of(global_transform * Vector3(x_of(1), BENCH_Y, 0)).x
	var half := maxf(16.0, absf(x1 - x0) * 0.5)
	for i in COUNT:
		var bot := stage.screen_of(global_transform * Vector3(x_of(i), BENCH_Y - 0.1, 0))
		var top := stage.screen_of(global_transform * Vector3(x_of(i), BENCH_Y + JAR_H + 0.1, 0))
		if p.y < top.y - 10.0 or p.y > bot.y + 30.0:
			continue
		var d := absf(p.x - bot.x)
		if d <= half and d < best_d:
			best = i
			best_d = d
	return best
