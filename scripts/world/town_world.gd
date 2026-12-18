class_name TownWorld
extends Node3D
## MIND TOWN 3D 월드. 땅·길·광장·시설 6곳·장식 자리·나무·울타리·주민과 플레이어·카메라를 코드로 만든다.

const PLOT_COUNT := 8
const SPAWN := Vector3(0, 0, 6)

var player: PlayerController
var rig: CameraRig
var sites := {}            # facility id -> FacilitySite
var npcs := {}             # npc id -> TownNpc
var plots: Array[DecorPlot] = []
var board: RequestBoard
## E4 통합 프로젝트: 게시판과 프로젝트가 마을에 남기는 결과물(건물 id -> 노드).
var project_board: ProjectBoard
var gallery_board: GalleryBoard
var home_gate: RegionGate
## E7 탐험 지역 입구: 지역 id -> {"gate": RegionGate, "closed": Node3D, "sign": Label3D}
var region_gates := {}
var project_outputs := {}
const PROJECT_BOARD_POS := Vector3(-9.2, 0, 0)
const GARDEN_POS := Vector3(8.5, 0, 15.5)   # 과학 연구소와 도서관 사이, 기본 카메라에서 가리지 않는 자리
const LANTERN_RADIUS := 6.8
## E2 마을 소품: 마을 발전도 단계 -> 그 단계에서 생기는 소품을 한 메시로 구운 노드. 단계가 되면 보인다.
var prop_levels := {}
var _prop_shapes := {}     # 단계 -> [CollisionShape3D] (숨긴 소품은 길을 막지 않게 끈다)
const BOARD_POS := Vector3(4.6, 0, -7.97)
## 확장 E5: 동쪽 분수 뒤 '내 집' 오두막 문과 작품 게시판
const HOME_GATE_POS := Vector3(25.5, 0, 1.5)
const HOME_HOUSE_POS := Vector3(28.0, 0, 1.5)
const GALLERY_POS := Vector3(24.5, 0, -4.2)
## 모험 모드 A4: 모험 문(수학 탑과 디지털 센터 사이 가장자리, 초록 숲 입구와 마주 보는 자리).
## Adventure.enabled()일 때만 짓는다(2.1.0부터 배포 빌드에도 있다).
const ADV_GATE_POS := Vector3(12, 0, -24)
var adv_gate: RegionGate
var _adv_closed: Node3D
## A5: 보스와 친구가 되면 모험 문 옆에 작은 친구 모형이 선다(세계마다 하나, docs/adventure/01 §7.4 "마을 장식")
var _adv_friends: Node3D
var _adv_friend_key := "-"
var _lamp_core: MeshInstance3D
var _lamp_light: OmniLight3D
var _sun: DirectionalLight3D
var _env: WorldEnvironment


func _ready() -> void:
	name = "TownWorld"
	_build_environment()
	_build_ground()
	_build_plaza()
	# 지역 학습소(E7, region이 town이 아닌 시설)는 마을이 아니라 그 지역 안에 선다.
	for f in Content.town_facilities():
		var site := FacilitySite.new()
		site.setup(f)
		add_child(site)
		sites[f["id"]] = site
		_build_road(site.position)
	for i in PLOT_COUNT:
		var a := TAU * (float(i) + 0.5) / float(PLOT_COUNT) + deg_to_rad(8)
		var plot := DecorPlot.new()
		plot.setup(i, Vector3(cos(a) * 12.5, 0, sin(a) * 12.5))
		add_child(plot)
		plots.append(plot)
	_build_nature()
	_build_town_props()
	board = RequestBoard.new()
	board.setup(BOARD_POS)
	add_child(board)
	project_board = ProjectBoard.new()
	project_board.setup(PROJECT_BOARD_POS)
	add_child(project_board)
	_build_home_gate()
	_build_region_gates()
	gallery_board = GalleryBoard.new()
	gallery_board.setup(GALLERY_POS)
	add_child(gallery_board)
	_build_project_outputs()
	for n in Content.npcs():
		var npc := TownNpc.new()
		npc.setup(n)
		add_child(npc)
		npcs[n["id"]] = npc
	player = PlayerController.new()
	player.position = SPAWN
	add_child(player)
	rig = CameraRig.new()
	rig.target = player
	add_child(rig)
	player.rig = rig
	rig.global_position = player.global_position
	EventBus.facility_stage_changed.connect(_on_stage_changed)
	EventBus.town_grade_changed.connect(func(_g): _refresh_lamp())
	EventBus.decor_changed.connect(_refresh_plots)
	EventBus.mission_updated.connect(refresh_highlights)
	EventBus.mission_completed.connect(func(_m): refresh_highlights())
	EventBus.profile_loaded.connect(refresh_all)
	EventBus.td_changed.connect(func(_p, _l): refresh_town_life())
	EventBus.requests_changed.connect(refresh_highlights)
	EventBus.quests_changed.connect(refresh_highlights)
	EventBus.projects_changed.connect(refresh_highlights)
	EventBus.project_completed.connect(func(_p): refresh_projects())
	EventBus.facility_upgraded.connect(_on_facility_upgraded)
	EventBus.region_unlocked.connect(func(_r): refresh_region_gates())
	EventBus.adventure_world_opened.connect(func(_w): refresh_region_gates())
	EventBus.adventure_boss_cleared.connect(func(_w): refresh_region_gates())
	refresh_all()


