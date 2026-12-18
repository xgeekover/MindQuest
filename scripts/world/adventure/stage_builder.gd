class_name StageBuilder
extends RefCounted
## 글자 지도로 스테이지 모습을 짓는다 (T-A1-04). 칸 종류마다 MultiMesh 하나로 묶어 드로우콜을 아낀다
## (예산: 스테이지 ≤150, docs/adventure/02 §7). 충돌은 모터가 하므로 물리 몸체는 만들지 않는다.
## 좌표: 칸 (cx, cy)의 가운데 = (cx+0.5, cy+0.5, 0). 주인공은 z=0 줄 위를 걷는다.

const DEPTH := 3.0
const DIRT := Color("#a8774f")
const DIRT_DARK := Color("#8a5f3e")
const GRASS := Color("#6cc15a")
const PLANK := Color("#d9a35f")
const THORN_BASE := Color("#4f6b3a")
const THORN := Color("#7b4f9c")
## A5 장치 색
const BELT := Color("#4a5a8a")
const BELT_MARK := Color("#7fe3ff")
const VINE := Color("#3f7d3a")
const VINE_LEAF := Color("#6cc15a")
const HIDDEN_LIT := Color("#ffe08a")
const HIDDEN_GHOST := Color(1.0, 1.0, 1.0, 0.16)

## 세계별 색(A5, OD-A07 A: 마을과 같은 단순 도형, 색만 세계마다 다르게)
##  field: 셈셈 들판(w1) / data: 반짝 반짝 회로 동굴(w2) / forest: 새싹 탐구 숲(w3)
const THEMES := {
	"field": {"dirt": "#a8774f", "dirt_dark": "#8a5f3e", "grass": "#6cc15a", "hill_a": "#9fd39a", "hill_b": "#7fbf8f", "cloud": "#ffffff"},
	"data": {"dirt": "#6f7fb3", "dirt_dark": "#5a6898", "grass": "#7fd3e0", "hill_a": "#a9b8ec", "hill_b": "#93a4de", "cloud": "#e8f4ff"},
	"forest": {"dirt": "#8a6a46", "dirt_dark": "#6f5436", "grass": "#4caf50", "hill_a": "#6fae72", "hill_b": "#5a9a60", "cloud": "#fff6e8"},
}


static func theme_of(world_id: String) -> String:
	match world_id:
		"w2":
			return "data"
		"w3":
			return "forest"
	return "field"


