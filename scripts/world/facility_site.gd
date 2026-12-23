class_name FacilitySite
extends Node3D
## 학습 시설 건물. 복구 단계(0~3)에 따라 모습이 바뀐다.
## V3: 단순 도형으로 짠 모형을 BlockKit.bake_blocks로 둥근 블록으로 바꿔 시설 하나를 한 메시로 굽는다.
## 0: 불 꺼짐(회색) / 1: 불 켜짐(시설 색) / 2: 꽃과 깃발 / 3: 지붕 장식이 빛나는 완전 복구

var facility: Dictionary = {}
var stage := -1
var _color := Color.WHITE
var _shell: Node3D
var _extras: Node3D
var _sign: Label3D
var _stage_label: Label3D
var _light: OmniLight3D
var _door_dir := Vector3.FORWARD
var upgrade := 0            # E2 발전 단계(0 또는 4·5)
var _upgrade_node: Node3D


func setup(f: Dictionary) -> void:
	facility = f
	name = "Facility_%s" % f["id"]
	_color = Color(String(f.get("color", "#888888")))
	var p: Array = f.get("pos", [0, 0])
	position = Vector3(float(p[0]), 0, float(p[1]))
	# 입구는 광장(원점)을 향한다.
	var to_center := -position
	to_center.y = 0
	_door_dir = to_center.normalized() if to_center.length() > 0.01 else Vector3.FORWARD
	rotation.y = atan2(_door_dir.x, _door_dir.z)
	add_to_group("interactable")


func _ready() -> void:
	_build()
	set_stage(Progression.facility_stage(String(facility["id"])) if Game.has_profile() else 0, false)


func _build() -> void:
	_shell = Node3D.new()
	add_child(_shell)
	MeshKit.static_box(self, Vector3(8.4, 5, 6.4), Vector3(0, 2.5, -0.2))
	_extras = Node3D.new()
	add_child(_extras)
	_upgrade_node = Node3D.new()
	_upgrade_node.name = "Upgrades"
	add_child(_upgrade_node)
	_sign = MeshKit.name_tag(String(facility.get("name", "")), 72, Color.WHITE, _color.darkened(0.45))   # Q4: 알약 바탕
	_sign.position = Vector3(0, 7.4, 0)
	add_child(_sign)
	_stage_label = MeshKit.text3d("", 44, Color("#fff8ec"), Color("#2b2b3a"))
	_stage_label.add_to_group(TownWorld.NEAR_LABEL)   # V3: 가까이 갔을 때만 보인다
	_stage_label.position = Vector3(0, 6.6, 0)
	add_child(_stage_label)
	_light = OmniLight3D.new()
	_light.position = Vector3(0, 6.5, 2)
	_light.omni_range = 9.0
	_light.light_energy = 0.0
	_light.shadow_enabled = false
	add_child(_light)


## 장식(지붕 위 상징물)의 위치·높이. 이름표는 장식 꼭대기보다 위에 둔다(예전엔 이름표가 장식을 가렸다).
var _orn_pos := Vector3(0, 6.4, -0.2)
var _orn_top := 7.6