func refresh_all() -> void:
	for id in sites.keys():
		sites[id].set_stage(Progression.facility_stage(id) if Game.has_profile() else 0, false)
	for id in sites.keys():
		sites[id].set_upgrade(TownLife.upgrade_level(id), false)
	_refresh_plots()
	_refresh_lamp()
	refresh_town_life()
	refresh_projects()
	refresh_highlights()
	refresh_region_gates()
	if player:
		player.rebuild_avatar()


func set_input_enabled(on: bool) -> void:
	if player:
		player.set_input_enabled(on)
	if rig:
		rig.input_enabled = on


func _on_stage_changed(facility_id: String, stage: int) -> void:
	if sites.has(facility_id):
		sites[facility_id].set_stage(stage, true)
	_refresh_lamp()


func _refresh_plots() -> void:
	for p in plots:
		p.refresh()


## 메인 미션 대상 NPC 머리 위에 표시
func refresh_highlights() -> void:
	var target := ""
	if Game.has_profile():
		target = String(Missions.current_main().get("target", ""))
	for id in npcs.keys():
		npcs[id].set_highlight(id == target)
	# 시설 대상이면 그 시설의 선생님을 표시
	if sites.has(target):
		var teacher := String(Content.facility(target).get("teacher", ""))
		if npcs.has(teacher):
			npcs[teacher].set_highlight(true)
	# 주민 부탁 표시(E2). 부탁이 없으면 퀘스트 표시(E3): "!" 줄 퀘스트, "?" 이야기하러 가야 함.
	for id in npcs.keys():
		var mark := ""
		if Game.has_profile():
			mark = TownLife.npc_request_mark(id)
			if mark == "":
				mark = Projects.npc_mark(id)
			if mark == "":
				mark = Quests.npc_mark(id)
		npcs[id].set_request_mark(mark)
	if board:
		board.refresh()
	if project_board:
		project_board.refresh()


## 끝낸 프로젝트의 결과물을 보인다(E4). 한 번 생긴 것은 사라지지 않는다.
func refresh_projects() -> void:
	for b in project_outputs.keys():
		(project_outputs[b] as Node3D).visible = Game.has_profile() and Game.state.world.building_unlocked(String(b))
	if project_board:
		project_board.refresh()


