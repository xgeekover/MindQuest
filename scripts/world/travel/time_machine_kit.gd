class_name TimeMachineKit
extends RefCounted
## J1 타임머신 모형(docs/expansion/PLAN_J.md §2). 시간 여행 장면·마인드 타운 타임머신 정류장·쥐라기 마을 정류장이 같은 모양을 쓴다.
## 세 다리로 선 둥근 받침 위에 청록 둥근 자리(아이가 앉는 곳)와 투명한 유리 덮개, 앞쪽 큰 시계판,
## 둘레를 도는 놋쇠 고리 둘(시간 여행 때 빠르게 돈다), 덮개 위 작은 등이 있다.
## 외부 파일 없이 코드로 만든 새 모양이다(다른 작품의 타임머신을 본뜨지 않음, 07_ORIGINALITY_GUIDE).
## build()는 {"root", "dome", "rings": [바깥, 안], "hands": [시침, 분침], "lamp"}를 돌려준다. 받침 바닥이 원점(y=0), 앞이 +z.

const BODY := Color("#2bb5a8")
const BRASS := Color("#d9a441")
const CREAM := Color("#fff4dc")
const GLASS := Color("#bfefff")
## 아이가 앉는 자리(발 자리)
const SEAT := Vector3(0, 0.95, -0.05)
## 아이가 올라서 들어가는 자리(받침 앞 계단 위)
const STEP := Vector3(0, 0.62, 1.55)
const DOME_Y := 1.25