## 시설마다 몸체 모양이 다르다(품질 점검 2026-12-16: 여섯 곳이 같은 집이라 멀리서 구분이 안 됐다).
## 몸체는 한 메시로 굽고, 빛나는 창은 같은 재질끼리 하나로 묶인다(NFR-02).
func _rebuild_shell(lit: bool) -> void:
	UiTheme.clear(_shell)
	var id := String(facility["id"])
	# Y5: 꺼진 시설은 회색 덩어리 대신 "잠든" 색(시설 색을 거의 뺀 저녁 푸른 회색)이라 어떤 시설인지 조금 보인다.
	var base := _color if lit else sleep_color(_color)
	var wall := base.lightened(0.55) if lit else SLEEP_WALL.lerp(_color, 0.1)
	var trim := Color("#fff8ec") if lit else SLEEP_TRIM
	var glass := Color("#fff3b0") if lit else SLEEP_GLASS
	var glow := 0.9 if lit else 0.0
	var body := Node3D.new()
	body.add_child(MeshKit.box(Vector3(8, 0.4, 6), Color("#d7ccc8") if lit else SLEEP_BASE, Vector3(0, 0.2, 0)))
	match id:
		"math":
			_body_math(body, base, wall, trim, glass, glow)
		"science":
			_body_science(body, base, wall, trim, glass, glow)
		"museum":
			_body_museum(body, base, wall, trim, lit)
		"digital":
			_body_digital(body, base, wall, trim, lit)
		"workshop":
			_body_workshop(body, base, wall, trim, glass, glow)
		"english":
			_body_english(body, base, wall, trim, glass, glow)
		_:
			_body_library(body, base, wall, trim, glass, glow)
	var orn := _ornament(id, base, lit, stage >= 3)
	orn.position = _orn_pos
	orn.name = "Ornament"
	body.add_child(orn)
	# V3: 복구 단계 꾸밈·발전 단계 별관·탑까지 한 덩어리로 굽는다(시설 하나 = 그리기 1번).
	if stage >= 2:
		body.add_child(_stage2_parts())
	if stage >= 3:
		var props := _stage3_props(id)
		props.add_child(MeshKit.torus(0.9, 1.05, Color("#ffd54f"), _orn_pos + Vector3(0, 0.6, 0), 1.5))
		body.add_child(props)
	if upgrade >= 4:
		body.add_child(_annex_parts())
	if upgrade >= 5:
		body.add_child(_tower_parts())
	var baked := BlockKit.bake_blocks(body)
	baked.name = "Model"
	_shell.add_child(baked)
	_sign.position = Vector3(_orn_pos.x, _orn_top + 1.9, _orn_pos.z)
	_stage_label.position = Vector3(_orn_pos.x, _orn_top + 0.95, _orn_pos.z)
	_light.position = Vector3(0, 4.2, 4.0)   # 지붕에 하얀 얼룩이 생기지 않게 입구 앞 낮은 곳에서 비춘다


func _door(body: Node3D, color: Color, z: float, width: float = 1.6, height: float = 2.4) -> void:
	body.add_child(MeshKit.box(Vector3(width, height, 0.2), color, Vector3(0, 0.4 + height / 2.0, z)))
	body.add_child(MeshKit.box(Vector3(width + 0.3, 0.15, 0.22), color.darkened(0.2), Vector3(0, 0.4 + height + 0.07, z + 0.02)))
	body.add_child(MeshKit.box(Vector3(width + 0.8, 0.25, 1.4), Color("#bcaaa4"), Vector3(0, 0.12, z + 0.65)))


func _window(body: Node3D, size: Vector2, pos: Vector3, glass: Color, glow: float, frame: Color) -> void:
	body.add_child(MeshKit.box(Vector3(size.x + 0.2, size.y + 0.2, 0.08), frame, pos - Vector3(0, 0, 0.02)))
	body.add_child(MeshKit.box(Vector3(size.x, size.y, 0.1), glass, pos, glow))


## 수학 아카데미: 평지붕 2층 건물 + 계단처럼 쌓인 블록
func _body_math(body: Node3D, base: Color, wall: Color, trim: Color, glass: Color, glow: float) -> void:
	body.add_child(MeshKit.box(Vector3(7.6, 3.8, 5.6), wall, Vector3(0, 2.3, -0.2)))
	body.add_child(MeshKit.box(Vector3(8.0, 0.3, 6.0), base, Vector3(0, 4.35, -0.2)))
	body.add_child(MeshKit.box(Vector3(4.4, 1.6, 3.6), base.lightened(0.15), Vector3(0, 5.3, -0.6)))
	body.add_child(MeshKit.box(Vector3(4.6, 0.2, 3.8), base, Vector3(0, 6.2, -0.6)))
	for x in [-3.2, 3.2]:
		body.add_child(MeshKit.box(Vector3(0.9, 0.9, 0.9), base.darkened(0.15), Vector3(x, 4.95, 2.0)))
		body.add_child(MeshKit.box(Vector3(0.6, 0.6, 0.6), base.lightened(0.3), Vector3(x, 5.7, 2.0)))
	for x in [-2.6, -1.5, 1.5, 2.6]:
		for y in [1.9, 3.3]:
			_window(body, Vector2(0.8, 0.8), Vector3(x, y, 2.62), glass, glow, trim)
	_window(body, Vector2(3.4, 0.5), Vector3(0, 5.3, 1.22), glass, glow, trim)
	_door(body, base.darkened(0.35), 2.65)
	_orn_pos = Vector3(0, 6.3, -0.6)
	_orn_top = 7.5


