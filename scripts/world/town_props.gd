class_name TownProps
extends RefCounted
## 마을 발전도 단계에서 생기는 소품 모양(E2). 장식 아이템 모양(MeshKit.decor_model)을 재사용하고,
## 마을에만 있는 꽃수레·문구점·광장 깃발·축제 불빛을 더한다. 굽기(MeshKit.bake)는 부르는 쪽이 단계별로 한 번 한다.


static func parts(model: String) -> Node3D:
	match model:
		"flower_cart":
			return _flower_cart()
		"shop":
			return _shop()
		"banners":
			return _banners()
		"festival":
			return _festival()
		_:
			return MeshKit._decor_parts(model)


static func _flower_cart() -> Node3D:
	var n := Node3D.new()
	n.add_child(MeshKit.box(Vector3(1.6, 0.6, 1.0), Color("#a1785a"), Vector3(0, 0.75, 0)))
	n.add_child(MeshKit.box(Vector3(1.7, 0.08, 1.1), Color("#6d4c41"), Vector3(0, 1.08, 0)))
	for x in [-0.55, 0.55]:
		var w := MeshKit.cylinder(0.35, 0.12, Color("#5d4037"), Vector3(x, 0.35, 0.56), -1.0, 12)
		w.rotation_degrees = Vector3(90, 0, 0)
		n.add_child(w)
		var w2 := MeshKit.cylinder(0.35, 0.12, Color("#5d4037"), Vector3(x, 0.35, -0.56), -1.0, 12)
		w2.rotation_degrees = Vector3(90, 0, 0)
		n.add_child(w2)
	n.add_child(MeshKit.flower_patch(Vector3(-0.4, 1.1, 0), [Color("#ff6f91"), Color("#ffd54f"), Color("#ffffff")]))
	n.add_child(MeshKit.flower_patch(Vector3(0.4, 1.1, 0), [Color("#ba68c8"), Color("#ff8a65")]))
	n.add_child(MeshKit.cylinder(0.05, 1.5, Color("#eceff1"), Vector3(0.75, 1.75, 0), -1.0, 6))
	n.add_child(MeshKit.cone(1.0, 0.5, Color("#ec6f9b"), Vector3(0.75, 2.6, 0), 12))
	return n


static func _shop() -> Node3D:
	var n := Node3D.new()
	n.add_child(MeshKit.box(Vector3(4.4, 0.3, 3.6), Color("#d7ccc8"), Vector3(0, 0.15, 0)))
	n.add_child(MeshKit.box(Vector3(4.0, 2.8, 3.2), Color("#fff3e0"), Vector3(0, 1.7, 0)))
	n.add_child(MeshKit.prism(Vector3(4.6, 1.2, 3.8), Color("#5c6bc0"), Vector3(0, 3.7, 0)))
	# 줄무늬 차양(앞면 +z)
	for i in 6:
		var col := Color("#ef5350") if i % 2 == 0 else Color("#fafafa")
		n.add_child(MeshKit.box(Vector3(0.66, 0.08, 0.9), col, Vector3(-1.65 + i * 0.66, 2.75, 1.95)))
	n.add_child(MeshKit.box(Vector3(1.1, 1.9, 0.1), Color("#6d4c41"), Vector3(-0.9, 1.25, 1.62)))
	n.add_child(MeshKit.box(Vector3(1.4, 1.0, 0.1), Color("#fff3b0"), Vector3(0.9, 1.6, 1.62), 0.6))
	n.add_child(MeshKit.box(Vector3(2.6, 0.5, 0.08), Color("#ffca28"), Vector3(0, 3.2, 1.66)))
	# 창가의 연필 모양 장식
	n.add_child(MeshKit.cylinder(0.12, 1.0, Color("#ffd54f"), Vector3(2.3, 0.8, 1.3), -1.0, 6))
	n.add_child(MeshKit.cone(0.12, 0.3, Color("#ffcc80"), Vector3(2.3, 1.45, 1.3), 6))
	return n


## 광장 둘레(길과 길 사이 6곳)의 깃대와 깃발.
static func _banners() -> Node3D:
	var n := Node3D.new()
	var cols := [Color("#ef5350"), Color("#ffca28"), Color("#66bb6a"), Color("#42a5f5"), Color("#ab47bc"), Color("#ff7043")]
	for i in 6:
		var a := deg_to_rad(-60.0 + 60.0 * i)
		var p := Vector3(cos(a) * 7.9, 0, sin(a) * 7.9)
		n.add_child(MeshKit.cylinder(0.07, 3.6, Color("#eceff1"), p + Vector3(0, 1.8, 0), -1.0, 6))
		n.add_child(MeshKit.sphere(0.12, Color("#ffd54f"), p + Vector3(0, 3.65, 0), 0.0, 8))
		var flag := MeshKit.box(Vector3(0.05, 0.7, 1.0), cols[i], p + Vector3(0, 3.1, 0.5))
		flag.rotation.y = -a
		n.add_child(flag)
	return n


## 축제 불빛: 광장 위를 두르는 작은 전구 줄(색마다 한 재질이라 드로우콜은 색 수만큼).
static func _festival() -> Node3D:
	var n := Node3D.new()
	var cols := [Color("#ff8a80"), Color("#ffe57f"), Color("#b9f6ca"), Color("#80d8ff"), Color("#ea80fc")]
	var count := 30
	for i in count:
		var a := TAU * float(i) / float(count)
		var sag := 0.35 * absf(sin(a * 3.0))
		n.add_child(MeshKit.sphere(0.13, cols[i % cols.size()], Vector3(cos(a) * 7.9, 3.4 - sag, sin(a) * 7.9), 1.6, 8))
	# 등불 기둥 위 별 장식
	n.add_child(MeshKit.torus(1.15, 1.3, Color("#ffe082"), Vector3(0, 5.0, 0), 1.2))
	return n