## 텃밭(b_garden)과 별빛 축제 등불(b_festival)을 미리 구워 두고 숨긴다. 마을 신문은 게시판이 그린다.
## 둘 다 부딪히지 않는 장식이다(길을 막지 않음). 드로우콜: 각각 불투명 1 + 빛나는 재질 몇 개.
func _build_project_outputs() -> void:
	var g := Node3D.new()
	g.add_child(MeshKit.box(Vector3(4.4, 0.12, 3.4), Color("#8d6e4f"), Vector3(0, 0.06, 0)))
	for x in [-2.25, 2.25]:
		g.add_child(MeshKit.box(Vector3(0.12, 0.5, 3.5), Color("#a1785a"), Vector3(x, 0.25, 0)))
	for z in [-1.75, 1.75]:
		g.add_child(MeshKit.box(Vector3(4.6, 0.5, 0.12), Color("#a1785a"), Vector3(0, 0.25, z)))
	# 사각형 이랑 셋: 상추(초록), 당근 잎, 토마토(빨강)
	for i in 3:
		var x := -1.4 + i * 1.4
		g.add_child(MeshKit.box(Vector3(1.0, 0.18, 2.6), Color("#6d4c41"), Vector3(x, 0.2, 0)))
		for k in 4:
			var z := -0.95 + k * 0.63
			match i:
				0:
					g.add_child(MeshKit.sphere(0.24, Color("#7cb342"), Vector3(x, 0.42, z), 0.0, 8))
				1:
					g.add_child(MeshKit.cone(0.14, 0.45, Color("#43a047"), Vector3(x, 0.52, z), 6))
				_:
					g.add_child(MeshKit.cylinder(0.04, 0.6, Color("#558b2f"), Vector3(x, 0.55, z), -1.0, 5))
					g.add_child(MeshKit.sphere(0.13, Color("#e53935"), Vector3(x + 0.1, 0.7, z), 0.0, 8))
	# 색 팻말(빨강+노랑 = 주황)
	g.add_child(MeshKit.cylinder(0.05, 0.9, Color("#6d4c41"), Vector3(2.0, 0.45, 1.9), -1.0, 5))
	g.add_child(MeshKit.box(Vector3(0.7, 0.4, 0.05), Color("#ff9800"), Vector3(2.0, 0.95, 1.9)))
	var garden := MeshKit.bake(g)
	garden.name = "ProjectGarden"
	garden.position = GARDEN_POS
	garden.rotation.y = atan2(GARDEN_POS.x, GARDEN_POS.z)   # 긴 쪽이 광장 둘레를 따라 놓인다
	add_child(garden)
	project_outputs["b_garden"] = garden
	var f := Node3D.new()
	var cols := [Color("#ffe57f"), Color("#80d8ff"), Color("#ffab91"), Color("#b388ff"), Color("#a5d6a7"), Color("#ffccbc")]
	for i in 6:
		var a := deg_to_rad(15.0 + 60.0 * i)
		var p := Vector3(cos(a) * LANTERN_RADIUS, 0, sin(a) * LANTERN_RADIUS)
		f.add_child(MeshKit.cylinder(0.06, 2.6, Color("#5d4037"), p + Vector3(0, 1.3, 0), -1.0, 6))
		f.add_child(MeshKit.sphere(0.32, cols[i], p + Vector3(0, 2.85, 0), 1.4, 10))
		f.add_child(MeshKit.torus(0.38, 0.46, Color("#ffd54f"), p + Vector3(0, 2.85, 0), 0.8))
	var fest := MeshKit.bake(f)
	fest.name = "ProjectFestival"
	add_child(fest)
	project_outputs["b_festival"] = fest
	for b in project_outputs.keys():
		(project_outputs[b] as Node3D).visible = false


## 마을 발전도에 맞춰 소품을 보이고, 이사 온 주민만 마을에 둔다(E2). 한 번 생긴 것은 사라지지 않는다(TD는 줄지 않음).
func refresh_town_life() -> void:
	var lv := TownLife.td_level() if Game.has_profile() else 1
	for l in prop_levels.keys():
		var on := int(l) <= lv
		(prop_levels[l] as Node3D).visible = on
		for cs in _prop_shapes.get(l, []):
			(cs as CollisionShape3D).disabled = not on
	for id in npcs.keys():
		npcs[id].set_present(TownLife.npc_present(id) if Game.has_profile() else int(Content.npc(id).get("min_td", 1)) <= 1)


func _on_facility_upgraded(facility_id: String, level: int) -> void:
	if sites.has(facility_id):
		sites[facility_id].set_upgrade(level, true)