## 과학 연구소: 둥근 건물 + 관측 돔
func _body_science(body: Node3D, base: Color, wall: Color, trim: Color, glass: Color, glow: float) -> void:
	body.add_child(MeshKit.cylinder(3.0, 3.8, wall, Vector3(0, 2.3, -0.2), -1.0, 28))
	body.add_child(MeshKit.cylinder(3.15, 0.3, trim, Vector3(0, 4.25, -0.2), -1.0, 28))
	var dome := MeshKit.sphere(2.95, base, Vector3(0, 4.2, -0.2), 0.0, 28)
	dome.scale = Vector3(1, 0.72, 1)
	body.add_child(dome)
	var slot := MeshKit.box(Vector3(0.8, 1.6, 0.4), base.darkened(0.45), Vector3(0, 5.5, 1.7))
	slot.rotation_degrees = Vector3(-40, 0, 0)
	body.add_child(slot)
	# 옆 실험동
	body.add_child(MeshKit.box(Vector3(2.0, 2.4, 2.6), wall.darkened(0.06), Vector3(2.9, 1.6, -1.4)))
	body.add_child(MeshKit.box(Vector3(2.2, 0.2, 2.8), base, Vector3(2.9, 2.9, -1.4)))
	for ang in [-40.0, 40.0]:
		var r := deg_to_rad(ang)
		var w := Node3D.new()
		w.position = Vector3(sin(r) * 3.0, 2.6, -0.2 + cos(r) * 3.0)
		w.rotation.y = r
		_window(w, Vector2(0.9, 1.1), Vector3.ZERO, glass, glow, trim)
		body.add_child(w)
	_door(body, base.darkened(0.35), 2.75)
	_orn_pos = Vector3(0, 6.3, -0.2)
	_orn_top = 7.9


## 국어 도서관: 가파른 박공지붕 + 높은 아치 창 + 굴뚝
func _body_library(body: Node3D, base: Color, wall: Color, trim: Color, glass: Color, glow: float) -> void:
	body.add_child(MeshKit.box(Vector3(7.6, 3.8, 5.6), wall, Vector3(0, 2.3, -0.2)))
	body.add_child(MeshKit.box(Vector3(7.8, 0.25, 5.8), trim, Vector3(0, 4.25, -0.2)))
	body.add_child(MeshKit.prism(Vector3(8.4, 2.4, 6.2), base.darkened(0.1), Vector3(0, 5.55, -0.2)))
	body.add_child(MeshKit.box(Vector3(0.6, 1.8, 0.6), Color("#a1887f") if glow > 0.0 else Color("#8d8d8d"), Vector3(2.3, 6.0, -1.4)))
	for x in [-3.0, -1.9, 1.9, 3.0]:
		_window(body, Vector2(0.7, 1.8), Vector3(x, 2.2, 2.62), glass, glow, trim)
		var arch := MeshKit.cylinder(0.35, 0.1, glass, Vector3(x, 3.1, 2.62), -1.0, 12, glow)
		arch.rotation_degrees = Vector3(90, 0, 0)
		body.add_child(arch)
	# 박공 둥근 창
	var rose := MeshKit.cylinder(0.45, 0.1, glass, Vector3(0, 5.0, 2.86), -1.0, 16, glow)
	rose.rotation_degrees = Vector3(90, 0, 0)
	body.add_child(rose)
	_door(body, base.darkened(0.35), 2.65)
	_orn_pos = Vector3(0, 6.6, -0.2)
	_orn_top = 7.5


## 영어 회관(3.5.0): 가운데 둥근 지붕 탑 + 양쪽 낮은 날개 + 둥근 창(우체국처럼 편지가 오가는 집)
func _body_english(body: Node3D, base: Color, wall: Color, trim: Color, glass: Color, glow: float) -> void:
	for side in [-1.0, 1.0]:
		body.add_child(MeshKit.box(Vector3(2.6, 2.8, 4.8), wall, Vector3(side * 2.6, 1.8, -0.2)))
		body.add_child(MeshKit.box(Vector3(2.8, 0.3, 5.0), base.darkened(0.15), Vector3(side * 2.6, 3.35, -0.2)))
		_window(body, Vector2(1.0, 1.0), Vector3(side * 2.6, 2.0, 2.22), glass, glow, trim)
	body.add_child(MeshKit.box(Vector3(2.8, 4.6, 5.0), wall.lightened(0.08), Vector3(0, 2.7, -0.2)))
	body.add_child(MeshKit.box(Vector3(3.0, 0.3, 5.2), trim, Vector3(0, 5.15, -0.2)))
	body.add_child(MeshKit.sphere(1.45, base, Vector3(0, 5.3, -0.2), 0.0, 16))
	var round_win := MeshKit.cylinder(0.55, 0.1, glass, Vector3(0, 3.9, 2.32), -1.0, 16, glow)
	round_win.rotation_degrees = Vector3(90, 0, 0)
	body.add_child(round_win)
	_door(body, base.darkened(0.35), 2.35, 1.4, 2.2)
	_orn_pos = Vector3(0, 6.75, -0.2)
	_orn_top = 7.9


