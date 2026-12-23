class_name SnowSite
extends Node3D
## S3: 눈꽃 마을 배움터 건물. 0단계는 꽁꽁 얼어 있고(서리 낀 벽·꺼진 창·두꺼운 눈·고드름),
## 단계가 오를수록 눈이 녹고 창에 불이 켜진다. 2단계부터 굴뚝 연기, 3단계는 문 화환과 불빛 줄.
## 누르면 그 배움터 창(FacilityPanel)이 열린다. 모양은 새로 만든 블록 건물이다(07_ORIGINALITY_GUIDE).
## 앞면(+z, 문)이 광장을 보게 돌려 세운다.

var facility: Dictionary = {}
var facility_id := ""
var stage := -1
var _body: Node3D
var _smoke: CPUParticles3D
var _stage_label: Label3D


func setup(f: Dictionary) -> void:
	facility = f
	facility_id = String(f["id"])
	name = "SnowSite_" + facility_id
	var p: Array = f.get("pos", [0, 0])
	position = Vector3(float(p[0]), 0, float(p[1]))
	rotation.y = atan2(-position.x, -position.z)
	add_to_group("interactable")


func _ready() -> void:
	var tag := MeshKit.name_tag(String(facility.get("name", "")), 44, Color.WHITE, Color(String(facility.get("color", "#888888"))).darkened(0.35))
	tag.position = Vector3(0, 6.2, 0)
	add_child(tag)
	_stage_label = MeshKit.text3d("", 26, Color.WHITE, Color("#2b2b3a"))
	_stage_label.position = Vector3(0, 5.55, 0)
	add_child(_stage_label)
	MeshKit.static_box(self, Vector3(5.2, 3.0, 4.2), Vector3(0, 1.5, -0.4))
	set_stage(Progression.facility_stage(facility_id) if Game.has_profile() else 0)


const STAGE_WORDS := ["꽁꽁 얼었어요", "녹기 시작했어요", "따뜻해졌어요", "활짝 밝아졌어요"]


func set_stage(s: int) -> void:
	s = clampi(s, 0, 3)
	if s == stage:
		return
	stage = s
	if _body:
		_body.queue_free()
	_body = build_body(facility_id, Color(String(facility.get("color", "#888888"))), s)
	add_child(_body)
	if _smoke:
		_smoke.queue_free()
		_smoke = null
	if s >= 2 and not Settings.reduce_motion:
		_smoke = TrainKit.steam(chimney_top(facility_id))
		_smoke.local_coords = true
		_smoke.amount = 6
		_smoke.lifetime = 2.2
		_smoke.initial_velocity_min = 0.4
		_smoke.initial_velocity_max = 0.7
		add_child(_smoke)
	if _stage_label:
		_stage_label.text = "%d단계 · %s" % [s, STAGE_WORDS[s]]


static func chimney_top(fid: String) -> Vector3:
	match fid:
		"snow_story":
			return Vector3(1.6, 5.4, -1.4)
		"snow_customs":
			return Vector3(-1.8, 4.2, -1.2)
	return Vector3(1.5, 4.6, -1.3)


