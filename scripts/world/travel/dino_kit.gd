class_name DinoKit
extends RefCounted
## J2: 쥐라기 마을 공룡 모형(docs/expansion/PLAN_J.md §3). 외부 파일 없이 코드로 만든 둥근 장난감 모양(새로 만든 모양, 07_ORIGINALITY_GUIDE).
## build(species) → {"root", "body", "neck", "head", "tail", "legs": [앞왼·앞오·뒤왼·뒤오 또는 왼·오], "wings": [왼·오], "height"}.
## 몸 부분마다 따로 굽고 돌릴 수 있는 받침(pivot)에 붙인다. DinoCreature가 받침을 돌려 걷고, 고개를 숙이고, 꼬리를 흔든다.
## 앞이 +z, 발바닥이 y=0이다. 크기는 실제 공룡을 줄인 장난감 크기(브라키오사우루스가 가장 크다).
## 3.12.1(Joon 12-24 "백악기 시대의 공룡도 같이 출현하게"): 마을 안은 쥐라기 공룡, 시간의 문 너머 들판에는 백악기 공룡
## (트리케라톱스·안킬로사우루스·파라사우롤로푸스·티라노사우루스·프테라노돈)이 산다. 이름표에 살던 시대(PERIOD)를 함께 적는다.

const SPECIES := ["brachio", "diplo", "stego", "allo", "compy", "archae", "ptero", "baby",
	"trice", "anky", "parasaur", "trex", "pteranodon"]
const NAMES := {
	"brachio": "브라키오사우루스", "diplo": "디플로도쿠스", "stego": "스테고사우루스", "allo": "알로사우루스",
	"compy": "콤프소그나투스", "archae": "시조새", "ptero": "람포링쿠스", "baby": "아기 공룡",
	"trice": "트리케라톱스", "anky": "안킬로사우루스", "parasaur": "파라사우롤로푸스", "trex": "티라노사우루스",
	"pteranodon": "프테라노돈",
}
## 살던 시대(이름표·관찰대 글). 아기 공룡은 마을 안내 친구라 시대를 적지 않는다.
const PERIOD := {
	"brachio": "쥐라기", "diplo": "쥐라기", "stego": "쥐라기", "allo": "쥐라기", "compy": "쥐라기", "archae": "쥐라기",
	"ptero": "쥐라기", "trice": "백악기", "anky": "백악기", "parasaur": "백악기", "trex": "백악기", "pteranodon": "백악기",
}
const CRETACEOUS := ["trice", "anky", "parasaur", "trex", "pteranodon"]
## 누르거나 관찰대에서 보면 나오는 짧은 설명(사실만, 교사 검수 대상)
const FACTS := {
	"brachio": "브라키오사우루스는 앞다리가 뒷다리보다 길어 어깨가 높이 솟은 목 긴 초식 공룡이에요. 높은 나무의 잎을 먹었어요.",
	"diplo": "디플로도쿠스는 목과 꼬리가 아주 긴 초식 공룡이에요. 몸길이가 20미터가 넘었어요.",
	"stego": "스테고사우루스는 등에 큰 골판이 두 줄로 나 있고, 꼬리 끝에 뾰족한 가시가 있는 초식 공룡이에요.",
	"allo": "알로사우루스는 쥐라기에 살았던 큰 육식 공룡이에요. 눈 위에 작은 뿔처럼 솟은 부분이 있어요.",
	"compy": "콤프소그나투스는 몸길이가 약 1미터인 작은 육식 공룡이에요. 몸이 가벼워 재빨리 달렸어요.",
	"archae": "시조새는 깃털과 날개가 있지만 입에 이빨이 있고 꼬리뼈가 길어요. 새와 공룡의 모습을 함께 가졌어요.",
	"ptero": "람포링쿠스는 하늘을 날던 익룡이에요. 익룡은 공룡과 가까운 파충류지만 공룡은 아니에요.",
	"baby": "공룡은 알을 낳았어요. 아기 공룡은 알을 깨고 나왔어요.",
	"trice": "트리케라톱스는 백악기 끝 무렵에 살았던 초식 공룡이에요. 머리 뒤에 넓은 목 장식이 있고 뿔이 세 개예요.",
	"anky": "안킬로사우루스는 백악기에 살았던 초식 공룡이에요. 등이 단단한 뼈 판으로 덮여 있고, 꼬리 끝에 뼈 곤봉이 있어요.",
	"parasaur": "파라사우롤로푸스는 백악기에 살았던 초식 공룡이에요. 머리 뒤로 길게 뻗은 대롱 모양 볏이 있어요.",
	"trex": "티라노사우루스는 백악기 끝 무렵에 살았던 아주 큰 육식 공룡이에요. 머리와 이빨이 크고 앞다리는 아주 짧았어요.",
	"pteranodon": "프테라노돈은 백악기 하늘을 날던 익룡이에요. 머리 뒤로 긴 볏이 있고 부리에 이빨이 없었어요. 익룡은 공룡이 아니에요.",
}
const EYE := Color("#ffffff")
const PUPIL := Color("#1b1b24")


# ================================================================ 도우미

## a에서 b로 가는 원기둥(굵기 r0 → r1)
static func seg(n: Node3D, a: Vector3, b: Vector3, r0: float, r1: float, col: Color, segs := 10) -> MeshInstance3D:
	var l := maxf(a.distance_to(b), 0.01)
	var m := MeshKit.cylinder(r0, l, col, Vector3.ZERO, r1, segs)
	var up := (b - a) / l
	var side := up.cross(Vector3.FORWARD)
	if side.length() < 0.01:
		side = up.cross(Vector3.RIGHT)
	side = side.normalized()
	# MeshKit.cylinder는 아래가 radius, 위가 top_radius이므로 a 쪽이 r0
	m.transform = Transform3D(Basis(side, up, side.cross(up)), (a + b) * 0.5)
	n.add_child(m)
	return m


static func ell(n: Node3D, r: float, col: Color, p: Vector3, sc: Vector3, segs := 16) -> MeshInstance3D:
	var s := MeshKit.sphere(r, col, p, 0.0, segs)
	s.scale = sc
	n.add_child(s)
	return s


