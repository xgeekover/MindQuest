class_name CaveDiscovery
extends Node3D
## U2: 땅속 마을 관찰 자리(PLAN_U §3). 광물 여덟(돌 받침 위 큰 표본과 돋보기)과 샘 셋(맑은 샘·온천·땅속 호수).
## 누르면 한 문장 이야기가 알림으로 뜨고, 처음 본 것은 업적에 센다(광물 cave_minerals, 샘 cave_springs).
## 광물 모양은 실제 결정의 생김새를 단순하게 만든 것이다. 크기는 보기 좋게 키웠다.

const MINERALS := ["quartz", "amethyst", "pyrite", "halite", "magnetite", "fluorite", "calcite", "talc"]
const SPRINGS := ["clear", "hot", "lake"]
const NAMES := {"quartz": "수정", "amethyst": "자수정", "pyrite": "황철석", "halite": "암염", "magnetite": "자철석",
	"fluorite": "형석", "calcite": "방해석", "talc": "활석", "clear": "맑은 샘", "hot": "따뜻한 온천", "lake": "땅속 호수"}
const FACTS := {
	"quartz": "수정은 석영이라는 광물이 여섯모 기둥 모양으로 곱게 자란 거예요.",
	"amethyst": "자수정은 보랏빛을 띠는 수정이에요. 바위 속 빈 곳에 촘촘히 자라기도 해요.",
	"pyrite": "황철석은 금처럼 노랗게 반짝이지만 금이 아니에요. 주사위 모양으로 자라기도 해요.",
	"halite": "암염은 옛날 바닷물이 마르면서 생긴 소금 돌이에요. 돌은 절대로 맛보지 않아요.",
	"magnetite": "자철석은 검고 자석에 잘 붙어요. 스스로 자석처럼 쇠붙이를 끌어당기는 것도 있어요.",
	"fluorite": "형석은 초록, 보라처럼 색이 여러 가지예요. 자외선을 비추면 빛나는 것도 있어요.",
	"calcite": "방해석은 석회암을 이루는 광물이에요. 맑은 조각을 글자 위에 놓으면 글자가 두 개로 보여요.",
	"talc": "활석은 아주 무른 광물이에요. 손톱으로 긁어도 자국이 남아요.",
	"clear": "빗물이 땅속으로 스며들어 모인 물이 지하수예요. 지하수가 땅 위로 솟는 곳을 샘이라고 해요.",
	"hot": "땅속의 열로 데워진 지하수가 솟아 나오면 온천이 돼요. 뜨거울 수 있으니 함부로 손을 넣지 않아요.",
	"lake": "동굴 안으로 스며든 물이 낮은 곳에 모이면 땅속 호수가 돼요. 진짜 동굴에는 어른과 함께, 정해진 길로만 다녀요.",
}

var kind := "mineral"
var key := "quartz"
var tag: Label3D


func setup(p_key: String, pos: Vector3) -> void:
	key = p_key
	kind = "spring" if key in SPRINGS else "mineral"
	name = "%s_%s" % ["Spring" if kind == "spring" else "Mineral", key]
	position = pos
	rotation.y = atan2(-pos.x, -pos.z)   # 앞이 광장을 본다
	add_to_group("interactable")


func _ready() -> void:
	if kind == "spring":
		_build_spring()
	else:
		_build_mineral()
	tag = MeshKit.name_tag(String(NAMES[key]), 34, Color.WHITE, Color("#1f6f86") if kind == "spring" else Color("#5a3f86"))
	tag.position = Vector3(0, 2.5 if kind == "spring" else 2.75, 0)
	add_child(tag)


# ================================================================ 광물

func _build_mineral() -> void:
	var rn := Node3D.new()
	rn.add_child(MeshKit.cylinder(1.15, 0.5, Color("#8b7a8c"), Vector3(0, 0.25, 0), 0.95, 9))
	rn.add_child(MeshKit.cylinder(1.0, 0.1, Color("#b3a1b3"), Vector3(0, 0.54, 0), -1.0, 9))
	specimen(rn, key, Vector3(0, 0.58, 0))
	# 돋보기 받침
	var g := MeshKit.torus(0.27, 0.35, Color("#d9a441"), Vector3(1.25, 1.15, 0.7))
	g.rotation = Vector3(PI / 2.0 - 0.3, -0.5, 0)
	rn.add_child(g)
	var lens := MeshKit.cylinder(0.27, 0.03, Color("#c9f0ff"), Vector3(1.25, 1.15, 0.7), -1.0, 18, 0.25)
	lens.rotation = g.rotation
	rn.add_child(lens)
	DinoKit.seg(rn, Vector3(1.25, 0.0, 0.72), Vector3(1.25, 0.84, 0.72), 0.05, 0.04, Color("#8a5f3c"), 8)
	add_child(CaveKit.bake(rn))
	MeshKit.static_box(self, Vector3(1.9, 1.8, 1.9), Vector3(0, 0.9, 0))


