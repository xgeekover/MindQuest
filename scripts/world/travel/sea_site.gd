class_name SeaSite
extends Node3D
## O2: 바닷속 마을 배움터 건물. 0단계는 산호 불빛이 꺼져 어둑하고(빛바랜 벽·꺼진 창·처진 해초 깃발),
## 단계가 오를수록 제 색이 돌아오고 창에 불이 켜진다. 2단계부터 해파리 등·작은 산호 정원, 3단계는 진주 불빛 줄.
## 누르면 그 배움터 창(FacilityPanel)이 열린다. 모양은 새로 만든 블록 건물이다(07_ORIGINALITY_GUIDE).
## 건물은 모래 받침 위에 서고, 앞면(+z, 문)이 광장을 보게 돌려 세운다.

var facility: Dictionary = {}
var facility_id := ""
var stage := -1
var _body: Node3D
var _stage_label: Label3D

const STAGE_WORDS := ["불빛이 꺼졌어요", "불빛이 돌아왔어요", "해파리 등이 떴어요", "진주처럼 빛나요"]
const CORALS := ["#ef7a6d", "#f2a65a", "#ffd54f", "#4fc3c3", "#c47ad1"]


func setup(f: Dictionary) -> void:
	facility = f
	facility_id = String(f["id"])
	name = "SeaSite_" + facility_id
	var p: Array = f.get("pos", [0, 0])
	position = Vector3(float(p[0]), 0, float(p[1]))
	rotation.y = atan2(-position.x, -position.z)
	add_to_group("interactable")


func _ready() -> void:
	var tag := MeshKit.name_tag(String(facility.get("name", "")), 44, Color.WHITE, Color(String(facility.get("color", "#888888"))).darkened(0.35))
	tag.position = Vector3(0, 7.1, 0)
	add_child(tag)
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


## 색을 단계에 맞춰 어둡게(0단계 어두운 잿빛 바다색 → 3단계 제 색)
static func tint(c: Color, s: int) -> Color:
	return c.lerp(Color("#6f7f88"), [0.7, 0.12, 0.0, 0.0][clampi(s, 0, 3)])


