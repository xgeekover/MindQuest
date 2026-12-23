class_name WaterwayBoard
extends Node3D
## D3 오아시스 물길 잇기 3D 판(WaterwayRules 한 판). 모래 판 위에 돌 물길 조각이 놓이고,
## 왼쪽 샘에서 물이 들어와 이어진 조각마다 파란 물이 차오르며, 오른쪽 야자나무까지 이어지면 나무가 푸르게 살아난다.
## rotate_at(c): 그 조각을 90° 돌린다(움직임 줄이기면 바로, 아니면 부드럽게). 바위·네 갈래는 돌지 않는다.

signal changed

const TILE := 1.0
const STONE := Color("#c4945a")   # 3.10.1: 바탕보다 진하게(조각이 바탕에 묻히지 않게)
const GROOVE := Color("#55657a")   # 3.10.1: 빈 물길은 청회색(물이 지나갈 길이 보이게)

var lv: Dictionary = {}
var rots: Array = []
var wet := {}
var moves := 0
var _tiles := {}        # Vector2i → Node3D(돌아가는 조각)
var _water := {}        # Vector2i → Array[MeshInstance3D]
var _target := {}       # Vector2i → 목표 각도
var _water_mat: StandardMaterial3D
var _palm_live: Node3D
var _palm_dry: Node3D
var _outlet: MeshInstance3D


func setup(level: Dictionary, p_rots: Array = []) -> void:
	lv = level
	rots = p_rots if not p_rots.is_empty() else WaterwayRules.start_rots(level)


func _ready() -> void:
	name = "WaterwayBoard"
	_water_mat = StandardMaterial3D.new()
	_water_mat.albedo_color = Color("#4fc3f7")
	_water_mat.emission_enabled = true
	_water_mat.emission = Color("#7fdcff")
	_water_mat.emission_energy_multiplier = 0.35
	_water_mat.roughness = 0.08
	_water_mat.metallic = 0.2
	var w := int(lv["w"])
	var h := int(lv["h"])
	# 판 바닥(모래 틀)
	var frame := Node3D.new()
	frame.add_child(MeshKit.box(Vector3(w * TILE + 0.5, 0.16, h * TILE + 0.5), Color("#7a5a3c"), Vector3(0, -0.02, 0)))
	frame.add_child(MeshKit.box(Vector3(w * TILE + 0.3, 0.04, h * TILE + 0.3), Color("#e2c48c"), Vector3(0, 0.07, 0)))
	add_child(MeshKit.bake(frame))
	for y in h:
		for x in w:
			var c := Vector2i(x, y)
			var t := _build_tile(WaterwayRules.kind_at(lv, c), c)
			t.position = center_of(c)
			t.rotation.y = -float(rots[y][x]) * PI / 2.0
			_target[c] = t.rotation.y
			add_child(t)
			_tiles[c] = t
	_build_spring()
	_build_palm()
	refresh()


func center_of(c: Vector2i) -> Vector3:
	var w := int(lv["w"])
	var h := int(lv["h"])
	return Vector3((float(c.x) - float(w - 1) * 0.5) * TILE, 0.09, (float(c.y) - float(h - 1) * 0.5) * TILE)


func _arm_pos(d: int, dist: float) -> Vector3:
	var v: Vector2i = WaterwayRules.DIRS[d]
	return Vector3(float(v.x), 0, float(v.y)) * dist