## 둥근 눈 한 쌍(흰자 + 눈동자 + 반짝이). side_x: 머리 가운데에서 옆으로 떨어진 거리
static func eyes(n: Node3D, c: Vector3, side_x: float, r: float, fwd := 0.35) -> void:
	for sx in [-1.0, 1.0]:
		var p := c + Vector3(sx * side_x, 0, 0)
		var w := MeshKit.sphere(r, EYE, p, 0.0, 10)
		n.add_child(w)
		var dir := Vector3(sx * 0.55, 0.05, fwd).normalized()
		n.add_child(MeshKit.sphere(r * 0.58, PUPIL, p + dir * r * 0.62, 0.0, 8))
		n.add_child(MeshKit.sphere(r * 0.2, EYE, p + dir * r * 0.9 + Vector3(0, r * 0.28, 0), 0.4, 6))


## 받침 하나를 만들어 parent에 붙이고, shapes(Node3D)를 둥근 모양 그대로 구워 그 아래에 둔다.
static func part(parent: Node3D, pivot: Vector3, shapes: Node3D, part_name: String) -> Node3D:
	var pv := Node3D.new()
	pv.name = part_name
	pv.position = pivot
	parent.add_child(pv)
	if shapes.get_child_count() > 0:
		var baked := MeshKit.bake(shapes)
		baked.name = "Mesh"
		pv.add_child(baked)
	else:
		shapes.free()
	return pv


# ================================================================ 모형

static func build(species: String, col := Color(0, 0, 0, 0)) -> Dictionary:
	match species:
		"brachio":
			return sauropod(col if col.a > 0.0 else Color("#8fb08a"), 1.0, 1.0, true)
		"diplo":
			return sauropod(col if col.a > 0.0 else Color("#b49a72"), 0.8, 1.0, false)
		"stego":
			return stego(col if col.a > 0.0 else Color("#7fae6a"))
		"allo":
			return theropod(col if col.a > 0.0 else Color("#c98a54"), 1.0, true)
		"compy":
			return theropod(col if col.a > 0.0 else Color("#a6c95a"), 0.28, false)
		"archae":
			return archae()
		"ptero":
			return ptero()
		"trice":
			return trice(col if col.a > 0.0 else Color("#b98f5e"))
		"anky":
			return anky(col if col.a > 0.0 else Color("#8f9a6a"))
		"parasaur":
			return parasaur(col if col.a > 0.0 else Color("#6fa3a0"))
		"trex":
			return trex(col if col.a > 0.0 else Color("#8a7a5c"))
		"pteranodon":
			return pteranodon()
	return baby(col if col.a > 0.0 else Color("#9fd97a"))


## 목 긴 공룡(용각류). tall이면 브라키오사우루스(앞다리가 길고 목을 높이 듦), 아니면 디플로도쿠스(목을 앞으로 길게, 채찍 같은 꼬리).
static func sauropod(col: Color, sc: float, _k: float, tall: bool) -> Dictionary:
	var root := Node3D.new()
	root.name = "Dino"
	var belly := col.lightened(0.32)
	var spot := col.darkened(0.22)
	var hip_y := 3.0 * sc if tall else 2.6 * sc
	var sh_y := 3.6 * sc if tall else 2.5 * sc
	var blen := 4.2 * sc
	var b := Node3D.new()
	ell(b, 1.0, col, Vector3(0, (hip_y + sh_y) * 0.5 + 0.3 * sc, 0.2 * sc), Vector3(1.35, 1.25, blen * 0.62) * sc, 20)
	ell(b, 1.0, belly, Vector3(0, (hip_y + sh_y) * 0.5 - 0.15 * sc, 0.2 * sc), Vector3(1.15, 0.85, blen * 0.52) * sc, 16)
	for k in 7:   # 등 무늬(둥근 점)
		var z := lerpf(-1.4, 1.6, float(k) / 6.0) * sc
		ell(b, 0.28 * sc, spot, Vector3((0.55 if k % 2 == 0 else -0.5) * sc, (hip_y + sh_y) * 0.5 + 1.15 * sc, z), Vector3(1.0, 0.35, 1.2), 10)
	var body_pv := part(root, Vector3.ZERO, b, "Body")
	# 다리 넷(앞다리가 긴 쪽이 브라키오사우루스)
	var legs: Array = []
	for i in 4:
		var front := i < 2
		var sx := -0.85 if i % 2 == 0 else 0.85
		var top := Vector3(sx * sc, sh_y if front else hip_y, (1.5 if front else -1.3) * sc)
		var ln := Node3D.new()
		var h: float = top.y
		seg(ln, Vector3(0, 0, 0), Vector3(0, -h * 0.55, 0.05 * sc), 0.48 * sc, 0.42 * sc, col)
		seg(ln, Vector3(0, -h * 0.55, 0.05 * sc), Vector3(0, -h + 0.25 * sc, 0), 0.42 * sc, 0.4 * sc, col)
		ell(ln, 0.44 * sc, col, Vector3(0, -h * 0.55, 0.05 * sc), Vector3.ONE, 12)   # 무릎(이음매를 가린다)
		ell(ln, 0.5 * sc, col, Vector3(0, -0.05 * sc, 0), Vector3(1.0, 1.1, 1.0), 12)
		ell(ln, 0.5 * sc, col.darkened(0.1), Vector3(0, -h + 0.22 * sc, 0.08 * sc), Vector3(1.0, 0.45, 1.15), 12)
		for t in 3:   # 발톱
			ln.add_child(MeshKit.sphere(0.1 * sc, Color("#efe6d2"), Vector3((-0.22 + 0.22 * float(t)) * sc, -h + 0.12 * sc, 0.5 * sc), 0.0, 6))
		legs.append(part(root, top, ln, "Leg%d" % i))
	# 목과 머리(목 받침이 어깨에 있다. 목을 숙이면 머리도 같이 내려간다)
	var neck_base := Vector3(0, sh_y + 0.5 * sc, 2.1 * sc)
	var nn := Node3D.new()
	var nlen := (5.2 if tall else 5.6) * sc
	var ang := deg_to_rad(62.0 if tall else 18.0)
	var tip := Vector3(0, sin(ang) * nlen, cos(ang) * nlen)
	var mid := tip * 0.5 + Vector3(0, 0.25 * sc, -0.2 * sc)
	seg(nn, Vector3.ZERO, mid, 0.85 * sc, 0.55 * sc, col, 14)
	seg(nn, mid, tip, 0.55 * sc, 0.36 * sc, col, 12)
	ell(nn, 0.6 * sc, col, Vector3.ZERO, Vector3(1.2, 1.0, 1.0), 14)
	ell(nn, 0.42 * sc, col, mid, Vector3.ONE, 10)
	var neck := part(root, neck_base, nn, "Neck")
	var hn := Node3D.new()
	ell(hn, 0.55 * sc, col, Vector3(0, 0.15 * sc, 0.25 * sc), Vector3(1.0, 0.85, 1.4), 14)
	if tall:   # 브라키오사우루스 머리 위 둥근 볏(콧구멍 자리)
		ell(hn, 0.32 * sc, col.darkened(0.08), Vector3(0, 0.6 * sc, 0.15 * sc), Vector3(1.0, 0.9, 1.2), 10)
	ell(hn, 0.4 * sc, belly, Vector3(0, -0.05 * sc, 0.75 * sc), Vector3(1.05, 0.6, 1.0), 10)
	eyes(hn, Vector3(0, 0.32 * sc, 0.45 * sc), 0.4 * sc, 0.17 * sc)
	seg(hn, Vector3(-0.22, -0.02, 0.98) * sc, Vector3(0.22, -0.02, 0.98) * sc, 0.03 * sc, 0.03 * sc, col.darkened(0.45), 6)   # 웃는 입
	var head := part(neck, tip, hn, "Head")
	# 꼬리(디플로도쿠스는 길고 가늘게)
	var tn := Node3D.new()
	var tl := (4.0 if tall else 6.2) * sc
	var p0 := Vector3.ZERO
	var pts := [p0, Vector3(0, -0.6, -tl * 0.35), Vector3(0, -1.2, -tl * 0.7), Vector3(0, -1.5 if tall else -1.3, -tl)]
	var rads := [0.85 * sc, 0.55 * sc, 0.3 * sc, 0.08 * sc]
	for k in 3:
		seg(tn, pts[k + 1], pts[k], rads[k + 1], rads[k], col, 12)
		ell(tn, rads[k + 1], col, pts[k + 1], Vector3.ONE, 10)
	var tail := part(root, Vector3(0, hip_y + 0.4 * sc, -1.7 * sc), tn, "Tail")
	var res := {"root": root, "body": body_pv, "neck": neck, "head": head, "tail": tail, "legs": legs, "wings": [],
		"height": sh_y + tip.y + 1.0 * sc}
	return res


