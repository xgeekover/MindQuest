class_name SubmarineKit
extends RefCounted
## O1 노란 잠수함 블록 모형(PLAN_O §3). 잠수함 타기 장면·마인드 타운 항구·바닷속 마을 정류장이 같은 모양을 쓴다.
## 앞이 +x다. 둥근 몸통(원기둥 + 양 끝 반구), 위 망루와 덮개(hatch), 앞쪽 큰 유리창(조종석),
## 옆 동그란 창 셋, 꼬리 프로펠러와 지느러미. 외부 파일 없이 코드로 만든다(새로 만든 모양, 07_ORIGINALITY_GUIDE).
## build()는 {"root", "hatch", "prop", "lamp"}를 돌려준다. 몸통 바닥이 원점(y=0)이다.

const BODY := Color("#ffc42e")
const TRIM := Color("#e0762b")
const GLASS := Color("#9be3f5")
const LEN := 5.2
const R := 1.15
## 몸통 가운데 높이
const CY := 1.25
## 망루 위 덮개 자리(아이가 들어가는 곳)
const HATCH := Vector3(-0.3, 3.05, 0)
## 조종석에 앉은 아이 발 자리(유리창 안)
const SEAT := Vector3(2.0, 0.72, 0)


static func build(dim := false) -> Dictionary:
	var root := Node3D.new()
	root.name = "Submarine"
	var n := Node3D.new()
	var body := BODY if not dim else Color("#b9b39e")
	var trim := TRIM if not dim else Color("#8f8a80")
	# 몸통: x 방향으로 누운 원기둥 + 뒤쪽 반구(앞쪽은 유리창)
	var hull := MeshKit.cylinder(R, LEN - 1.4, body, Vector3(-0.3, CY, 0), -1.0, 20)
	hull.rotation.z = PI / 2.0
	n.add_child(hull)
	var tail := MeshKit.sphere(R, body, Vector3(-0.3 - (LEN - 1.4) * 0.5, CY, 0), 0.0, 16)
	tail.scale = Vector3(1.25, 1.0, 1.0)
	n.add_child(tail)
	# 앞 띠와 뒤 띠(주황)
	for x in [1.1, -1.7]:
		var band := MeshKit.cylinder(R + 0.05, 0.22, trim, Vector3(x, CY, 0), -1.0, 20)
		band.rotation.z = PI / 2.0
		n.add_child(band)
	# 옆 동그란 창 셋(양쪽)
	for side in [-1.0, 1.0]:
		for k in 3:
			var x := 0.5 - 0.75 * float(k)
			var ring := MeshKit.cylinder(0.27, 0.08, trim, Vector3(x, CY + 0.15, side * (R - 0.01)), -1.0, 14)
			ring.rotation.x = PI / 2.0
			n.add_child(ring)
			var pane := MeshKit.cylinder(0.2, 0.1, GLASS, Vector3(x, CY + 0.15, side * (R + 0.01)), -1.0, 14, 0.25)
			pane.rotation.x = PI / 2.0
			n.add_child(pane)
	# 망루(위 탑) + 덮개 받침
	n.add_child(MeshKit.cylinder(0.55, 0.9, body, Vector3(-0.3, CY + R + 0.3, 0), 0.5, 16))
	n.add_child(MeshKit.cylinder(0.6, 0.12, trim, Vector3(-0.3, CY + R + 0.78, 0), -1.0, 16))
	# 잠망경
	n.add_child(MeshKit.box(Vector3(0.1, 0.7, 0.1), Color("#8d8d8d"), Vector3(-0.65, CY + R + 1.1, 0)))
	n.add_child(MeshKit.box(Vector3(0.3, 0.12, 0.12), Color("#8d8d8d"), Vector3(-0.55, CY + R + 1.45, 0)))
	# 뒤 지느러미(위·아래·옆)
	for f in [Vector3(0, 1, 0), Vector3(0, -1, 0), Vector3(0, 0, 1), Vector3(0, 0, -1)]:
		var fin := MeshKit.box(Vector3(0.7, 0.08 if f.y == 0 else 0.6, 0.6 if f.y == 0 else 0.08), trim, Vector3(-2.75, CY + f.y * 0.75, f.z * 0.75))
		n.add_child(fin)
	# 아래 받침 썰매(가라앉아 서 있을 때 땅에 닿는 곳)
	for z in [-0.6, 0.6]:
		n.add_child(MeshKit.box(Vector3(3.2, 0.12, 0.16), Color("#8d6e63"), Vector3(-0.3, 0.06, z)))
		for x in [-1.2, 0.6]:
			n.add_child(MeshKit.box(Vector3(0.12, 0.3, 0.12), Color("#8d6e63"), Vector3(x, 0.2, z)))
	root.add_child(BlockKit.bake_blocks(n))
	# 앞 유리창(조종석): 살짝 비치는 둥근 유리
	var glass := MeshKit.sphere(R * 0.98, GLASS, Vector3(1.6, CY, 0), 0.15, 18)
	glass.scale = Vector3(0.95, 0.95, 0.95)
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(GLASS.r, GLASS.g, GLASS.b, 0.28)
	gm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	gm.roughness = 0.15
	gm.cull_mode = BaseMaterial3D.CULL_DISABLED
	glass.material_override = gm
	glass.name = "Glass"
	root.add_child(glass)
	# 덮개(열리고 닫힌다)
	var hatch := Node3D.new()
	hatch.name = "Hatch"
	hatch.position = Vector3(-0.3 - 0.5, CY + R + 0.86, 0)
	hatch.add_child(MeshKit.cylinder(0.5, 0.1, trim.darkened(0.1), Vector3(0.5, 0.0, 0), -1.0, 16))
	root.add_child(hatch)
	# 꼬리 프로펠러(돈다)
	var prop := Node3D.new()
	prop.name = "Prop"
	prop.position = Vector3(-3.15, CY, 0)
	for k in 3:
		var bl := MeshKit.box(Vector3(0.08, 0.8, 0.22), Color("#9e9e9e"), Vector3(0, 0.35, 0))
		var arm := Node3D.new()
		arm.rotation.x = TAU * float(k) / 3.0
		arm.add_child(bl)
		prop.add_child(arm)
	prop.add_child(MeshKit.sphere(0.16, trim, Vector3.ZERO, 0.0, 10))
	root.add_child(prop)
	# 앞 등불(깊은 곳에서 켜진다)
	var lamp := MeshKit.sphere(0.16, Color("#fff4c2"), Vector3(2.55, CY - 0.55, 0), 1.6, 10)
	lamp.name = "Lamp"
	root.add_child(lamp)
	return {"root": root, "hatch": hatch, "prop": prop, "lamp": lamp}


## 덮개를 연다(true) / 닫는다(false). 열면 뒤쪽으로 젖혀진다.
static func set_hatch(hatch: Node3D, open: bool) -> void:
	if hatch:
		hatch.rotation.z = 1.9 if open else 0.0