func _build_tile(kind: String, c: Vector2i) -> Node3D:
	var n := Node3D.new()
	n.name = "Tile_%d_%d" % [c.x, c.y]
	if kind == "rock":
		var r := Node3D.new()
		r.add_child(MeshKit.box(Vector3(0.9, 0.12, 0.9), Color("#cdb184"), Vector3(0, 0.06, 0)))
		var b := MeshKit.sphere(0.36, Color("#a1714a"), Vector3(0.02, 0.24, 0), 0.0, 10)
		b.scale = Vector3(1.15, 0.8, 1.0)
		r.add_child(b)
		r.add_child(MeshKit.sphere(0.18, Color("#8d6e4f"), Vector3(-0.24, 0.16, 0.22), 0.0, 8))
		n.add_child(MeshKit.bake(r))
		return n
	var stone := Node3D.new()
	stone.add_child(MeshKit.box(Vector3(0.92, 0.18, 0.92), STONE.darkened(0.04 * float((c.x + c.y) % 2)), Vector3(0, 0.09, 0)))
	# 가운데 홈과 열린 쪽마다 홈 줄
	stone.add_child(MeshKit.box(Vector3(0.34, 0.03, 0.34), GROOVE, Vector3(0, 0.185, 0)))
	var arms: Array = []
	for d in WaterwayRules.BASE[kind]:
		var dd := int(d)
		var horiz: bool = dd == 1 or dd == 3
		var sz := Vector3(0.3, 0.03, 0.34) if not horiz else Vector3(0.34, 0.03, 0.3)
		stone.add_child(MeshKit.box(sz, GROOVE, _arm_pos(dd, 0.29) + Vector3(0, 0.185, 0)))
		# 홈 양쪽 돌 턱
		for s in [-1.0, 1.0]:
			var off := Vector3(s * 0.2, 0, 0) if not horiz else Vector3(0, 0, s * 0.2)
			stone.add_child(MeshKit.box(Vector3(0.06, 0.06, 0.4) if not horiz else Vector3(0.4, 0.06, 0.06), STONE.lightened(0.08), _arm_pos(dd, 0.27) + off + Vector3(0, 0.21, 0)))
		arms.append(dd)
	n.add_child(MeshKit.bake(stone))
	# 물(가운데 + 열린 쪽 줄)을 메시 하나로 합친다(조각 하나 = 물 그리기 한 번)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.append_from(_water_box(Vector3(0.3, 0.03, 0.3)), 0, Transform3D(Basis.IDENTITY, Vector3(0, 0.205, 0)))
	for dd in arms:
		var horiz: bool = dd == 1 or dd == 3
		st.append_from(_water_box(Vector3(0.26, 0.03, 0.34) if not horiz else Vector3(0.34, 0.03, 0.26)), 0,
				Transform3D(Basis.IDENTITY, _arm_pos(dd, 0.29) + Vector3(0, 0.205, 0)))
	var wm := MeshInstance3D.new()
	wm.name = "Water"
	wm.mesh = st.commit()
	wm.material_override = _water_mat
	n.add_child(wm)
	var waters: Array = [wm]
	_water[c] = waters
	return n


