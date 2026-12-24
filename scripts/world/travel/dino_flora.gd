class_name DinoFlora
extends RefCounted
## J2 쥐라기 숲 식물·화산 모형(PLAN_J §3). 쥐라기에는 꽃이 피는 식물과 풀이 아직 거의 없었으므로
## 양치식물·나무고사리·소철·은행나무·침엽수(아라우카리아 닮은 키 큰 나무)와 이끼로만 숲을 꾸민다(꽃·잔디 없음).
## 3.12.1: 시간의 문 너머 백악기 들판에만 꽃 피는 나무(magnolia)와 꽃덤불(flower_bush)이 있다(꽃 피는 식물은 백악기에 나타났다).
## 모두 n(굽기 전 Node3D)에 도형을 더하는 함수다. 바닥이 y=0. 외부 파일 없이 코드로 만든 새 모양이다.

const FERN := Color("#5f9f4a")
const FERN_LIGHT := Color("#8cc463")
const BARK := Color("#7a5a3e")
const CYCAD := Color("#4f8a43")
const GINKGO := Color("#c7d65a")
const CONIFER := Color("#3f7a4f")


## 3.12.4 키 큰 나무(나무고사리·은행나무·침엽수·꽃나무) 거르개와 기록.
## tall_filter가 있으면 false인 자리에는 심지 않는다. 심은 나무는 tall_log에 [자리, 꼭대기 높이, 잎 반지름]으로 남는다.
static var tall_filter: Callable = Callable()
static var tall_log: Array = []


static func _tall_ok(p: Vector3, top: float, crown: float) -> bool:
	if tall_filter.is_valid() and not bool(tall_filter.call(p)):
		return false
	tall_log.append([p, top, crown])
	return true


## 양치식물 한 포기: 바닥에서 비스듬히 퍼지는 잎줄기 여섯(잎줄기마다 작은 잎 조각)
static func fern(n: Node3D, p: Vector3, sc: float, turn: float) -> void:
	for k in 6:
		var a := turn + TAU * float(k) / 6.0
		var d := Vector3(sin(a), 0, cos(a))
		var col := FERN.lerp(FERN_LIGHT, float(k % 3) / 2.0)
		var frond := MeshKit.box(Vector3(0.16, 0.04, 1.1) * sc, col, p + d * 0.5 * sc + Vector3(0, 0.38 * sc, 0))
		frond.rotation.y = a
		frond.rotation.x = -0.55
		n.add_child(frond)
		for j in 3:
			var leaf := MeshKit.box(Vector3(0.5 - 0.12 * float(j), 0.03, 0.14) * sc, col.lightened(0.08), p + d * (0.3 + 0.28 * float(j)) * sc + Vector3(0, (0.22 + 0.17 * float(j)) * sc, 0))
			leaf.rotation.y = a
			leaf.rotation.x = -0.55
			n.add_child(leaf)


## 나무고사리: 털 많은 줄기 위에 둥글게 처진 큰 잎
static func tree_fern(n: Node3D, p: Vector3, sc: float) -> void:
	var h := 2.6 * sc
	if not _tall_ok(p, h + 0.3 * sc, 1.5 * sc):
		return
	n.add_child(MeshKit.cylinder(0.2 * sc, h, BARK.darkened(0.1), p + Vector3(0, h * 0.5, 0), 0.16 * sc, 8))
	for k in 7:
		var a := TAU * float(k) / 7.0
		var d := Vector3(sin(a), 0, cos(a))
		var fr := MeshKit.box(Vector3(0.28, 0.05, 1.5) * sc, FERN.lerp(FERN_LIGHT, float(k % 2) * 0.6), p + Vector3(0, h, 0) + d * 0.65 * sc + Vector3(0, -0.15 * sc, 0))
		fr.rotation.y = a
		fr.rotation.x = 0.35
		n.add_child(fr)


