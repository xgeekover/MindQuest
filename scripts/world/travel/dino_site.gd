class_name DinoSite
extends Node3D
## J2: 쥐라기 마을 배움터 건물(PLAN_J §3). 0단계는 화산재를 덮어써 잿빛이고(꺼진 창·처진 잎 깃발),
## 단계가 오를수록 제 색이 돌아오고 창에 불이 켜진다. 2단계부터 덩굴 등불·양치식물 화분, 3단계는 알 모양 등 줄.
## 누르면 그 배움터 창(FacilityPanel)이 열린다. 모양은 새로 만든 블록 건물이다(07_ORIGINALITY_GUIDE).
## 건물은 돌 받침 위에 서고, 앞면(+z, 문)이 광장을 보게 돌려 세운다.

var facility: Dictionary = {}
var facility_id := ""
var stage := -1
var _body: Node3D
var _stage_label: Label3D

const STAGE_WORDS := ["화산재에 덮였어요", "새싹이 돋았어요", "덩굴 등불이 켜졌어요", "알처럼 반짝여요"]
const BULBS := ["#ffd54f", "#ff8a65", "#aed581", "#4fc3f7", "#ba68c8"]


func setup(f: Dictionary) -> void:
	facility = f
	facility_id = String(f["id"])
	name = "DinoSite_" + facility_id
	var p: Array = f.get("pos", [0, 0])
	position = Vector3(float(p[0]), 0, float(p[1]))
	rotation.y = atan2(-position.x, -position.z)
	add_to_group("interactable")


func _ready() -> void:
	var tag := MeshKit.name_tag(String(facility.get("name", "")), 44, Color.WHITE, Color(String(facility.get("color", "#888888"))).darkened(0.35))
	tag.position = Vector3(0, 7.3, 0)
	add_child(tag)
	_stage_label = MeshKit.name_tag("", 32, Color.WHITE, Color("#2b2b3a"))
	_stage_label.position = Vector3(0, 6.55, 0)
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


## 색을 단계에 맞춰 잿빛으로(0단계 화산재 회색 → 3단계 제 색)
static func tint(c: Color, s: int) -> Color:
	return c.lerp(Color("#8c8681"), [0.72, 0.12, 0.0, 0.0][clampi(s, 0, 3)])


## 뼈 하나(가운데 막대 + 양 끝 둥근 마디 둘씩). 화석 연구소 지붕·축제 화석 모형이 쓴다.
static func bone(n: Node3D, a: Vector3, b: Vector3, r: float, col: Color) -> void:
	DinoKit.seg(n, a, b, r, r, col, 8)
	var side := (b - a).cross(Vector3.UP).normalized() * r * 0.9
	if side.length() < 0.01:
		side = Vector3(r * 0.9, 0, 0)
	for e in [a, b]:
		n.add_child(MeshKit.sphere(r * 1.25, col, e + side, 0.0, 8))
		n.add_child(MeshKit.sphere(r * 1.25, col, e - side, 0.0, 8))