func _water_box(sz: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = sz
	return b


func _build_spring() -> void:
	var c := Vector2i(0, int(lv["src"]))
	var p := center_of(c) + Vector3(-TILE * 0.95, 0, 0)
	var n := Node3D.new()
	n.add_child(MeshKit.cylinder(0.42, 0.34, Color("#b8946a"), p + Vector3(0, 0.17, 0), -1.0, 14))
	n.add_child(MeshKit.box(Vector3(0.5, 0.18, 0.3), Color("#b8946a"), p + Vector3(0.42, 0.12, 0)))
	add_child(MeshKit.bake(n))
	var water := MeshKit.cylinder(0.34, 0.04, Color("#4fc3f7"), p + Vector3(0, 0.33, 0), -1.0, 14)
	water.material_override = _water_mat
	add_child(water)
	var inlet := MeshInstance3D.new()
	inlet.mesh = _water_box(Vector3(0.5, 0.03, 0.2))
	inlet.material_override = _water_mat
	inlet.position = p + Vector3(0.42, 0.22, 0)
	add_child(inlet)
	var tag := MeshKit.name_tag("샘", 30)
	tag.position = p + Vector3(0, 0.9, 0)
	add_child(tag)


func _build_palm() -> void:
	var c := Vector2i(int(lv["w"]) - 1, int(lv["dst"]))
	var p := center_of(c) + Vector3(TILE * 1.0, 0, 0)
	var dry := Node3D.new()
	DesertTownRegion.palm(dry, p, 0.42)
	_palm_dry = _recolor(MeshKit.bake(dry), Color("#8f7a4c"))   # 3.10.1: 시든 야자는 마른 올리브·갈색
	add_child(_palm_dry)
	var live := Node3D.new()
	DesertTownRegion.palm(live, p, 0.5)
	live.add_child(MeshKit.cylinder(0.4, 0.04, Color("#7cb342"), p + Vector3(0, 0.03, 0), -1.0, 14))
	_palm_live = MeshKit.bake(live)
	add_child(_palm_live)
	_outlet = MeshInstance3D.new()
	_outlet.mesh = _water_box(Vector3(0.5, 0.03, 0.2))
	_outlet.material_override = _water_mat
	_outlet.position = center_of(c) + Vector3(TILE * 0.6, 0.12, 0)
	add_child(_outlet)
	var tag := MeshKit.name_tag("야자나무", 30)
	tag.position = p + Vector3(0, 2.0, 0)
	add_child(tag)


## 마른 나무: 구운 메시의 꼭짓점 색을 한 가지 갈색으로(잎이 마른 모습)
func _recolor(baked: Node3D, col: Color) -> Node3D:
	for ch in baked.get_children():
		if ch is MeshInstance3D:
			var m := StandardMaterial3D.new()
			m.albedo_color = col
			m.roughness = 0.9
			(ch as MeshInstance3D).material_override = m
	return baked


func palm_point() -> Vector3:
	var c := Vector2i(int(lv["w"]) - 1, int(lv["dst"]))
	return global_transform * (center_of(c) + Vector3(TILE * 1.0, 1.2, 0))


## 물이 닿는 칸·나무 모습을 다시 그린다.
func refresh() -> void:
	wet = WaterwayRules.flow(lv, rots)
	for c in _water.keys():
		for wm in _water[c]:
			(wm as MeshInstance3D).visible = wet.has(c)
	var ok := solved()
	_palm_live.visible = ok
	_palm_dry.visible = not ok
	_outlet.visible = ok


func solved() -> bool:
	return WaterwayRules.solved(lv, rots)


## 조각 하나를 돌린다. 돌릴 수 없으면 false.
func rotate_at(c: Vector2i) -> bool:
	if not _tiles.has(c) or not WaterwayRules.can_rotate(WaterwayRules.kind_at(lv, c)):
		return false
	rots[c.y][c.x] = (int(rots[c.y][c.x]) + 1) % 4
	moves += 1
	_target[c] = float(_target[c]) - PI / 2.0
	if Settings.reduce_motion or not is_inside_tree():
		(_tiles[c] as Node3D).rotation.y = _target[c]
	refresh()
	changed.emit()
	return true


func _process(delta: float) -> void:
	for c in _tiles.keys():
		var t: Node3D = _tiles[c]
		var goal: float = _target[c]
		if absf(t.rotation.y - goal) > 0.001:
			t.rotation.y = move_toward(t.rotation.y, goal, delta * 9.0)


## 화면 자리 → 조각 칸(가장 가까운 조각 가운데, 조각 반쯤 안). 없으면 (-1, -1).
func cell_at(stage: SnowStage, p: Vector2) -> Vector2i:
	var best := Vector2i(-1, -1)
	var best_d := INF
	var a := stage.screen_of(global_transform * center_of(Vector2i(0, 0)))
	var b := stage.screen_of(global_transform * center_of(Vector2i(1, 0)))
	var reach := maxf(20.0, a.distance_to(b) * 0.62)
	for c in _tiles.keys():
		var s := stage.screen_of(global_transform * (center_of(c) + Vector3(0, 0.2, 0)))
		var d := s.distance_to(p)
		if d < reach and d < best_d:
			best = c
			best_d = d
	return best