## 역사 박물관: 계단 기단 + 앞 기둥 + 삼각 박공(신전 모양)
func _body_museum(body: Node3D, base: Color, wall: Color, trim: Color, lit: bool) -> void:
	var stone := Color("#f2efe9") if lit else SLEEP_WALL
	body.add_child(MeshKit.box(Vector3(7.4, 0.3, 5.4), stone.darkened(0.08), Vector3(0, 0.55, -0.1)))
	body.add_child(MeshKit.box(Vector3(6.6, 3.3, 3.8), wall, Vector3(0, 2.35, -1.0)))
	for x in [-2.85, -0.95, 0.95, 2.85]:
		body.add_child(MeshKit.cylinder(0.3, 3.3, stone, Vector3(x, 2.35, 2.0), 0.26, 14))
		body.add_child(MeshKit.box(Vector3(0.75, 0.2, 0.75), stone.darkened(0.05), Vector3(x, 4.1, 2.0)))
	body.add_child(MeshKit.box(Vector3(7.4, 0.5, 5.4), stone, Vector3(0, 4.45, -0.1)))
	body.add_child(MeshKit.box(Vector3(7.42, 0.16, 0.06), base, Vector3(0, 4.45, 2.62)))
	body.add_child(MeshKit.prism(Vector3(7.6, 1.3, 5.6), base, Vector3(0, 5.35, -0.1)))
	_door(body, base.darkened(0.35), 0.95)
	_orn_pos = Vector3(0, 6.0, -0.1)
	_orn_top = 7.4


## 디지털 센터: 유리 띠를 두른 낮은 건물 + 옆 탑 + 접시 안테나
func _body_digital(body: Node3D, base: Color, wall: Color, trim: Color, lit: bool) -> void:
	var screen := Color("#9ff3ff") if lit else SLEEP_GLASS
	var g := 0.9 if lit else 0.0
	body.add_child(MeshKit.box(Vector3(7.6, 2.8, 5.6), wall, Vector3(0, 1.8, -0.2)))
	body.add_child(MeshKit.box(Vector3(7.64, 0.9, 5.64), screen, Vector3(0, 2.3, -0.2), g))
	body.add_child(MeshKit.box(Vector3(7.8, 0.2, 5.8), base, Vector3(0, 3.3, -0.2)))
	body.add_child(MeshKit.box(Vector3(3.0, 2.8, 3.0), base, Vector3(1.9, 4.8, -1.0)))
	for y in [4.0, 4.8, 5.6]:
		body.add_child(MeshKit.box(Vector3(3.04, 0.22, 3.04), screen, Vector3(1.9, y, -1.0), g))
	body.add_child(MeshKit.box(Vector3(3.2, 0.15, 3.2), trim, Vector3(1.9, 6.25, -1.0)))
	body.add_child(MeshKit.cylinder(0.06, 0.8, Color("#90a4ae"), Vector3(-2.3, 3.8, -0.8), -1.0, 6))
	var dish := MeshKit.sphere(0.7, trim, Vector3(-2.3, 4.3, -0.8), 0.0, 14)
	dish.scale = Vector3(1, 0.3, 1)
	dish.rotation_degrees = Vector3(-50, 0, 0)
	body.add_child(dish)
	_door(body, base.darkened(0.35), 2.65, 1.8, 2.0)
	_orn_pos = Vector3(1.9, 6.3, -1.0)
	_orn_top = 7.6