## 스테고사우루스: 둥글게 솟은 등, 작은 머리, 두 줄 골판(엇갈려 섬), 꼬리 끝 가시 넷, 짧은 앞다리
static func stego(col: Color) -> Dictionary:
	var root := Node3D.new()
	root.name = "Dino"
	var belly := col.lightened(0.3)
	var plate := Color("#f08a4b")
	var b := Node3D.new()
	ell(b, 1.0, col, Vector3(0, 1.7, -0.1), Vector3(1.05, 1.0, 1.9), 20)
	ell(b, 1.0, belly, Vector3(0, 1.35, 0.0), Vector3(0.9, 0.7, 1.6), 16)
	# 골판: 등 곡선을 따라 두 줄로 엇갈리게(가운데가 가장 크다)
	for k in 11:
		var t := float(k) / 10.0
		var z := lerpf(1.45, -2.3, t)
		var bump := sin(t * PI)
		var y := 1.7 + 0.95 * sqrt(maxf(0.0, 1.0 - pow((z + 0.1) / 2.2, 2.0))) * 1.0
		var hgt := 0.35 + 0.75 * bump
		var sx := 0.16 if k % 2 == 0 else -0.16
		var pl := MeshKit.sphere(0.5, plate.lerp(Color("#e0573a"), bump * 0.5), Vector3(sx, y + hgt * 0.32, z), 0.0, 10)
		pl.scale = Vector3(0.12, hgt * 1.25, 0.62 * (0.55 + 0.6 * bump) * 1.7)
		pl.rotation.x = -0.12 + t * 0.3
		pl.rotation.z = sx * 0.6
		b.add_child(pl)
	var body_pv := part(root, Vector3.ZERO, b, "Body")
	var legs: Array = []
	for i in 4:
		var front := i < 2
		var sx2 := -0.62 if i % 2 == 0 else 0.62
		var top := Vector3(sx2, 1.25 if front else 1.75, 1.15 if front else -0.95)
		var ln := Node3D.new()
		var h: float = top.y
		seg(ln, Vector3.ZERO, Vector3(0, -h * 0.55, 0.06), 0.3, 0.26, col)
		seg(ln, Vector3(0, -h * 0.55, 0.06), Vector3(0, -h + 0.16, 0), 0.26, 0.24, col)
		ell(ln, 0.28, col, Vector3(0, -h * 0.55, 0.06), Vector3.ONE, 10)
		ell(ln, 0.32, col, Vector3(0, -0.05, 0), Vector3(1.0, 1.1, 1.0), 10)
		ell(ln, 0.3, col.darkened(0.1), Vector3(0, -h + 0.14, 0.06), Vector3(1.0, 0.45, 1.15), 10)
		legs.append(part(root, top, ln, "Leg%d" % i))
	var nn := Node3D.new()
	seg(nn, Vector3.ZERO, Vector3(0, -0.35, 0.65), 0.42, 0.3, col)
	var neck := part(root, Vector3(0, 1.55, 1.55), nn, "Neck")
	var hn := Node3D.new()
	ell(hn, 0.36, col, Vector3(0, 0.0, 0.2), Vector3(0.95, 0.8, 1.35), 12)
	ell(hn, 0.24, belly, Vector3(0, -0.12, 0.52), Vector3(1.0, 0.55, 0.9), 10)
	eyes(hn, Vector3(0, 0.13, 0.32), 0.26, 0.11)
	var head := part(neck, Vector3(0, -0.35, 0.75), hn, "Head")
	var tn := Node3D.new()
	var pts := [Vector3.ZERO, Vector3(0, -0.25, -1.1), Vector3(0, -0.45, -2.1)]
	seg(tn, pts[1], pts[0], 0.32, 0.55, col, 12)
	seg(tn, pts[2], pts[1], 0.12, 0.32, col, 10)
	for k in 4:   # 꼬리 끝 가시 넷(옆과 위로 비스듬히)
		var sx3 := -1.0 if k % 2 == 0 else 1.0
		var z2 := -1.7 - 0.35 * floorf(float(k) / 2.0)
		var base := Vector3(sx3 * 0.12, -0.38 - 0.05 * floorf(float(k) / 2.0), z2)
		seg(tn, base, base + Vector3(sx3 * 0.7, 0.45, -0.15), 0.09, 0.015, Color("#f3ead2"), 8)
	var tail := part(root, Vector3(0, 1.85, -1.85), tn, "Tail")
	return {"root": root, "body": body_pv, "neck": neck, "head": head, "tail": tail, "legs": legs, "wings": [], "height": 3.6}


