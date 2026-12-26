class_name CaveSite
extends Node3D
## U2: 땅속 마을 배움터 건물(PLAN_U §3). 0단계는 돌가루를 덮어써 잿빛이고(꺼진 창·돌무더기), 단계가 오를수록 제 색이 돌아온다.
## 1단계 등불, 2단계 둘레에 자란 수정, 3단계 보석 줄. 누르면 그 배움터 창(FacilityPanel)이 열린다.
## 모양은 새로 만든 건물이다(07_ORIGINALITY_GUIDE). 앞면(+z, 문)이 광장을 보게 돌려 세운다.

var facility: Dictionary = {}
var facility_id := ""
var stage := -1
var _body: Node3D
var _stage_label: Label3D

const STAGE_WORDS := ["돌가루에 덮였어요", "등불이 켜졌어요", "수정이 자랐어요", "보석처럼 반짝여요"]


func setup(f: Dictionary) -> void:
	facility = f
	facility_id = String(f["id"])
	name = "CaveSite_" + facility_id
	var p: Array = f.get("pos", [0, 0])
	position = Vector3(float(p[0]), 0, float(p[1]))
	rotation.y = atan2(-position.x, -position.z)
	add_to_group("interactable")


func _ready() -> void:
	var tag := MeshKit.name_tag(String(facility.get("name", "")), 44, Color.WHITE, Color(String(facility.get("color", "#888888"))).darkened(0.4))
	tag.position = Vector3(0, 7.5, 0)
	add_child(tag)
	_stage_label = MeshKit.name_tag("", 32, Color.WHITE, Color("#2b2b3a"))
	_stage_label.position = Vector3(0, 6.75, 0)
	add_child(_stage_label)
	MeshKit.static_box(self, Vector3(5.4, 3.0, 4.4), Vector3(0, 1.5, -0.5))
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


## 색을 단계에 맞춰 잿빛으로(0단계 돌가루 회색 → 2단계부터 제 색)
static func tint(c: Color, s: int) -> Color:
	return c.lerp(CaveKit.DUST, [0.7, 0.1, 0.0, 0.0][clampi(s, 0, 3)])


static func _round_window(n: Node3D, p: Vector3, r: float, acc: Color, col: Color, glow: float) -> void:
	var ring := MeshKit.cylinder(r * 1.24, 0.08, acc, p, -1.0, 18)
	ring.rotation.x = PI / 2.0
	n.add_child(ring)
	var w := MeshKit.cylinder(r, 0.12, col, p + Vector3(0, 0, 0.02), -1.0, 18, glow)
	w.rotation.x = PI / 2.0
	n.add_child(w)
	n.add_child(MeshKit.box(Vector3(r * 2.0, 0.05, 0.05), acc, p + Vector3(0, 0, 0.1)))
	n.add_child(MeshKit.box(Vector3(0.05, r * 2.0, 0.05), acc, p + Vector3(0, 0, 0.1)))