## town_props.json의 소품을 단계별로 묶어 굽는다(드로우콜 예산 N-06: 단계마다 불투명 1 + 빛나는 재질 몇 개).
func _build_town_props() -> void:
	var groups := {}
	for p in Content.town_props():
		var lv := int(p.get("min_td", 2))
		if not groups.has(lv):
			groups[lv] = []
		groups[lv].append(p)
	var levels: Array = groups.keys()
	levels.sort()
	for lv in levels:
		var root := Node3D.new()
		var labels: Array = []
		for p in groups[lv]:
			var part := TownProps.parts(String(p.get("model", "")))
			var pos: Array = p.get("pos", [0, 0])
			part.position = Vector3(float(pos[0]), 0, float(pos[1]))
			part.rotation.y = deg_to_rad(float(p.get("rot", 0)))
			root.add_child(part)
			if String(p.get("label", "")) != "":
				labels.append([String(p["label"]), part.position])
		var baked := MeshKit.bake(root)
		baked.name = "TownProps_%d" % int(lv)
		add_child(baked)
		var shapes: Array = []
		for p in groups[lv]:
			var solid: Array = p.get("solid", [])
			if solid.size() == 2:
				var pos: Array = p.get("pos", [0, 0])
				var body := MeshKit.static_box(baked, Vector3(float(solid[0]), 2.0, float(solid[1])),
					Vector3(float(pos[0]), 1.0, float(pos[1])))
				body.rotation.y = deg_to_rad(float(p.get("rot", 0)))
				for ch in body.get_children():
					if ch is CollisionShape3D:
						shapes.append(ch)
		for lab in labels:
			var t := MeshKit.text3d(lab[0], 44, Color.WHITE, Color("#4e342e"))
			t.position = (lab[1] as Vector3) + Vector3(0, 4.4, 0)
			baked.add_child(t)
		prop_levels[int(lv)] = baked
		_prop_shapes[int(lv)] = shapes


## 지식의 등불: 마을 등급(0~4)에 따라 밝기가 올라간다.
func _refresh_lamp() -> void:
	var g := 0
	if Game.has_profile():
		g = int(Progression.town_grade()["index"])
	if _lamp_core:
		_lamp_core.material_override = MeshKit.mat(Color("#ffe082") if g > 0 else Color("#b0bec5"), 0.4 + g * 0.6)
	if _lamp_light:
		_lamp_light.light_energy = 0.3 + g * 0.45
		_lamp_light.omni_range = 6.0 + g * 2.5
	if _env:
		_env.environment.ambient_light_energy = 0.5 + g * 0.04
		_env.environment.background_color = Color("#9fd1f2").lerp(Color("#7ec8ff"), g / 4.0)


func _build_environment() -> void:
	_env = WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#9fd1f2")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#ffffff")
	env.ambient_light_energy = 0.5
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	_env.environment = env
	add_child(_env)
	_sun = DirectionalLight3D.new()
	_sun.rotation_degrees = Vector3(-55, -30, 0)
	_sun.light_energy = 0.6
	# 그림자는 끈다(ADR-006): Compatibility 렌더러에서 그림자를 켜면 환경광이 한 번 더 더해져 화면이 하얗게 뜨는
	# 현상을 확인했다. 대신 인물·나무 아래에 동그란 그림자(blob)를 깐다. 저사양 PC에도 유리하다.
	_sun.shadow_enabled = false
	add_child(_sun)


func _build_ground() -> void:
	var ground := MeshKit.cylinder(42.0, 0.4, Color("#9ccc65"), Vector3(0, -0.2, 0), -1.0, 48)
	add_child(ground)
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(90, 0.4, 90)
	cs.shape = sh
	body.add_child(cs)
	body.position = Vector3(0, -0.2, 0)
	add_child(body)


func _build_plaza() -> void:
	add_child(MeshKit.cylinder(7.5, 0.1, Color("#e8dcc4"), Vector3(0, 0.03, 0), -1.0, 40))
	add_child(MeshKit.torus(7.2, 7.6, Color("#cbb994"), Vector3(0, 0.06, 0)))
	# 지식의 등불
	add_child(MeshKit.cylinder(1.3, 0.6, Color("#b0bec5"), Vector3(0, 0.3, 0), 1.0, 16))
	add_child(MeshKit.cylinder(0.25, 3.4, Color("#78909c"), Vector3(0, 2.0, 0), 0.18, 12))
	MeshKit.static_box(self, Vector3(2.2, 2, 2.2), Vector3(0, 1, 0))
	_lamp_core = MeshKit.sphere(0.75, Color("#b0bec5"), Vector3(0, 4.3, 0), 0.4, 20)
	add_child(_lamp_core)
	add_child(MeshKit.torus(0.8, 0.95, Color("#ffd54f"), Vector3(0, 4.3, 0), 0.5))
	_lamp_light = OmniLight3D.new()
	_lamp_light.position = Vector3(0, 4.3, 0)
	_lamp_light.light_color = Color("#ffe082")
	add_child(_lamp_light)
	var label := MeshKit.text3d("지식의 등불", 48, Color("#fff8e1"), Color("#5d4037"))
	label.position = Vector3(0, 5.6, 0)
	add_child(label)