## 표본 하나(받침 위 p). 실제 결정 모양을 단순하게.
static func specimen(n: Node3D, id: String, p: Vector3) -> void:
	match id:
		"quartz":
			CaveKit.crystals(n, p, 0.85, Color("#e6f3fb"), 0.28, 61, 6)
		"amethyst":   # 바위 껍데기 속 보라 수정
			var shell := MeshKit.sphere(0.85, Color("#6b6070"), p + Vector3(0, 0.5, -0.12), 0.0, 16)
			shell.scale = Vector3(1.1, 1.05, 0.7)
			n.add_child(shell)
			var inn := MeshKit.sphere(0.72, Color("#4d2f75"), p + Vector3(0, 0.52, 0.12), 0.1, 16)
			inn.scale = Vector3(1.05, 1.0, 0.62)
			n.add_child(inn)
			for k in 22:
				var a := float(k) * 2.4
				var r := 0.62 * sqrt((float(k) + 0.5) / 22.0)
				var q := p + Vector3(cos(a) * r, 0.52 + sin(a) * r, 0.5 - r * 0.3)
				CaveKit.crystal(n, q, Vector3(cos(a) * r * 0.7, sin(a) * r * 0.7, 1.0), 0.3 + 0.1 * float(k % 3), 0.09, Color("#a06be0") if k % 2 == 0 else Color("#c79bf5"), 0.35)
		"pyrite":   # 금빛 정육면체들
			for e in [[Vector3(0, 0.38, 0), 0.78, 0.35], [Vector3(0.5, 0.26, 0.3), 0.5, 0.9], [Vector3(-0.5, 0.24, 0.22), 0.46, -0.4], [Vector3(-0.12, 0.92, 0.05), 0.42, 0.75]]:
				var c := MeshKit.box(Vector3.ONE * float(e[1]), Color("#d8b04a"), p + (e[0] as Vector3), 0.22)
				c.rotation = Vector3(0.12, e[2], 0.08)
				n.add_child(c)
		"halite":   # 맑고 흰 네모 덩어리
			for e in [[Vector3(-0.2, 0.36, 0), 0.74, 0.1], [Vector3(0.42, 0.26, 0.16), 0.54, 0.16], [Vector3(-0.02, 0.86, -0.06), 0.46, 0.05], [Vector3(0.36, 0.66, -0.12), 0.36, 0.2], [Vector3(-0.5, 0.2, 0.45), 0.38, 0.0]]:
				var c2 := MeshKit.box(Vector3.ONE * float(e[1]), Color("#fbeef0"), p + (e[0] as Vector3), 0.12)
				c2.rotation.y = e[2]
				n.add_child(c2)
		"magnetite":   # 검은 팔면체와 붙은 쇠 클립
			for e in [[Vector3(0, 0.62, 0), 0.72], [Vector3(0.55, 0.32, 0.28), 0.42], [Vector3(-0.52, 0.34, 0.2), 0.46]]:
				_octa(n, p + (e[0] as Vector3), e[1], Color("#4a4a56"), 0.0)
			for k in 5:
				var clip := MeshKit.torus(0.055, 0.085, Color("#d7dde4"), p + Vector3(-0.35 + 0.17 * float(k), 1.05 - 0.13 * absf(float(k) - 2.0), 0.4), 0.0)
				clip.rotation = Vector3(1.2, float(k) * 0.7, 0.4)
				n.add_child(clip)
		"fluorite":   # 초록·보라 팔면체
			_octa(n, p + Vector3(-0.22, 0.62, 0), 0.68, Color("#69d6a4"), 0.32)
			_octa(n, p + Vector3(0.5, 0.42, 0.18), 0.5, Color("#a884ec"), 0.32)
			_octa(n, p + Vector3(-0.02, 0.28, 0.56), 0.34, Color("#7fd6e6"), 0.32)
		"calcite":   # 비스듬히 기운 마름모 덩어리
			for e in [[Vector3(-0.1, 0.4, 0), Vector3(0.95, 0.62, 0.72), 0.2], [Vector3(0.45, 0.26, 0.36), Vector3(0.6, 0.4, 0.46), 0.6], [Vector3(-0.05, 0.92, -0.04), Vector3(0.6, 0.4, 0.46), -0.3]]:
				var c3 := MeshKit.box(e[1], Color("#fff1cf"), Vector3.ZERO, 0.16)
				var shear := Basis(Vector3(1, 0, 0), Vector3(0.36, 1, 0), Vector3(0, 0, 1))
				c3.transform = Transform3D(Basis(Vector3.UP, e[2]) * shear * Basis.from_scale(c3.scale), p + (e[0] as Vector3))
				n.add_child(c3)
		_:   # 활석: 겹겹이 얇게 벗겨지는 부드러운 옅은 풀빛 판
			for k in 6:
				var pl := MeshKit.cylinder(0.85 - 0.09 * float(k), 0.15, Color("#dcebdc").darkened(0.05 * float(k % 2)), p + Vector3(0.05 * sin(float(k) * 2.0), 0.08 + 0.15 * float(k), 0.05 * cos(float(k) * 1.7)), -1.0, 7)
				pl.rotation = Vector3(0.05 * float(k % 3 - 1), float(k) * 0.6, 0.04)
				n.add_child(pl)