## 건물 한 채(굽기). stage 0~3에 따라 색·창 불빛·수정·보석 줄이 바뀐다.
static func build_body(fid: String, accent: Color, s: int) -> Node3D:
	var n := Node3D.new()    # 블록으로 굽는 부분
	var rn := Node3D.new()   # 둥근 모양 그대로 굽는 부분
	var wall := tint(Color("#efdcc0"), s)
	var stone := tint(Color("#9c8a98"), s)
	var acc := tint(accent, s)
	var wood := tint(Color("#8a5f3c"), s)
	var win: Color = [Color("#6a6570"), Color("#ffeaa0"), Color("#ffe48a"), Color("#fff4bf")][s]
	var wg: float = [0.0, 0.7, 1.0, 1.3][s]
	var gem_glow: float = [0.0, 0.25, 0.55, 0.9][s]
	rn.add_child(MeshKit.cylinder(3.4, 0.2, stone, Vector3(0, 0.1, -0.3), -1.0, 28))
	for k in 9:
		var a := TAU * float(k) / 9.0 + 0.2
		var q := Vector3(cos(a) * 3.3, 0.05, sin(a) * 3.0 - 0.3)
		if q.z > 1.8 and absf(q.x) < 1.6:
			continue
		CaveKit.rock(rn, q, 0.36, tint(CaveKit.ROCK, s), k % 2 == 0 and s > 0)
	var door_z := 1.62
	match fid:
		"cv_science":
			# 땅속 과학 연구소: 둥근 돌집 위 유리 온실(흙 층과 새싹), 옆에 거르기 깔때기와 비커
			rn.add_child(MeshKit.cylinder(2.35, 2.5, wall, Vector3(0, 1.25, -0.5), 2.2, 28))
			rn.add_child(MeshKit.cylinder(2.5, 0.3, acc, Vector3(0, 2.6, -0.5), -1.0, 28))
			for k in 3:   # 온실 안 흙 층 셋
				rn.add_child(MeshKit.cylinder(1.62 - 0.04 * float(k), 0.32, tint([Color("#8a7a6c"), Color("#c98a5a"), Color("#6f4b33")][k], s), Vector3(0, 2.9 + 0.32 * float(k), -0.5), -1.0, 24))
			for k in 6:
				var a2 := TAU * float(k) / 6.0
				var sp := Vector3(cos(a2) * 0.95, 3.7, -0.5 + sin(a2) * 0.95)
				rn.add_child(MeshKit.cylinder(0.04, 0.5, tint(Color("#5fa653"), s), sp + Vector3(0, 0.2, 0), -1.0, 6))
				for sx in [-1.0, 1.0]:
					var leaf := MeshKit.sphere(0.2, tint(Color("#86cf6e"), s), sp + Vector3(sx * 0.17, 0.46, 0), 0.0, 8)
					leaf.scale = Vector3(1.2, 0.35, 0.7)
					leaf.rotation.z = sx * 0.4
					rn.add_child(leaf)
			for k in 8:   # 온실 살
				for j in 5:
					var a3 := TAU * float(k) / 8.0
					var b0 := PI / 2.0 * float(j) / 5.0
					var b1 := PI / 2.0 * float(j + 1) / 5.0
					var pa := Vector3(cos(a3) * cos(b0) * 1.8, 2.75 + sin(b0) * 2.15, -0.5 + sin(a3) * cos(b0) * 1.8)
					var pb := Vector3(cos(a3) * cos(b1) * 1.8, 2.75 + sin(b1) * 2.15, -0.5 + sin(a3) * cos(b1) * 1.8)
					DinoKit.seg(rn, pa, pb, 0.05, 0.05, acc.lightened(0.35), 6)
			rn.add_child(MeshKit.sphere(0.2, tint(Color("#ffe082"), s), Vector3(0, 4.98, -0.5), wg, 10))
			for sx in [-1.25, 1.25]:
				_round_window(rn, Vector3(sx, 1.55, 1.42), 0.34, acc.darkened(0.2), win, wg)
			# 비커와 거르기 깔때기
			rn.add_child(MeshKit.cylinder(0.34, 0.6, tint(Color("#bfeaf5"), s), Vector3(2.75, 0.5, 1.0), -1.0, 16, 0.2 if s > 0 else 0.0))
			rn.add_child(MeshKit.cylinder(0.31, 0.3, tint(Color("#5fd0e6"), s), Vector3(2.75, 0.36, 1.0), -1.0, 16, 0.3 if s > 0 else 0.0))
			rn.add_child(MeshKit.cylinder(0.06, 0.5, acc, Vector3(2.75, 1.2, 1.0), 0.4, 16))
			rn.add_child(MeshKit.cylinder(0.05, 1.5, wood, Vector3(3.2, 0.85, 1.0), -1.0, 8))
			DinoKit.seg(rn, Vector3(3.2, 1.35, 1.0), Vector3(2.85, 1.35, 1.0), 0.04, 0.04, wood, 6)
		"cv_math":
			# 수정 수학 공방: 여섯모 탑에 커다란 수정 지붕, 옆은 자릿값 블록(낱개·열 묶음·백 묶음)
			rn.add_child(MeshKit.cylinder(2.2, 2.6, wall, Vector3(0, 1.3, -0.5), 2.05, 6))
			rn.add_child(MeshKit.cylinder(2.45, 0.28, acc.darkened(0.1), Vector3(0, 2.7, -0.5), -1.0, 6))
			CaveKit.crystal(rn, Vector3(0, 2.7, -0.5), Vector3.UP, 3.3, 1.05, acc.lightened(0.12), gem_glow)
			for k in 6:
				var a4 := TAU * (float(k) + 0.5) / 6.0
				CaveKit.crystal(rn, Vector3(cos(a4) * 1.35, 2.7, -0.5 + sin(a4) * 1.35), Vector3(cos(a4) * 0.4, 1, sin(a4) * 0.4), 1.5, 0.36, acc.lightened(0.28 if k % 2 == 0 else 0.0), gem_glow)
			for sx in [-1.2, 1.2]:
				_round_window(rn, Vector3(sx, 1.55, 1.24), 0.32, acc.darkened(0.25), win, wg)
			for i in 10:   # 백 묶음 판
				for j in 5:
					n.add_child(MeshKit.box(Vector3(0.17, 0.17, 0.17), tint(CaveKit.GEMS[0], s), Vector3(-3.35 + 0.18 * float(j), 0.3 + 0.18 * float(i), 1.0)))
			for i in 10:   # 열 묶음 막대
				n.add_child(MeshKit.box(Vector3(0.17, 0.17, 0.17), tint(CaveKit.GEMS[2], s), Vector3(2.7, 0.3 + 0.18 * float(i), 1.0)))
			for i in 3:
				n.add_child(MeshKit.box(Vector3(0.17, 0.17, 0.17), tint(CaveKit.GEMS[3], s), Vector3(3.0 + 0.24 * float(i), 0.3, 1.1)))
		"cv_society":
			# 땅굴 생활 박물관: 잘린 언덕 속에 방 여섯이 보이는 커다란 굴집
			var mound := MeshKit.sphere(3.0, tint(Color("#a5836a"), s), Vector3(0, 0.0, -0.9), 0.0, 26)
			mound.scale = Vector3(1.05, 1.5, 0.82)
			rn.add_child(mound)
			var moss := MeshKit.sphere(2.95, tint(Color("#86ab6c"), s), Vector3(0, 0.5, -1.05), 0.0, 26)
			moss.scale = Vector3(1.02, 1.42, 0.78)
			rn.add_child(moss)
			var fw := MeshKit.cylinder(2.2, 2.0, wall, Vector3(0, 1.75, 0.3), -1.0, 30)
			fw.rotation.x = PI / 2.0
			rn.add_child(fw)
			n.add_child(MeshKit.box(Vector3(4.0, 1.5, 2.0), wall, Vector3(0, 0.75, 0.3)))
			var rooms := [Vector3(-1.35, 1.5, 1.32), Vector3(1.35, 1.5, 1.32), Vector3(-0.85, 2.65, 1.32), Vector3(0.85, 2.65, 1.32), Vector3(0, 3.35, 1.32)]
			for k in rooms.size():
				_round_window(rn, rooms[k], 0.38 if k < 4 else 0.3, acc.darkened(0.15), win, wg)
			rn.add_child(MeshKit.cylinder(0.24, 0.8, wood, Vector3(-1.4, 4.25, -0.9), 0.2, 10))
			rn.add_child(MeshKit.cylinder(0.31, 0.14, wood.darkened(0.2), Vector3(-1.4, 4.68, -0.9), -1.0, 10))
			for k in 3:   # 지붕 위 여러 가지 집 모형(기와집·아파트·단독 주택)
				var hp := Vector3(-0.35 + 0.95 * float(k), [4.62, 4.5, 4.05][k], -0.75)
				var hh: float = [0.36, 0.95, 0.46][k]
				n.add_child(MeshKit.box(Vector3(0.58, hh, 0.5), tint([Color("#fff4dc"), Color("#cfe3f5"), Color("#ffe0b2")][k], s), hp + Vector3(0, hh * 0.5, 0)))
				if k != 1:
					n.add_child(MeshKit.prism(Vector3(0.84 if k == 0 else 0.7, 0.3, 0.72), tint([Color("#4c5a73"), Color("#888"), Color("#e57373")][k], s), hp + Vector3(0, hh + 0.14, 0)))
				else:
					for j in 3:
						n.add_child(MeshKit.box(Vector3(0.4, 0.1, 0.05), tint(Color("#5c7fb8"), s), hp + Vector3(0, 0.2 + 0.27 * float(j), 0.27)))
		_:
			# 메아리 이야기관: 커다란 버섯 집 + 소리가 퍼지는 나팔 둘 + 앞 펼친 책
			rn.add_child(MeshKit.cylinder(1.75, 2.7, wall, Vector3(0, 1.35, -0.4), 1.4, 26))
			var cap := MeshKit.sphere(2.9, acc, Vector3(0, 2.75, -0.4), gem_glow * 0.25, 30)
			cap.scale = Vector3(1.0, 0.68, 0.96)
			rn.add_child(cap)
			rn.add_child(MeshKit.cylinder(2.72, 0.14, acc.lightened(0.5), Vector3(0, 2.62, -0.4), -1.0, 30, gem_glow * 0.4))
			for k in 9:
				var a5 := TAU * float(k) / 9.0
				var e := 0.55 + 0.35 * float(k % 2)
				var dp := Vector3(cos(a5) * cos(e) * 2.9, 2.75 + sin(e) * 2.9 * 0.68, -0.4 + sin(a5) * cos(e) * 2.78)
				var dot := MeshKit.sphere(0.34, tint(Color("#fffaf0"), s), dp, gem_glow * 0.4, 12)
				dot.scale = Vector3(1.0, 0.45, 1.0)
				rn.add_child(dot)
			rn.add_child(MeshKit.sphere(0.42, tint(Color("#fffaf0"), s), Vector3(0, 4.62, -0.4), gem_glow * 0.4, 12))
			for sx in [-0.98, 0.98]:
				_round_window(rn, Vector3(sx, 1.72, 1.12), 0.3, acc.darkened(0.2), win, wg)
			door_z = 1.42
			for sx in [-1.0, 1.0]:   # 나팔과 소리 물결 고리
				DinoKit.seg(rn, Vector3(sx * 1.9, 0.9, 0.9), Vector3(sx * 2.5, 1.3, 1.35), 0.1, 0.42, tint(Color("#f6c445"), s), 16)
				DinoKit.seg(rn, Vector3(sx * 1.9, 0.0, 0.85), Vector3(sx * 1.95, 0.95, 0.9), 0.07, 0.07, wood, 8)
				if s > 0:
					for k in 2:
						var ring := MeshKit.torus(0.42 + 0.2 * float(k), 0.48 + 0.2 * float(k), Color("#ffe9a0"), Vector3(sx * (2.75 + 0.3 * float(k)), 1.47 + 0.2 * float(k), 1.54 + 0.22 * float(k)), 0.7)
						ring.transform.basis = Basis(Quaternion(Vector3.UP, Vector3(sx * 0.6, 0.4, 0.45).normalized()))
						rn.add_child(ring)
			for sx in [-1.0, 1.0]:   # 펼친 책
				var pg := MeshKit.box(Vector3(0.6, 0.07, 0.8), tint(Color("#ffffff"), s), Vector3(sx * 0.32 + 1.55, 0.86, 2.2))
				pg.rotation.z = sx * -0.25
				n.add_child(pg)
			n.add_child(MeshKit.box(Vector3(0.16, 0.76, 0.16), wood, Vector3(1.55, 0.4, 2.2)))
	# 동그란 문
	var fr := MeshKit.torus(0.76, 0.96, acc.darkened(0.3), Vector3(0, 0.92, door_z))
	fr.rotation.x = PI / 2.0
	rn.add_child(fr)
	var dr := MeshKit.cylinder(0.8, 0.14, wood, Vector3(0, 0.92, door_z), -1.0, 24)
	dr.rotation.x = PI / 2.0
	rn.add_child(dr)
	for dx in [-0.36, 0.0, 0.36]:
		n.add_child(MeshKit.box(Vector3(0.04, 1.3 if dx == 0.0 else 1.1, 0.04), wood.darkened(0.25), Vector3(dx, 0.92, door_z + 0.08)))
	rn.add_child(MeshKit.sphere(0.09, tint(Color("#ffd54f"), s), Vector3(0.5, 0.92, door_z + 0.12), 0.3 if s > 0 else 0.0, 8))
	# 앞마당 길(납작 돌)
	for k in 3:
		rn.add_child(MeshKit.cylinder(0.62 - 0.06 * float(k), 0.07, tint(Color("#cdbdc4"), s), Vector3(0.18 * float(k % 2 * 2 - 1), 0.14 - 0.03 * float(k), 2.35 + 0.95 * float(k)), -1.0, 14))
	# 문 양옆 등불
	for sx in [-1.0, 1.0]:
		CaveKit.lantern(rn, Vector3(sx * 1.2, 0.62 if fid == "cv_story" else 0.5, door_z + 0.75), 1.15, s > 0)
	if s == 0:   # 돌가루와 굴러떨어진 돌
		for k in 6:
			CaveKit.rock(rn, Vector3(-2.3 + 0.9 * float(k), 0.0, 2.1 + 0.4 * float(k % 2)), 0.26 + 0.1 * float(k % 3), Color("#9a929c"))
	if s >= 2:   # 둘레에 자란 수정
		for k in 4:
			var a6: float = [0.5, 2.64, 3.7, 5.7][k]
			CaveKit.crystals(rn, Vector3(cos(a6) * 3.15, 0.1, -0.4 + sin(a6) * 2.6), 0.75, CaveKit.GEMS[k], 0.5, k + 20)
	if s >= 3:   # 처마 보석 줄
		for k in 11:
			var u := lerpf(-1.0, 1.0, float(k) / 10.0)
			var gp := Vector3(u * 2.4, 2.42 - 0.3 * (1.0 - u * u) + 0.35, 1.75 - 0.75 * u * u)
			rn.add_child(MeshKit.cylinder(0.11, 0.14, CaveKit.GEMS[k % 5], gp, 0.02, 6, 1.0))
			var bot := MeshKit.cylinder(0.02, 0.16, CaveKit.GEMS[k % 5], gp - Vector3(0, 0.15, 0), 0.11, 6, 1.0)
			rn.add_child(bot)
	var out := BlockKit.bake_blocks(n)
	out.add_child(CaveKit.bake(rn))
	return out


func interact_point() -> Vector3:
	return global_transform * Vector3(0, 0, 2.7)


func interact_radius() -> float:
	return 2.6


func interact_info() -> Dictionary:
	return {"kind": "facility", "id": facility_id, "label": "%s 들어가기" % String(facility.get("name", ""))}


func interact() -> void:
	EventBus.open_facility.emit(facility_id)