func _build_road(to: Vector3) -> void:
	var flat := Vector3(to.x, 0, to.z)
	var length := flat.length() - 7.0
	var dir := flat.normalized()
	var road := MeshKit.box(Vector3(3.2, 0.06, length), Color("#d7c7a5"), dir * (7.0 + length * 0.5) + Vector3(0, 0.02, 0))
	road.rotation.y = atan2(dir.x, dir.z)
	add_child(road)


## '내 집'으로 가는 문(E5). 작은 오두막 모양이고, 문 앞에서 누르면 내 집 지역으로 간다.
func _build_home_gate() -> void:
	var n := Node3D.new()
	var d := HOME_HOUSE_POS - HOME_GATE_POS
	n.add_child(MeshKit.box(Vector3(4.2, 0.2, 4.0), Color("#bcaaa4"), d + Vector3(0, 0.1, 0)))
	n.add_child(MeshKit.box(Vector3(3.6, 2.4, 3.4), Color("#fff8e1"), d + Vector3(0, 1.4, 0)))
	var roof := MeshKit.prism(Vector3(4.2, 1.4, 4.0), Color("#e57373"), d + Vector3(0, 3.3, 0))
	roof.rotation_degrees = Vector3(0, 90, 0)
	n.add_child(roof)
	n.add_child(MeshKit.box(Vector3(0.12, 1.7, 1.0), Color("#8d6e63"), d + Vector3(-1.82, 1.05, 0)))
	n.add_child(MeshKit.box(Vector3(0.1, 0.7, 0.8), Color("#fff3b0"), d + Vector3(-1.82, 1.6, 1.15), 0.5))
	n.add_child(MeshKit.box(Vector3(0.1, 0.7, 0.8), Color("#fff3b0"), d + Vector3(-1.82, 1.6, -1.15), 0.5))
	n.add_child(MeshKit.box(Vector3(1.2, 0.06, 1.4), Color("#d7c7a5"), Vector3(-0.2, 0.03, 0)))
	n.add_child(MeshKit.cylinder(0.25, 1.0, Color("#a1887f"), d + Vector3(0.9, 3.9, -0.9), -1.0, 8))
	home_gate = RegionGate.new()
	home_gate.setup("to_home", "home", "from_town", "내 집에 들어가기")
	home_gate.custom_model = MeshKit.bake(n)
	home_gate.position = HOME_GATE_POS
	add_child(home_gate)
	MeshKit.static_box(home_gate, Vector3(3.6, 2.4, 3.4), d + Vector3(0, 1.2, 0))
	var label := MeshKit.text3d("내 집", 44, Color.WHITE, Color("#c62828"))
	label.position = d + Vector3(0, 4.6, 0)
	home_gate.add_child(label)


## 탐험 지역 입구 자리(E7). regions.json의 town_gate [x, z].
static func region_gate_pos(region_id: String) -> Vector3:
	var g: Array = Content.region(region_id).get("town_gate", [0, 0])
	return Vector3(float(g[0]), 0, float(g[1]))


func _near_region_gate(p: Vector3, dist: float) -> bool:
	for r in Content.regions():
		if region_gate_pos(String(r["id"])).distance_to(p) < dist:
			return true
	if Adventure.enabled() and ADV_GATE_POS.distance_to(p) < dist:   # A4 모험 문
		return true
	return false