## 소철: 짧고 굵은 비늘 줄기 + 위로 퍼지는 뻣뻣한 잎
static func cycad(n: Node3D, p: Vector3, sc: float) -> void:
	var h := 1.0 * sc
	for k in 3:
		n.add_child(MeshKit.cylinder((0.36 - 0.05 * float(k)) * sc, h / 3.0, BARK.lerp(Color("#9b7b52"), float(k % 2)), p + Vector3(0, h / 6.0 + h / 3.0 * float(k), 0), (0.31 - 0.05 * float(k)) * sc, 10))
	for k in 8:
		var a := TAU * float(k) / 8.0 + 0.2
		var d := Vector3(sin(a), 0, cos(a))
		var lf := MeshKit.box(Vector3(0.18, 0.05, 1.2) * sc, CYCAD.lerp(FERN_LIGHT, float(k % 2) * 0.35), p + Vector3(0, h + 0.2 * sc, 0) + d * 0.5 * sc)
		lf.rotation.y = a
		lf.rotation.x = -0.6
		n.add_child(lf)
	n.add_child(MeshKit.sphere(0.2 * sc, Color("#d8a845"), p + Vector3(0, h + 0.15 * sc, 0), 0.0, 8))


## 은행나무: 곧은 줄기와 연둣빛 부채 잎 덩어리
static func ginkgo(n: Node3D, p: Vector3, sc: float) -> void:
	var h := 3.2 * sc
	if not _tall_ok(p, h + 0.3 + 0.85 * sc, 1.6 * sc):
		return
	n.add_child(MeshKit.cylinder(0.22 * sc, h, BARK, p + Vector3(0, h * 0.5, 0), 0.15 * sc, 8))
	for q in [Vector3(0, h + 0.3, 0), Vector3(0.7, h - 0.3, 0.2), Vector3(-0.65, h - 0.2, -0.2), Vector3(0.1, h - 0.6, 0.65)]:
		n.add_child(MeshKit.sphere(0.85 * sc, GINKGO.lerp(Color("#a8c64a"), absf(q.x) * 0.5), p + q * Vector3(sc, 1.0, sc), 0.0, 10))


## 침엽수(아라우카리아처럼 키 큰 나무): 곧은 줄기 위쪽에 층층이 짧은 가지 덩어리
static func conifer(n: Node3D, p: Vector3, sc: float) -> void:
	var h := 5.0 * sc
	if not _tall_ok(p, h + 0.75 * sc, 1.3 * sc):
		return
	n.add_child(MeshKit.cylinder(0.22 * sc, h, BARK.darkened(0.05), p + Vector3(0, h * 0.5, 0), 0.12 * sc, 8))
	for k in 4:
		var y := h * (0.55 + 0.13 * float(k))
		var r := (1.3 - 0.25 * float(k)) * sc
		var tier := MeshKit.sphere(r, CONIFER.lerp(Color("#5a9a5e"), float(k) * 0.2), p + Vector3(0, y, 0), 0.0, 10)
		tier.scale = Vector3(1.0, 0.45, 1.0)
		n.add_child(tier)
	n.add_child(MeshKit.cone(0.5 * sc, 0.9 * sc, CONIFER.lightened(0.1), p + Vector3(0, h + 0.3 * sc, 0), 8))


## 3.12.2 속새 무리: 마디진 가는 초록 줄기가 곧게 솟는다(쥐라기 숲 아래쪽에 흔했던 식물, 풀이 아니다)
static func horsetail(n: Node3D, p: Vector3, sc: float, seed_f: float) -> void:
	for k in 7:
		var a := seed_f + TAU * float(k) / 7.0
		var r := (0.15 + 0.25 * float(k % 3)) * sc
		var h := (0.9 + 0.35 * float((k * 5) % 4)) * sc
		var q := p + Vector3(sin(a) * r, 0, cos(a) * r)
		n.add_child(MeshKit.cylinder(0.05 * sc, h, Color("#6f9a3f").lerp(Color("#8db352"), float(k % 2)), q + Vector3(0, h * 0.5, 0), 0.035 * sc, 6))
		for j in 3:
			n.add_child(MeshKit.cylinder(0.065 * sc, 0.04 * sc, Color("#3f5a2a"), q + Vector3(0, h * (0.3 + 0.25 * float(j)), 0), -1.0, 6))
		n.add_child(MeshKit.cone(0.06 * sc, 0.16 * sc, Color("#a08a4e"), q + Vector3(0, h + 0.08 * sc, 0), 6))