## 두 발로 걷는 공룡(수각류). big이면 알로사우루스(큰 머리, 눈 위 작은 뿔, 줄무늬), 아니면 콤프소그나투스(작고 날쌘 몸).
static func theropod(col: Color, sc: float, big: bool, rex := false) -> Dictionary:
	var root := Node3D.new()
	root.name = "Dino"
	var belly := col.lightened(0.35)
	var stripe := col.darkened(0.3)
	var hip := Vector3(0, 2.4 * sc, 0)
	var b := Node3D.new()
	ell(b, 1.0, col, hip + Vector3(0, 0.25 * sc, 0.5 * sc), Vector3(0.85, 0.9, 1.55) * sc, 18)
	ell(b, 1.0, belly, hip + Vector3(0, -0.05 * sc, 0.75 * sc), Vector3(0.7, 0.7, 1.2) * sc, 14)
	if big:
		for k in 5:   # 등 줄무늬
			var z := lerpf(-0.6, 1.4, float(k) / 4.0) * sc
			seg(b, hip + Vector3(-0.75 * sc, 0.6 * sc, z), hip + Vector3(0.75 * sc, 0.6 * sc, z), 0.09 * sc, 0.09 * sc, stripe, 8)
	# 작은 팔(손가락 셋, 티라노사우루스는 아주 짧은 팔에 손가락 둘)
	for sx in [-1.0, 1.0]:
		var sp := hip + Vector3(sx * 0.6 * sc, 0.0, 1.55 * sc)
		var ep := sp + (Vector3(sx * 0.06 * sc, -0.22 * sc, 0.16 * sc) if rex else Vector3(sx * 0.12 * sc, -0.45 * sc, 0.3 * sc))
		seg(b, sp, ep, 0.13 * sc, 0.1 * sc, col)
		for f in (2 if rex else 3):
			seg(b, ep, ep + Vector3((float(f) - 1.0) * 0.08 * sc, -0.18 * sc, 0.12 * sc), 0.04 * sc, 0.02 * sc, Color("#efe6d2"), 6)
	var body_pv := part(root, Vector3.ZERO, b, "Body")
	# 다리 둘(넓적다리 → 정강이 → 발)
	var legs: Array = []
	for i in 2:
		var sx2 := -0.55 if i == 0 else 0.55
		var ln := Node3D.new()
		var knee := Vector3(0, -1.15 * sc, 0.35 * sc)
		var ankle := Vector3(0, -1.95 * sc, -0.15 * sc)
		var foot := Vector3(0, -2.32 * sc, 0.25 * sc)
		ell(ln, 0.55 * sc, col, Vector3(0, -0.4 * sc, 0.1 * sc), Vector3(0.8, 1.2, 1.0), 12)
		seg(ln, Vector3(0, -0.4 * sc, 0.1 * sc), knee, 0.42 * sc, 0.25 * sc, col)
		seg(ln, knee, ankle, 0.22 * sc, 0.16 * sc, col)
		seg(ln, ankle, foot, 0.16 * sc, 0.13 * sc, col)
		ell(ln, 0.24 * sc, col, knee, Vector3.ONE, 10)
		ell(ln, 0.17 * sc, col, ankle, Vector3.ONE, 8)
		for f in 3:
			seg(ln, foot, foot + Vector3((float(f) - 1.0) * 0.18 * sc, -0.06 * sc, 0.42 * sc), 0.08 * sc, 0.05 * sc, col.darkened(0.12), 6)
		legs.append(part(root, hip + Vector3(sx2 * sc, 0, 0), ln, "Leg%d" % i))
	# 목·머리
	var nn := Node3D.new()
	var ntip := Vector3(0, 0.7 * sc, 0.55 * sc) if big else Vector3(0, 0.9 * sc, 0.6 * sc)
	seg(nn, Vector3.ZERO, ntip, 0.45 * sc, 0.38 * sc, col, 12)
	var neck := part(root, hip + Vector3(0, 0.45 * sc, 1.85 * sc), nn, "Neck")
	var hn := Node3D.new()
	if rex:
		ell(hn, 0.78 * sc, col, Vector3(0, 0.12 * sc, 0.45 * sc), Vector3(0.9, 0.95, 1.5), 14)
		ell(hn, 0.6 * sc, belly, Vector3(0, -0.3 * sc, 0.75 * sc), Vector3(0.85, 0.45, 1.35), 12)   # 아래턱
		for t in 7:   # 이(무섭지 않게 짧고 둥글게)
			var zr := lerpf(0.45, 1.3, float(t) / 6.0) * sc
			for sxr in [-0.42, 0.42]:
				hn.add_child(MeshKit.sphere(0.06 * sc, Color("#fffdf3"), Vector3(sxr * sc * (1.0 - 0.2 * float(t) / 6.0), -0.12 * sc, zr), 0.0, 6))
		eyes(hn, Vector3(0, 0.5 * sc, 0.38 * sc), 0.5 * sc, 0.17 * sc)
	elif big:
		ell(hn, 0.6 * sc, col, Vector3(0, 0.12 * sc, 0.35 * sc), Vector3(0.9, 0.85, 1.45), 14)
		ell(hn, 0.46 * sc, belly, Vector3(0, -0.22 * sc, 0.6 * sc), Vector3(0.85, 0.45, 1.3), 12)   # 아래턱
		for t in 6:   # 작은 이(무섭지 않게 짧고 둥글게)
			var z3 := lerpf(0.35, 1.0, float(t) / 5.0) * sc
			for sx4 in [-0.32, 0.32]:
				hn.add_child(MeshKit.sphere(0.05 * sc, Color("#fffdf3"), Vector3(sx4 * sc * (1.0 - 0.2 * float(t) / 5.0), -0.08 * sc, z3), 0.0, 6))
		for sx5 in [-0.32, 0.32]:   # 눈 위 작은 뿔
			seg(hn, Vector3(sx5 * sc, 0.48 * sc, 0.25 * sc), Vector3(sx5 * sc * 1.1, 0.78 * sc, 0.18 * sc), 0.14 * sc, 0.03 * sc, Color("#e5683a"), 8)
		eyes(hn, Vector3(0, 0.36 * sc, 0.3 * sc), 0.42 * sc, 0.17 * sc)
	else:
		ell(hn, 0.75 * sc, col, Vector3(0, 0.1 * sc, 0.35 * sc), Vector3(0.75, 0.7, 1.4), 12)
		eyes(hn, Vector3(0, 0.3 * sc, 0.32 * sc), 0.42 * sc, 0.22 * sc)
	var head := part(neck, ntip, hn, "Head")
	var tn := Node3D.new()
	var tl := 3.4 * sc
	var pts := [Vector3.ZERO, Vector3(0, 0.05 * sc, -tl * 0.45), Vector3(0, -0.15 * sc, -tl)]
	seg(tn, pts[1], pts[0], 0.38 * sc, 0.62 * sc, col, 12)
	seg(tn, pts[2], pts[1], 0.06 * sc, 0.38 * sc, col, 10)
	if big:
		for k in 3:
			seg(tn, Vector3(-0.42 * sc, 0.25 * sc, -0.4 * sc - 0.8 * sc * float(k)), Vector3(0.42 * sc, 0.25 * sc, -0.4 * sc - 0.8 * sc * float(k)), 0.07 * sc, 0.07 * sc, stripe, 8)
	var tail := part(root, hip + Vector3(0, 0.3 * sc, -0.85 * sc), tn, "Tail")
	return {"root": root, "body": body_pv, "neck": neck, "head": head, "tail": tail, "legs": legs, "wings": [], "height": 4.0 * sc}