## 탐험 지역으로 가는 길 입구(E7). 나무 아치 + 이름 팻말. 닫혀 있으면 밧줄과 안내 팻말이 보인다.
func _build_region_gates() -> void:
	for r in Content.regions():
		var rid := String(r["id"])
		var pos := region_gate_pos(rid)
		var theme := String(r.get("theme", "forest"))
		var wood := Color("#8d6e63") if theme == "forest" else Color("#d7ccc8")
		var trim := Color("#66bb6a") if theme == "forest" else Color("#4fc3f7")
		var n := Node3D.new()
		n.add_child(MeshKit.box(Vector3(3.6, 0.06, 3.0), Color("#d7c7a5") if theme == "forest" else Color("#f3e5ab"), Vector3(0, 0.03, -0.4)))
		for sx in [-1.7, 1.7]:
			n.add_child(MeshKit.box(Vector3(0.36, 3.0, 0.36), wood, Vector3(sx, 1.5, 0)))
			n.add_child(MeshKit.sphere(0.32, trim, Vector3(sx, 3.15, 0), 0.0, 10))
		n.add_child(MeshKit.box(Vector3(4.0, 0.34, 0.44), wood, Vector3(0, 2.85, 0)))
		n.add_child(MeshKit.box(Vector3(2.6, 0.7, 0.12), Color("#fff8e1"), Vector3(0, 2.3, 0.24)))
		if theme == "forest":
			for k in 3:
				n.add_child(MeshKit.cone(0.5, 1.1, Color("#43a047"), Vector3(-1.2 + 1.2 * k, 3.4, 0), 8))
		else:
			n.add_child(MeshKit.torus(0.22, 0.34, Color("#ff8a65"), Vector3(0, 3.35, 0)))
		var gate := RegionGate.new()
		gate.setup("to_" + rid, rid, "from_town", "%s 가기" % Josa.ro(String(r.get("name", rid))))
		gate.locked_label = "%s 길 (닫힘)" % r.get("name", rid)
		gate.lock_check = Explore.lock_reason.bind(rid)
		gate.custom_model = MeshKit.bake(n)
		gate.position = pos
		gate.rotation.y = atan2(pos.x, pos.z)   # 아치 앞면(+z)이 마을 바깥을, 길은 마을 안쪽을 본다
		add_child(gate)
		for sx in [-1.7, 1.7]:
			MeshKit.static_box(gate, Vector3(0.4, 3.0, 0.4), Vector3(sx, 1.5, 0))
		var name_sign := MeshKit.text3d(String(r.get("name", rid)), 40, Color("#5d4037"), Color("#fff8e1"))
		name_sign.position = Vector3(0, 2.3, 0.4)
		gate.add_child(name_sign)
		var closed := Node3D.new()
		var rope := Node3D.new()
		rope.add_child(MeshKit.box(Vector3(3.0, 0.08, 0.08), Color("#a1887f"), Vector3(0, 0.9, 0)))
		rope.add_child(MeshKit.box(Vector3(3.0, 0.08, 0.08), Color("#a1887f"), Vector3(0, 0.5, 0)))
		closed.add_child(MeshKit.bake(rope))
		var lock_sign := MeshKit.text3d("발전 %d단계에 열려요" % int(r.get("unlock", {}).get("n", 1)), 28, Color.WHITE, Color("#6d4c41"))
		lock_sign.position = Vector3(0, 1.35, 0.1)
		closed.add_child(lock_sign)
		gate.add_child(closed)
		region_gates[rid] = {"gate": gate, "closed": closed}
	if Adventure.enabled():
		_build_adventure_gate()


