class_name CaveDecorKit
extends RefCounted
## U3 땅속 마을 꾸미기 소품 3D 모형(새로 만든 모양, 07_ORIGINALITY_GUIDE).
## build(model, color) → 굽은 Node3D. 바닥(y=0)에 서고 앞이 +z. 꾸미기 창 미리 보기와 마을 자리가 같은 모양을 쓴다.
## color는 소품의 주 색(CloudDecorRules.CAVE_COLORS 가운데 하나). 크기는 대략 너비 2 안, 높이 3 안.

const WOOD := Color("#9a6b44")
const STONE := Color("#a597a8")


static func build(model: String, col: Color) -> Node3D:
	var n := Node3D.new()
	var rn := Node3D.new()   # 둥근 모양 그대로 굽는 부분
	match model:
		"crystal_bench":
			# 수정 벤치: 통나무 앉는 자리 + 등받이로 선 수정 일곱 + 방석
			var log := MeshKit.cylinder(0.3, 1.8, WOOD, Vector3(0, 0.42, 0.05), -1.0, 14)
			log.rotation.z = PI / 2.0
			rn.add_child(log)
			for sx in [-0.62, 0.62]:
				n.add_child(MeshKit.box(Vector3(0.22, 0.3, 0.6), WOOD.darkened(0.25), Vector3(sx, 0.15, 0.05)))
			n.add_child(MeshKit.box(Vector3(1.4, 0.12, 0.5), col.lightened(0.35), Vector3(0, 0.74, 0.08)))
			for k in 7:
				var x := -0.75 + 0.25 * float(k)
				CaveKit.crystal(rn, Vector3(x, 0.5, -0.24), Vector3(x * 0.25, 1, -0.12), 1.25 - 0.32 * absf(x), 0.13, col.lightened(0.15 * float(k % 2)), 0.35)
		"mushroom_lamp":
			# 버섯 등불: 큰 빛 버섯 하나와 작은 버섯 둘
			CaveKit.mushroom(rn, Vector3.ZERO, 1.95, col, 0.9)
			CaveKit.mushroom(rn, Vector3(0.62, 0, 0.35), 0.72, col.lightened(0.2), 0.8)
			CaveKit.mushroom(rn, Vector3(-0.55, 0, 0.42), 0.55, Color("#ffe3a0"), 0.8)
			CaveKit.rock(rn, Vector3(0.1, 0, 0.55), 0.18, STONE)
		"root_arch":
			# 나무뿌리 아치: 꼬인 뿌리 두 줄기가 둥글게 만나고 매달린 등불
			for w in 3:
				var prev := Vector3.ZERO
				for k in 13:
					var a := PI * float(k) / 12.0
					var wob := 0.09 * sin(float(k) * 1.5 + float(w) * 2.1)
					var q := Vector3(cos(a) * (0.82 + wob), 0.05 + sin(a) * (2.15 + wob), 0.1 * cos(float(k) * 1.3 + float(w) * 2.1))
					if k > 0:
						DinoKit.seg(rn, prev, q, 0.1, 0.1, WOOD.lightened(0.06 * float(w)), 8)
					prev = q
			for k in 6:
				var a2 := PI * (float(k) + 0.5) / 6.0
				var leaf := MeshKit.sphere(0.16, Color("#8ac77a").lerp(col, 0.35), Vector3(cos(a2) * 0.95, 0.12 + sin(a2) * 2.25, 0.12), 0.0, 8)
				leaf.scale = Vector3(1.2, 0.5, 0.8)
				leaf.rotation.z = a2
				rn.add_child(leaf)
			n.add_child(MeshKit.box(Vector3(0.03, 0.3, 0.03), Color("#5d4037"), Vector3(0, 1.98, 0)))
			rn.add_child(MeshKit.cylinder(0.17, 0.32, col.lightened(0.3), Vector3(0, 1.66, 0), 0.14, 8, 1.1))
			rn.add_child(MeshKit.cylinder(0.2, 0.07, Color("#7a5230"), Vector3(0, 1.85, 0), 0.1, 8))
		"gem_path":
			# 보석 징검돌: 납작한 돌 넷에 박힌 보석
			for k in 4:
				var p := Vector3(-0.28 + 0.56 * float(k % 2), 0.0, -0.84 + 0.56 * float(k))
				rn.add_child(MeshKit.cylinder(0.4, 0.14, STONE.lightened(0.05 * float(k % 2)), p + Vector3(0, 0.07, 0), 0.36, 9))
				rn.add_child(MeshKit.cylinder(0.2, 0.09, col.lightened(0.2 * float(k % 2)), p + Vector3(0, 0.17, 0), 0.12, 6, 0.6))
				for j in 5:
					var a := TAU * float(j) / 5.0
					rn.add_child(MeshKit.sphere(0.035, Color("#fff3c4"), p + Vector3(cos(a) * 0.29, 0.145, sin(a) * 0.29), 0.6, 6))
		"glow_jar":
			# 반딧불 병: 그루터기 위 둥근 유리병 속에 반짝이는 불빛
			rn.add_child(MeshKit.cylinder(0.62, 0.5, WOOD, Vector3(0, 0.25, 0), 0.54, 14))
			rn.add_child(MeshKit.cylinder(0.5, 0.05, Color("#e3bd8c"), Vector3(0, 0.52, 0), -1.0, 14))
			var jar := MeshKit.sphere(0.52, col.lightened(0.45), Vector3(0, 1.08, 0), 0.4, 20)
			jar.scale = Vector3(1.0, 1.08, 1.0)
			rn.add_child(jar)
			rn.add_child(MeshKit.cylinder(0.3, 0.2, col.lightened(0.45), Vector3(0, 1.66, 0), -1.0, 16, 0.4))
			rn.add_child(MeshKit.cylinder(0.34, 0.14, WOOD.lightened(0.1), Vector3(0, 1.82, 0), 0.3, 14))
			for k in 12:   # 병 겉에 비친 불빛 점
				var a3 := float(k) * 2.4
				var y := -0.8 + 1.6 * (float(k) + 0.5) / 12.0
				var rr := sqrt(1.0 - y * y) * 0.53
				rn.add_child(MeshKit.sphere(0.065, Color("#fff7b8"), Vector3(cos(a3) * rr, 1.08 + y * 0.56, sin(a3) * rr), 1.6, 8))
			var bow := MeshKit.torus(0.29, 0.36, col, Vector3(0, 1.6, 0))
			rn.add_child(bow)
			for sx in [-1.0, 1.0]:
				var b := MeshKit.sphere(0.13, col, Vector3(sx * 0.14, 1.6, 0.37), 0.0, 8)
				b.scale = Vector3(1.2, 0.8, 0.45)
				rn.add_child(b)
		"mine_cart":
			# 꽃 광차: 짧은 선로 위 나무 광차에 가득 핀 꽃과 수정 하나
			for z in [-0.42, 0.42]:
				n.add_child(MeshKit.box(Vector3(2.1, 0.08, 0.08), Color("#a9aeb8"), Vector3(0, 0.12, z)))
			for k in 4:
				n.add_child(MeshKit.box(Vector3(0.2, 0.07, 1.2), WOOD.darkened(0.3), Vector3(-0.78 + 0.52 * float(k), 0.04, 0)))
			n.add_child(MeshKit.box(Vector3(1.5, 0.66, 0.95), col, Vector3(0, 0.74, 0)))
			n.add_child(MeshKit.box(Vector3(1.62, 0.12, 1.07), WOOD, Vector3(0, 1.08, 0)))
			for sx in [-0.45, 0.45]:
				for sz in [-0.5, 0.5]:
					var w2 := MeshKit.cylinder(0.24, 0.1, Color("#4a4452"), Vector3(sx, 0.36, sz), -1.0, 16)
					w2.rotation.x = PI / 2.0
					rn.add_child(w2)
					var hb := MeshKit.cylinder(0.09, 0.13, Color("#ffd54f"), Vector3(sx, 0.36, sz), -1.0, 10)
					hb.rotation.x = PI / 2.0
					rn.add_child(hb)
			for k in 10:
				var fp := Vector3(-0.6 + 0.3 * float(k % 5), 1.24 + 0.12 * float((k * 3) % 4), -0.24 + 0.46 * float(k / 5))
				rn.add_child(MeshKit.sphere(0.2, Color("#7cbf6a"), fp - Vector3(0, 0.14, 0), 0.0, 8))
				for j in 5:
					var a4 := TAU * float(j) / 5.0
					rn.add_child(MeshKit.sphere(0.075, [Color("#ffffff"), Color("#ffd1dc"), Color("#ffe082")][k % 3], fp + Vector3(cos(a4) * 0.1, 0.06, sin(a4) * 0.1), 0.05, 6))
				rn.add_child(MeshKit.sphere(0.06, Color("#ffb300"), fp + Vector3(0, 0.09, 0), 0.1, 6))
			CaveKit.crystal(rn, Vector3(0.05, 1.1, 0.0), Vector3(0.15, 1, 0), 0.95, 0.15, CaveKit.GEMS[1], 0.6)
		"spring_fountain":
			# 샘물 분수: 조약돌 못 위 돌 그릇 둘, 꼭대기 수정과 흐르는 물
			rn.add_child(MeshKit.cylinder(0.98, 0.26, STONE, Vector3(0, 0.13, 0), -1.0, 26))
			rn.add_child(MeshKit.cylinder(0.85, 0.05, Color("#6fd6ee"), Vector3(0, 0.27, 0), -1.0, 26, 0.35))
			for k in 11:
				var a5 := TAU * float(k) / 11.0
				var pb := MeshKit.sphere(0.13, col if k % 3 == 0 else STONE.darkened(0.12), Vector3(cos(a5) * 0.95, 0.28, sin(a5) * 0.95), 0.0, 8)
				pb.scale = Vector3(1.2, 0.8, 1.0)
				rn.add_child(pb)
			rn.add_child(MeshKit.cylinder(0.2, 0.75, STONE.lightened(0.1), Vector3(0, 0.6, 0), 0.15, 12))
			rn.add_child(MeshKit.cylinder(0.2, 0.22, STONE, Vector3(0, 1.0, 0), 0.6, 20))
			rn.add_child(MeshKit.cylinder(0.53, 0.04, Color("#8fe4f6"), Vector3(0, 1.11, 0), -1.0, 20, 0.4))
			CaveKit.crystal(rn, Vector3(0, 1.0, 0), Vector3.UP, 0.95, 0.15, col, 0.6)
			for k in 6:
				var a6 := TAU * float(k) / 6.0 + 0.3
				var d := Vector3(cos(a6), 0, sin(a6))
				DinoKit.seg(rn, d * 0.6 + Vector3(0, 1.1, 0), d * 0.74 + Vector3(0, 0.3, 0), 0.045, 0.065, Color("#c8f5ff"), 6)
		_:
			# 두더지 미끄럼틀: 흙 언덕을 오르는 계단과 색 미끄럼대, 꼭대기 두더지 표지
			var hill := MeshKit.sphere(0.9, Color("#a5836a"), Vector3(-0.1, 0.25, -0.55), 0.0, 18)
			hill.scale = Vector3(0.95, 1.35, 0.72)
			rn.add_child(hill)
			var gr := MeshKit.sphere(0.86, Color("#86b56c"), Vector3(-0.1, 0.42, -0.62), 0.0, 18)
			gr.scale = Vector3(0.92, 1.28, 0.66)
			rn.add_child(gr)
			for k in 6:   # 미끄럼대
				var u := (float(k) + 0.5) / 6.0
				var y2 := lerpf(1.45, 0.16, u * u * 0.35 + u * 0.65)
				var sl := MeshKit.box(Vector3(0.66, 0.1, 0.42), col.lightened(0.06 * float(k % 2)), Vector3(0.1, y2, -0.35 + 1.5 * u))
				sl.rotation.x = 0.72 if k < 5 else 0.25
				n.add_child(sl)
				for sx in [-0.36, 0.36]:
					var rail := MeshKit.box(Vector3(0.09, 0.24, 0.44), col.darkened(0.18), Vector3(0.1 + sx, y2 + 0.1, -0.35 + 1.5 * u))
					rail.rotation.x = sl.rotation.x
					n.add_child(rail)
			for k in 4:
				n.add_child(MeshKit.box(Vector3(0.34, 0.16, 0.42), WOOD.lightened(0.05 * float(k % 2)), Vector3(-0.78 + 0.13 * float(k), 0.12 + 0.34 * float(k), 0.05 - 0.13 * float(k))))
			n.add_child(MeshKit.cylinder(0.045, 0.8, WOOD, Vector3(-0.3, 1.8, -0.7), -1.0, 8))
			var head := MeshKit.sphere(0.27, Color("#8d6e63"), Vector3(-0.3, 2.3, -0.7), 0.0, 14)
			rn.add_child(head)
			var nose := MeshKit.sphere(0.075, Color("#ff8fa3"), Vector3(-0.3, 2.26, -0.42), 0.0, 8)
			rn.add_child(nose)
			for sx in [-0.1, 0.1]:
				rn.add_child(MeshKit.sphere(0.035, CaveFolk.EYE, Vector3(-0.3 + sx, 2.37, -0.47), 0.0, 6))
			rn.add_child(MeshKit.cylinder(0.3, 0.04, Color("#ffb300"), Vector3(-0.3, 2.43, -0.7), -1.0, 16))
			var hat := MeshKit.sphere(0.25, Color("#ffca28"), Vector3(-0.3, 2.44, -0.7), 0.0, 14)
			hat.scale = Vector3(1, 0.65, 1)
			rn.add_child(hat)
	var out := BlockKit.bake_blocks(n)
	if rn.get_child_count() > 0:
		out.add_child(CaveKit.bake(rn))
	else:
		rn.free()
	return out
