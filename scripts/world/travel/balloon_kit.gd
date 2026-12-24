class_name BalloonKit
extends RefCounted
## C1 열기구 블록 모델(PLAN_C). 열기구 타기 장면·구름 마을 정류장·마인드 타운 열기구 정류장(3.12.1)이 같은 모양을 쓴다.
## 둥근 풍선(층층 원기둥을 쌓아 둥글게, 세로 줄무늬 색), 줄 네 가닥, 버너, 고리버들 바구니. 외부 파일 없이 코드로 만든다.
## build()는 {"root", "flame", "basket_top"}를 돌려준다. 바구니 바닥이 원점이다.

const BASKET := Vector3(1.5, 1.0, 1.5)
const ENVELOPE_Y := 4.6
const ENVELOPE_R := 2.3
const COLORS := ["#ef5350", "#ffca28", "#42a5f5", "#66bb6a", "#ab47bc", "#ffa726"]
## 바구니 안에 선 사람 발 높이(바구니 바닥 기준)
const FLOOR_Y := 0.12


static func build(colors: Array = [], sc := 1.0) -> Dictionary:
	var cols := colors if not colors.is_empty() else COLORS
	var root := Node3D.new()
	root.name = "Balloon"
	root.add_child(_assemble(cols))
	var flame := MeshKit.cone(0.16, 0.5, Color("#ffb300"), Vector3(0, BASKET.y + 1.35, 0), 8)
	var fm := StandardMaterial3D.new()
	fm.albedo_color = Color("#ffcc33")
	fm.emission_enabled = true
	fm.emission = Color("#ff9800")
	fm.emission_energy_multiplier = 2.0
	flame.material_override = fm
	flame.name = "Flame"
	root.add_child(flame)
	root.scale = Vector3.ONE * sc
	return {"root": root, "flame": flame, "basket_top": BASKET.y}


## 풍선 모양: 아래(0)는 좁고, 0.55쯤에서 가장 넓고, 위(1)는 둥글게 닫힌다.
static func _radius_at(f: float) -> float:
	if f < 0.55:
		var k := f / 0.55
		return lerpf(0.42, ENVELOPE_R, sin(k * PI * 0.5))
	var k2 := (f - 0.55) / 0.45
	return ENVELOPE_R * sqrt(maxf(0.0, 1.0 - k2 * k2))


## 바구니·줄·버너와 둥근 풍선(층마다 색 띠, 가로 줄무늬)을 한 덩어리로 굽는다.
static func _assemble(cols: Array) -> Node3D:
	var n := Node3D.new()
	var wicker := Color("#a1714a")
	n.add_child(MeshKit.box(Vector3(BASKET.x, 0.1, BASKET.z), wicker.darkened(0.2), Vector3(0, 0.05, 0)))
	for k in 4:
		var a := PI / 2.0 * float(k)
		var dir := Vector3(sin(a), 0, cos(a))
		for row in 4:
			var w := MeshKit.box(Vector3(BASKET.x + 0.02, 0.22, 0.1), wicker.lightened(0.07 * float(row % 2)), dir * (BASKET.x * 0.5) + Vector3(0, 0.15 + 0.24 * float(row), 0))
			w.rotation.y = a
			n.add_child(w)
	for cx in [-1.0, 1.0]:
		for cz in [-1.0, 1.0]:
			n.add_child(MeshKit.box(Vector3(0.1, BASKET.y + 0.05, 0.1), Color("#6d4c41"), Vector3(cx * BASKET.x * 0.5, BASKET.y * 0.5, cz * BASKET.z * 0.5)))
	n.add_child(MeshKit.box(Vector3(BASKET.x + 0.16, 0.1, BASKET.z + 0.16), Color("#6d4c41"), Vector3(0, BASKET.y + 0.02, 0)))
	var top_y := ENVELOPE_Y - ENVELOPE_R * 1.05
	for cx in [-1.0, 1.0]:
		for cz in [-1.0, 1.0]:
			var a := Vector3(cx * BASKET.x * 0.45, BASKET.y, cz * BASKET.z * 0.45)
			var b := Vector3(cx * 0.36, top_y + 0.05, cz * 0.36)
			var rope := MeshKit.box(Vector3(0.04, 0.04, a.distance_to(b)), Color("#5d4037"), (a + b) * 0.5)
			rope.look_at_from_position((a + b) * 0.5, b, Vector3.UP if absf((b - a).normalized().y) < 0.99 else Vector3.RIGHT)
			n.add_child(rope)
	n.add_child(MeshKit.box(Vector3(0.5, 0.14, 0.5), Color("#546e7a"), Vector3(0, BASKET.y + 0.75, 0)))
	n.add_child(MeshKit.cylinder(0.12, 0.3, Color("#90a4ae"), Vector3(0, BASKET.y + 0.95, 0), -1.0, 8))
	var layers := 12
	for i in layers:
		var f0 := float(i) / float(layers)
		var f1 := float(i + 1) / float(layers)
		var y0 := top_y + f0 * ENVELOPE_R * 2.05
		var y1 := top_y + f1 * ENVELOPE_R * 2.05
		var col := Color(cols[i % cols.size()])
		n.add_child(MeshKit.cylinder(_radius_at(f0), y1 - y0, col, Vector3(0, (y0 + y1) * 0.5, 0), _radius_at(f1), 20))
	# 꼭대기 단추
	n.add_child(MeshKit.cylinder(0.3, 0.08, Color("#fff8e1"), Vector3(0, top_y + ENVELOPE_R * 2.05, 0), -1.0, 12))
	var baked := MeshKit.bake(n)
	baked.name = "Body"
	return baked