## 날개 하나(깃털): 날개 받침 아래 둔다. 길이 len, 깃털 색 col
static func _feather_wing(sx: float, len: float, col: Color, tipc: Color) -> Node3D:
	var n := Node3D.new()
	for k in 5:
		var t := float(k) / 4.0
		var fl := len * (0.55 + 0.45 * (1.0 - absf(t - 0.6)))
		var f := MeshKit.box(Vector3(fl, 0.04, 0.16), col.lerp(tipc, t * 0.7), Vector3(sx * fl * 0.5, 0, 0.1 - 0.17 * float(k)))
		f.rotation.y = sx * (-0.05 - 0.07 * float(k))
		n.add_child(f)
	return n


## 시조새: 깃털 몸, 날개 둘(퍼덕임), 깃털 꼬리, 이빨 난 부리
static func archae() -> Dictionary:
	var root := Node3D.new()
	root.name = "Dino"
	var col := Color("#3e5f7a")
	var light := Color("#7fb6d6")
	var b := Node3D.new()
	ell(b, 0.32, col, Vector3(0, 0.62, 0), Vector3(0.9, 0.9, 1.35), 12)
	ell(b, 0.24, light, Vector3(0, 0.55, 0.12), Vector3(0.8, 0.8, 1.1), 10)
	for k in 7:   # 긴 깃털 꼬리(꼬리뼈를 따라 양옆 깃털)
		var z := -0.35 - 0.12 * float(k)
		b.add_child(MeshKit.box(Vector3(0.06, 0.05, 0.14), col, Vector3(0, 0.6 - 0.01 * float(k), z)))
		for sx in [-1.0, 1.0]:
			var f := MeshKit.box(Vector3(0.2, 0.03, 0.08), light if k % 2 == 0 else col, Vector3(sx * 0.12, 0.6, z))
			f.rotation.y = sx * 0.4
			b.add_child(f)
	for sx in [-0.1, 0.1]:   # 다리
		seg(b, Vector3(sx, 0.45, 0.02), Vector3(sx, 0.05, 0.05), 0.04, 0.03, Color("#5d4037"), 6)
		seg(b, Vector3(sx, 0.05, 0.05), Vector3(sx, 0.02, 0.18), 0.03, 0.02, Color("#5d4037"), 6)
	var body_pv := part(root, Vector3.ZERO, b, "Body")
	var hn := Node3D.new()
	ell(hn, 0.17, col, Vector3.ZERO, Vector3(0.9, 0.9, 1.1), 10)
	seg(hn, Vector3(0, -0.03, 0.12), Vector3(0, -0.05, 0.36), 0.07, 0.02, Color("#e0b060"), 8)
	for t in 3:
		hn.add_child(MeshKit.sphere(0.012, Color("#ffffff"), Vector3(0, -0.08, 0.16 + 0.06 * float(t)), 0.0, 4))
	eyes(hn, Vector3(0, 0.05, 0.05), 0.12, 0.05)
	var head := part(root, Vector3(0, 0.88, 0.32), hn, "Head")
	var wings: Array = []
	for sx2 in [-1.0, 1.0]:
		wings.append(part(root, Vector3(sx2 * 0.22, 0.7, 0.1), _feather_wing(sx2, 0.6, col, light), "Wing%d" % (0 if sx2 < 0 else 1)))
	var r := {"root": root, "body": body_pv, "neck": null, "head": head, "tail": null, "legs": [], "wings": wings, "height": 1.1}
	return r