## 건물 한 채(굽기). stage 0~3에 따라 서리·눈 두께·창 불빛·고드름·화환이 바뀐다.
static func build_body(fid: String, accent: Color, s: int) -> Node3D:
	var n := Node3D.new()
	var frost := float(3 - s) * 0.12
	var win_col: Color = [Color("#7c8fa3"), Color("#ffb86b"), Color("#ffd27a"), Color("#ffe08a")][s]
	var win_glow: float = [0.0, 0.5, 0.9, 1.2][s]
	var snow_t: float = [0.5, 0.36, 0.22, 0.12][s]
	var roof_y := 3.0
	match fid:
		"snow_science":
			var wall := Color("#e3f2fd").lerp(Color.WHITE, frost)
			n.add_child(MeshKit.box(Vector3(5.0, 3.0, 4.0), wall, Vector3(0, 1.5, -0.4)))
			n.add_child(MeshKit.box(Vector3(5.4, 0.3, 4.4), accent.darkened(0.2), Vector3(0, 3.15, -0.4)))
			n.add_child(MeshKit.sphere(1.5, accent.lerp(Color.WHITE, frost), Vector3(-0.6, 3.4, -0.6), 0.0, 14))
			n.add_child(MeshKit.cylinder(0.22, 1.6, Color("#5d6b7a"), Vector3(0.6, 4.2, -0.6), 0.3, 10))
			for k in 3:
				var arm := MeshKit.box(Vector3(1.6, 0.14, 0.14), Color.WHITE, Vector3(0, 2.2, 1.65))
				arm.rotation.z = PI / 3.0 * float(k)
				n.add_child(arm)
			roof_y = 3.3
		"snow_math":
			var ice := Color("#b3e5fc").lerp(Color.WHITE, frost)
			for row in 3:
				for col in 4:
					var off := 0.0 if row % 2 == 0 else 0.6
					n.add_child(MeshKit.box(Vector3(1.18, 0.95, 3.9), ice.darkened(0.04 * float((row + col) % 2)),
						Vector3(-1.8 + 1.2 * float(col) + off * 0.0, 0.5 + 0.98 * float(row), -0.4)))
			n.add_child(MeshKit.box(Vector3(5.4, 0.35, 4.4), Color("#5c6bc0"), Vector3(0, 3.1, -0.4)))
			n.add_child(MeshKit.cylinder(0.85, 0.2, accent, Vector3(0, 3.6, 1.2), -1.0, 6))
			roof_y = 3.3
		"snow_customs":
			var wall2 := Color("#fff8e1").lerp(Color.WHITE, frost)
			n.add_child(MeshKit.box(Vector3(5.6, 0.5, 4.6), Color("#9e9e9e"), Vector3(0, 0.25, -0.4)))
			n.add_child(MeshKit.box(Vector3(4.8, 2.3, 3.6), wall2, Vector3(0, 1.65, -0.4)))
			for px in [-2.3, -0.8, 0.8, 2.3]:
				n.add_child(MeshKit.box(Vector3(0.22, 2.3, 0.22), Color("#6d4c41"), Vector3(px, 1.65, 1.42)))
			var roof := MeshKit.prism(Vector3(6.4, 1.4, 5.2), Color("#546e7a"), Vector3(0, 3.5, -0.4))
			roof.rotation_degrees = Vector3(0, 90, 0)
			n.add_child(roof)
			for ex in [-3.2, 3.2]:
				n.add_child(MeshKit.box(Vector3(0.5, 0.25, 5.4), Color("#546e7a"), Vector3(ex, 2.95, -0.4)))
			# 연(방패연 모양을 새로 그림): 장대와 네모 연
			n.add_child(MeshKit.box(Vector3(0.12, 3.6, 0.12), Color("#8d6e63"), Vector3(3.3, 1.8, 1.4)))
			n.add_child(MeshKit.box(Vector3(1.0, 1.2, 0.06), Color("#fff3e0"), Vector3(3.3, 3.9, 1.4)))
			n.add_child(MeshKit.box(Vector3(0.36, 0.36, 0.08), accent, Vector3(3.3, 3.9, 1.42)))
			roof_y = 4.1
		_:
			var log_col := Color("#a1887f").lerp(Color.WHITE, frost)
			n.add_child(MeshKit.cylinder(2.5, 2.8, log_col, Vector3(0, 1.4, -0.4), -1.0, 12))
			n.add_child(MeshKit.cone(3.0, 2.0, accent.darkened(0.25), Vector3(0, 3.8, -0.4), 12))
			n.add_child(MeshKit.box(Vector3(0.9, 4.6, 0.9), Color("#9e9e9e"), Vector3(1.6, 2.6, -1.4)))
			n.add_child(MeshKit.box(Vector3(0.6, 0.5, 0.1), win_col, Vector3(1.6, 1.2, -0.92), win_glow * 1.3))
			roof_y = 3.6
	# 문과 창
	n.add_child(MeshKit.box(Vector3(1.1, 1.9, 0.14), Color("#6d4c41"), Vector3(0, 0.95, 1.65)))
	for wx in [-1.6, 1.6]:
		n.add_child(MeshKit.box(Vector3(0.9, 0.8, 0.1), win_col, Vector3(wx, 1.7, 1.66), win_glow))
	# 지붕 눈(단계가 오를수록 얇아짐)
	n.add_child(MeshKit.box(Vector3(5.6, snow_t, 4.6), Color.WHITE, Vector3(0, roof_y + snow_t * 0.5 + 0.1, -0.4)))
	# 고드름(0~1단계)
	if s <= 1:
		for k in 7:
			var ic := MeshKit.cone(0.08, 0.45 - 0.1 * float(s), Color("#dff3ff"), Vector3(-2.4 + 0.8 * float(k), 2.85, 1.75), 6)
			ic.rotation_degrees.x = 180.0   # 끝이 아래로
			n.add_child(ic)
	# 2단계부터 문 화환, 3단계는 불빛 줄
	if s >= 2:
		n.add_child(MeshKit.torus(0.18, 0.34, Color("#2e7d32"), Vector3(0, 2.15, 1.76)))
	if s >= 3:
		for k in 9:
			var c: Color = [Color("#ff8a65"), Color("#ffd54f"), Color("#81d4fa")][k % 3]
			n.add_child(MeshKit.sphere(0.11, c, Vector3(-2.4 + 0.6 * float(k), 2.95, 1.8), 1.2, 6))
	# 앞마당 눈길
	n.add_child(MeshKit.box(Vector3(1.6, 0.04, 2.0), Color("#dce4ee"), Vector3(0, 0.02, 2.7)))
	return BlockKit.bake_blocks(n)


func interact_point() -> Vector3:
	return global_transform * Vector3(0, 0, 2.6)


func interact_radius() -> float:
	return 2.6


func interact_info() -> Dictionary:
	return {"kind": "facility", "id": facility_id, "label": "%s 들어가기" % String(facility.get("name", ""))}


func interact() -> void:
	EventBus.open_facility.emit(facility_id)