## 3.12.2 쓰러진 통나무: 이끼 낀 줄기와 버섯 같은 혹, 끝에 나이테
static func fallen_log(n: Node3D, p: Vector3, sc: float, turn: float) -> void:
	var lg := MeshKit.cylinder(0.32 * sc, 3.0 * sc, BARK.darkened(0.12), p + Vector3(0, 0.3 * sc, 0), 0.28 * sc, 10)
	lg.rotation = Vector3(0, turn, PI / 2.0)
	n.add_child(lg)
	var d := Vector3(cos(turn), 0, -sin(turn))
	for k in 3:
		var m := MeshKit.sphere(0.3 * sc, Color("#6f9a46"), p + d * (-0.9 + 0.9 * float(k)) * sc + Vector3(0, 0.55 * sc, 0), 0.0, 8)
		m.scale = Vector3(1.3, 0.45, 1.0)
		n.add_child(m)
	n.add_child(MeshKit.sphere(0.26 * sc, Color("#cdb48a"), p + d * 1.5 * sc + Vector3(0, 0.3 * sc, 0), 0.0, 8))


## 3.12.2 이끼 둔덕: 낮고 둥근 초록 언덕(빈 땅을 숲 바닥처럼)
static func moss_mound(n: Node3D, p: Vector3, sc: float) -> void:
	var m := MeshKit.sphere(0.9 * sc, Color("#6a9443").lerp(Color("#88ad55"), fposmod(p.x * 0.37, 1.0)), p + Vector3(0, -0.15 * sc, 0), 0.0, 10)
	m.scale = Vector3(1.4, 0.5, 1.2)
	n.add_child(m)


## 3.12.3 땅 얼룩: 아주 얇은 둥근 판(이끼·낙엽·맨흙). 넓은 숲 바닥이 한 빛깔로 비어 보이지 않게.
static func floor_patch(n: Node3D, p: Vector3, radius: float, col: Color) -> void:
	var d := MeshKit.cylinder(radius, 0.03, col, p + Vector3(0, 0.015, 0), -1.0, 10)
	d.scale = Vector3(1.0, 1.0, 0.7 + 0.5 * fposmod(p.x * 0.31 + p.z * 0.17, 1.0))
	d.rotation.y = p.x * 0.7
	n.add_child(d)


## 3.12.3 낮은 꽃 무리(백악기 들판 전용): 작은 잎 덩이 위에 꽃잎 조각 몇 개
static func flower_patch(n: Node3D, p: Vector3, sc: float, petal: Color) -> void:
	var g := MeshKit.box(Vector3(0.9, 0.18, 0.7) * sc, Color("#5f9a46"), p + Vector3(0, 0.09 * sc, 0))
	g.rotation.y = p.z * 0.9
	n.add_child(g)
	for k in 5:
		var a := float(k) * 1.37 + p.x
		var q := p + Vector3(sin(a) * 0.32, 0.22, cos(a) * 0.26) * sc
		n.add_child(MeshKit.box(Vector3(0.14, 0.08, 0.14) * sc, petal.lerp(Color.WHITE, 0.25 * float(k % 2)), q))


## 3.12.1 목련을 닮은 꽃 피는 나무(백악기 들판): 짧은 줄기 위 둥근 잎 덩어리 셋, 그 위에 분홍 또는 흰 꽃송이
static func magnolia(n: Node3D, p: Vector3, sc: float, pink: bool) -> void:
	var h := 2.6 * sc
	if not _tall_ok(p, h + 0.4 + 0.95 * sc, 1.7 * sc):
		return
	var petal := Color("#f6a6c1") if pink else Color("#fbf3e4")
	n.add_child(MeshKit.cylinder(0.2 * sc, h, BARK, p + Vector3(0, h * 0.5, 0), 0.14 * sc, 8))
	var crowns := [Vector3(0, h + 0.4, 0), Vector3(0.75, h, 0.25), Vector3(-0.7, h + 0.1, -0.2)]
	for q in crowns:
		n.add_child(MeshKit.sphere(0.95 * sc, Color("#5c8f45"), p + q * Vector3(sc, 1.0, sc), 0.0, 10))
	for k in 9:
		var a := TAU * float(k) / 9.0
		var c: Vector3 = crowns[k % 3]
		var fp := p + c * Vector3(sc, 1.0, sc) + Vector3(cos(a) * 0.75, 0.45 + 0.2 * float(k % 2), sin(a) * 0.75) * sc
		n.add_child(MeshKit.sphere(0.2 * sc, petal, fp, 0.2, 8))
		n.add_child(MeshKit.sphere(0.07 * sc, Color("#ffd54f"), fp + Vector3(0, 0.12 * sc, 0), 0.3, 6))