## 창작 공방: 톱니 지붕 + 굴뚝 + 넓은 작업장 문 + 둥근 창
func _body_workshop(body: Node3D, base: Color, wall: Color, trim: Color, glass: Color, glow: float) -> void:
	body.add_child(MeshKit.box(Vector3(7.6, 3.4, 5.6), wall, Vector3(0, 2.1, -0.2)))
	body.add_child(MeshKit.box(Vector3(7.8, 0.2, 5.8), trim, Vector3(0, 3.85, -0.2)))
	for i in 3:
		var x := -2.55 + 2.55 * i
		body.add_child(MeshKit.prism(Vector3(2.6, 1.4, 6.0), base if i % 2 == 0 else base.lightened(0.18), Vector3(x, 4.65, -0.2)))
	body.add_child(MeshKit.cylinder(0.35, 2.4, Color("#6d4c41") if glow > 0.0 else Color("#7a7a7a"), Vector3(-3.0, 4.9, -1.9), 0.3, 12))
	for x in [-2.6, 2.6]:
		var w := MeshKit.cylinder(0.55, 0.1, glass, Vector3(x, 2.3, 2.62), -1.0, 16, glow)
		w.rotation_degrees = Vector3(90, 0, 0)
		body.add_child(w)
		var f := MeshKit.cylinder(0.66, 0.08, trim, Vector3(x, 2.3, 2.58), -1.0, 16)
		f.rotation_degrees = Vector3(90, 0, 0)
		body.add_child(f)
	_door(body, base.darkened(0.35), 2.65, 2.4, 2.6)
	for k in 3:
		body.add_child(MeshKit.box(Vector3(2.4, 0.06, 0.22), base.darkened(0.5), Vector3(0, 1.3 + k * 0.7, 2.66)))
	_orn_pos = Vector3(0, 5.4, 1.2)
	_orn_top = 6.9


## Y5: 꺼진 시설 색. 회색(#8a8a8a 등) 대신 푸른 회색 + 시설 색 조금.
const SLEEP_GRAY := Color("#8e96a8")
const SLEEP_WALL := Color("#b7bdca")
const SLEEP_TRIM := Color("#c8cdd8")
const SLEEP_GLASS := Color("#4e5a72")
const SLEEP_BASE := Color("#9aa1b0")


static func sleep_color(c: Color) -> Color:
	return SLEEP_GRAY.lerp(c, 0.22)


func _ornament(id: String, color: Color, lit: bool, shine: bool) -> Node3D:
	var n := Node3D.new()
	var glow := 1.2 if shine else 0.0   # 완전 복구 때는 대표 색 조각만 빛난다
	var accent := color.lightened(0.3)
	var grey := SLEEP_WALL
	match id:
		"math":
			n.add_child(MeshKit.box(Vector3(1.4, 0.35, 0.35), accent, Vector3(0, 0.5, 0), glow))
			n.add_child(MeshKit.box(Vector3(0.35, 1.4, 0.35), accent, Vector3(0, 0.5, 0), glow))
		"science":
			n.add_child(MeshKit.cylinder(0.25, 0.8, accent, Vector3(0, 0.4, 0), 0.25, 12, glow))
			n.add_child(MeshKit.sphere(0.55, accent, Vector3(0, 1.1, 0), glow, 14))
		"library":
			for i in 3:
				n.add_child(MeshKit.box(Vector3(1.4 - i * 0.2, 0.28, 1.0), [Color("#e57373"), Color("#64b5f6"), Color("#81c784")][i] if lit else grey, Vector3(0, 0.15 + i * 0.3, 0)))
			n.add_child(MeshKit.box(Vector3(0.1, 0.3, 0.06), accent, Vector3(0.3, 0.95, 0.4), glow))   # 책갈피
		"museum":
			# 항아리: 받침·몸통·목·입구
			n.add_child(MeshKit.cylinder(0.3, 0.15, Color("#eeeeee") if lit else grey, Vector3(0, 0.08, 0), -1.0, 12))
			var belly := MeshKit.sphere(0.5, accent, Vector3(0, 0.6, 0), glow, 14)
			belly.scale = Vector3(1, 0.9, 1)
			n.add_child(belly)
			n.add_child(MeshKit.cylinder(0.22, 0.4, accent, Vector3(0, 1.15, 0), 0.3, 12, glow))
			n.add_child(MeshKit.cylinder(0.34, 0.08, Color("#eeeeee") if lit else grey, Vector3(0, 1.38, 0), -1.0, 12))
		"digital":
			n.add_child(MeshKit.box(Vector3(1.6, 1.0, 0.15), Color("#263238"), Vector3(0, 0.6, 0)))
			n.add_child(MeshKit.box(Vector3(1.4, 0.8, 0.05), accent if lit else SLEEP_GLASS, Vector3(0, 0.6, 0.09), glow))
			n.add_child(MeshKit.cylinder(0.04, 0.2, Color("#90a4ae"), Vector3(0, 0.0, 0), -1.0, 6))
		"workshop":
			var pal := MeshKit.cylinder(0.8, 0.12, Color("#ffe0b2") if lit else grey, Vector3(0, 0.6, 0), -1.0, 20, glow)
			pal.rotation_degrees = Vector3(70, 0, 0)
			n.add_child(pal)
			if lit:
				var dots := [Color("#e53935"), Color("#fdd835"), Color("#1e88e5"), Color("#43a047")]
				for i in 4:
					var a := TAU * float(i) / 4.0 + 0.4
					n.add_child(MeshKit.sphere(0.13, dots[i], Vector3(cos(a) * 0.45, 0.6 + sin(a) * 0.42, 0.25), 0.0, 8))
		"english":
			# 글자 블록 셋(빨강·노랑·파랑). 완전 복구 때는 가운데 블록이 빛난다.
			var cols := [Color("#e57373"), Color("#ffd54f"), Color("#64b5f6")]
			for i in 3:
				n.add_child(MeshKit.box(Vector3(0.55, 0.55, 0.55), cols[i] if lit else grey, Vector3(-0.62 + 0.62 * i, 0.3 + (0.12 if i == 1 else 0.0), 0), glow if i == 1 else 0.0))
		_:
			n.add_child(MeshKit.sphere(0.5, accent))
	return n