## 람포링쿠스(익룡): 가죽 날개 둘(긴 넷째 손가락에 걸린 막), 긴 부리, 끝에 마름모 막이 달린 긴 꼬리
static func ptero() -> Dictionary:
	var root := Node3D.new()
	root.name = "Dino"
	var col := Color("#9c7a5b")
	var mem := Color("#d9a67a")
	var b := Node3D.new()
	ell(b, 0.3, col, Vector3.ZERO, Vector3(0.8, 0.75, 1.4), 12)
	seg(b, Vector3(0, 0, -0.35), Vector3(0, -0.04, -1.5), 0.05, 0.02, col, 6)
	var vane := MeshKit.box(Vector3(0.02, 0.26, 0.26), Color("#e0573a"), Vector3(0, -0.04, -1.55))
	vane.rotation.x = PI / 4.0
	b.add_child(vane)
	var body_pv := part(root, Vector3.ZERO, b, "Body")
	var hn := Node3D.new()
	ell(hn, 0.17, col, Vector3.ZERO, Vector3(0.9, 0.9, 1.2), 10)
	seg(hn, Vector3(0, -0.02, 0.12), Vector3(0, -0.06, 0.62), 0.08, 0.015, Color("#d9b48a"), 8)
	eyes(hn, Vector3(0, 0.06, 0.05), 0.12, 0.05)
	var head := part(root, Vector3(0, 0.12, 0.42), hn, "Head")
	var wings: Array = []
	for sx in [-1.0, 1.0]:
		var wn := Node3D.new()
		seg(wn, Vector3.ZERO, Vector3(sx * 1.6, 0.05, -0.1), 0.06, 0.02, col, 6)   # 날개 뼈(넷째 손가락)
		var m := MeshKit.sphere(0.5, mem, Vector3(sx * 0.8, 0, -0.28), 0.0, 14)
		m.scale = Vector3(1.65, 0.05, 0.75)
		m.rotation.y = sx * 0.12
		wn.add_child(m)
		wings.append(part(root, Vector3(sx * 0.18, 0.05, 0.1), wn, "Wing%d" % (0 if sx < 0 else 1)))
	return {"root": root, "body": body_pv, "neck": null, "head": head, "tail": null, "legs": [], "wings": wings, "height": 0.6}


## 아기 공룡(안내하는 "콩이"와 축제 때 알에서 나오는 아기들): 큰 머리, 통통한 몸, 짧은 다리
static func baby(col: Color) -> Dictionary:
	var root := Node3D.new()
	root.name = "Dino"
	var belly := Color("#fff3c4")
	var spot := col.darkened(0.2)
	var b := Node3D.new()
	ell(b, 0.5, col, Vector3(0, 0.62, -0.05), Vector3(1.0, 1.0, 1.2), 16)
	ell(b, 0.4, belly, Vector3(0, 0.55, 0.15), Vector3(0.95, 0.95, 0.9), 12)
	for k in 4:
		ell(b, 0.09, spot, Vector3(-0.3 + 0.2 * float(k), 0.98 - 0.03 * float(k % 2), -0.2 + 0.08 * float(k % 2)), Vector3(1.2, 0.5, 1.2), 8)
	for sx in [-0.28, 0.28]:
		ell(b, 0.14, col, Vector3(sx, 0.55, 0.45), Vector3(0.8, 1.2, 0.8), 8)   # 앞발
	var body_pv := part(root, Vector3.ZERO, b, "Body")
	var legs: Array = []
	for i in 2:
		var ln := Node3D.new()
		ell(ln, 0.2, col, Vector3(0, -0.12, 0), Vector3(1.0, 1.1, 1.0), 10)
		ell(ln, 0.17, col.darkened(0.08), Vector3(0, -0.28, 0.1), Vector3(1.0, 0.5, 1.3), 8)
		legs.append(part(root, Vector3(-0.27 if i == 0 else 0.27, 0.33, 0.0), ln, "Leg%d" % i))
	var hn := Node3D.new()
	ell(hn, 0.48, col, Vector3.ZERO, Vector3(1.0, 0.95, 1.05), 16)
	ell(hn, 0.3, belly, Vector3(0, -0.16, 0.32), Vector3(1.1, 0.7, 0.8), 12)
	eyes(hn, Vector3(0, 0.08, 0.3), 0.22, 0.12)
	for sx2 in [-0.32, 0.32]:
		hn.add_child(MeshKit.sphere(0.07, Color("#f8b4b4"), Vector3(sx2, -0.06, 0.38), 0.0, 8))   # 볼
	seg(hn, Vector3(-0.1, -0.15, 0.46), Vector3(0.1, -0.15, 0.46), 0.022, 0.022, Color("#5d4037"), 6)
	for k in 3:   # 머리 위 작은 등돌기
		hn.add_child(MeshKit.sphere(0.07, Color("#ffb74d"), Vector3(0, 0.44 - 0.05 * float(k), -0.08 - 0.16 * float(k)), 0.0, 8))
	var head := part(root, Vector3(0, 1.32, 0.12), hn, "Head")
	var tn := Node3D.new()
	seg(tn, Vector3(0, -0.15, -0.55), Vector3.ZERO, 0.06, 0.24, col, 10)
	var tail := part(root, Vector3(0, 0.55, -0.45), tn, "Tail")
	return {"root": root, "body": body_pv, "neck": null, "head": head, "tail": tail, "legs": legs, "wings": [], "height": 1.9}


# ================================================================ 백악기 공룡(3.12.1)

## 네 발 공룡 다리 넷(앞왼·앞오·뒤왼·뒤오). 높이 front_h·back_h, 옆 거리 sx, 앞뒤 자리 fz·bz.
static func _quad_legs(root: Node3D, col: Color, front_h: float, back_h: float, sx: float, fz: float, bz: float, thick := 0.3) -> Array:
	var legs: Array = []
	for i in 4:
		var front := i < 2
		var x := -sx if i % 2 == 0 else sx
		var h := front_h if front else back_h
		var top := Vector3(x, h, fz if front else bz)
		var ln := Node3D.new()
		var t := thick * (0.85 if front else 1.0)
		seg(ln, Vector3.ZERO, Vector3(0, -h * 0.55, 0.05), t, t * 0.85, col)
		seg(ln, Vector3(0, -h * 0.55, 0.05), Vector3(0, -h + 0.14, 0), t * 0.85, t * 0.8, col)
		ell(ln, t * 0.95, col, Vector3(0, -h * 0.55, 0.05), Vector3.ONE, 10)
		ell(ln, t * 1.1, col, Vector3(0, -0.05, 0), Vector3(1.0, 1.1, 1.0), 10)
		ell(ln, t, col.darkened(0.12), Vector3(0, -h + 0.12, 0.06), Vector3(1.05, 0.45, 1.2), 10)
		legs.append(part(root, top, ln, "Leg%d" % i))
	return legs