## 건물 한 채(굽기). stage 0~3에 따라 색·창 불빛·덩굴 등·알 등 줄이 바뀐다.
static func build_body(fid: String, accent: Color, s: int) -> Node3D:
	var n := Node3D.new()
	var rn := Node3D.new()   # 둥근 모양 그대로 굽는 부분(돔·알 지붕·뼈)
	var wall := tint(Color("#efe3cc"), s)
	var stone := tint(Color("#b8a88f"), s)
	var acc := tint(accent, s)
	var win_col: Color = [Color("#6a6560"), Color("#fff0a8"), Color("#ffe98a"), Color("#fff6c2")][s]
	var win_glow: float = [0.0, 0.6, 1.0, 1.3][s]
	# 돌 받침과 둘레 돌·이끼(모든 건물 공통)
	n.add_child(MeshKit.cylinder(3.3, 0.18, stone, Vector3(0, 0.09, -0.3), -1.0, 24))
	for k in 9:
		var a := TAU * float(k) / 9.0
		var pb := MeshKit.sphere(0.34, tint(Color("#8f8576"), s).lerp(tint(Color("#6f9a4c"), s), float(k % 2)), Vector3(cos(a) * 3.2, 0.12, sin(a) * 2.9 - 0.3), 0.0, 8)
		pb.scale = Vector3(1.3, 0.55, 1.0)
		n.add_child(pb)
	match fid:
		"jr_science":
			# 화석 연구소: 돌벽 건물 위에 커다란 갈비뼈 아치와 등뼈, 옆에 돋보기
			n.add_child(MeshKit.box(Vector3(4.6, 2.6, 3.4), wall, Vector3(0, 1.3, -0.4)))
			n.add_child(MeshKit.box(Vector3(4.9, 0.3, 3.7), acc, Vector3(0, 2.7, -0.4)))
			var bc := tint(Color("#f6ecd6"), s)
			for k in 5:   # 갈비뼈 아치(반원)
				var z := -1.6 + 0.6 * float(k)
				var r := 1.6 - 0.12 * absf(float(k) - 2.0)
				for j in 7:
					var am := PI * float(j) / 6.0
					var am2 := PI * float(j + 1) / 6.0
					if j == 6:
						continue
					DinoKit.seg(rn, Vector3(cos(am) * r, 2.85 + sin(am) * r * 0.85, z), Vector3(cos(am2) * r, 2.85 + sin(am2) * r * 0.85, z), 0.1, 0.1, bc, 6)
			bone(rn, Vector3(0, 4.25, -2.2), Vector3(0, 4.25, 1.2), 0.14, bc)   # 등뼈
			var lens := MeshKit.torus(0.45, 0.6, acc.darkened(0.15), Vector3(2.9, 1.9, 1.0))
			lens.rotation.x = PI / 2.0
			rn.add_child(lens)
			rn.add_child(MeshKit.cylinder(0.42, 0.05, tint(Color("#bfefff"), s), Vector3(2.9, 1.9, 1.0), -1.0, 16, 0.2 if s > 0 else 0.0))
			DinoKit.seg(rn, Vector3(2.9, 1.35, 1.0), Vector3(2.7, 0.2, 1.1), 0.09, 0.09, acc.darkened(0.2), 8)
		"jr_math":
			# 발자국 수학관: 육각 탑 둘(높이가 다른 수 막대처럼) + 앞마당 큰 발자국 돌 셋
			var hs := [2.6, 3.6]
			for i in 2:
				var x := -1.1 + 2.2 * float(i)
				var h: float = hs[i]
				n.add_child(MeshKit.cylinder(1.25, h, wall if i == 0 else acc.lightened(0.25), Vector3(x, h * 0.5, -0.5), 1.15, 6))
				n.add_child(MeshKit.cylinder(1.4, 0.24, acc, Vector3(x, h + 0.12, -0.5), -1.0, 6))
				for k in int(h / 0.9):   # 층마다 셈 구슬 띠
					n.add_child(MeshKit.cylinder(1.27, 0.08, acc.darkened(0.12), Vector3(x, 0.8 + 0.9 * float(k), -0.5), -1.0, 6))
			n.add_child(MeshKit.box(Vector3(1.2, 1.4, 1.0), wall, Vector3(0, 0.7, 0.4)))
			for k in 3:   # 공룡 발자국 돌(발가락 셋)
				var fp := Vector3(-0.9 + 0.9 * float(k), 0.05, 2.5 + 0.35 * float(k % 2))
				var pad := MeshKit.sphere(0.32, tint(Color("#9b8f7d"), s), fp, 0.0, 10)
				pad.scale = Vector3(1.0, 0.15, 1.1)
				rn.add_child(pad)
				for t in 3:
					var ta := -0.5 + 0.5 * float(t)
					var toe := MeshKit.sphere(0.13, tint(Color("#9b8f7d"), s), fp + Vector3(sin(ta) * 0.42, 0, cos(ta) * 0.42), 0.0, 8)
					toe.scale = Vector3(0.8, 0.2, 1.6)
					toe.rotation.y = ta
					rn.add_child(toe)
		"jr_history":
			# 시간 여행 박물관: 기둥 넷 + 둥근 돔 + 앞 큰 시계판
			n.add_child(MeshKit.box(Vector3(4.8, 2.4, 3.4), wall, Vector3(0, 1.2, -0.5)))
			for x in [-1.9, -0.65, 0.65, 1.9]:
				n.add_child(MeshKit.cylinder(0.22, 2.4, tint(Color("#ffffff"), s), Vector3(x, 1.2, 1.35), -1.0, 10))
			n.add_child(MeshKit.box(Vector3(5.0, 0.35, 1.1), acc, Vector3(0, 2.55, 1.05)))
			var dome := MeshKit.sphere(1.9, acc.lightened(0.15), Vector3(0, 2.6, -0.5), 0.0, 22)
			dome.scale = Vector3(1.0, 0.75, 0.9)
			rn.add_child(dome)
			var face := MeshKit.cylinder(0.75, 0.12, tint(Color("#fff4dc"), s), Vector3(0, 3.45, 1.0), -1.0, 22, 0.15 if s > 0 else 0.0)
			face.rotation.x = PI / 2.0
			rn.add_child(face)
			var rim := MeshKit.torus(0.72, 0.86, tint(TimeMachineKit.BRASS, s), Vector3(0, 3.45, 1.02))
			rim.rotation.x = PI / 2.0
			rn.add_child(rim)
			for k in 12:
				var a3 := TAU * float(k) / 12.0
				n.add_child(MeshKit.box(Vector3(0.06, 0.13, 0.05), Color("#3e2723"), Vector3(sin(a3) * 0.6, 3.45 + cos(a3) * 0.6, 1.1)))
			n.add_child(MeshKit.box(Vector3(0.07, 0.42, 0.05), Color("#2b2b3a"), Vector3(0, 3.62, 1.12)))
			var mh := MeshKit.box(Vector3(0.07, 0.32, 0.05), Color("#2b2b3a"), Vector3(0.12, 3.4, 1.12))
			mh.rotation.z = -1.0
			n.add_child(mh)
		_:
			# 알 둥지 이야기관: 커다란 알 모양 집(윗부분이 톡 깨진 지붕) + 둥지 테두리 + 앞 펼친 책
			var shell := MeshKit.sphere(2.1, tint(Color("#fdf3dc"), s), Vector3(0, 2.1, -0.5), 0.0, 22)
			shell.scale = Vector3(1.0, 1.15, 0.95)
			rn.add_child(shell)
			for k in 6:
				var a4 := TAU * float(k) / 6.0 + 0.3
				var sp := MeshKit.sphere(0.36, acc, Vector3(cos(a4) * 1.9, 2.0 + 0.7 * float(k % 2), -0.5 + sin(a4) * 1.75), 0.0, 10)
				sp.scale = Vector3(1.0, 0.75, 0.3)
				sp.rotation.y = -a4 + PI / 2.0
				rn.add_child(sp)
			for k in 8:   # 깨진 윗부분 톱니(지붕)
				var a5 := TAU * float(k) / 8.0
				rn.add_child(MeshKit.cone(0.38, 0.6, tint(Color("#fdf3dc"), s), Vector3(cos(a5) * 1.15, 4.15, -0.5 + sin(a5) * 1.05), 8))
			for k in 16:   # 둥지 테두리
				var a6 := TAU * float(k) / 16.0
				var st := MeshKit.box(Vector3(0.22, 0.24, 1.3), tint(Color("#8d6e4f"), s), Vector3(cos(a6) * 2.3, 0.35, -0.5 + sin(a6) * 2.1))
				st.rotation.y = -a6 + 0.5
				n.add_child(st)
			for sx in [-1.0, 1.0]:   # 펼친 책
				var pg := MeshKit.box(Vector3(0.55, 0.06, 0.75), tint(Color("#ffffff"), s), Vector3(sx * 0.3, 1.25, 1.75))
				pg.rotation.z = sx * -0.25
				n.add_child(pg)
			n.add_child(MeshKit.box(Vector3(0.14, 1.1, 0.14), tint(Color("#8d6e4f"), s), Vector3(0, 0.6, 1.75)))
	# 문과 둥근 창
	var door := Color("#7a5a44").lerp(Color("#8c8681"), 0.6 if s == 0 else 0.0)
	n.add_child(MeshKit.box(Vector3(1.1, 1.8, 0.14), door, Vector3(0, 0.9, 1.55)))
	n.add_child(MeshKit.cylinder(0.55, 0.14, door, Vector3(0, 1.8, 1.55), -1.0, 14))
	for wx in [-1.5, 1.5]:
		var w := MeshKit.cylinder(0.38, 0.1, win_col, Vector3(wx, 1.75, 1.45), -1.0, 14, win_glow)
		w.rotation.x = PI / 2.0
		n.add_child(w)
		var ring := MeshKit.cylinder(0.45, 0.08, acc.darkened(0.15), Vector3(wx, 1.75, 1.41), -1.0, 14)
		ring.rotation.x = PI / 2.0
		n.add_child(ring)
	# 0단계: 처진 잿빛 잎 깃발·화산재 더미 / 2단계부터 덩굴 등불과 양치식물 화분
	if s == 0:
		var droop := MeshKit.box(Vector3(0.45, 0.75, 0.04), Color("#8c8681"), Vector3(2.4, 2.55, 1.2))
		droop.rotation.z = 0.3
		n.add_child(droop)
		n.add_child(MeshKit.box(Vector3(0.08, 3.0, 0.08), Color("#8c8681"), Vector3(2.7, 1.5, 1.2)))
		for k in 3:
			var ash := MeshKit.sphere(0.5, Color("#9a9590"), Vector3(-2.2 + 0.6 * float(k), 0.12, 2.0), 0.0, 8)
			ash.scale = Vector3(1.3, 0.35, 1.0)
			n.add_child(ash)
	if s >= 2:
		for k in 5:   # 덩굴 줄에 매단 등불
			var bx := -2.0 + 1.0 * float(k)
			var by := 2.95 - 0.18 * sin(float(k) / 4.0 * PI)
			n.add_child(MeshKit.sphere(0.18, Color(BULBS[k % BULBS.size()]), Vector3(bx, by, 1.85), 0.9, 8))
		n.add_child(MeshKit.box(Vector3(4.2, 0.05, 0.05), Color("#5f8f3e"), Vector3(0, 3.05, 1.85)))
		for px in [1.5, 2.3]:
			n.add_child(MeshKit.cylinder(0.3, 0.4, Color("#c0703e"), Vector3(px, 0.2, 2.1), 0.24, 10))
			DinoFlora.fern(n, Vector3(px, 0.3, 2.1), 0.45, px)
	# 3단계: 알 모양 등 줄
	if s >= 3:
		for k in 9:
			var eg := MeshKit.sphere(0.13, Color("#fff8e6"), Vector3(-2.4 + 0.6 * float(k), 3.25 - 0.14 * absf(sin(float(k) * 0.7)), 2.0), 0.9, 8)
			eg.scale = Vector3(0.85, 1.15, 0.85)
			n.add_child(eg)
	# 앞마당 길(납작 돌)
	n.add_child(MeshKit.box(Vector3(1.6, 0.04, 2.0), tint(Color("#cdbb9a"), s), Vector3(0, 0.02, 2.7)))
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