static func _box(size: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = size
	return b


## 배경용 공 모양(노드 없이 메시만: MeshKit.sphere(...).mesh는 노드가 남는다)
static func _ball() -> SphereMesh:
	var m := SphereMesh.new()
	m.radius = 1.0
	m.height = 2.0
	m.radial_segments = 16
	m.rings = 8
	return m


## 지형 전체. 돌려주는 노드 아래에 MultiMeshInstance3D들이 붙는다(이름: Ground, Grass, Planks, Thorns, Hills, Clouds).
static func build(grid: StageGrid, theme: String = "field") -> Node3D:
	var th: Dictionary = THEMES.get(theme, THEMES["field"])
	var dirt := Color(th["dirt"])
	var dirt_dark := Color(th["dirt_dark"])
	var grass := Color(th["grass"])
	var root := Node3D.new()
	root.name = "Terrain"
	var ground_x: Array = []
	var ground_c: Array = []
	var grass_x: Array = []
	var grass_c: Array = []
	var plank_x: Array = []
	var plank_c: Array = []
	var spike_x: Array = []
	var spike_c: Array = []
	var belt_x: Array = []
	var belt_c: Array = []
	var mark_x: Array = []
	var mark_c: Array = []
	var vine_x: Array = []
	var vine_c: Array = []
	var leaf_x: Array = []
	var leaf_c: Array = []
	var lit_x: Array = []
	var lit_c: Array = []
	var ghost_x: Array = []
	var ghost_c: Array = []
	var hidden := {}
	for hc in grid.hidden_cells:
		hidden[hc] = true
	for cy in grid.height:
		for cx in grid.width:
			var t := grid.tile_at(cx, cy)
			var center := Vector3(cx + 0.5, cy + 0.5, 0)
			# 칸마다 조금씩 다른 색(같은 입력이면 같은 색: 좌표로 정함)
			var n := float((cx * 7 + cy * 13) % 5) / 5.0
			match t:
				StageGrid.SOLID, StageGrid.THORN:
					var top := not grid.is_solid(cx, cy + 1) and grid.tile_at(cx, cy + 1) != StageGrid.THORN
					ground_x.append(Transform3D(Basis(), center))
					var base := THORN_BASE if t == StageGrid.THORN else (dirt if top else dirt_dark)
					ground_c.append(base.lerp(base.darkened(0.12), n))
					if t == StageGrid.SOLID and top:
						grass_x.append(Transform3D(Basis(), Vector3(cx + 0.5, cy + 1.0 - 0.1, 0)))
						grass_c.append(grass.lerp(grass.lightened(0.1), n))
					if t == StageGrid.THORN:
						for i in 3:
							for zi in 3:
								var p := Vector3(cx + 0.2 + i * 0.3, cy + 1.0 + 0.18, -1.0 + zi * 1.0)
								spike_x.append(Transform3D(Basis(), p))
								spike_c.append(THORN.lerp(THORN.lightened(0.2), float((i + zi) % 2)))
				StageGrid.ONEWAY:
					if hidden.has(Vector2i(cx, cy)):
						# 등불 랜턴으로 드러난 숨은 발판: 은은히 빛나는 판
						lit_x.append(Transform3D(Basis(), Vector3(cx + 0.5, cy + 1.0 - 0.1, 0)))
						lit_c.append(HIDDEN_LIT)
					else:
						plank_x.append(Transform3D(Basis(), Vector3(cx + 0.5, cy + 1.0 - 0.1, 0)))
						plank_c.append(PLANK.lerp(PLANK.darkened(0.1), n))
				StageGrid.HIDDEN:
					# 랜턴이 없으면 아주 흐린 윤곽만(무언가 있다는 것만 알게)
					ghost_x.append(Transform3D(Basis(), Vector3(cx + 0.5, cy + 1.0 - 0.1, 0)))
					ghost_c.append(HIDDEN_GHOST)
				StageGrid.BELT_L, StageGrid.BELT_R:
					belt_x.append(Transform3D(Basis(), center))
					belt_c.append(BELT.lerp(BELT.lightened(0.08), n))
					# 윗면 화살표(꺾쇠 하나 = 막대 두 개): 미는 쪽을 가리킨다
					var sgn := -1.0 if t == StageGrid.BELT_L else 1.0
					for k in 2:
						var up := 1.0 if k == 0 else -1.0
						var b := Basis().rotated(Vector3(0, 1, 0), sgn * up * deg_to_rad(40.0))
						mark_x.append(Transform3D(b, Vector3(cx + 0.5 - sgn * 0.06, cy + 1.02, up * 0.17)))
						mark_c.append(BELT_MARK)
				StageGrid.VINE:
					vine_x.append(Transform3D(Basis(), center))
					vine_c.append(VINE.lerp(VINE.darkened(0.15), n))
					for k in 3:
						var lp := Vector3(cx + 0.2 + 0.3 * k, cy + 0.25 + 0.25 * float((k + cx + cy) % 3), 0.0)
						leaf_x.append(Transform3D(Basis().scaled(Vector3(0.16, 0.1, 0.12)), lp + Vector3(0, 0, 1.55)))
						leaf_c.append(VINE_LEAF)
	_add(root, "Ground", _box(Vector3(1.0, 1.0, DEPTH)), ground_x, ground_c)
	_add(root, "Grass", _box(Vector3(1.02, 0.2, DEPTH + 0.06)), grass_x, grass_c)
	_add(root, "Planks", _box(Vector3(1.0, 0.2, 1.4)), plank_x, plank_c)
	var spike := MeshKit.cylinder_mesh(0.12, 0.36, 0.0, 6)
	_add(root, "Thorns", spike, spike_x, spike_c)
	_add(root, "Belts", _box(Vector3(1.0, 1.0, DEPTH)), belt_x, belt_c)
	_add(root, "BeltMarks", _box(Vector3(0.36, 0.05, 0.08)), mark_x, mark_c, false, true)
	_add(root, "Vines", _box(Vector3(1.0, 1.0, DEPTH)), vine_x, vine_c)
	_add(root, "VineLeaves", _ball(), leaf_x, leaf_c)
	_add(root, "LitPlanks", _box(Vector3(1.0, 0.2, 1.4)), lit_x, lit_c, false, true)
	_add(root, "GhostPlanks", _box(Vector3(1.0, 0.2, 1.4)), ghost_x, ghost_c, true, true)
	_background(root, grid, th)
	return root


static func _add(root: Node3D, node_name: String, mesh: Mesh, xs: Array, cs: Array, transparent: bool = false, unshaded: bool = false) -> void:
	if xs.is_empty():
		return
	var mmi := MeshKit.multimesh(mesh, xs, cs, transparent, unshaded)
	mmi.name = node_name
	root.add_child(mmi)


## 뒤 배경: 먼 언덕과 구름(각각 MultiMesh 하나)
static func _background(root: Node3D, grid: StageGrid, th: Dictionary = THEMES["field"]) -> void:
	var hills_x: Array = []
	var hills_c: Array = []
	var x := -6.0
	var i := 0
	while x < grid.width + 8:
		var r := 4.0 + float(i % 3) * 1.6
		var b := Basis().scaled(Vector3(r * 1.6, r, 1.0))
		hills_x.append(Transform3D(b, Vector3(x, -1.0, -14.0)))
		hills_c.append(Color(th["hill_a"]).lerp(Color(th["hill_b"]), float(i % 2)))
		x += 7.0 + float(i % 4)
		i += 1
	_add(root, "Hills", _ball(), hills_x, hills_c)
	var cl_x: Array = []
	var cl_c: Array = []
	var cx := 4.0
	var k := 0
	while cx < grid.width + 6:
		var y := float(grid.height) + 0.5 - float(k % 3) * 1.3
		for j in 3:
			var s := 0.9 + 0.3 * float(j % 2)
			cl_x.append(Transform3D(Basis().scaled(Vector3(s * 1.4, s, s)), Vector3(cx + j * 0.9, y, -10.0)))
			cl_c.append(Color(th["cloud"]))
		cx += 11.0 + float(k % 3) * 3.0
		k += 1
	_add(root, "Clouds", _ball(), cl_x, cl_c)


## 큰 등불(목표). 기둥 + 빛나는 등 + 이름표. feet: 발 좌표(칸)
static func goal_lantern(feet: Vector2) -> Node3D:
	var g := Node3D.new()
	g.name = "GoalLantern"
	g.position = Vector3(feet.x, feet.y, -0.6)
	g.add_child(MeshKit.cylinder(0.12, 2.6, Color("#6b4a2f"), Vector3(0, 1.3, 0)))
	g.add_child(MeshKit.sphere(0.5, Color("#ffd75e"), Vector3(0, 2.9, 0), 1.6))
	var label := MeshKit.text3d("큰 등불", 48)
	label.position = Vector3(0, 3.8, 0)
	g.add_child(label)
	return g
