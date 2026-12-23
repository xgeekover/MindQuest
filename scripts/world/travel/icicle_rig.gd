class_name IcicleRig
extends Node3D
## 3.8.1 고드름 실로폰 3D 틀. 눈 쌓인 나무 들보에 길이가 다른 얼음 고드름 여덟 개(도~높은 도)가 매달려 있다.
## 고드름은 울퉁불퉁한 얼음 마디 여러 개 + 뾰족한 끝으로 만들고, 반투명 얼음 재질에 테두리 빛을 준다.
## strike(i): 그 고드름이 환하게 빛나고(lit), 앞뒤로 흔들리고, 나무 채가 톡 친다. 움직임 줄이기면 빛만 난다.

const COUNT := 8
const SPACING := 0.8
const TOP_Y := 2.45
const LONGEST := 1.75

var lit: Array = []
var _swing: Array = []
var _icicles: Array = []       # 매다는 점(Node3D, 회전으로 흔들림)
var _mats: Array = []
var _base_cols: Array = []
var _mallet: Node3D
var _mallet_t := 0.0
var _mallet_i := -1
var _t := 0.0
var labels: Array = []


func _init() -> void:
	name = "IcicleRig"
	lit.resize(COUNT)
	lit.fill(0.0)
	_swing.resize(COUNT)
	_swing.fill(0.0)


func _ready() -> void:
	_build_frame()
	var rng := RandomNumberGenerator.new()
	rng.seed = 2412
	for i in COUNT:
		var hang := Node3D.new()
		hang.name = "Icicle_%d" % i
		hang.position = Vector3(x_of(i), TOP_Y, 0)
		add_child(hang)
		var m := _ice_mat(i)
		_mats.append(m)
		_build_icicle(hang, length_of(i), 0.2 - 0.007 * float(i), m, rng)
		_icicles.append(hang)
		var tag := MeshKit.name_tag(String(IciclePanel.NOTES[i]), 26)
		# 이웃 이름표와 겹치지 않게 홀수 번째는 조금 더 아래
		tag.position = Vector3(x_of(i) + (0.12 if i == COUNT - 1 else 0.0), TOP_Y - length_of(i) - 0.32 - (0.3 if i % 2 == 1 else 0.0), 0.2)
		add_child(tag)
		labels.append(tag)
	_mallet = _build_mallet()
	_mallet.visible = false
	add_child(_mallet)


static func x_of(i: int) -> float:
	return (float(i) - float(COUNT - 1) * 0.5) * SPACING


## 낮은 도가 가장 길고 높은 도로 갈수록 짧다.
static func length_of(i: int) -> float:
	return LONGEST * (1.0 - 0.075 * float(i))


func top_of(i: int) -> Vector3:
	return global_transform * Vector3(x_of(i), TOP_Y, 0)


func tip_of(i: int) -> Vector3:
	return global_transform * Vector3(x_of(i), TOP_Y - length_of(i), 0)


func _build_frame() -> void:
	var f := Node3D.new()
	var wood := Color("#8d6e63")
	var dark := Color("#6d4c41")
	var half := float(COUNT) * SPACING * 0.5 + 0.45
	for x in [-half, half]:
		f.add_child(MeshKit.box(Vector3(0.22, 2.9, 0.22), wood, Vector3(x, 1.45, 0)))
		f.add_child(MeshKit.box(Vector3(0.5, 0.12, 0.5), dark, Vector3(x, 0.06, 0)))
		# 기둥 꼭대기 눈
		f.add_child(MeshKit.sphere(0.2, Color("#ffffff"), Vector3(x, 2.95, 0), 0.0, 10))
	f.add_child(MeshKit.box(Vector3(half * 2.0 + 0.4, 0.26, 0.34), wood, Vector3(0, TOP_Y + 0.16, 0)))
	f.add_child(MeshKit.box(Vector3(half * 2.0 + 0.4, 0.05, 0.36), dark, Vector3(0, TOP_Y + 0.02, 0)))
	# 들보 위 울퉁불퉁 쌓인 눈
	var n := int(half * 2.0 / 0.3) + 2
	for k in n:
		var x := -half - 0.1 + 0.3 * float(k)
		var r := 0.17 + 0.05 * sin(float(k) * 1.7)
		var s := MeshKit.sphere(r, Color("#fbfdff"), Vector3(x, TOP_Y + 0.33, 0.0), 0.0, 10)
		s.scale = Vector3(1.3, 0.75, 1.15)
		f.add_child(s)
	# 받침 눈 더미
	for x in [-half, half]:
		var mound := MeshKit.sphere(0.45, Color("#f7fbff"), Vector3(x, 0.0, 0.05), 0.0, 12)
		mound.scale = Vector3(1.4, 0.5, 1.2)
		f.add_child(mound)
	var baked := MeshKit.bake(f)
	baked.name = "Frame"
	add_child(baked)