## 건물 한 채(굽기). stage 0~3에 따라 색·창 불빛·해파리 등·진주 줄이 바뀐다.
static func build_body(fid: String, accent: Color, s: int) -> Node3D:
	var n := Node3D.new()
	var rn := Node3D.new()   # 둥근 모양 그대로 굽는 부분(유리 돔·고래 몸·소라 입구)
	var wall := tint(Color("#f4efe6"), s)
	var acc := tint(accent, s)
	var win_col: Color = [Color("#5f6b73"), Color("#fff0a8"), Color("#ffe98a"), Color("#fff6c2")][s]
	var win_glow: float = [0.0, 0.6, 1.0, 1.3][s]
	# 모래 받침과 둘레 조약돌(모든 건물 공통)
	n.add_child(MeshKit.cylinder(3.3, 0.16, Color("#bfa77a"), Vector3(0, 0.08, -0.3), -1.0, 24))
	for k in 9:
		var a := TAU * float(k) / 9.0
		var pb := MeshKit.sphere(0.34, Color("#8a9aa3").lerp(Color("#c9b48a"), float(k % 2)), Vector3(cos(a) * 3.2, 0.12, sin(a) * 2.9 - 0.3), 0.0, 8)
		pb.scale = Vector3(1.3, 0.55, 1.0)
		n.add_child(pb)
	match fid:
		"sea_science":
			# 둥근 유리 돔 연구소 + 위에 볼록 렌즈 망원경
			n.add_child(MeshKit.cylinder(2.3, 1.2, wall, Vector3(0, 0.6, -0.4), -1.0, 20))
			var dome := MeshKit.sphere(2.2, tint(Color("#9fd8e6"), s), Vector3(0, 1.2, -0.4), 0.0, 24)
			dome.scale = Vector3(1.0, 0.85, 1.0)
			rn.add_child(dome)
			for k in 5:
				var am := lerpf(-1.1, 1.1, float(k) / 4.0)
				var rib := MeshKit.box(Vector3(0.12, 1.9, 0.12), acc, Vector3(sin(am) * 1.15, 2.0, -0.4 + cos(am) * 1.15))
				rib.rotation.x = cos(am) * 0.95
				rib.rotation.z = -sin(am) * 0.95
				n.add_child(rib)
			n.add_child(MeshKit.cylinder(2.35, 0.2, acc, Vector3(0, 1.25, -0.4), -1.0, 20))
			var scope := MeshKit.cylinder(0.3, 1.4, acc.darkened(0.1), Vector3(0.4, 3.3, -0.7), 0.22, 12)
			scope.rotation.z = -0.6
			n.add_child(scope)
			n.add_child(MeshKit.cylinder(0.32, 0.08, tint(Color("#9be3f5"), s), Vector3(1.0, 3.7, -0.7), -1.0, 12, 0.3 if s > 0 else 0.0))
		"sea_math":
			# 산호 탑: 둥근 층 셋이 위로 갈수록 좁아지고, 꼭대기에 산호 가지
			var y := 0.0
			var rs := [2.0, 1.55, 1.1]
			for i in 3:
				var r: float = rs[i]
				var col := wall if i % 2 == 0 else acc.lightened(0.2)
				n.add_child(MeshKit.cylinder(r, 1.15, col, Vector3(0, y + 0.58, -0.4), r * 0.92, 18))
				n.add_child(MeshKit.cylinder(r + 0.08, 0.1, acc, Vector3(0, y + 1.15, -0.4), -1.0, 18))
				y += 1.15
			for q in [Vector3(0.0, 0.0, 0.0), Vector3(0.5, -0.2, 0.2), Vector3(-0.45, -0.1, -0.1)]:
				n.add_child(MeshKit.cylinder(0.12, 1.0, acc, Vector3(q.x, y + 0.5 + q.y, -0.4 + q.z), 0.08, 8))
				n.add_child(MeshKit.sphere(0.18, acc.lightened(0.25), Vector3(q.x, y + 1.05 + q.y, -0.4 + q.z), 0.0, 8))
		"sea_port":
			# 고래 모양 박물관: 길고 둥근 몸 + 꼬리 + 위에 등대 불
			var body := MeshKit.sphere(2.3, acc, Vector3(0, 1.5, -0.6), 0.0, 24)
			body.scale = Vector3(1.15, 0.72, 0.9)
			rn.add_child(body)
			var belly := MeshKit.sphere(2.0, wall, Vector3(0, 1.05, -0.3), 0.0, 20)
			belly.scale = Vector3(1.1, 0.5, 0.85)
			rn.add_child(belly)
			for ex in [-1.6, 1.6]:
				n.add_child(MeshKit.box(Vector3(0.22, 0.26, 0.1), Color("#1b2a2a"), Vector3(ex, 2.0, 1.25)))
			for sx in [-1.0, 1.0]:
				var tail := MeshKit.box(Vector3(1.0, 0.16, 0.6), acc.darkened(0.12), Vector3(-2.7, 2.2 + 0.2 * sx, -0.6 + sx * 0.45))
				tail.rotation.y = sx * 0.6
				n.add_child(tail)
			n.add_child(MeshKit.cylinder(0.35, 0.9, wall, Vector3(0.6, 3.2, -0.6), 0.3, 12))
			n.add_child(MeshKit.sphere(0.32, Color("#fff4c2") if s > 0 else Color("#7d8a90"), Vector3(0.6, 3.85, -0.6), 1.2 if s > 0 else 0.0, 10))
		_:
			# 소라 이야기관: 층층이 감겨 올라가는 소라 껍데기
			var cols := [wall, acc.lightened(0.15), wall, acc]
			for i in 4:
				var r2 := 2.3 - 0.45 * float(i)
				n.add_child(MeshKit.cylinder(r2, 0.95, cols[i], Vector3(0.15 * float(i), 0.48 + 0.9 * float(i), -0.5 - 0.1 * float(i)), r2 - 0.3, 18))
			n.add_child(MeshKit.cone(0.6, 0.8, acc, Vector3(0.6, 4.0, -0.9), 12))
			var lip := MeshKit.sphere(1.2, tint(Color("#f6c6b0"), s), Vector3(0, 1.0, 1.0), 0.0, 20)
			lip.scale = Vector3(1.0, 0.85, 0.35)
			rn.add_child(lip)
	# 문과 둥근 창
	n.add_child(MeshKit.box(Vector3(1.1, 1.8, 0.14), Color("#7a5a44").lerp(Color("#6f7f88"), 0.6 if s == 0 else 0.0), Vector3(0, 0.9, 1.55)))
	n.add_child(MeshKit.cylinder(0.55, 0.14, Color("#7a5a44").lerp(Color("#6f7f88"), 0.6 if s == 0 else 0.0), Vector3(0, 1.8, 1.55), -1.0, 14))
	for wx in [-1.5, 1.5]:
		var w := MeshKit.cylinder(0.38, 0.1, win_col, Vector3(wx, 1.75, 1.45), -1.0, 14, win_glow)
		w.rotation.x = PI / 2.0
		n.add_child(w)
		var ring := MeshKit.cylinder(0.45, 0.08, acc.darkened(0.15), Vector3(wx, 1.75, 1.41), -1.0, 14)
		ring.rotation.x = PI / 2.0
		n.add_child(ring)
	# 0단계: 처진 잿빛 해초 깃발 / 2단계부터 해파리 등과 산호 정원
	if s == 0:
		var droop := MeshKit.box(Vector3(0.45, 0.75, 0.04), Color("#7d8a90"), Vector3(2.4, 2.55, 1.2))
		droop.rotation.z = 0.3
		n.add_child(droop)
		n.add_child(MeshKit.box(Vector3(0.08, 3.0, 0.08), Color("#7d8a90"), Vector3(2.7, 1.5, 1.2)))
	if s >= 2:
		for k in 3:
			var jx := -2.4 + 0.45 * float(k)
			var jy := 2.8 + 0.2 * float(k % 2)
			var bell := MeshKit.sphere(0.28, Color(CORALS[(k + 3) % 5]).lightened(0.3), Vector3(jx, jy, 1.9), 0.8, 10)
			bell.scale = Vector3(1.0, 0.7, 1.0)
			n.add_child(bell)
			for j in 3:
				n.add_child(MeshKit.box(Vector3(0.03, 0.5, 0.03), Color("#e0f7fa"), Vector3(jx - 0.12 + 0.12 * float(j), jy - 0.4, 1.9)))
		for px in [1.4, 2.2]:
			var cc := Color(CORALS[int(px) % 5])
			n.add_child(MeshKit.cylinder(0.1, 0.6, cc, Vector3(px, 0.4, 2.1), 0.07, 8))
			n.add_child(MeshKit.sphere(0.2, cc.lightened(0.2), Vector3(px + 0.15, 0.75, 2.1), 0.0, 8))
			n.add_child(MeshKit.sphere(0.16, cc.lightened(0.2), Vector3(px - 0.15, 0.65, 2.15), 0.0, 8))
	# 3단계: 진주 불빛 줄
	if s >= 3:
		for k in 9:
			n.add_child(MeshKit.sphere(0.14, Color("#fff8f0"), Vector3(-2.4 + 0.6 * float(k), 3.0 - 0.14 * absf(sin(float(k) * 0.7)), 2.0), 0.9, 8))
	# 앞마당 길(납작 조개돌)
	n.add_child(MeshKit.box(Vector3(1.6, 0.04, 2.0), Color("#d8ccb0"), Vector3(0, 0.02, 2.7)))
	var out := BlockKit.bake_blocks(n)
	if rn.get_child_count() > 0:
		out.add_child(MeshKit.bake(rn))
	else:
		rn.free()
	return out


func interact_point() -> Vector3:
	return global_transform * Vector3(0, 0, 2.6)


func interact_radius() -> float:
	return 2.6


func interact_info() -> Dictionary:
	return {"kind": "facility", "id": facility_id, "label": "%s 들어가기" % String(facility.get("name", ""))}


func interact() -> void:
	EventBus.open_facility.emit(facility_id)