## 트리케라톱스: 통통한 네 발 몸, 머리 뒤 넓은 목 장식(가장자리 돌기), 눈 위 긴 뿔 둘과 코 위 짧은 뿔, 앵무새 같은 부리
static func trice(col: Color) -> Dictionary:
	var root := Node3D.new()
	root.name = "Dino"
	var belly := col.lightened(0.3)
	var horn := Color("#f3ead2")
	var frill := Color("#e0874a")
	var b := Node3D.new()
	ell(b, 1.0, col, Vector3(0, 1.55, -0.2), Vector3(1.05, 0.95, 1.85), 20)
	ell(b, 1.0, belly, Vector3(0, 1.25, -0.1), Vector3(0.9, 0.65, 1.55), 16)
	var body_pv := part(root, Vector3.ZERO, b, "Body")
	var legs := _quad_legs(root, col, 1.15, 1.45, 0.62, 1.0, -1.15, 0.32)
	var nn := Node3D.new()
	seg(nn, Vector3.ZERO, Vector3(0, -0.15, 0.55), 0.5, 0.45, col)
	var neck := part(root, Vector3(0, 1.6, 1.4), nn, "Neck")
	var hn := Node3D.new()
	ell(hn, 0.55, col, Vector3(0, 0.0, 0.35), Vector3(0.9, 0.85, 1.3), 14)
	ell(hn, 0.3, belly, Vector3(0, -0.25, 0.8), Vector3(0.9, 0.6, 0.9), 10)
	seg(hn, Vector3(0, -0.1, 0.95), Vector3(0, -0.38, 1.18), 0.16, 0.03, Color("#6d5a45"), 8)   # 부리
	var fr := MeshKit.sphere(1.0, frill, Vector3(0, 0.55, -0.15), 0.0, 18)   # 목 장식(납작한 반원판)
	fr.scale = Vector3(1.05, 0.95, 0.14)
	fr.rotation.x = -0.45
	hn.add_child(fr)
	for k in 9:   # 장식 가장자리 둥근 돌기
		var a := PI * float(k) / 8.0
		hn.add_child(MeshKit.sphere(0.12, horn, Vector3(cos(a) * 1.02, 0.55 + sin(a) * 0.9, -0.15 - sin(a) * 0.4), 0.0, 8))
	for sx in [-0.3, 0.3]:   # 눈 위 긴 뿔 둘
		seg(hn, Vector3(sx, 0.35, 0.45), Vector3(sx * 1.25, 1.05, 1.1), 0.12, 0.02, horn, 8)
	seg(hn, Vector3(0, 0.08, 0.95), Vector3(0, 0.38, 1.12), 0.1, 0.02, horn, 8)   # 코 위 짧은 뿔
	eyes(hn, Vector3(0, 0.22, 0.62), 0.38, 0.12)
	var head := part(neck, Vector3(0, -0.15, 0.65), hn, "Head")
	var tn := Node3D.new()
	seg(tn, Vector3(0, -0.3, -1.4), Vector3.ZERO, 0.08, 0.45, col, 10)
	var tail := part(root, Vector3(0, 1.5, -1.9), tn, "Tail")
	return {"root": root, "body": body_pv, "neck": neck, "head": head, "tail": tail, "legs": legs, "wings": [], "height": 3.0}


## 안킬로사우루스: 낮고 넓적한 몸, 등을 덮은 둥근 뼈 판 여러 줄과 옆구리 가시, 꼬리 끝 뼈 곤봉
static func anky(col: Color) -> Dictionary:
	var root := Node3D.new()
	root.name = "Dino"
	var plate := col.darkened(0.25)
	var spike := Color("#efe2c2")
	var b := Node3D.new()
	ell(b, 1.0, col, Vector3(0, 1.05, -0.1), Vector3(1.35, 0.7, 1.9), 20)
	ell(b, 1.0, col.lightened(0.25), Vector3(0, 0.85, 0.0), Vector3(1.15, 0.45, 1.6), 14)
	for row in 5:   # 등 뼈 판(줄마다 다섯)
		var z := lerpf(1.2, -1.5, float(row) / 4.0)
		for k in 5:
			var x := (float(k) - 2.0) * 0.5
			var y := 1.05 + 0.68 * sqrt(maxf(0.0, 1.0 - pow(x / 1.4, 2.0) - pow((z + 0.1) / 2.0, 2.0)))
			var bump := MeshKit.sphere(0.17, plate, Vector3(x, y, z), 0.0, 8)
			bump.scale = Vector3(1.0, 0.55, 1.0)
			b.add_child(bump)
	for sx in [-1.0, 1.0]:   # 옆구리 가시
		for k in 4:
			var z2 := lerpf(0.9, -1.3, float(k) / 3.0)
			seg(b, Vector3(sx * 1.2, 1.0, z2), Vector3(sx * 1.6, 0.95, z2 - 0.1), 0.12, 0.02, spike, 8)
	var body_pv := part(root, Vector3.ZERO, b, "Body")
	var legs := _quad_legs(root, col, 0.75, 0.85, 0.85, 1.0, -1.05, 0.3)
	var nn := Node3D.new()
	seg(nn, Vector3.ZERO, Vector3(0, -0.08, 0.4), 0.4, 0.36, col)
	var neck := part(root, Vector3(0, 1.0, 1.55), nn, "Neck")
	var hn := Node3D.new()
	ell(hn, 0.42, col, Vector3(0, 0.0, 0.25), Vector3(1.15, 0.75, 1.05), 12)
	for sx2 in [-0.42, 0.42]:   # 머리 뒤 작은 뿔
		seg(hn, Vector3(sx2, 0.1, 0.0), Vector3(sx2 * 1.35, 0.2, -0.25), 0.1, 0.02, spike, 8)
	eyes(hn, Vector3(0, 0.14, 0.42), 0.3, 0.1)
	var head := part(neck, Vector3(0, -0.08, 0.5), hn, "Head")
	var tn := Node3D.new()
	seg(tn, Vector3(0, -0.15, -1.3), Vector3.ZERO, 0.14, 0.4, col, 10)
	seg(tn, Vector3(0, -0.25, -2.0), Vector3(0, -0.15, -1.3), 0.1, 0.14, col, 8)
	ell(tn, 0.38, plate, Vector3(0, -0.28, -2.2), Vector3(1.4, 0.7, 1.0), 12)   # 꼬리 곤봉
	var tail := part(root, Vector3(0, 1.0, -1.85), tn, "Tail")
	return {"root": root, "body": body_pv, "neck": neck, "head": head, "tail": tail, "legs": legs, "wings": [], "height": 2.0}


