class_name DesertSite
extends Node3D
## D2: 사막 마을 배움터 건물. 0단계는 모래에 반쯤 덮여 있고(빛바랜 벽·꺼진 창·모래 더미·처진 차양),
## 단계가 오를수록 모래가 걷히고 창에 불이 켜진다. 2단계부터 화분과 물 항아리, 3단계는 색 깃발 줄과 불빛.
## 누르면 그 배움터 창(FacilityPanel)이 열린다. 모양은 새로 만든 블록 건물이다(07_ORIGINALITY_GUIDE).
## 앞면(+z, 문)이 광장을 보게 돌려 세운다.

var facility: Dictionary = {}
var facility_id := ""
var stage := -1
var _body: Node3D
var _stage_label: Label3D

const STAGE_WORDS := ["모래에 덮였어요", "모래를 털었어요", "물이 흐르기 시작했어요", "활짝 밝아졌어요"]


func setup(f: Dictionary) -> void:
	facility = f
	facility_id = String(f["id"])
	name = "DesertSite_" + facility_id
	var p: Array = f.get("pos", [0, 0])
	position = Vector3(float(p[0]), 0, float(p[1]))
	rotation.y = atan2(-position.x, -position.z)
	add_to_group("interactable")


func _ready() -> void:
	var tag := MeshKit.name_tag(String(facility.get("name", "")), 44, Color.WHITE, Color(String(facility.get("color", "#888888"))).darkened(0.35))
	tag.position = Vector3(0, 7.1, 0)
	add_child(tag)
	# 3.10.1: 단계 글자도 어두운 알약 바탕을 깔고 키운다(밝은 땅 위에서도 읽히게)
	_stage_label = MeshKit.name_tag("", 32, Color.WHITE, Color("#2b2b3a"))
	_stage_label.position = Vector3(0, 6.35, 0)
	add_child(_stage_label)
	MeshKit.static_box(self, Vector3(5.2, 3.0, 4.2), Vector3(0, 1.5, -0.4))
	set_stage(Progression.facility_stage(facility_id) if Game.has_profile() else 0)


func set_stage(s: int) -> void:
	s = clampi(s, 0, 3)
	if s == stage:
		return
	stage = s
	if _body:
		_body.queue_free()
	_body = build_body(facility_id, Color(String(facility.get("color", "#888888"))), s)
	add_child(_body)
	if _stage_label:
		_stage_label.text = "%d단계 · %s" % [s, STAGE_WORDS[s]]
		MeshKit.fit_pill(_stage_label)


