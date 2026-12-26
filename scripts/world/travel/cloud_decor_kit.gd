class_name CloudDecorKit
extends RefCounted
## C3 구름 마을 꾸미기 소품 3D 모형(블록, 새로 만든 모양, 07_ORIGINALITY_GUIDE).
## build(model, color) → 굽은 Node3D. 바닥(y=0)에 서고 앞이 +z. 꾸미기 창 미리 보기와 마을 자리가 같은 모양을 쓴다.
## color는 소품의 주 색(CloudDecorRules.COLORS 가운데 하나). 크기는 대략 너비 2 안, 높이 3 안.

const CLOUD := Color("#ffffff")
const RAINBOW := ["#ef5350", "#ffa726", "#ffee58", "#66bb6a", "#42a5f5", "#ab47bc"]


static func _puff(n: Node3D, p: Vector3, r: float) -> void:
	var s := MeshKit.sphere(r, CLOUD, p, 0.0, 12)
	s.scale = Vector3(1.25, 0.8, 1.0)
	n.add_child(s)


static func build(model: String, col: Color) -> Node3D:
	if model in CloudDecorRules.SEA_MODELS:   # O3 바닷속 마을 소품
		return SeaDecorKit.build(model, col)
	if model in CloudDecorRules.DINO_MODELS:   # J3 쥐라기 마을 소품
		return DinoDecorKit.build(model, col)
	if model in CloudDecorRules.CAVE_MODELS:   # U3 땅속 마을 소품
		return CaveDecorKit.build(model, col)
	var n := Node3D.new()
	match model:
		"bench":
			# 구름 벤치: 몽글몽글 구름 앉는 자리 + 색 등받이
			for x in [-0.6, 0.0, 0.6]:
				_puff(n, Vector3(x, 0.42, 0.05), 0.38)
			n.add_child(MeshKit.box(Vector3(1.7, 0.6, 0.16), col, Vector3(0, 0.85, -0.32)))
			for x in [-0.7, 0.7]:
				n.add_child(MeshKit.box(Vector3(0.12, 0.4, 0.12), col.darkened(0.2), Vector3(x, 0.2, 0.15)))
		"star_lamp":
			# 별 가로등: 가는 기둥 + 빛나는 별(다섯 갈래 블록)
			n.add_child(MeshKit.cylinder(0.08, 2.4, Color("#9fa8da"), Vector3(0, 1.2, 0), -1.0, 8))
			_puff(n, Vector3(0, 0.15, 0), 0.32)
			n.add_child(MeshKit.sphere(0.2, Color("#fff8d0"), Vector3(0, 2.6, 0), 1.6, 10))
			for k in 5:
				var a := TAU * float(k) / 5.0 + PI / 2.0
				var arm := MeshKit.box(Vector3(0.14, 0.38, 0.1), col, Vector3(cos(a) * 0.26, 2.6 + sin(a) * 0.26, 0), 0.9)
				arm.rotation.z = a - PI / 2.0
				n.add_child(arm)
		"balloons":
			# 풍선 다발: 구름 추 + 줄 + 둥근 풍선 다섯
			_puff(n, Vector3(0, 0.2, 0), 0.3)
			for k in 5:
				var a := TAU * float(k) / 5.0
				var top := Vector3(cos(a) * 0.42, 2.1 + 0.2 * float(k % 2), sin(a) * 0.3)
				var mid := (Vector3(0, 0.3, 0) + top) * 0.5
				var rope := MeshKit.box(Vector3(0.03, top.y - 0.3, 0.03), Color("#8e8ea6"), mid)   # 3.10.1: 흰 바닥에서도 보이는 줄
				rope.rotation.z = -atan2(top.x, top.y - 0.3)
				n.add_child(rope)
				var c := col if k % 2 == 0 else col.lightened(0.3)
				if k == 2:
					c = Color(RAINBOW[4])
				n.add_child(MeshKit.sphere(0.32, c, top + Vector3(0, 0.25, 0), 0.15, 10))
		"cotton_tree":
			# 구름 솜 나무: 하얀 줄기 + 색 솜뭉치 세 덩이
			n.add_child(MeshKit.cylinder(0.14, 1.3, Color("#d7ccc8"), Vector3(0, 0.65, 0), 0.1, 8))
			for p in [Vector3(0, 1.75, 0), Vector3(0.45, 1.45, 0.1), Vector3(-0.42, 1.5, -0.05)]:
				var s := MeshKit.sphere(0.55, col.lightened(0.25), p, 0.0, 12)
				n.add_child(s)
			n.add_child(MeshKit.sphere(0.3, CLOUD, Vector3(0.1, 2.15, 0.2), 0.0, 10))
		"pinwheel":
			# 무지개 바람개비: 막대 + 날개 넷(돌아가는 건 마을 자리가 맡음)
			n.add_child(MeshKit.cylinder(0.06, 1.9, Color("#ffffff"), Vector3(0, 0.95, 0), -1.0, 8))
			_puff(n, Vector3(0, 0.12, 0), 0.28)
			for k in 4:
				var a := PI / 2.0 * float(k)
				var blade := MeshKit.prism(Vector3(0.55, 0.5, 0.05), col if k % 2 == 0 else Color(RAINBOW[k + 1]), Vector3(cos(a) * 0.26, 1.95 + sin(a) * 0.26, 0.08))
				blade.rotation.z = a
				n.add_child(blade)
			n.add_child(MeshKit.sphere(0.08, Color("#fff8e1"), Vector3(0, 1.95, 0.12), 0.0, 8))
		"moon_swing":
			# 달 그네: 구름 기둥 둘 + 초승달 자리
			for x in [-0.85, 0.85]:
				n.add_child(MeshKit.box(Vector3(0.14, 2.3, 0.14), Color("#ede7f6"), Vector3(x, 1.15, 0)))
				_puff(n, Vector3(x, 0.15, 0), 0.3)
			n.add_child(MeshKit.box(Vector3(1.9, 0.14, 0.18), Color("#ede7f6"), Vector3(0, 2.3, 0)))
			for x in [-0.35, 0.35]:
				n.add_child(MeshKit.box(Vector3(0.03, 1.4, 0.03), Color("#ffffff"), Vector3(x, 1.6, 0)))
			for k in 7:
				var a := lerpf(-1.1, 1.1, float(k) / 6.0)
				var seg := MeshKit.box(Vector3(0.18, 0.16, 0.34), col.lightened(0.1), Vector3(sin(a) * 0.45, 0.95 - cos(a) * 0.18 + 0.18, 0), 0.25)
				seg.rotation.z = a
				n.add_child(seg)
		"candy_cart":
			# 솜사탕 수레: 바퀴 달린 수레 + 줄무늬 차양 + 솜사탕 셋
			n.add_child(MeshKit.box(Vector3(1.5, 0.7, 0.8), col, Vector3(0, 0.65, 0)))
			for x in [-0.55, 0.55]:
				var w := MeshKit.cylinder(0.24, 0.1, Color("#5d4037"), Vector3(x, 0.24, 0.42), -1.0, 12)
				w.rotation.x = PI / 2.0
				n.add_child(w)
			for x in [-0.7, 0.7]:
				n.add_child(MeshKit.box(Vector3(0.08, 1.2, 0.08), Color("#ffffff"), Vector3(x, 1.6, 0.3)))
			for k in 4:
				n.add_child(MeshKit.box(Vector3(0.42, 0.12, 1.0), Color("#ffffff") if k % 2 == 0 else col.darkened(0.15), Vector3(-0.63 + 0.42 * float(k), 2.25, 0.05)))
			for k in 3:
				var x := -0.45 + 0.45 * float(k)
				n.add_child(MeshKit.box(Vector3(0.04, 0.4, 0.04), Color("#ffffff"), Vector3(x, 1.2, 0.05)))
				n.add_child(MeshKit.sphere(0.22, [Color("#f8bbd0"), Color("#b3e5fc"), Color("#fff59d")][k], Vector3(x, 1.5, 0.05), 0.1, 10))
		_:
			# 작은 무지개 문: 반원 띠 여섯 + 구름 받침 둘
			for b in 6:
				var r := 1.05 - 0.12 * float(b)
				for k in 10:
					var am := PI * (float(k) + 0.5) / 10.0
					var seg := MeshKit.box(Vector3(0.12, r * PI / 10.0 + 0.03, 0.3), Color(RAINBOW[b]).lerp(col, 0.2), Vector3(cos(am) * r, sin(am) * r + 0.2, 0), 0.2)
					seg.rotation.z = am
					n.add_child(seg)
			for x in [-0.95, 0.95]:
				_puff(n, Vector3(x, 0.25, 0), 0.36)
	return BlockKit.bake_blocks(n)