## 울퉁불퉁한 얼음 마디(위가 굵고 아래로 갈수록 가늘어짐) + 뾰족한 끝 + 마디 사이 작은 혹
func _build_icicle(hang: Node3D, length: float, radius: float, m: Material, rng: RandomNumberGenerator) -> void:
	# 조각들을 메시 하나로 합친다(고드름 하나 = 그리기 호출 하나)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segs := 5
	var body_len := length * 0.78
	var y := 0.0
	var r_top := radius
	for k in segs:
		var h := body_len / float(segs)
		var r_bot := radius * (1.0 - 0.16 * float(k + 1)) * rng.randf_range(0.92, 1.06)
		st.append_from(MeshKit.cylinder_mesh(r_bot, h, r_top, 9), 0,
				Transform3D(Basis.IDENTITY, Vector3(rng.randf_range(-0.008, 0.008), y - h * 0.5, 0)))
		if k < segs - 1 and rng.randf() < 0.6:
			var sm := SphereMesh.new()
			sm.radius = r_bot * 1.08
			sm.height = r_bot * 1.3
			sm.radial_segments = 9
			sm.rings = 4
			st.append_from(sm, 0, Transform3D(Basis.IDENTITY, Vector3(0, y - h, 0)))
		y -= h
		r_top = r_bot
	st.append_from(MeshKit.cylinder_mesh(0.004, length - body_len, r_top, 9), 0,
			Transform3D(Basis.IDENTITY, Vector3(0, y - (length - body_len) * 0.5, 0)))
	# 끝에 맺힌 물방울
	var drop := SphereMesh.new()
	drop.radius = 0.028
	drop.height = 0.056
	drop.radial_segments = 8
	drop.rings = 4
	st.append_from(drop, 0, Transform3D(Basis.IDENTITY, Vector3(0, -length - 0.03, 0)))
	var mi := MeshInstance3D.new()
	mi.name = "Ice"
	mi.mesh = st.commit()
	mi.material_override = m
	hang.add_child(mi)


func _ice_mat(i: int) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	var base := Color(IciclePanel.COLORS[i])
	_base_cols.append(base)
	m.albedo_color = Color(base.r, base.g, base.b, 0.78)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.roughness = 0.06
	m.metallic = 0.2
	m.metallic_specular = 1.0
	m.rim_enabled = true
	m.rim = 0.9
	m.rim_tint = 0.4
	m.emission_enabled = true
	m.emission = Color("#bfefff")
	m.emission_energy_multiplier = 0.08
	return m


func _build_mallet() -> Node3D:
	var n := Node3D.new()
	n.name = "Mallet"
	var handle := MeshKit.cylinder(0.025, 0.7, Color("#a1887f"), Vector3(0.35, 0, 0), -1.0, 6)
	handle.rotation_degrees.z = 90
	n.add_child(handle)
	n.add_child(MeshKit.sphere(0.09, Color("#ef5350"), Vector3(0, 0, 0), 0.0, 10))
	return n


## 고드름 하나를 친다.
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
		var m: StandardMaterial3D = _mats[i]
		var l := float(lit[i])
		m.emission_energy_multiplier = 0.08 + l * 1.5
		m.emission = Color("#bfefff").lerp(Color("#fff2b3"), l * 0.6)
		# 울린 고드름은 속이 환해진다(빛 번짐이 없는 화면에서도 보이게)
		var base: Color = _base_cols[i]
		m.albedo_color = Color(base.r, base.g, base.b, 0.78).lerp(Color(1.0, 0.97, 0.82, 0.95), l * 0.6)
		var hang: Node3D = _icicles[i]
		if _swing[i] > 0.0:
			_swing[i] = maxf(0.0, _swing[i] - delta * 1.6)
			hang.rotation.x = sin(_t * 22.0) * 0.12 * float(_swing[i])
		else:
			hang.rotation.x = 0.0
	if _mallet_i >= 0:
		_mallet_t += delta
		var target := Vector3(x_of(_mallet_i) + 0.09, TOP_Y - length_of(_mallet_i) * 0.45, 0.16)
		var k := clampf(_mallet_t / 0.32, 0.0, 1.0)
		# 앞에서 다가와 톡 치고 물러난다
		var away := 0.35 * absf(1.0 - 2.0 * k)
		_mallet.position = target + Vector3(0.0, 0.0, away)
		_mallet.rotation.y = -0.4
		if _mallet_t > 0.5:
			_mallet.visible = false
			_mallet_i = -1


## 화면 클릭 → 고드름 번호(stage가 3D 자리를 화면 자리로 바꿔 준다). 없으면 -1.
func index_at(stage: SnowStage, p: Vector2) -> int:
	var best := -1
	var best_d := INF
	for i in COUNT:
		var a := stage.screen_of(top_of(i))
		var b := stage.screen_of(tip_of(i) + Vector3(0, -0.5, 0))
		var half := maxf(18.0, absf(stage.screen_of(top_of(mini(i + 1, COUNT - 1))).x - stage.screen_of(top_of(maxi(i - 1, 0))).x) * 0.25)
		var cx := (a.x + b.x) * 0.5
		if p.y < a.y - 24.0 or p.y > b.y + 10.0:
			continue
		var d := absf(p.x - cx)
		if d <= half and d < best_d:
			best = i
			best_d = d
	return best