## 완전 복구(3단계) 소품: 입구 양쪽 등불, 깃대 사이 삼각 깃발 줄, 시설마다 다른 소품 하나.
## 등불과 지붕 위 고리는 같은 빛 재질이라 한 번에 그려진다.
func _stage3_props(id: String) -> Node3D:
	var n := Node3D.new()
	var lamp := Color("#ffd54f")
	for side in [-1.0, 1.0]:
		n.add_child(MeshKit.cylinder(0.07, 1.6, Color("#5d4037"), Vector3(side * 1.7, 0.8, 4.3), -1.0, 6))
		n.add_child(MeshKit.box(Vector3(0.36, 0.08, 0.36), Color("#5d4037"), Vector3(side * 1.7, 1.62, 4.3)))
		n.add_child(MeshKit.sphere(0.2, lamp, Vector3(side * 1.7, 1.85, 4.3), 1.5, 10))
	var flags := [Color("#ff6f91"), Color("#ffd54f"), Color("#4fc3f7"), Color("#81c784")]
	for i in 11:
		var t := float(i) / 10.0
		var x := lerpf(-4.4, 4.4, t)
		var y := 2.9 - sin(t * PI) * 0.5
		var f := MeshKit.prism(Vector3(0.36, 0.42, 0.03), flags[i % flags.size()], Vector3(x, y, 3.0))
		f.rotation_degrees = Vector3(0, 0, 180)
		n.add_child(f)
	var spot := Vector3(3.3, 0, 4.7)
	match id:
		"math":
			var cols := [Color("#e53935"), Color("#1e88e5"), Color("#fdd835")]
			for i in 3:
				n.add_child(MeshKit.box(Vector3(0.55, 0.55, 0.55), cols[i], spot + Vector3(0.3 * (i % 2), 0.28 + 0.55 * i, 0)))
		"science":
			for k in 3:
				var a := TAU * float(k) / 3.0
				var leg := MeshKit.cylinder(0.04, 1.3, Color("#5d4037"), spot + Vector3(cos(a) * 0.3, 0.62, sin(a) * 0.3), -1.0, 6)
				leg.rotation_degrees = Vector3(sin(a) * 12.0, 0, -cos(a) * 12.0)
				n.add_child(leg)
			var tube := MeshKit.cylinder(0.13, 1.2, Color("#eceff1"), spot + Vector3(0, 1.45, 0), 0.09, 12)
			tube.rotation_degrees = Vector3(-55, 0, 0)
			n.add_child(tube)
		"library":
			n.add_child(MeshKit.box(Vector3(1.4, 0.12, 0.5), Color("#8d6e63"), spot + Vector3(0, 0.45, 0)))
			for x in [-0.55, 0.55]:
				n.add_child(MeshKit.box(Vector3(0.1, 0.45, 0.45), Color("#6d4c41"), spot + Vector3(x, 0.22, 0)))
			for i in 3:
				n.add_child(MeshKit.box(Vector3(0.5, 0.12, 0.35), [Color("#e57373"), Color("#64b5f6"), Color("#81c784")][i], spot + Vector3(-0.3, 0.57 + 0.12 * i, 0)))
		"museum":
			n.add_child(MeshKit.box(Vector3(0.7, 0.9, 0.7), Color("#eeeeee"), spot + Vector3(0, 0.45, 0)))
			n.add_child(MeshKit.cylinder(0.2, 0.7, Color("#bdbdbd"), spot + Vector3(0, 1.25, 0), 0.15, 10))
			n.add_child(MeshKit.sphere(0.2, Color("#bdbdbd"), spot + Vector3(0, 1.75, 0), 0.0, 10))
		"digital":
			n.add_child(MeshKit.box(Vector3(0.6, 0.6, 0.5), Color("#b0bec5"), spot + Vector3(0, 0.45, 0)))
			n.add_child(MeshKit.box(Vector3(0.5, 0.4, 0.45), Color("#cfd8dc"), spot + Vector3(0, 0.98, 0)))
			n.add_child(MeshKit.box(Vector3(0.36, 0.14, 0.04), Color("#263238"), spot + Vector3(0, 1.0, 0.23)))
			for x in [-0.08, 0.08]:
				n.add_child(MeshKit.sphere(0.035, Color("#80deea"), spot + Vector3(x, 1.0, 0.26), 0.0, 6))
		"english":
			# 빨간 우체통: 몸통·둥근 머리·편지 넣는 틈
			n.add_child(MeshKit.box(Vector3(0.6, 1.1, 0.5), Color("#e53935"), spot + Vector3(0, 0.55, 0)))
			n.add_child(MeshKit.cylinder(0.32, 0.5, Color("#e53935"), spot + Vector3(0, 1.1, 0), -1.0, 12))
			n.add_child(MeshKit.box(Vector3(0.36, 0.06, 0.04), Color("#263238"), spot + Vector3(0, 0.9, 0.26)))
		"workshop":
			for x in [-0.3, 0.3]:
				var l := MeshKit.cylinder(0.04, 1.6, Color("#8d6e63"), spot + Vector3(x, 0.78, 0), -1.0, 6)
				l.rotation_degrees = Vector3(-10, 0, 0)
				n.add_child(l)
			n.add_child(MeshKit.box(Vector3(0.9, 0.7, 0.05), Color("#fffde7"), spot + Vector3(0, 1.2, 0.12)))
			n.add_child(MeshKit.sphere(0.16, Color("#e53935"), spot + Vector3(-0.15, 1.25, 0.16), 0.0, 8))
			n.add_child(MeshKit.sphere(0.12, Color("#1e88e5"), spot + Vector3(0.18, 1.1, 0.16), 0.0, 8))
	return n


