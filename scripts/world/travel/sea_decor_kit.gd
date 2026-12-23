class_name SeaDecorKit
extends RefCounted
## O3 바닷속 마을 꾸미기 소품 3D 모형(블록, 새로 만든 모양, 07_ORIGINALITY_GUIDE).
## build(model, color) → 굽은 Node3D. 바닥(y=0)에 서고 앞이 +z. 꾸미기 창 미리 보기와 마을 자리가 같은 모양을 쓴다.
## color는 소품의 주 색(CloudDecorRules.SEA_COLORS 가운데 하나). 크기는 대략 너비 2 안, 높이 3 안.
## 구름 소품과 같은 길(CloudDecorKit.build가 바닷속 모델이면 여기로 넘긴다).

const SAND := Color("#c9b48a")
const ROCK := Color("#6f8790")
const KELP := Color("#3f9a62")
const GOLD := Color("#f2c14e")


static func _rock(n: Node3D, p: Vector3, r: float) -> void:
	var s := MeshKit.sphere(r, ROCK, p, 0.0, 10)
	s.scale = Vector3(1.3, 0.7, 1.1)
	n.add_child(s)


static func build(model: String, col: Color) -> Node3D:
	var n := Node3D.new()
	match model:
		"shell_chair":
			# 조개 의자: 부채꼴 조개 등받이(골 일곱) + 둥근 앉는 자리
			n.add_child(MeshKit.cylinder(0.75, 0.36, col.darkened(0.15), Vector3(0, 0.18, 0.1), -1.0, 16))
			n.add_child(MeshKit.cylinder(0.7, 0.12, col.lightened(0.25), Vector3(0, 0.42, 0.1), -1.0, 16))
			for k in 7:
				var a := lerpf(-1.2, 1.2, float(k) / 6.0)
				var rib := MeshKit.box(Vector3(0.26, 1.3, 0.14), col if k % 2 == 0 else col.lightened(0.2), Vector3(sin(a) * 0.55, 0.95 + cos(a) * 0.35, -0.45))
				rib.rotation.z = -a * 0.8
				n.add_child(rib)
			n.add_child(MeshKit.sphere(0.12, Color("#fff8f0"), Vector3(0, 0.55, 0.55), 0.3, 10))   # 작은 진주
		"starfish_lamp":
			# 불가사리 등불: 바위 받침 + 해초 감긴 기둥 + 빛나는 불가사리
			_rock(n, Vector3(0, 0.12, 0), 0.42)
			n.add_child(MeshKit.cylinder(0.08, 2.3, Color("#8d6e63"), Vector3(0, 1.2, 0), -1.0, 8))
			for k in 4:
				n.add_child(MeshKit.box(Vector3(0.2, 0.08, 0.2), KELP, Vector3(0, 0.6 + 0.4 * float(k), 0)))
			n.add_child(MeshKit.sphere(0.18, Color("#fff4c2"), Vector3(0, 2.5, 0), 1.6, 10))
			for k in 5:
				var a := TAU * float(k) / 5.0 + PI / 2.0
				var arm := MeshKit.box(Vector3(0.18, 0.42, 0.12), col, Vector3(cos(a) * 0.3, 2.5 + sin(a) * 0.3, 0), 0.9)
				arm.rotation.z = a - PI / 2.0
				n.add_child(arm)
		"bubble_pillar":
			# 거품 기둥: 색 테 두른 바위 받침에서 크고 작은 거품이 줄지어 오른다
			_rock(n, Vector3(0, 0.15, 0), 0.5)
			n.add_child(MeshKit.cylinder(0.55, 0.12, col, Vector3(0, 0.36, 0), -1.0, 16))
			n.add_child(MeshKit.cylinder(0.32, 0.1, col.lightened(0.3), Vector3(0, 0.46, 0), -1.0, 16))
			var bub := [[0.0, 0.8, 0.22], [0.12, 1.25, 0.18], [-0.1, 1.65, 0.24], [0.08, 2.1, 0.16], [-0.05, 2.45, 0.2], [0.1, 2.85, 0.13]]
			for b in bub:
				n.add_child(MeshKit.sphere(float(b[2]), Color("#d8f6ff").lerp(col, 0.15), Vector3(float(b[0]), float(b[1]), 0.05), 0.5, 10))
		"coral_tree":
			# 산호 나무: 굵은 줄기에서 갈래갈래 뻗은 가지, 끝은 동글
			n.add_child(MeshKit.cylinder(0.18, 1.0, col.darkened(0.1), Vector3(0, 0.5, 0), 0.14, 8))
			var tips := [Vector3(0.6, 1.6, 0.1), Vector3(-0.55, 1.75, -0.1), Vector3(0.15, 2.3, 0.15), Vector3(-0.2, 1.3, 0.45), Vector3(0.35, 1.2, -0.45)]
			for tp in tips:
				var mid := Vector3(tp.x * 0.5, 1.0 + (tp.y - 1.0) * 0.5, tp.z * 0.5)
				var br := MeshKit.box(Vector3(0.16, Vector3(0, 1.0, 0).distance_to(tp), 0.16), col, mid)
				br.rotation.z = -atan2(tp.x, tp.y - 1.0)
				br.rotation.x = atan2(tp.z, tp.y - 1.0)
				n.add_child(br)
				n.add_child(MeshKit.sphere(0.17, col.lightened(0.25), tp, 0.0, 8))
			_rock(n, Vector3(0.4, 0.1, 0.3), 0.25)
		"kelp":
			# 해초 숲: 흔들리는 해초 다섯 줄기(잎마다 살짝 꺾임) + 둘레 조약돌, 꼭대기에 색 꽃방울
			for k in 5:
				var x := -0.6 + 0.3 * float(k)
				var z := 0.15 * sin(float(k) * 1.7)
				var h := 1.8 + 0.5 * float((k * 3) % 4) * 0.5
				var segs := 5
				for j in segs:
					var y := h * (float(j) + 0.5) / float(segs)
					var leaf := MeshKit.box(Vector3(0.2, h / float(segs) + 0.04, 0.08), KELP.lerp(Color("#6cc27f"), float(j) / float(segs)), Vector3(x + sin(float(j) * 0.9 + float(k)) * 0.08, y, z))
					leaf.rotation.z = sin(float(j) * 1.3 + float(k)) * 0.18
					n.add_child(leaf)
				n.add_child(MeshKit.sphere(0.1, col, Vector3(x, h + 0.08, z), 0.4, 8))
			for k in 4:
				_rock(n, Vector3(-0.7 + 0.46 * float(k), 0.06, 0.45), 0.14)
		"treasure":
			# 보물 상자: 나무 상자 + 색 띠·자물쇠, 반쯤 열린 뚜껑, 금화 더미
			n.add_child(MeshKit.box(Vector3(1.4, 0.8, 0.9), Color("#8d5a3b"), Vector3(0, 0.4, 0)))
			for x in [-0.55, 0.55]:
				n.add_child(MeshKit.box(Vector3(0.12, 0.84, 0.94), col, Vector3(x, 0.4, 0)))
			n.add_child(MeshKit.box(Vector3(1.3, 0.12, 0.8), GOLD, Vector3(0, 0.82, 0)))
			var lid := MeshKit.box(Vector3(1.44, 0.18, 0.92), Color("#9c6644"), Vector3(0, 1.15, -0.42))
			lid.rotation.x = -1.0
			n.add_child(lid)
			n.add_child(MeshKit.box(Vector3(0.22, 0.26, 0.08), GOLD, Vector3(0, 0.62, 0.47), 0.3))
			for k in 7:
				var a := float(k) * 0.9
				var coin := MeshKit.cylinder(0.12, 0.04, GOLD, Vector3(0.75 + cos(a) * 0.22, 0.04 + 0.04 * float(k % 3), 0.45 + sin(a) * 0.18), -1.0, 10)
				n.add_child(coin)
			n.add_child(MeshKit.sphere(0.1, Color("#fff8f0"), Vector3(-0.2, 0.92, 0.1), 0.3, 8))
		"turtle_slide":
			# 거북 미끄럼틀: 둥근 등딱지(무늬 색) 위로 오르는 계단, 머리 쪽으로 내려오는 미끄럼판
			var shell := MeshKit.sphere(0.95, col.darkened(0.1), Vector3(0, 0.55, 0), 0.0, 16)
			shell.scale = Vector3(1.0, 0.75, 1.15)
			n.add_child(shell)
			for k in 5:
				var a := TAU * float(k) / 5.0
				n.add_child(MeshKit.box(Vector3(0.34, 0.08, 0.34), col.lightened(0.25), Vector3(cos(a) * 0.45, 1.18, sin(a) * 0.5)))
			n.add_child(MeshKit.sphere(0.32, Color("#8bc49a"), Vector3(0, 0.45, 1.25), 0.0, 12))   # 머리
			for ex in [-0.13, 0.13]:
				n.add_child(MeshKit.box(Vector3(0.07, 0.09, 0.04), Color("#1b2a2a"), Vector3(ex, 0.55, 1.52)))
			for p in [Vector3(-0.75, 0.15, 0.6), Vector3(0.75, 0.15, 0.6), Vector3(-0.75, 0.15, -0.6), Vector3(0.75, 0.15, -0.6)]:
				n.add_child(MeshKit.sphere(0.22, Color("#8bc49a"), p, 0.0, 10))
			for k in 4:
				n.add_child(MeshKit.box(Vector3(0.6, 0.12, 0.28), Color("#d7ccc8"), Vector3(0, 0.15 + 0.27 * float(k), -1.35 + 0.22 * float(k))))
			var slide := MeshKit.box(Vector3(0.62, 0.08, 1.4), Color("#ffe082"), Vector3(0.95, 0.65, 0.35))
			slide.rotation.x = 0.55
			slide.rotation.y = 0.5
			n.add_child(slide)
		_:
			# 고래 분수: 둥근 고래 몸 + 꼬리 + 머리 위로 솟는 물줄기(물방울)
			var body := MeshKit.sphere(0.75, col, Vector3(0, 0.75, 0), 0.0, 16)
			body.scale = Vector3(1.0, 0.85, 1.35)
			n.add_child(body)
			var belly := MeshKit.sphere(0.6, Color("#f4efe6"), Vector3(0, 0.55, 0.25), 0.0, 14)
			belly.scale = Vector3(0.9, 0.6, 1.2)
			n.add_child(belly)
			for sx in [-1.0, 1.0]:
				var tail := MeshKit.box(Vector3(0.5, 0.1, 0.32), col.darkened(0.1), Vector3(sx * 0.28, 1.05, -1.15))
				tail.rotation.y = sx * 0.5
				tail.rotation.z = sx * 0.3
				n.add_child(tail)
			for ex in [-0.42, 0.42]:
				n.add_child(MeshKit.box(Vector3(0.08, 0.1, 0.04), Color("#1b2a2a"), Vector3(ex, 0.95, 0.8)))
			for k in 6:
				var y := 1.45 + 0.25 * float(k)
				var r := 0.12 - 0.012 * float(k)
				for q in [-1, 0, 1]:
					n.add_child(MeshKit.sphere(r, Color("#bfeaff"), Vector3(0.12 * float(q) * float(k) * 0.3, y - absf(float(q)) * 0.06 * float(k), 0.35), 0.6, 8))
	return BlockKit.bake_blocks(n)