static func _octa(n: Node3D, c: Vector3, r: float, col: Color, glow: float) -> void:
	n.add_child(MeshKit.cylinder(r * 0.82, r * 0.72, col, c + Vector3(0, r * 0.36, 0), 0.01, 4, glow))
	n.add_child(MeshKit.cylinder(0.01, r * 0.72, col.darkened(0.16), c - Vector3(0, r * 0.36, 0), r * 0.82, 4, glow))


# ================================================================ 샘

func _build_spring() -> void:
	var rn := Node3D.new()
	var r := 2.3 if key != "lake" else 1.0
	if key == "lake":
		# 호숫가 나무 마루와 등불(호수 물은 마을이 그린다)
		var wn := Node3D.new()
		for k in 7:
			wn.add_child(MeshKit.box(Vector3(2.6, 0.12, 0.5), Color("#a1784f").lerp(Color("#8a5f3c"), float(k % 2)), Vector3(0, 0.0, 0.6 - 0.56 * float(k))))
		for sx in [-1.2, 1.2]:
			for z in [0.6, -1.1, -2.8]:
				wn.add_child(MeshKit.box(Vector3(0.18, 0.9, 0.18), Color("#6d4c41"), Vector3(sx, 0.1, z)))
		add_child(BlockKit.bake_blocks(wn))
		CaveKit.lantern(rn, Vector3(-1.2, 0.75, -2.8), 1.2)
		CaveKit.lantern(rn, Vector3(1.2, 0.75, -2.8), 1.2)
	else:
		var hot := key == "hot"
		for k in 13:
			var a := TAU * float(k) / 13.0
			CaveKit.rock(rn, Vector3(cos(a) * r, 0, sin(a) * r), 0.4 + 0.1 * float(k % 3), Color("#b08a72") if hot else Color("#8a8a9c"), not hot and k % 3 == 0)
		add_child(CaveKit.water_disc(r - 0.1, Vector3(0, 0.12, 0), Color("#8fe0c8") if hot else Color("#62d2ef"), 0.32, 0.88))
		if hot:
			for k in 3:   # 물가에 놓인 나무 대야와 수건
				if k == 0:
					rn.add_child(MeshKit.cylinder(0.3, 0.26, Color("#d9a86c"), Vector3(1.7, 0.45, 1.9), 0.34, 14))
					rn.add_child(MeshKit.cylinder(0.28, 0.05, Color("#a8ecd6"), Vector3(1.7, 0.56, 1.9), -1.0, 14, 0.2))
			rn.add_child(MeshKit.box(Vector3(0.55, 0.16, 0.36), Color("#ffb3bd"), Vector3(-1.75, 0.5, 1.8)))
			if not Settings.reduce_motion:
				add_child(CaveKit.steam(Vector3(0, 0.3, 0), r * 0.7))
		else:
			# 바위틈에서 솟는 물기둥과 동그란 물결
			CaveKit.rock(rn, Vector3(0, 0, -1.3), 0.95, Color("#8a8a9c"), true)
			CaveKit.rock(rn, Vector3(0.75, 0, -1.5), 0.62, Color("#7d7d90"))
			DinoKit.seg(rn, Vector3(0, 0.72, -0.72), Vector3(0, 0.16, 0.0), 0.12, 0.24, Color("#c4f3ff"), 10)
			for k in 3:
				rn.add_child(MeshKit.torus(0.45 + 0.42 * float(k), 0.5 + 0.42 * float(k), Color("#c4f3ff"), Vector3(0, 0.13, 0.05), 0.4))
			CaveKit.crystals(rn, Vector3(-1.7, 0.1, -1.5), 0.7, CaveKit.GEMS[1], 0.5, 71)
		MeshKit.static_box(self, Vector3(r * 1.75, 1.0, r * 1.75), Vector3(0, 0.5, 0))
	add_child(CaveKit.bake(rn))


func fact() -> String:
	return "%s: %s" % [String(NAMES[key]), String(FACTS[key])]


func interact_point() -> Vector3:
	return global_transform * Vector3(0, 0, 2.6 if kind == "spring" and key != "lake" else (0.6 if key == "lake" else 1.3))


func interact_radius() -> float:
	return 2.4


func interact_info() -> Dictionary:
	return {"kind": "play", "id": kind, "label": "%s 살펴보기" % String(NAMES[key])}


func interact() -> void:
	EventBus.toast.emit(fact(), "info")
	Audio.play_sfx("pop", 0.8)
	if Game.has_profile() and not Game.read_only and TownTravel.mark("cave_town", "%s_%s" % [kind, key]):
		Game.add_stat("cave_springs" if kind == "spring" else "cave_minerals")