## 복구 2단계: 입구 양쪽 꽃과 깃대·깃발
func _stage2_parts() -> Node3D:
	var deco := Node3D.new()
	for side in [-1.0, 1.0]:
		deco.add_child(BlockKit.flowers(Vector3(side * 2.4, 0, 3.6), [Color("#ff6f91"), Color("#ffd54f"), Color("#ffffff")]))
		deco.add_child(MeshKit.cylinder(0.05, 3.0, Color("#eceff1"), Vector3(side * 4.4, 1.5, 3.0), -1.0, 6))
		deco.add_child(MeshKit.box(Vector3(0.9, 0.55, 0.04), _color, Vector3(side * 4.4 + 0.47 * side, 2.7, 3.0)))
	return deco


## 발전 4단계 별관(오른쪽)과 본관을 잇는 통로
func _annex_parts() -> Node3D:
	var annex := Node3D.new()
	var x := 6.4
	annex.add_child(MeshKit.box(Vector3(3.4, 0.3, 4.0), Color("#d7ccc8"), Vector3(x, 0.15, 0)))
	annex.add_child(MeshKit.box(Vector3(3.0, 2.6, 3.6), _color.lightened(0.55), Vector3(x, 1.6, 0)))
	annex.add_child(MeshKit.box(Vector3(3.3, 0.25, 3.9), _color, Vector3(x, 3.0, 0)))
	annex.add_child(MeshKit.box(Vector3(2.4, 0.6, 3.0), Color("#b3e5fc"), Vector3(x, 3.4, 0), 0.4))
	annex.add_child(MeshKit.box(Vector3(1.0, 1.8, 0.1), _color.darkened(0.35), Vector3(x, 1.2, 1.82)))
	for wx in [-0.9, 0.9]:
		annex.add_child(MeshKit.box(Vector3(0.6, 0.6, 0.1), Color("#fff3b0"), Vector3(x + wx, 1.9, 1.82), 0.9))
	annex.add_child(MeshKit.box(Vector3(1.0, 2.0, 1.6), _color.lightened(0.4), Vector3(4.4, 1.2, 0.6)))
	return annex


