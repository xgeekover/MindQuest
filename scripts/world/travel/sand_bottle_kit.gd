class_name SandBottleKit
extends RefCounted
## D3 모래 병 3D 모형(모래 병 쌓기 창과 사막 마을 광장 선반이 같은 모양을 쓴다).
## 둥근 유리병(반투명) 안에 똑같은 높이의 색모래 여덟 칸이 아래부터 쌓이고, 병 옆에 여덟 칸 눈금이 있다.
## top_fill(0~1): 맨 위 칸이 얼마나 찼는지(붓는 움직임). 외부 파일 없이 코드로 만든다.

const R := 0.5
const LAYER_H := 0.22
const BASE_Y := 0.1


static func body_h() -> float:
	return LAYER_H * float(SandBottleRules.LAYERS)


## 칸 i(0 = 맨 아래)의 가운데 높이
static func layer_y(i: int) -> float:
	return BASE_Y + LAYER_H * (float(i) + 0.5)


static func top_y(n: int) -> float:
	return BASE_Y + LAYER_H * float(n)


static func build(layers: Array, top_fill := 1.0) -> Node3D:
	var root := Node3D.new()
	root.name = "SandBottle"
	var sand := Node3D.new()
	var n := mini(layers.size(), SandBottleRules.LAYERS)
	for i in n:
		var h := LAYER_H * (top_fill if i == n - 1 else 1.0)
		if h <= 0.005:
			continue
		var col := SandBottleRules.color_of(int(layers[i]))
		sand.add_child(MeshKit.cylinder(R - 0.04, h, col, Vector3(0, BASE_Y + LAYER_H * float(i) + h * 0.5, 0), -1.0, 20))
		# 칸 사이 경계에 살짝 어두운 띠(층이 잘 보이게)
		if i > 0:
			sand.add_child(MeshKit.cylinder(R - 0.035, 0.012, col.darkened(0.22), Vector3(0, BASE_Y + LAYER_H * float(i) + 0.006, 0), -1.0, 20))
	if n > 0:
		# 맨 위 모래는 가운데가 봉긋
		var top_col := SandBottleRules.color_of(int(layers[n - 1]))
		var hump := MeshKit.sphere(R - 0.06, top_col.lightened(0.05), Vector3(0, BASE_Y + LAYER_H * (float(n - 1) + top_fill), 0), 0.0, 16)
		hump.scale = Vector3(1.0, 0.16, 1.0)
		sand.add_child(hump)
	var baked := MeshKit.bake(sand)
	baked.name = "Sand"
	root.add_child(baked)
	# 눈금 띠(병 앞 왼쪽, 여덟 칸)
	var ticks := Node3D.new()
	for k in SandBottleRules.LAYERS + 1:
		var w := 0.16 if k % 4 == 0 else 0.1
		ticks.add_child(MeshKit.box(Vector3(w, 0.014, 0.02), Color("#5d4037"), Vector3(-R * 0.55, BASE_Y + LAYER_H * float(k), R * 0.86)))
	ticks.add_child(MeshKit.box(Vector3(0.014, body_h(), 0.02), Color("#5d4037"), Vector3(-R * 0.55 - 0.08, BASE_Y + body_h() * 0.5, R * 0.86)))
	root.add_child(MeshKit.bake(ticks))
	# 유리: 몸통·어깨·목·입술, 나무 마개
	var glass := _glass_mat()
	var parts := [
		[MeshKit.cylinder_mesh(R, body_h() + 0.06, -1.0, 28), Vector3(0, BASE_Y + body_h() * 0.5, 0)],
		[MeshKit.cylinder_mesh(R, 0.28, 0.2, 28), Vector3(0, BASE_Y + body_h() + 0.17, 0)],
		[MeshKit.cylinder_mesh(0.2, 0.3, -1.0, 20), Vector3(0, BASE_Y + body_h() + 0.46, 0)],
		[MeshKit.cylinder_mesh(0.24, 0.06, -1.0, 20), Vector3(0, BASE_Y + body_h() + 0.62, 0)],
	]
	for pt in parts:
		var mi := MeshInstance3D.new()
		mi.mesh = pt[0]
		mi.position = pt[1]
		mi.material_override = glass
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mi)
	root.add_child(MeshKit.cylinder(0.17, 0.26, Color("#a1887f"), Vector3(0, BASE_Y + body_h() + 0.72, 0), 0.19, 14))
	root.add_child(MeshKit.cylinder(R + 0.02, 0.1, Color("#8d6e63"), Vector3(0, 0.05, 0), -1.0, 24))
	return root


static func _glass_mat() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.86, 0.95, 1.0, 0.07)   # 3.10.1: 유리가 모래 색을 하얗게 덮지 않게 더 맑게
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.roughness = 0.04
	m.metallic = 0.1
	m.metallic_specular = 0.6
	m.rim_enabled = true
	m.rim = 0.2
	m.rim_tint = 0.5
	m.cull_mode = BaseMaterial3D.CULL_BACK
	return m