static func build(dim := false) -> Dictionary:
	var root := Node3D.new()
	root.name = "TimeMachine"
	var body := BODY if not dim else Color("#9aa7a5")
	var brass := BRASS if not dim else Color("#a39c8e")
	var n := Node3D.new()
	# 세 다리와 둥근 받침
	for k in 3:
		var a := TAU * float(k) / 3.0 + PI / 2.0
		var lp := Vector3(cos(a) * 1.35, 0, sin(a) * 1.35)
		n.add_child(MeshKit.cylinder(0.13, 0.5, brass.darkened(0.15), lp + Vector3(0, 0.25, 0), 0.09, 10))
		n.add_child(MeshKit.sphere(0.2, brass, lp + Vector3(0, 0.06, 0), 0.0, 10))
	n.add_child(MeshKit.cylinder(1.75, 0.28, brass, Vector3(0, 0.55, 0), -1.0, 28))
	n.add_child(MeshKit.cylinder(1.6, 0.12, CREAM, Vector3(0, 0.72, 0), -1.0, 28))
	# 받침 앞 계단 두 칸
	n.add_child(MeshKit.box(Vector3(0.9, 0.18, 0.4), brass.darkened(0.1), Vector3(0, 0.12, 1.9)))
	n.add_child(MeshKit.box(Vector3(0.9, 0.18, 0.4), brass.darkened(0.05), Vector3(0, 0.34, 1.65)))
	# 둥근 자리(아래 그릇) + 크림 띠
	var bowl := MeshKit.sphere(1.15, body, Vector3(0, 1.05, 0), 0.0, 24)
	bowl.scale = Vector3(1.0, 0.55, 1.0)
	n.add_child(bowl)
	n.add_child(MeshKit.cylinder(1.18, 0.14, CREAM, Vector3(0, 1.08, 0), -1.0, 24))
	# 옆 둥근 창(작은 등) 넷
	for k in 4:
		var a2 := TAU * float(k) / 4.0 + PI / 4.0
		n.add_child(MeshKit.sphere(0.12, Color("#fff1a8") if not dim else Color("#8f948f"), Vector3(cos(a2) * 1.1, 0.95, sin(a2) * 1.1), 0.9 if not dim else 0.0, 8))
	# 앞 시계판(크림 바탕 + 열두 눈금 + 놋쇠 테)
	var face_c := Vector3(0, 1.45, 1.05)
	var rim := MeshKit.cylinder(0.62, 0.12, brass, face_c, -1.0, 24)
	rim.rotation.x = PI / 2.0
	rim.rotation.z = 0.0
	var tilt := Node3D.new()
	tilt.rotation.x = -0.35
	tilt.position = face_c
	rim.position = Vector3.ZERO
	tilt.add_child(rim)
	var face := MeshKit.cylinder(0.52, 0.13, CREAM, Vector3(0, 0, 0.01), -1.0, 24)
	face.rotation.x = PI / 2.0
	tilt.add_child(face)
	for k in 12:
		var a3 := TAU * float(k) / 12.0
		var tick := MeshKit.box(Vector3(0.05, 0.12 if k % 3 == 0 else 0.07, 0.04), Color("#3e2723"), Vector3(sin(a3) * 0.42, cos(a3) * 0.42, 0.08))
		tick.rotation.z = -a3
		tilt.add_child(tick)
	n.add_child(tilt)
	root.add_child(BlockKit.bake_blocks(n))
	# 시곗바늘(시간 여행 때 빙글빙글 돈다)
	var hands: Array = []
	for k in 2:
		var hp := Node3D.new()
		hp.name = "Hand%d" % k
		hp.position = face_c
		hp.rotation.x = -0.35
		var arm := Node3D.new()
		arm.position = Vector3(0, 0, 0.1)
		var len := 0.26 if k == 0 else 0.38
		arm.add_child(MeshKit.box(Vector3(0.05, len, 0.03), Color("#2b2b3a"), Vector3(0, len * 0.5, 0)))
		hp.add_child(arm)
		arm.rotation.z = -0.9 if k == 0 else 1.7
		root.add_child(hp)
		hands.append(arm)
	root.add_child(MeshKit.sphere(0.06, brass, face_c + Vector3(0, -0.03, 0.12), 0.0, 8))
	# 놋쇠 고리 둘(바깥은 비스듬히, 안은 반대로 기울어 돈다)
	var rings: Array = []
	for k in 2:
		var rp := Node3D.new()
		rp.name = "Ring%d" % k
		rp.position = Vector3(0, 1.35, 0)
		var tilt2 := Node3D.new()
		tilt2.rotation = Vector3(0.0, 0.0, 0.55 if k == 0 else -0.95)
		var r := 1.95 if k == 0 else 1.72
		var tor := MeshKit.torus(r - 0.07, r + 0.07, brass.lightened(0.1 * float(k)), Vector3.ZERO, 0.25 if not dim else 0.0)
		tilt2.add_child(tor)
		for j in 4:   # 고리 위 작은 구슬
			var a4 := TAU * float(j) / 4.0
			tilt2.add_child(MeshKit.sphere(0.11, CREAM if not dim else Color("#a7a7a0"), Vector3(cos(a4) * r, 0, sin(a4) * r), 0.6 if not dim else 0.0, 8))
		rp.add_child(tilt2)
		root.add_child(rp)
		rings.append(rp)
	# 유리 덮개(뒤쪽 경첩을 축으로 열린다) + 위 등
	var dome := Node3D.new()
	dome.name = "Dome"
	dome.position = Vector3(0, DOME_Y, -1.05)
	var glass := MeshKit.sphere(1.08, GLASS, Vector3(0, 0, 1.05), 0.1, 22)
	glass.scale = Vector3(1.0, 0.9, 1.0)
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(GLASS.r, GLASS.g, GLASS.b, 0.26)
	gm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	gm.roughness = 0.1
	gm.cull_mode = BaseMaterial3D.CULL_DISABLED
	glass.material_override = gm
	glass.name = "Glass"
	dome.add_child(glass)
	var top := Node3D.new()
	top.add_child(MeshKit.cylinder(0.12, 0.35, brass, Vector3(0, 1.1, 1.05), 0.08, 10))
	var lamp := MeshKit.sphere(0.17, Color("#ffe17a") if not dim else Color("#9b9b94"), Vector3(0, 1.36, 1.05), 1.4 if not dim else 0.0, 10)
	lamp.name = "Lamp"
	dome.add_child(BlockKit.bake_blocks(top))
	dome.add_child(lamp)
	root.add_child(dome)
	return {"root": root, "dome": dome, "rings": rings, "hands": hands, "lamp": lamp}


## 덮개를 연다(true) / 닫는다(false). 열면 뒤로 젖혀진다.
static func set_dome(dome: Node3D, open: bool) -> void:
	if dome:
		dome.rotation.x = -1.35 if open else 0.0


## 고리와 바늘을 speed만큼 돌린다(delta초).
static func spin(parts: Dictionary, delta: float, speed: float) -> void:
	var rings: Array = parts.get("rings", [])
	for i in rings.size():
		(rings[i] as Node3D).rotation.y += delta * speed * (1.0 if i == 0 else -1.4)
	var hands: Array = parts.get("hands", [])
	for i in hands.size():
		(hands[i] as Node3D).rotation.z -= delta * speed * (0.6 if i == 0 else 3.0)