## 3.12.1 꽃덤불(백악기 들판): 낮고 둥근 잎 덤불 위에 작은 꽃 여러 송이
static func flower_bush(n: Node3D, p: Vector3, sc: float, pink: bool) -> void:
	var leaf := MeshKit.sphere(0.7 * sc, Color("#6f9f4a"), p + Vector3(0, 0.38 * sc, 0), 0.0, 10)
	leaf.scale = Vector3(1.3, 0.7, 1.1)
	n.add_child(leaf)
	var petal := Color("#f48fb1") if pink else Color("#fff1c9")
	for k in 6:
		var a := TAU * float(k) / 6.0 + 0.4
		n.add_child(MeshKit.sphere(0.13 * sc, petal, p + Vector3(cos(a) * 0.55, 0.72, sin(a) * 0.45) * Vector3(sc, sc, sc), 0.2, 6))


## 이끼 낀 바위
static func rock(n: Node3D, p: Vector3, sc: float, moss := true) -> void:
	var r := MeshKit.sphere(0.9 * sc, Color("#8a8072"), p + Vector3(0, 0.25 * sc, 0), 0.0, 10)
	r.scale = Vector3(1.4, 0.75, 1.1)
	n.add_child(r)
	if moss:
		var m := MeshKit.sphere(0.6 * sc, Color("#6f9a4c"), p + Vector3(0.1 * sc, 0.62 * sc, 0), 0.0, 8)
		m.scale = Vector3(1.4, 0.35, 1.1)
		n.add_child(m)


## 연기 나는 화산(멀리 보이는 큰 산). smoke면 연기 알갱이(움직임 줄이기면 없음). 굽은 Node3D를 돌려준다.
static func volcano(p: Vector3, sc: float, smoke: bool) -> Node3D:
	var root := Node3D.new()
	root.name = "Volcano"
	var n := Node3D.new()
	n.add_child(MeshKit.cylinder(16.0 * sc, 14.0 * sc, Color("#7b6656"), p + Vector3(0, 7.0 * sc, 0), 4.2 * sc, 24))
	n.add_child(MeshKit.cylinder(4.3 * sc, 1.2 * sc, Color("#5d4c40"), p + Vector3(0, 14.4 * sc, 0), 3.6 * sc, 20))
	n.add_child(MeshKit.cylinder(3.4 * sc, 0.4 * sc, Color("#ff8a3d"), p + Vector3(0, 14.9 * sc, 0), -1.0, 18, 1.4))
	# 비탈을 흐르다 굳은 용암 줄기(어두운 띠)와 아래쪽 숲
	for k in 5:
		var a := TAU * float(k) / 5.0 + 0.4
		var d := Vector3(sin(a), 0, cos(a))
		var lava := MeshKit.box(Vector3(1.0, 0.3, 11.0) * sc, Color("#4e3f36"), p + d * 8.5 * sc + Vector3(0, 7.2 * sc, 0))
		lava.rotation.y = a
		lava.rotation.x = -0.72
		n.add_child(lava)
	for k in 14:
		var a2 := TAU * float(k) / 14.0
		conifer(n, p + Vector3(sin(a2), 0, cos(a2)) * 17.0 * sc, (1.2 + 0.3 * float(k % 3)) * sc)
	root.add_child(BlockKit.bake_blocks(n))
	if smoke:
		var sm := CPUParticles3D.new()
		sm.name = "Smoke"
		sm.amount = 28
		sm.lifetime = 7.0
		sm.position = p + Vector3(0, 15.5 * sc, 0)
		sm.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
		sm.emission_sphere_radius = 1.8 * sc
		sm.direction = Vector3(0.25, 1, 0)
		sm.spread = 14.0
		sm.gravity = Vector3(0.18, 0.5, 0)
		sm.initial_velocity_min = 1.0 * sc
		sm.initial_velocity_max = 1.8 * sc
		sm.scale_amount_min = 2.4 * sc
		sm.scale_amount_max = 4.2 * sc
		var sp := SphereMesh.new()
		sp.radius = 0.5
		sp.height = 1.0
		sp.radial_segments = 8
		sp.rings = 4
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.86, 0.84, 0.82, 0.5)
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		sp.material = m
		sm.mesh = sp
		root.add_child(sm)
	return root