## 모험 문(A4): 보라 기둥과 구름 지붕. 닫혀 있으면 밧줄과 "배움터 1단계" 팻말.
func _build_adventure_gate() -> void:
	var pos := ADV_GATE_POS
	var post := Color("#7a6fd6")
	var n := Node3D.new()
	n.add_child(MeshKit.box(Vector3(3.6, 0.06, 3.0), Color("#e6cf9b"), Vector3(0, 0.03, -0.4)))
	for sx in [-1.7, 1.7]:
		n.add_child(MeshKit.box(Vector3(0.36, 3.0, 0.36), post, Vector3(sx, 1.5, 0)))
		n.add_child(MeshKit.sphere(0.3, Color("#ffcf4a"), Vector3(sx, 3.15, 0), 0.6, 10))
	n.add_child(MeshKit.box(Vector3(4.0, 0.34, 0.44), post, Vector3(0, 2.85, 0)))
	n.add_child(MeshKit.box(Vector3(2.6, 0.7, 0.12), Color("#fff8e1"), Vector3(0, 2.3, 0.24)))
	for k in 3:
		n.add_child(MeshKit.sphere(0.55 if k == 1 else 0.42, Color("#eef0fb"), Vector3(-0.9 + 0.9 * k, 3.35, 0), 0.0, 10))
	adv_gate = RegionGate.new()
	adv_gate.setup("to_adv_map", AdventureMapRegion.ID, "from_town", "모험 문 들어가기")
	adv_gate.locked_label = "모험 문 (닫힘)"
	adv_gate.lock_check = Adventure.door_lock_reason
	adv_gate.custom_model = MeshKit.bake(n)
	adv_gate.position = pos
	adv_gate.rotation.y = atan2(pos.x, pos.z)
	add_child(adv_gate)
	for sx in [-1.7, 1.7]:
		MeshKit.static_box(adv_gate, Vector3(0.4, 3.0, 0.4), Vector3(sx, 1.5, 0))
	var name_sign := MeshKit.text3d("모험 문", 40, Color("#3b2f5c"), Color("#fff8e1"))
	name_sign.position = Vector3(0, 2.3, 0.4)
	adv_gate.add_child(name_sign)
	_adv_closed = Node3D.new()
	var rope := Node3D.new()
	rope.add_child(MeshKit.box(Vector3(3.0, 0.08, 0.08), Color("#a1887f"), Vector3(0, 0.9, 0)))
	rope.add_child(MeshKit.box(Vector3(3.0, 0.08, 0.08), Color("#a1887f"), Vector3(0, 0.5, 0)))
	_adv_closed.add_child(MeshKit.bake(rope))
	var lock_sign := MeshKit.text3d("배움터 1단계에 열려요", 28, Color.WHITE, Color("#5e548e"))
	lock_sign.position = Vector3(0, 1.35, 0.1)
	_adv_closed.add_child(lock_sign)
	adv_gate.add_child(_adv_closed)


## 친구가 된 보스 모형(모험 문 옆에 나란히. 문 뒤에 두면 기둥에 가리고, 문의 x축으로 늘어놓으면 화면 깊이 방향이라 서로 겹친다). 바뀐 것이 없으면 그대로 둔다.
func _refresh_adv_friends() -> void:
	if adv_gate == null:
		return
	var looks: Array = []
	for w in Content.adv_worlds():
		if Adventure.boss_done(String(w["id"])):
			var bs := Content.adv_stage(String(w.get("boss_stage", "")))
			looks.append(String(Adventure.boss_info(String(bs.get("boss_enemy", ""))).get("look", "mungesem")))
	var key := ",".join(looks)
	if key == _adv_friend_key:
		return
	_adv_friend_key = key
	if _adv_friends:
		_adv_friends.queue_free()
		_adv_friends = null
	if looks.is_empty():
		return
	var n := Node3D.new()
	for i in looks.size():
		n.add_child(AdvBoss.friend_figure(String(looks[i]), Vector3(2.6, 0, -0.4 - 1.3 * i)))
	_adv_friends = MeshKit.bake(n)
	_adv_friends.name = "AdvFriends"
	adv_gate.add_child(_adv_friends)


func adv_friend_count() -> int:
	return 0 if _adv_friend_key == "" or _adv_friend_key == "-" else _adv_friend_key.split(",").size()


func refresh_region_gates() -> void:
	for rid in region_gates.keys():
		(region_gates[rid]["closed"] as Node3D).visible = not Explore.is_open(rid)
	if _adv_closed:
		_adv_closed.visible = not Adventure.any_world_open()
	_refresh_adv_friends()
	# 입구 앞에 서 있는 동안 길이 열리면 아래 안내 글이 "(닫힘)"으로 남지 않게 다시 보낸다.
	if player:
		player.refresh_target()


