class_name SnowmanKit
extends RefCounted
## S4 눈사람 모양(3D). 디자인(SnowmanRules) → 눈덩이 세 개·숯 눈·당근 코·나뭇가지 팔 + 산 소품(모자·목도리·단추).
## 서지 않는 크기(아래가 더 작음)는 이 함수가 받지 않는다(창에서 막는다). 그래도 받으면 아래부터 쌓는다.
## 새로 그린 모양이다(다른 작품의 눈사람을 본뜨지 않음, PLAN_S A8).


## 소품 아이템 id → {model, color}. 없거나 눈사람 소품이 아니면 {}.
static func item_part(item_id: String) -> Dictionary:
	if item_id == "":
		return {}
	var it := Content.item(item_id)
	if String(it.get("kind", "")) != "snowman":
		return {}
	var p: Dictionary = it.get("params", {})
	return {"model": String(p.get("model", "")), "color": Color(String(p.get("color", "#888888")))}


## 눈사람 높이(머리 꼭대기까지)
static func height_of(sizes: Array) -> float:
	var h := 0.0
	for s in sizes:
		h += SnowmanRules.RADIUS[clampi(int(s), 0, 2)] * 1.8
	return h


static func build(design: Dictionary) -> Node3D:
	var d := SnowmanRules.sanitize(design)
	var root := Node3D.new()
	root.name = "Snowman"
	var sizes: Array = d["sizes"]
	var y := 0.0
	var centers: Array = []
	var radii: Array = []
	for i in 3:
		var r: float = SnowmanRules.RADIUS[int(sizes[i])]
		var cy := y + r * 0.92
		root.add_child(MeshKit.sphere(r, Color("#fbfdff"), Vector3(0, cy, 0), 0.0, 18))
		centers.append(cy)
		radii.append(r)
		y = cy + r * 0.88
	var head_y: float = centers[2]
	var head_r: float = radii[2]
	# 얼굴: 숯 눈 두 개, 당근 코
	for ex in [-0.32, 0.32]:
		root.add_child(MeshKit.sphere(head_r * 0.11, Color("#2b2b3a"), Vector3(ex * head_r, head_y + head_r * 0.22, head_r * 0.9), 0.0, 8))
	var nose := MeshKit.cone(head_r * 0.13, head_r * 0.7, Color("#ff8a3d"), Vector3(0, head_y, head_r * 1.15), 8)
	nose.rotation_degrees.x = 90
	root.add_child(nose)
	# 3.8.1: 숯 조각으로 웃는 입
	for k in 5:
		var a := deg_to_rad(-40.0 + 20.0 * float(k))
		var mx := sin(a) * head_r * 0.42
		var my := head_y - head_r * 0.28 - cos(a) * head_r * 0.08 + head_r * 0.08
		var mz := sqrt(maxf(0.0, head_r * head_r - mx * mx - pow(my - head_y, 2))) * 0.97
		root.add_child(MeshKit.sphere(head_r * 0.065, Color("#2b2b3a"), Vector3(mx, my, mz), 0.0, 6))
	# 나뭇가지 팔(가운데 눈덩이 옆)
	var mid_y: float = centers[1]
	var mid_r: float = radii[1]
	for side in [-1.0, 1.0]:
		var arm := MeshKit.cylinder(0.04, mid_r * 1.5, Color("#6d4c41"), Vector3(side * mid_r * 1.45, mid_y + mid_r * 0.25, 0), -1.0, 6)
		arm.rotation_degrees.z = -side * 60.0
		root.add_child(arm)
		# 3.8.1: 나뭇가지 끝의 잔가지 두 개
		var tip := Vector3(side * mid_r * (1.45 + 0.65), mid_y + mid_r * 0.25 + mid_r * 0.375, 0)
		for f in [-1.0, 1.0]:
			var tw := MeshKit.cylinder(0.025, mid_r * 0.45, Color("#5d4037"), tip + Vector3(side * mid_r * 0.08, mid_r * 0.12, f * 0.04), -1.0, 5)
			tw.rotation_degrees.z = -side * (60.0 + 35.0 * f)
			root.add_child(tw)
	# 단추(가운데 눈덩이 앞). 산 단추가 없으면 숯 단추.
	var btn := item_part(String(d["buttons"]))
	var btn_col: Color = btn.get("color", Color("#2b2b3a"))
	for k in 3:
		var by := mid_y + mid_r * (0.45 - 0.42 * float(k))
		var bz := sqrt(maxf(0.0, mid_r * mid_r - pow(by - mid_y, 2))) * 0.98
		var c := btn_col if btn.is_empty() or k != 1 else btn_col.lightened(0.25)
		root.add_child(MeshKit.sphere(mid_r * 0.09, c, Vector3(0, by, bz), 0.0, 8))
	# 목도리(머리와 가운데 사이)
	var scarf := item_part(String(d["scarf"]))
	if not scarf.is_empty():
		var neck_y: float = (centers[1] + mid_r * 0.85 + head_y - head_r * 0.85) * 0.5
		root.add_child(MeshKit.torus(head_r * 0.62, head_r * 0.95, scarf["color"], Vector3(0, neck_y, 0)))
		root.add_child(MeshKit.box(Vector3(head_r * 0.34, head_r * 0.9, 0.06), scarf["color"], Vector3(head_r * 0.42, neck_y - head_r * 0.45, head_r * 0.75)))
	# 모자
	var hat := item_part(String(d["hat"]))
	if not hat.is_empty():
		var top := head_y + head_r * 0.82
		var hc: Color = hat["color"]
		match String(hat["model"]):
			"hat_bucket":
				var b := MeshKit.cylinder(head_r * 0.62, head_r * 0.8, hc, Vector3(0, top + head_r * 0.32, 0), head_r * 0.48, 14)
				b.rotation_degrees.z = 12
				root.add_child(b)
			"hat_flower":
				root.add_child(MeshKit.torus(head_r * 0.6, head_r * 0.82, Color("#66bb6a"), Vector3(0, top - head_r * 0.05, 0)))
				for k in 6:
					var a := TAU * float(k) / 6.0
					root.add_child(MeshKit.sphere(head_r * 0.15, hc if k % 2 == 0 else Color("#f48fb1"),
						Vector3(cos(a) * head_r * 0.72, top, sin(a) * head_r * 0.72), 0.0, 8))
			_:
				root.add_child(MeshKit.sphere(head_r * 0.74, hc, Vector3(0, head_y + head_r * 0.62, 0), 0.0, 16))
				root.add_child(MeshKit.torus(head_r * 0.66, head_r * 0.9, hc.lightened(0.35), Vector3(0, head_y + head_r * 0.6, 0)))
				root.add_child(MeshKit.sphere(head_r * 0.22, Color.WHITE, Vector3(0, head_y + head_r * 1.38, 0), 0.0, 8))
	return root