## 파라사우롤로푸스(오리주둥이 공룡): 네 발로 서서 풀을 뜯는 몸(앞다리가 짧다), 넓적한 부리, 머리 뒤로 길게 휜 대롱 볏, 등 줄무늬
static func parasaur(col: Color) -> Dictionary:
	var root := Node3D.new()
	root.name = "Dino"
	var belly := col.lightened(0.35)
	var stripe := col.darkened(0.22)
	var crest := Color("#e0874a")
	var b := Node3D.new()
	ell(b, 1.0, col, Vector3(0, 1.9, -0.2), Vector3(0.85, 0.95, 1.75), 18)
	ell(b, 1.0, belly, Vector3(0, 1.6, 0.0), Vector3(0.75, 0.65, 1.4), 14)
	for k in 5:
		var z := lerpf(1.0, -1.3, float(k) / 4.0)
		seg(b, Vector3(-0.7, 2.45, z), Vector3(0.7, 2.45, z), 0.08, 0.08, stripe, 8)
	var body_pv := part(root, Vector3.ZERO, b, "Body")
	var legs := _quad_legs(root, col, 1.2, 1.85, 0.5, 0.95, -0.95, 0.3)
	var nn := Node3D.new()
	seg(nn, Vector3.ZERO, Vector3(0, 0.75, 0.7), 0.42, 0.3, col, 12)
	var neck := part(root, Vector3(0, 2.15, 1.35), nn, "Neck")
	var hn := Node3D.new()
	ell(hn, 0.36, col, Vector3(0, 0.0, 0.25), Vector3(0.85, 0.85, 1.35), 12)
	ell(hn, 0.26, belly, Vector3(0, -0.12, 0.72), Vector3(1.25, 0.45, 1.1), 10)   # 넓적한 부리
	seg(hn, Vector3(0, 0.22, 0.2), Vector3(0, 0.55, -0.6), 0.14, 0.12, crest, 10)   # 대롱 볏
	seg(hn, Vector3(0, 0.55, -0.6), Vector3(0, 0.5, -1.15), 0.12, 0.08, crest, 10)
	eyes(hn, Vector3(0, 0.12, 0.36), 0.27, 0.1)
	var head := part(neck, Vector3(0, 0.75, 0.7), hn, "Head")
	var tn := Node3D.new()
	seg(tn, Vector3(0, -0.2, -1.5), Vector3.ZERO, 0.1, 0.5, col, 10)
	seg(tn, Vector3(0, -0.4, -2.6), Vector3(0, -0.2, -1.5), 0.04, 0.1, col, 8)
	var tail := part(root, Vector3(0, 2.0, -1.8), tn, "Tail")
	return {"root": root, "body": body_pv, "neck": neck, "head": head, "tail": tail, "legs": legs, "wings": [], "height": 3.9}


## 티라노사우루스: 두 발 육식 공룡 몸을 크게 쓰고, 머리를 더 크고 깊게, 앞다리는 아주 짧게(손가락 둘) 바꾼다.
## 마을 밖 먼 들판에서만 걷는다(아이를 쫓지 않는다).
static func trex(col: Color) -> Dictionary:
	var d := theropod(col, 1.0, true, true)
	return d


## 프테라노돈(익룡): 큰 가죽 날개, 이빨 없는 긴 부리, 머리 뒤로 길게 뻗은 볏, 꼬리는 아주 짧다
static func pteranodon() -> Dictionary:
	var root := Node3D.new()
	root.name = "Dino"
	var col := Color("#b0a596")
	var mem := Color("#c99a7a")
	var b := Node3D.new()
	ell(b, 0.34, col, Vector3.ZERO, Vector3(0.75, 0.75, 1.4), 12)
	ell(b, 0.25, Color("#efe9e0"), Vector3(0, -0.08, 0.05), Vector3(0.8, 0.6, 1.2), 10)
	var body_pv := part(root, Vector3.ZERO, b, "Body")
	var hn := Node3D.new()
	ell(hn, 0.18, col, Vector3.ZERO, Vector3(0.85, 0.95, 1.2), 10)
	seg(hn, Vector3(0, -0.02, 0.14), Vector3(0, -0.07, 0.95), 0.08, 0.01, Color("#e6c27a"), 8)   # 이빨 없는 긴 부리
	seg(hn, Vector3(0, 0.08, -0.08), Vector3(0, 0.3, -0.72), 0.07, 0.015, Color("#e0573a"), 8)   # 뒤로 뻗은 볏
	eyes(hn, Vector3(0, 0.06, 0.05), 0.13, 0.05)
	var head := part(root, Vector3(0, 0.16, 0.5), hn, "Head")
	var wings: Array = []
	for sx in [-1.0, 1.0]:
		var wn := Node3D.new()
		seg(wn, Vector3.ZERO, Vector3(sx * 2.4, 0.08, -0.15), 0.07, 0.02, col, 6)
		var m := MeshKit.sphere(0.5, mem, Vector3(sx * 1.2, 0, -0.32), 0.0, 14)
		m.scale = Vector3(2.45, 0.05, 0.85)
		m.rotation.y = sx * 0.1
		wn.add_child(m)
		wings.append(part(root, Vector3(sx * 0.2, 0.06, 0.12), wn, "Wing%d" % (0 if sx < 0 else 1)))
	return {"root": root, "body": body_pv, "neck": null, "head": head, "tail": null, "legs": [], "wings": wings, "height": 0.8}


## 알(축제 전에는 둥지에서 자고, 축제 때 깨진다). 점무늬 알 하나
static func egg(col: Color, r := 0.45, cracked := false) -> Node3D:
	var n := Node3D.new()
	var s := MeshKit.sphere(r, Color("#fdf6e3"), Vector3(0, r * 1.15, 0), 0.0, 16)
	s.scale = Vector3(0.85, 1.15, 0.85)
	n.add_child(s)
	for k in 6:
		var a := TAU * float(k) / 6.0 + 0.3
		var sp := MeshKit.sphere(r * 0.18, col, Vector3(cos(a) * r * 0.72, r * (0.9 + 0.5 * float(k % 2)), sin(a) * r * 0.72), 0.0, 8)
		sp.scale = Vector3(1.0, 0.7, 1.0)
		n.add_child(sp)
	if cracked:
		for k in 6:   # 깨진 윗부분 톱니
			var a2 := TAU * float(k) / 6.0
			var tooth := MeshKit.cone(r * 0.2, r * 0.35, Color("#fdf6e3"), Vector3(cos(a2) * r * 0.7, r * 1.55, sin(a2) * r * 0.7), 6)
			n.add_child(tooth)
	return MeshKit.bake(n)