## 건물 한 채(굽기). stage 0~3에 따라 모래 더미·벽 색·창 불빛·차양·화분·깃발이 바뀐다.
static func build_body(fid: String, accent: Color, s: int) -> Node3D:
	var n := Node3D.new()
	var fade := float(3 - s) * 0.1
	var adobe := Color("#e6c193").lerp(Color("#d9cbb4"), fade)
	var win_col: Color = [Color("#6d5a48"), Color("#ffb86b"), Color("#ffd27a"), Color("#ffe08a")][s]
	var win_glow: float = [0.0, 0.5, 0.9, 1.2][s]
	var cloth := accent.lerp(Color("#c8b8a0"), fade * 2.0)
	match fid:
		"desert_science":
			# 둥근 지붕 흙집 + 해 모양 판
			n.add_child(MeshKit.box(Vector3(5.0, 2.8, 4.0), adobe, Vector3(0, 1.4, -0.4)))
			n.add_child(MeshKit.sphere(1.9, adobe.lightened(0.06), Vector3(0, 2.8, -0.4), 0.0, 16))
			n.add_child(MeshKit.cylinder(0.75, 0.12, Color("#ffca28"), Vector3(0, 4.85, -0.4), -1.0, 12, 0.3 * float(s)))
			for k in 8:
				var ray := MeshKit.box(Vector3(0.14, 0.5, 0.1), Color("#ffca28"), Vector3(0, 4.85, -0.4))
				ray.rotation.z = TAU * float(k) / 8.0
				ray.position += Vector3(sin(ray.rotation.z) * -0.95, cos(ray.rotation.z) * 0.95, 0)
				n.add_child(ray)
		"desert_math":
			# 사각 벽돌 공방 + 모래시계 간판
			for row in 3:
				for col in 4:
					n.add_child(MeshKit.box(Vector3(1.18, 0.95, 3.9), adobe.darkened(0.04 * float((row + col) % 2)),
						Vector3(-1.8 + 1.2 * float(col), 0.5 + 0.98 * float(row), -0.4)))
			n.add_child(MeshKit.box(Vector3(5.4, 0.3, 4.4), Color("#c67f45").lerp(Color("#cdb79a"), fade * 1.5), Vector3(0, 3.1, -0.4)))
			n.add_child(MeshKit.box(Vector3(0.9, 0.12, 0.6), Color("#8d6e63"), Vector3(0, 3.4, 1.3)))
			n.add_child(MeshKit.cone(0.38, 0.55, accent, Vector3(0, 3.75, 1.3), 8))
			var top := MeshKit.cone(0.38, 0.55, accent, Vector3(0, 4.3, 1.3), 8)
			top.rotation.x = PI
			n.add_child(top)
			n.add_child(MeshKit.box(Vector3(0.9, 0.12, 0.6), Color("#8d6e63"), Vector3(0, 4.62, 1.3)))
		"desert_trade":
			# 시장 천막: 낮은 벽 + 기둥 + 줄무늬 천 지붕 + 짐 상자
			n.add_child(MeshKit.box(Vector3(5.2, 1.2, 3.8), adobe, Vector3(0, 0.6, -0.6)))
			for px in [-2.4, 2.4]:
				for pz in [-2.3, 1.3]:
					n.add_child(MeshKit.box(Vector3(0.2, 3.0, 0.2), Color("#8d6e63"), Vector3(px, 1.5, pz)))
			for k in 6:
				var stripe := MeshKit.box(Vector3(0.9, 0.12, 4.2), cloth if k % 2 == 0 else Color("#fff3e0").lerp(Color("#d9cbb4"), fade), Vector3(-2.25 + 0.9 * float(k), 3.05, -0.5))
				stripe.rotation.x = 0.12
				n.add_child(stripe)
			for bx in [-1.6, 0.0, 1.5]:
				n.add_child(MeshKit.box(Vector3(0.8, 0.7, 0.7), Color("#a1887f"), Vector3(bx, 0.35, 1.9)))
		_:
			# 이야기 천막: 둥근 큰 천막 + 꼭대기 깃발
			n.add_child(MeshKit.cylinder(2.6, 2.2, cloth.lightened(0.15), Vector3(0, 1.1, -0.4), -1.0, 14))
			n.add_child(MeshKit.cone(2.9, 2.3, cloth, Vector3(0, 3.35, -0.4), 14))
			n.add_child(MeshKit.box(Vector3(0.08, 1.0, 0.08), Color("#5d4037"), Vector3(0, 4.9, -0.4)))
			n.add_child(MeshKit.box(Vector3(0.6, 0.35, 0.04), Color("#ffca28"), Vector3(0.3, 5.2, -0.4)))
	# 3.10.1: 흙벽 위 테라코타 띠·청록 문틀·창틀(건물이 모래 땅과 같은 색으로 묻히지 않게)
	var terra := Color("#c67f45").lerp(Color("#cdb79a"), fade * 1.5)
	var teal := Color("#1f8f84").lerp(Color("#9fb8b0"), fade * 1.5)
	if fid == "desert_science":
		n.add_child(MeshKit.box(Vector3(5.2, 0.28, 4.2), terra, Vector3(0, 2.72, -0.4)))
	elif fid == "desert_trade":
		n.add_child(MeshKit.box(Vector3(5.4, 0.22, 4.0), terra, Vector3(0, 1.26, -0.6)))
	# 문과 창
	n.add_child(MeshKit.box(Vector3(1.45, 2.2, 0.1), teal, Vector3(0, 1.08, 1.6)))
	n.add_child(MeshKit.box(Vector3(1.1, 1.9, 0.14), Color("#6d4c41"), Vector3(0, 0.95, 1.65)))
	if fid != "desert_trade":
		for wx in [-1.6, 1.6]:
			n.add_child(MeshKit.box(Vector3(1.05, 1.05, 0.08), teal, Vector3(wx, 1.7, 1.62)))
			n.add_child(MeshKit.box(Vector3(0.8, 0.8, 0.1), win_col, Vector3(wx, 1.7, 1.66), win_glow))
	else:
		n.add_child(MeshKit.box(Vector3(3.6, 0.3, 0.1), win_col, Vector3(0, 1.0, 1.32), win_glow))
	# 앞 차양(1단계부터, 0단계는 처져 있음)
	if fid != "desert_trade":
		var awn := MeshKit.box(Vector3(3.2, 0.1, 1.2), cloth, Vector3(0, 2.55 if s >= 1 else 2.25, 2.2))
		awn.rotation.x = 0.25 if s >= 1 else 0.6
		n.add_child(awn)
	# 0~1단계: 앞마당 모래 더미
	if s <= 1:
		for k in 4:
			var m := MeshKit.sphere(0.9 - 0.25 * float(s), Color("#e2c28a"), Vector3(-2.2 + 1.45 * float(k), 0.1, 1.9 + 0.3 * float(k % 2)), 0.0, 10)
			m.scale = Vector3(1.5, 0.5 - 0.15 * float(s), 1.0)
			n.add_child(m)
	# 2단계부터 화분·물 항아리
	if s >= 2:
		for px in [-2.0, 2.0]:
			n.add_child(MeshKit.cylinder(0.3, 0.5, Color("#c0703a"), Vector3(px, 0.25, 2.1), 0.36, 8))
			n.add_child(MeshKit.sphere(0.34, Color("#4caf50"), Vector3(px, 0.75, 2.1), 0.0, 8))
		n.add_child(MeshKit.sphere(0.36, Color("#b5653a"), Vector3(1.0, 0.36, 2.4), 0.0, 10))
	# 3단계: 색 깃발 줄
	if s >= 3:
		for k in 9:
			var c: Color = [Color("#ff8a65"), Color("#ffd54f"), Color("#26a69a")][k % 3]
			var flag := MeshKit.box(Vector3(0.28, 0.32, 0.04), c, Vector3(-2.4 + 0.6 * float(k), 3.4 - 0.12 * absf(sin(float(k) * 0.7)), 1.9), 0.4)
			n.add_child(flag)
	# 앞마당 길
	n.add_child(MeshKit.box(Vector3(1.6, 0.04, 2.0), Color("#d7c4a3"), Vector3(0, 0.02, 2.7)))
	return BlockKit.bake_blocks(n)


func interact_point() -> Vector3:
	return global_transform * Vector3(0, 0, 2.6)


func interact_radius() -> float:
	return 2.6


func interact_info() -> Dictionary:
	return {"kind": "facility", "id": facility_id, "label": "%s 들어가기" % String(facility.get("name", ""))}


func interact() -> void:
	EventBus.open_facility.emit(facility_id)