## 발전 5단계 탑(왼쪽)
func _tower_parts() -> Node3D:
	var tower := Node3D.new()
	var x := -6.2
	tower.add_child(MeshKit.box(Vector3(2.6, 0.3, 2.6), Color("#d7ccc8"), Vector3(x, 0.15, -0.4)))
	tower.add_child(MeshKit.box(Vector3(2.0, 5.2, 2.0), _color.lightened(0.5), Vector3(x, 2.9, -0.4)))
	tower.add_child(MeshKit.box(Vector3(2.4, 0.3, 2.4), _color, Vector3(x, 5.6, -0.4)))
	tower.add_child(MeshKit.cone(1.3, 1.6, _color.darkened(0.2), Vector3(x, 6.55, -0.4), 14))
	tower.add_child(MeshKit.sphere(0.35, Color("#ffd54f"), Vector3(x, 7.6, -0.4), 1.2, 12))
	for y in [2.0, 3.6]:
		tower.add_child(MeshKit.box(Vector3(0.5, 0.7, 0.1), Color("#fff3b0"), Vector3(x, y, 0.62), 0.9))
	return tower


func set_stage(new_stage: int, animate: bool = true) -> void:
	new_stage = clampi(new_stage, 0, 3)
	if new_stage == stage:
		return
	var was := stage
	stage = new_stage
	_rebuild_shell(stage >= 1)
	_light.light_color = _color.lightened(0.4)
	_light.light_energy = [0.0, 0.6, 1.0, 1.6][stage]
	_stage_label.text = ["불 꺼짐", "복구 1단계", "복구 2단계", "완전 복구"][stage]
	_update_stage_label()
	if animate and was >= 0 and stage > was and not Settings.reduce_motion:
		var tw := create_tween()
		_shell.scale = Vector3(0.92, 0.92, 0.92)
		tw.tween_property(_shell, "scale", Vector3.ONE, 0.6).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)


## 시설 발전 4·5단계(E2, town.facility_upgrades). 4단계는 오른쪽 별관, 5단계는 왼쪽 탑이 생긴다.
## 이름은 upgrades.json에서 가져온다. 복구 단계(0~3)와 따로 그려서 1.1.0 모습은 그대로 둔다.
func set_upgrade(level: int, animate: bool = true) -> void:
	level = clampi(level, 0, 5)
	if level == upgrade and (level == 0 or _upgrade_node.get_child_count() > 0):
		return
	var was := upgrade
	upgrade = level
	UiTheme.clear(_upgrade_node)
	var names := {}
	for u in Content.upgrades_for(String(facility["id"])):
		names[int(u["stage"])] = String(u.get("name", ""))
	if level >= 4:
		var x := 6.4
		MeshKit.static_box(_upgrade_node, Vector3(3.4, 3, 4.0), Vector3(x, 1.5, 0))
		_add_upgrade_label(String(names.get(4, "")), Vector3(x, 4.6, 0))
	if level >= 5:
		var x := -6.2
		MeshKit.static_box(_upgrade_node, Vector3(2.4, 5, 2.4), Vector3(x, 2.5, -0.4))
		_add_upgrade_label(String(names.get(5, "")), Vector3(x, 8.4, -0.4))
	if stage >= 0:
		_rebuild_shell(stage >= 1)   # 별관·탑은 본관과 한 덩어리로 굽는다
	_update_stage_label()
	if animate and level > was and not Settings.reduce_motion:
		_shell.scale = Vector3(0.94, 0.94, 0.94)
		var tw := create_tween()
		tw.tween_property(_shell, "scale", Vector3.ONE, 0.6).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)


func _add_upgrade_label(text: String, pos: Vector3) -> void:
	if text == "":
		return
	var l := MeshKit.text3d(text, 36, Color("#fff8ec"), _color.darkened(0.45))
	l.add_to_group(TownWorld.NEAR_LABEL)
	l.position = pos
	_upgrade_node.add_child(l)


func _update_stage_label() -> void:
	if _stage_label == null or stage < 0:
		return
	if upgrade >= 4:
		_stage_label.text = "발전 %d단계" % upgrade
	else:
		_stage_label.text = ["불 꺼짐", "복구 1단계", "복구 2단계", "완전 복구"][stage]


# ------------------------------------------------------------ interactable

func interact_point() -> Vector3:
	return global_position + _door_dir * 4.6


func interact_radius() -> float:
	return 2.6


func interact_info() -> Dictionary:
	return {"kind": "facility", "id": facility["id"], "label": "%s 들어가기" % facility["name"]}


func interact() -> void:
	EventBus.open_facility.emit(String(facility["id"]))
