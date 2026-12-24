class_name DinoDecorKit
extends RefCounted
## J3 쥐라기 마을 꾸미기 소품 3D 모형(블록, 새로 만든 모양, 07_ORIGINALITY_GUIDE).
## build(model, color) → 굽은 Node3D. 바닥(y=0)에 서고 앞이 +z. 꾸미기 창 미리 보기와 마을 자리가 같은 모양을 쓴다.
## color는 소품의 주 색(CloudDecorRules.DINO_COLORS 가운데 하나). 크기는 대략 너비 2 안, 높이 3 안.
## 구름·바닷속 소품과 같은 길(CloudDecorKit.build가 쥐라기 모델이면 여기로 넘긴다).

const BONE := Color("#f4ead2")
const STONE := Color("#a39886")
const WOOD := Color("#8d6e4f")
const AMBER := Color("#f0a030")


static func _stone(n: Node3D, p: Vector3, r: float) -> void:
	var s := MeshKit.sphere(r, STONE, p, 0.0, 10)
	s.scale = Vector3(1.3, 0.65, 1.1)
	n.add_child(s)


static func build(model: String, col: Color) -> Node3D:
	var n := Node3D.new()
	var rn := Node3D.new()   # 둥근 모양 그대로 굽는 부분
	match model:
		"fossil_bench":
			# 화석 벤치: 납작 돌 앉는 자리 + 등받이는 갈비뼈처럼 휜 뼈 다섯 + 색 방석
			n.add_child(MeshKit.box(Vector3(1.8, 0.2, 0.7), STONE.lightened(0.1), Vector3(0, 0.5, 0.05)))
			for x in [-0.7, 0.7]:
				n.add_child(MeshKit.box(Vector3(0.3, 0.42, 0.55), STONE, Vector3(x, 0.21, 0.05)))
			n.add_child(MeshKit.box(Vector3(1.5, 0.1, 0.5), col, Vector3(0, 0.65, 0.08)))
			for k in 5:
				var x2 := -0.72 + 0.36 * float(k)
				DinoKit.seg(rn, Vector3(x2, 0.6, -0.25), Vector3(x2 * 1.05, 1.45, -0.42), 0.06, 0.05, BONE, 6)
			DinoSite.bone(rn, Vector3(-0.85, 1.45, -0.42), Vector3(0.85, 1.45, -0.42), 0.07, BONE)
		"egg_lamp":
			# 알 가로등: 나무 기둥 위에 빛나는 점박이 알
			n.add_child(MeshKit.cylinder(0.09, 2.2, WOOD, Vector3(0, 1.1, 0), 0.07, 8))
			_stone(n, Vector3(0, 0.12, 0), 0.32)
			var egg := MeshKit.sphere(0.32, Color("#fff6dc"), Vector3(0, 2.55, 0), 1.2, 12)
			egg.scale = Vector3(0.85, 1.15, 0.85)
			rn.add_child(egg)
			for k in 5:
				var a := TAU * float(k) / 5.0
				rn.add_child(MeshKit.sphere(0.07, col, Vector3(cos(a) * 0.25, 2.5 + 0.12 * float(k % 2), sin(a) * 0.25), 0.6, 6))
			for sx in [-1.0, 1.0]:
				var arm := MeshKit.box(Vector3(0.4, 0.06, 0.06), WOOD, Vector3(sx * 0.2, 2.2, 0))
				n.add_child(arm)
		"fern_arch":
			# 양치식물 아치: 굽은 나무 아치 둘레로 잎이 늘어진다
			for k in 9:
				var a := PI * float(k) / 8.0
				var q := Vector3(cos(a) * 0.72, 0.2 + sin(a) * 2.0, 0)
				n.add_child(MeshKit.box(Vector3(0.24, 0.42, 0.24), WOOD.lerp(col, 0.15), q))
				if k % 2 == 1:
					var leaf := MeshKit.box(Vector3(0.12, 0.04, 0.7), Color("#6fae4f").lerp(col, 0.35), q + Vector3(0, -0.2, 0.15))
					leaf.rotation.x = 0.9
					leaf.rotation.y = a
					n.add_child(leaf)
			for sx in [-1.0, 1.0]:
				DinoFlora.fern(n, Vector3(sx * 0.6, 0.0, 0.25), 0.36, sx)
		"volcano_fountain":
			# 화산 분수: 작은 돌 화산 꼭대기에서 맑은 물이 솟아 둘레 연못으로 흐른다(용암 아님)
			rn.add_child(MeshKit.cylinder(0.95, 0.25, STONE, Vector3(0, 0.12, 0), -1.0, 24))
			rn.add_child(MeshKit.cylinder(0.8, 0.06, Color("#7fd0f0"), Vector3(0, 0.27, 0), -1.0, 24, 0.2))
			rn.add_child(MeshKit.cylinder(0.6, 1.1, col.lerp(STONE, 0.4), Vector3(0, 0.8, 0), 0.22, 18))
			for k in 4:   # 비탈을 흘러내리는 물줄기
				var a2 := TAU * float(k) / 4.0
				var rill := MeshKit.box(Vector3(0.1, 0.05, 0.62), Color("#9fdcf5"), Vector3(sin(a2) * 0.42, 0.82, cos(a2) * 0.42), 0.3)
				rill.rotation.y = a2
				rill.rotation.x = 1.05
				rn.add_child(rill)
			rn.add_child(MeshKit.cylinder(0.2, 0.08, Color("#bfeaff"), Vector3(0, 1.38, 0), -1.0, 12, 0.6))
			for k in 4:
				var a := TAU * float(k) / 4.0 + 0.4
				var drop := MeshKit.sphere(0.1, Color("#bfeaff"), Vector3(cos(a) * (0.25 + 0.1 * float(k)), 1.55 + 0.12 * float(k), sin(a) * 0.2), 0.5, 8)
				rn.add_child(drop)
		"footprint_path":
			# 발자국 징검돌: 공룡 발자국 모양 돌 넷이 비스듬히 이어진다
			for k in 4:
				var p := Vector3(-0.3 + 0.6 * float(k % 2), 0.0, -0.72 + 0.48 * float(k))
				var pad := MeshKit.sphere(0.3, col.lerp(STONE, 0.3), p + Vector3(0, 0.06, 0), 0.0, 10)
				pad.scale = Vector3(1.0, 0.25, 1.1)
				rn.add_child(pad)
				for t in 3:
					var ta := -0.5 + 0.5 * float(t)
					var toe := MeshKit.sphere(0.12, col.lerp(STONE, 0.3), p + Vector3(sin(ta) * 0.38, 0.06, cos(ta) * 0.38), 0.0, 8)
					toe.scale = Vector3(0.8, 0.3, 1.6)
					toe.rotation.y = ta
					rn.add_child(toe)
		"bone_swing":
			# 뼈 그네: 큰 뼈 기둥 둘과 가로 뼈, 줄과 색 앉는 판
			for sx in [-0.85, 0.85]:
				DinoKit.seg(rn, Vector3(sx, 0.0, 0), Vector3(sx * 0.8, 2.3, 0), 0.1, 0.09, BONE, 8)
				rn.add_child(MeshKit.sphere(0.17, BONE, Vector3(sx * 0.8, 2.35, 0), 0.0, 8))
			DinoSite.bone(rn, Vector3(-0.8, 2.35, 0), Vector3(0.8, 2.35, 0), 0.09, BONE)
			for sx in [-0.3, 0.3]:
				n.add_child(MeshKit.box(Vector3(0.04, 1.45, 0.04), Color("#6d4c35"), Vector3(sx, 1.6, 0)))
			n.add_child(MeshKit.box(Vector3(0.8, 0.1, 0.36), col, Vector3(0, 0.85, 0)))
		"amber_lantern":
			# 호박 등불: 돌 받침 위 네모 나무 틀 안에 노랗게 빛나는 호박 덩어리(안에 작은 잎)
			_stone(n, Vector3(0, 0.15, 0), 0.45)
			n.add_child(MeshKit.box(Vector3(0.12, 1.5, 0.12), WOOD, Vector3(0, 0.95, 0)))
			for sx in [-0.3, 0.3]:
				for sz in [-0.3, 0.3]:
					n.add_child(MeshKit.box(Vector3(0.07, 0.8, 0.07), WOOD.darkened(0.1), Vector3(sx, 2.1, sz)))
			n.add_child(MeshKit.box(Vector3(0.72, 0.1, 0.72), col.darkened(0.15), Vector3(0, 2.55, 0)))
			n.add_child(MeshKit.box(Vector3(0.72, 0.1, 0.72), col.darkened(0.15), Vector3(0, 1.7, 0)))
			var am := MeshKit.sphere(0.27, AMBER, Vector3(0, 2.1, 0), 1.3, 12)
			am.scale = Vector3(1.0, 1.25, 1.0)
			rn.add_child(am)
			rn.add_child(MeshKit.box(Vector3(0.18, 0.02, 0.06), Color("#6a8f3a"), Vector3(0, 2.12, 0.1)))
		"dino_slide":
			# 공룡 미끄럼틀: 목이 긴 공룡 등을 따라 내려오는 미끄럼틀(새로 만든 모양). 목이 계단, 꼬리가 미끄럼판.
			var body := MeshKit.sphere(0.7, col, Vector3(0, 0.9, 0), 0.0, 14)
			body.scale = Vector3(0.9, 0.8, 1.1)
			rn.add_child(body)
			DinoKit.seg(rn, Vector3(0, 1.2, -0.5), Vector3(0, 2.4, -0.7), 0.25, 0.18, col, 10)
			var head := MeshKit.sphere(0.26, col.lightened(0.1), Vector3(0, 2.55, -0.6), 0.0, 10)
			head.scale = Vector3(0.9, 0.85, 1.3)
			rn.add_child(head)
			for ex in [-0.13, 0.13]:
				rn.add_child(MeshKit.sphere(0.05, Color("#1b1b24"), Vector3(ex, 2.62, -0.42), 0.0, 6))
			for k in 4:   # 목 옆 계단
				n.add_child(MeshKit.box(Vector3(0.5, 0.08, 0.2), WOOD, Vector3(0.45, 0.4 + 0.45 * float(k), -0.4 - 0.13 * float(k))))
			var slide := MeshKit.box(Vector3(0.55, 0.08, 1.3), col.lightened(0.3), Vector3(0, 0.72, 0.85))
			slide.rotation.x = 0.55
			n.add_child(slide)
			for sx in [-0.29, 0.29]:
				var rail := MeshKit.box(Vector3(0.06, 0.16, 1.3), col.darkened(0.2), Vector3(sx, 0.8, 0.85))
				rail.rotation.x = 0.55
				n.add_child(rail)
			for k in 4:   # 등 위 둥근 돌기
				rn.add_child(MeshKit.sphere(0.12, col.darkened(0.15), Vector3(0, 1.55 - 0.08 * float(k), -0.4 + 0.3 * float(k)), 0.0, 8))
			for p in [Vector3(-0.4, 0.25, -0.5), Vector3(0.4, 0.25, -0.5), Vector3(-0.4, 0.25, 0.5), Vector3(0.4, 0.25, 0.5)]:
				n.add_child(MeshKit.cylinder(0.14, 0.5, col.darkened(0.1), p, -1.0, 8))
		_:
			n.add_child(MeshKit.box(Vector3(0.8, 0.8, 0.8), col, Vector3(0, 0.4, 0)))
	var out := BlockKit.bake_blocks(n)
	if rn.get_child_count() > 0:
		out.add_child(MeshKit.bake(rn))
	else:
		rn.free()
	return out