func _build_nature() -> void:
	# 나무·덤불·울타리는 수가 많아 MultiMesh로 묶는다(드로우콜 약 300 → 7, NFR-02).
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261216
	var shadow_x: Array = []
	var shadow_c: Array = []
	var trunk_x: Array = []
	var trunk_c: Array = []
	var low_x: Array = []
	var low_c: Array = []
	var top_x: Array = []
	var top_c: Array = []
	var placed := 0
	var guard := 0
	while placed < 46 and guard < 600:
		guard += 1
		var a := rng.randf() * TAU
		var r := rng.randf_range(27.0, 39.0)
		var p := Vector3(cos(a) * r, 0, sin(a) * r)
		var ok := true
		for id in sites.keys():
			if (sites[id] as Node3D).position.distance_to(p) < 7.5:
				ok = false
				break
		if not ok:
			continue
		var leaf := Color("#5cae5a").lerp(Color("#3e8e41"), rng.randf())
		var sc := rng.randf_range(0.9, 1.4)
		# E5 '내 집' 오두막 자리. 색·크기를 뽑은 뒤에 건너뛰어 나머지 나무 자리는 E4와 같다.
		if p.distance_to(HOME_HOUSE_POS) < 5.5:
			continue
		if _near_region_gate(p, 4.5):   # E7 탐험 지역 입구(같은 방식으로 건너뛴다)
			continue
		var b := Basis.from_scale(Vector3.ONE * sc)
		shadow_x.append(Transform3D(Basis.from_scale(Vector3(sc, 1, sc)), p + Vector3(0, 0.035, 0)))
		shadow_c.append(Color(0.1, 0.12, 0.1, 0.28))
		trunk_x.append(Transform3D(b, p + Vector3(0, 0.6 * sc, 0)))
		trunk_c.append(Color("#8d6e4f"))
		low_x.append(Transform3D(b, p + Vector3(0, 1.7 * sc, 0)))
		low_c.append(leaf)
		top_x.append(Transform3D(b, p + Vector3(0, 2.4 * sc, 0)))
		top_c.append(leaf.lightened(0.08))
		placed += 1
	var blob := MeshKit.cylinder_mesh(1.0, 0.01, -1.0, 20)
	blob.rings = 1
	add_child(MeshKit.multimesh(blob, shadow_x, shadow_c, true, true))
	add_child(MeshKit.multimesh(MeshKit.cylinder_mesh(0.18, 1.2, -1.0, 8), trunk_x, trunk_c))
	add_child(MeshKit.multimesh(MeshKit.cylinder_mesh(1.0, 1.6, 0.0, 12), low_x, low_c))
	add_child(MeshKit.multimesh(MeshKit.cylinder_mesh(0.75, 1.3, 0.0, 12), top_x, top_c))
	var bush_x: Array = []
	var bush_c: Array = []
	for i in 20:
		var a := rng.randf() * TAU
		var r := rng.randf_range(16.0, 25.0)
		var p := Vector3(cos(a) * r, 0, sin(a) * r)
		var ok := true
		for id in sites.keys():
			if (sites[id] as Node3D).position.distance_to(p) < 6.5:
				ok = false
		if p.distance_to(GARDEN_POS) < 3.8:   # E4 텃밭 자리
			ok = false
		if p.distance_to(HOME_GATE_POS) < 3.5 or p.distance_to(GALLERY_POS) < 3.0:   # E5 내 집 문·작품 게시판
			ok = false
		if ok:
			var bc := Color("#7cc36f").lerp(Color("#5aa65a"), rng.randf())
			if _near_region_gate(p, 3.5):   # E7: 난수는 그대로 쓰고 자리만 비운다(다른 덤불 자리 유지)
				continue
			bush_x.append(Transform3D(Basis.IDENTITY, p + Vector3(0, 0.35, 0)))
			bush_c.append(bc)
	var bush_mesh := SphereMesh.new()
	bush_mesh.radius = 0.55
	bush_mesh.height = 1.1
	bush_mesh.radial_segments = 10
	bush_mesh.rings = 5
	add_child(MeshKit.multimesh(bush_mesh, bush_x, bush_c))
	# 울타리
	var post_x: Array = []
	var post_c: Array = []
	for i in 72:
		var a := TAU * float(i) / 72.0
		post_x.append(Transform3D(Basis.IDENTITY, Vector3(cos(a) * 40.5, 0.45, sin(a) * 40.5)))
		post_c.append(Color("#a1887f"))
	var post_mesh := BoxMesh.new()
	post_mesh.size = Vector3(0.18, 0.9, 0.18)
	add_child(MeshKit.multimesh(post_mesh, post_x, post_c))
	var rail := MeshKit.torus(40.4, 40.6, Color("#bcaaa4"), Vector3(0, 0.7, 0))
	add_child(rail)
