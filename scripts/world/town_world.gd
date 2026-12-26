class_name TownWorld
extends Node3D
## MIND TOWN 3D 월드. 땅·길·광장·시설 6곳·장식 자리·나무·울타리·주민과 플레이어·카메라를 코드로 만든다.

const PLOT_COUNT := 8
const SPAWN := Vector3(0, 0, 6)

var player: PlayerController
var rig: CameraRig
var sites := {}            # facility id -> FacilitySite
var npcs := {}             # npc id -> TownNpc
## Q4: 처음 10분 길 안내. 처음 몇 문제를 풀기 전까지 "!"가 뜬 주민 쪽을 가끔 가리킨다(설정 "길 안내 화살표").
const GUIDE_UNTIL_ANSWERS := 10
var guide_arrow: GuideArrow
var _guide_npc := ""
var _guide_t := 0.0
var plots: Array[DecorPlot] = []
var board: RequestBoard
## E4 통합 프로젝트: 게시판과 프로젝트가 마을에 남기는 결과물(건물 id -> 노드).
var project_board: ProjectBoard
var gallery_board: GalleryBoard
var home_gate: RegionGate
## E7 탐험 지역 입구: 지역 id -> {"gate": RegionGate, "closed": Node3D, "sign": Label3D}
var region_gates := {}
var project_outputs := {}
const PROJECT_BOARD_POS := Vector3(-9.36, 0, -2.14)   # 3.11.1: 광장 서쪽, 기차역 쪽 길 사이(TownLayout)
const GARDEN_POS := Vector3(24.43, 0, 13.47)   # 3.11.1: 둘레길 바깥, 잠수함 항구 가는 길 옆(TownLayout)
const LANTERN_RADIUS := 6.8
## E2 마을 소품: 마을 발전도 단계 -> 그 단계에서 생기는 소품을 한 메시로 구운 노드. 단계가 되면 보인다.
var prop_levels := {}
var _prop_shapes := {}     # 단계 -> [CollisionShape3D] (숨긴 소품은 길을 막지 않게 끈다)
const BOARD_POS := Vector3(8.44, 0, 6.73)   # 3.11.1: 광장 남동쪽, 과학 연구소와 국어 도서관 길 사이
## 확장 E5: 동쪽 분수 뒤 '내 집' 오두막 문과 작품 게시판
## 3.11.1: 둘레길 바깥 동쪽(TownLayout "home"). 오두막은 광장 쪽을 보게 돌려 놓는다.
const HOME_GATE_POS := Vector3(31.2, 0, -7.12)
const HOME_HOUSE_POS := Vector3(33.64, 0, -7.68)
const GALLERY_POS := Vector3(29.83, 0, -1.88)
## 모험 모드 A4: 모험 문(수학 탑과 디지털 센터 사이 가장자리, 초록 숲 입구와 마주 보는 자리).
## Adventure.enabled()일 때만 짓는다(2.1.0부터 배포 빌드에도 있다).
const ADV_GATE_POS := Vector3(13.02, 0, -27.03)   # 3.11.1: 북동쪽 바깥(TownLayout "adventure")
## M1(docs/maker/PLAN_MAKER.md §3.1): 모험 섬 공방 문. 도서관 서쪽 바깥 길(다른 입구와 같은 거리).
const MAKER_GATE_POS := Vector3(-23.45, 0, 18.7)   # 3.11.1: 남서쪽 바깥(TownLayout "maker")
var adv_gate: RegionGate
var _adv_closed: Node3D
## M1: 공방 문과 닫힘 밧줄
var maker_gate: RegionGate
var _maker_closed: Node3D
## S1(docs/expansion/PLAN_S.md §3.1): 기차역. 박물관과 공방 사이 서쪽 끝, 선로 가운데 자리(승강장은 마을 쪽).
## 마을 목록(Content.towns)이 두 곳 이상일 때만 짓는다.
const STATION_POS := Vector3(-35.1, 0, -8.01)   # 3.11.1: 서쪽 바깥(TownLayout "station")
var station: StationGate
## O1(docs/expansion/PLAN_O.md §3): 잠수함 항구. 과학 연구소 바깥, 바닷가 길 동쪽(마을 가장자리 쪽에 물웅덩이).
## 잠수함으로 가는 마을(towns.json port "town")이 있을 때만 짓는다.
const HARBOR_POS := Vector3(26.58, 0, 21.2)   # 3.11.1: 남동쪽 바깥(TownLayout "harbor")
var harbor: SubmarineDock
const TIMEPORT_POS := Vector3(-8.93, 0, 33.32)   # 3.12.0(J1): 역사 박물관 뒤 남남서쪽 바깥(TownLayout "timeport" 195°·34.5m)
var timeport: TimeMachineDock
const BALLOONPORT_POS := Vector3(-6.41, 0, -33.9)   # 3.12.1: 수학 회관 뒤 북북서쪽 바깥(TownLayout "balloonport" 349.3°·34.5m)
var balloonport: BalloonPad
const TUNNELPORT_POS := Vector3(22.5, 0, -26.15)   # 3.15.0(U1): 디지털 센터 뒤 북동쪽 바깥(TownLayout "tunnelport" 40.7°·34.5m)
var tunnelport: TunnelDock
## A5: 보스와 친구가 되면 모험 문 옆에 작은 친구 모형이 선다(세계마다 하나, docs/adventure/01 §7.4 "마을 장식")
var _adv_friends: Node3D
var _adv_friend_key := "-"
## V3: 가까이 갔을 때만 보이는 이름표 그룹(주민 이름·시설 단계·소품·닫힌 길 안내 등, docs/visual/03 VR-36).
## 시설 이름·길 입구 이름·느낌표처럼 길을 찾는 데 쓰는 표시는 늘 보인다.
const NEAR_LABEL := "town_near_label"
const LABEL_NEAR := 13.0
var _label_t := 0.0
## V3 바닥: 길이 지나가는 선분(광장 가장자리 → 목적지) [시작 거리, 끝 점]
var _roads: Array = []
## 3.11.1 둘레길 바깥 장소(지금 지은 것만): [id, 각도, 땅 색, 공터 중심 거리, 길 끝 거리, 표지 글]
var _places: Array = []
## 3.11.1 꾸미기 자리 8곳: 배움터 길 사이 가운데(광장과 둘레길 사이). 남쪽 사이에는 두 자리.
const PLOT_SPOTS := [Vector3(5.42, 0, -11.26), Vector3(12.19, 0, -2.78), Vector3(10.79, 0, 8.6), Vector3(-9.77, 0, 7.79),
	Vector3(-12.19, 0, -2.78), Vector3(-5.42, 0, -11.26), Vector3(1.81, 0, 12.87), Vector3(-1.81, 0, 12.87)]
var _lamp_core: MeshInstance3D
var _lamp_light: OmniLight3D
var _sun: DirectionalLight3D
var _env: WorldEnvironment


func _ready() -> void:
	name = "TownWorld"
	_build_environment()
	_build_plaza()
	# 지역 학습소(E7, region이 town이 아닌 시설)는 마을이 아니라 그 지역 안에 선다.
	for f in Content.town_facilities():
		var site := FacilitySite.new()
		site.setup(f)
		add_child(site)
		sites[f["id"]] = site
		_build_road(site.position)
	_places = active_places()
	_build_ground()
	for i in PLOT_COUNT:
		var plot := DecorPlot.new()
		plot.setup(i, PLOT_SPOTS[i])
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
	_build_station()
	_build_harbor()
	_build_timeport()
	_build_balloonport()
	_build_tunnelport()
	_build_signposts()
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
	guide_arrow = GuideArrow.new()
	add_child(guide_arrow)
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


## 이름표는 플레이어 가까이(LABEL_NEAR)만 보인다. 0.2초마다 확인한다(이름표 하나가 그리기 2번이라
## 가장 넓게 본 마을에서 이름표만 96번 그렸다, PHASE_V3 §3).
func _process(delta: float) -> void:
	_tick_guide(delta)
	_label_t -= delta
	if _label_t > 0.0:
		return
	_label_t = 0.2
	update_near_labels()


func update_near_labels() -> void:
	if player == null:
		return
	var pp := player.global_position
	for l in get_tree().get_nodes_in_group(NEAR_LABEL):
		var n := l as Node3D
		if n == null or not n.is_inside_tree():
			continue
		var d := Vector2(n.global_position.x - pp.x, n.global_position.z - pp.z).length()
		n.visible = d < LABEL_NEAR
	spread_labels()


## Q4: 화면에서 서로 겹친 이름표(알약 바탕이 있는 것)를 위로 비켜 세운다. 아래에 있는 것부터 자리를 잡는다.
## 이름표 자리는 처음 자리(meta "base_y")에서 한 칸씩(글자 높이) 최대 3칸까지 올린다.
func spread_labels() -> void:
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	if cam == null:
		return
	var tags: Array = []
	for n in get_tree().get_nodes_in_group(MeshKit.SCALED_LABEL):
		var l := n as Label3D
		if l == null or not l.is_inside_tree() or l.get_node_or_null("Pill") == null or not is_ancestor_of(l):
			continue
		if not l.has_meta("base_y"):
			l.set_meta("base_y", l.position.y)
		l.position.y = float(l.get_meta("base_y"))
		if l.is_visible_in_tree() and not cam.is_position_behind(l.global_position):
			tags.append(l)
	tags.sort_custom(func(a, b): return cam.unproject_position(a.global_position).y > cam.unproject_position(b.global_position).y)
	var placed: Array = []
	for t in tags:
		var l := t as Label3D
		var step: float = float(l.font_size) * l.pixel_size * 1.5
		for k in 4:
			var r := label_rect(cam, l)
			var hit := false
			for pr in placed:
				if r.intersects(pr):
					hit = true
					break
			if not hit or k == 3:
				placed.append(r)
				break
			l.position.y += step / maxf(0.001, l.global_transform.basis.get_scale().y)


## 이름표가 화면에서 차지하는 사각형(대략)
static func label_rect(cam: Camera3D, l: Label3D) -> Rect2:
	var w := UiTheme.font("bold").get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, l.font_size).x * l.pixel_size + l.font_size * l.pixel_size
	var h := float(l.font_size) * l.pixel_size * 1.35
	var c := l.global_position
	var right := cam.global_transform.basis.x.normalized()
	var up := cam.global_transform.basis.y.normalized()
	var p0 := cam.unproject_position(c - right * w / 2.0 - up * h / 2.0)
	var p1 := cam.unproject_position(c + right * w / 2.0 + up * h / 2.0)
	return Rect2(Vector2(minf(p0.x, p1.x), minf(p0.y, p1.y)), (p1 - p0).abs())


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
	if station:
		station.refresh()
	if harbor:
		harbor.refresh()
	if timeport:
		timeport.refresh()
	if balloonport:
		balloonport.refresh()
	if tunnelport:
		tunnelport.refresh()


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
	_guide_npc = guide_target()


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
	var garden := BlockKit.bake_blocks(g)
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
	var fest := BlockKit.bake_blocks(f)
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
		var baked := BlockKit.bake_blocks(root)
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
			t.add_to_group(NEAR_LABEL)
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
		# Y5: 마을 등급이 오를수록 하늘 위쪽이 더 맑은 파랑
		var sm: ProceduralSkyMaterial = null
		if _env.environment.sky:
			sm = _env.environment.sky.sky_material as ProceduralSkyMaterial
		if sm:
			sm.sky_top_color = SKY_TOP.lerp(SKY_TOP_BRIGHT, g / 4.0)


## Y5: 하늘 그라데이션(위는 파랑, 지평선은 섬 안개 바다와 비슷한 옅은 색이라 뒤에서 보기에서 띠가 덜 끊긴다).
## 빛·주변광은 예전 그대로(색 주변광, Linear). 빛 번짐(glow)은 그래픽 품질 "높음"에서만.
const SKY_TOP := Color("#78bdf0")
const SKY_TOP_BRIGHT := Color("#5aaef0")
const SKY_HORIZON := Color("#dcecf8")
const SKY_BELOW := Color("#cfe2f2")


func _build_environment() -> void:
	_env = WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.background_color = Color("#9fd1f2")
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = SKY_TOP
	sm.sky_horizon_color = SKY_HORIZON
	sm.sky_curve = 0.12
	sm.ground_horizon_color = SKY_HORIZON
	sm.ground_bottom_color = SKY_BELOW
	sm.ground_curve = 0.05
	sm.sun_angle_max = 0.0
	sm.sun_curve = 0.0
	sm.use_debanding = true
	env.sky = Sky.new()
	env.sky.sky_material = sm
	env.sky.radiance_size = Sky.RADIANCE_SIZE_32
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED   # 하늘 반사는 쓰지 않음(예전 색 배경과 같은 광택)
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
	_sun.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY   # 하늘에 해 원반을 그리지 않음
	add_child(_sun)
	apply_env_quality()
	if not EventBus.settings_changed.is_connected(apply_env_quality):
		EventBus.settings_changed.connect(apply_env_quality)


## Y5: 빛 번짐은 "높음"에서만(낮은 PC 부담·하얗게 뜨는 것 방지). 빛나는 재질(EMISSION)만 번지도록 문턱을 높게.
func apply_env_quality() -> void:
	if _env == null or _env.environment == null:
		return
	var e := _env.environment
	e.glow_enabled = Settings.graphics_quality >= 2
	e.glow_intensity = 0.55
	e.glow_strength = 0.9
	e.glow_bloom = 0.0
	e.glow_hdr_threshold = 0.95
	e.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE


## V3 바닥(VR-31): 2m 블록 타일, 광장·길·경계는 1m 타일. 타일 크기마다 MultiMesh 하나(색은 타일마다 조금씩 다름).
## 부딪힘은 예전과 같은 평평한 상자 하나다.
func _build_ground() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261219
	var big_x: Array = []
	var big_c: Array = []
	var small_x: Array = []
	var small_c: Array = []
	var cells := 21   # 반지름 42 → 2m 칸 -21..20
	for gz in range(-cells, cells):
		for gx in range(-cells, cells):
			var cx := gx * 2.0 + 1.0
			var cz := gz * 2.0 + 1.0
			if Vector2(cx, cz).length() > 42.5:   # 그 밖은 언덕 칸(같은 2m 격자라 틈이 없다)
				continue
			var kinds: Array = []
			for sub in [Vector2(-0.5, -0.5), Vector2(0.5, -0.5), Vector2(-0.5, 0.5), Vector2(0.5, 0.5)]:
				kinds.append(_ground_kind(Vector2(cx, cz) + sub))
			var same := true
			for k in kinds:
				if k != kinds[0]:
					same = false
			if same and kinds[0] != "":
				big_x.append(Transform3D(Basis.IDENTITY, Vector3(cx, 0, cz)))
				big_c.append(_ground_color(String(kinds[0]), rng, Vector2(cx, cz)))
			else:
				var subs := [Vector2(-0.5, -0.5), Vector2(0.5, -0.5), Vector2(-0.5, 0.5), Vector2(0.5, 0.5)]
				for i in 4:
					if kinds[i] == "":
						continue
					var sp: Vector2 = Vector2(cx, cz) + subs[i]
					small_x.append(Transform3D(Basis.IDENTITY, Vector3(sp.x, 0, sp.y)))
					small_c.append(_ground_color(String(kinds[i]), rng, sp))
	var mat := BlockKit.plastic_glow_vc()
	var big := MeshKit.multimesh(BlockKit.tile_mesh(2.0, 0.5, 0.1), big_x, big_c)
	big.material_override = mat
	big.name = "GroundTiles2"
	add_child(big)
	var small := MeshKit.multimesh(BlockKit.tile_mesh(1.0, 0.5, 0.07), small_x, small_c)
	small.material_override = mat
	small.name = "GroundTiles1"
	add_child(small)
	# 타일 사이 홈 아래 깔판(홈 사이로 하늘색이 비치지 않게)
	var under := MeshKit.cylinder(52.0, 0.1, Color("#6f8c48"), Vector3(0, -0.16, 0), -1.0, 48)
	under.name = "GroundUnder"
	add_child(under)
	_build_hills(rng)
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(90, 0.4, 90)
	cs.shape = sh
	body.add_child(cs)
	body.position = Vector3(0, -0.2, 0)
	add_child(body)


## 땅 종류: 광장 · 광장 테두리 · 길 · 풀 · ""(섬 밖)
func _ground_kind(p: Vector2) -> String:
	var r := p.length()
	if r > 44.5:
		return ""
	if r <= 7.0:
		return "plaza"
	if r <= 7.9:
		return "rim"
	# 3.11.1: 배움터 앞마당(배움터 색이 살짝 도는 돌바닥)과 바깥 장소 공터(장소마다 다른 색)
	for fid in sites.keys():
		var sp: Vector3 = (sites[fid] as Node3D).position
		if p.distance_to(Vector2(sp.x, sp.z)) <= TownLayout.COURT_R:
			return "court:" + String(fid)
	for pl in _places:
		var c := TownLayout.at(float(pl[1]), float(pl[3]))
		if p.distance_to(Vector2(c.x, c.z)) <= TownLayout.CLEAR_R:
			return "clear:" + String(pl[0])
	if absf(r - TownLayout.RING_R) <= TownLayout.RING_HALF:   # 둘레길
		return "path"
	for pl in _places:   # 나들이 길(둘레길 → 바깥 장소, 조금 좁고 색이 다르다)
		var d3 := TownLayout.dir(float(pl[1]))
		var dir2 := Vector2(d3.x, d3.z)
		var al := p.dot(dir2)
		if al >= TownLayout.RING_R and al <= float(pl[4]) and absf(p.dot(Vector2(-dir2.y, dir2.x))) <= TownLayout.TRAIL_HALF:
			return "trail"
	for to in _roads:
		var t := Vector2((to as Vector3).x, (to as Vector3).z)
		var dir := t.normalized()
		var along := p.dot(dir)
		if along < 7.0 or along > t.length() - 1.0:
			continue
		if absf(p.dot(Vector2(-dir.y, dir.x))) <= 1.6:
			return "path"
	return "grass"


func _ground_color(kind: String, rng: RandomNumberGenerator, at := Vector2.ZERO) -> Color:
	var base: Color
	match kind:
		"plaza":
			base = Color("#e8dcc4")
		"rim":
			base = Color("#cbb994")
		"path":
			base = Color("#d7c7a5")
		"trail":
			base = Color("#c9bfa6")
		_:
			if kind.begins_with("court:"):
				base = Color("#e6dcc6").lerp(Color(String(Content.facility(kind.substr(6)).get("color", "#e6dcc6"))), 0.2)
			elif kind.begins_with("clear:"):
				base = Color(String(TownLayout.PLACES.get(kind.substr(6), [0, "#d7c7a5"])[1]))
			else:
				base = _grass_tint(at)
				# 3.11.1: 풀밭은 타일마다 흔들림을 줄이고(바둑판처럼 보이지 않게) 넓은 얼룩으로 결을 준다
				var jg := rng.randf_range(-0.015, 0.015)
				return base.lightened(jg) if jg > 0.0 else base.darkened(-jg)
	var j := rng.randf_range(-0.035, 0.035)
	return base.lightened(j) if j > 0.0 else base.darkened(-j)


## 3.11.1: 풀밭 색 얼룩(넓게 번지는 밝은 풀·짙은 풀). 같은 자리는 늘 같은 색.
static func _grass_tint(p: Vector2) -> Color:
	var base := Color("#9ccc65")
	var u := sin(p.x * 0.13 + 0.6) + cos(p.y * 0.11 - p.x * 0.04)
	var v := sin(p.y * 0.17 + 2.1) * cos(p.x * 0.09 - 0.8)
	if u > 0.7:
		return base.lerp(Color("#addb72"), clampf((u - 0.7) * 1.2, 0.0, 1.0))
	if v < -0.35:
		return base.lerp(Color("#8cbf5a"), clampf((-v - 0.35) * 1.6, 0.0, 1.0))
	return base


## V3 언덕(VR-32): 울타리 밖을 두르는 블록 계단 언덕(1~3층)과 멀리 큰 블록 덩어리.
## 풀색 한 가지로 칠한다(옆면에 흙이 보이는 풀 블록 무늬는 쓰지 않음, docs/visual/07 §2).
func _build_hills(rng: RandomNumberGenerator) -> void:
	var heights := {}
	for gz in range(-26, 26):
		for gx in range(-26, 26):
			var c := Vector2(gx * 2.0 + 1.0, gz * 2.0 + 1.0)
			var r := c.length()
			if r <= 42.5 or r > 50.0:
				continue
			var a := atan2(c.y, c.x)
			var wave := 0.5 + 0.5 * sin(a * 5.0 + 0.7) * cos(a * 3.0 - 1.1)
			heights[Vector2i(gx, gz)] = clampi(int(1.0 + wave * 2.6 + (r - 42.5) / 4.0), 1, 4)
	var hx: Array = []
	var hc: Array = []
	for cell in heights.keys():
		var h: int = heights[cell]
		var c := Vector2(cell.x * 2.0 + 1.0, cell.y * 2.0 + 1.0)
		for k in h:
			# 네 이웃이 모두 이 층보다 높으면 옆면이 안 보이고, 맨 위가 아니면 윗면도 안 보여서 뺀다(삼각형 절약)
			if k < h - 1:
				var hidden := true
				for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
					if int(heights.get(cell + d, 0)) <= k:
						hidden = false
				if hidden:
					continue
			hx.append(Transform3D(Basis.IDENTITY, Vector3(c.x, float(k + 1) * 0.9, c.y)))
			var col := Color("#8bc34a").darkened(0.18 - 0.05 * k).lerp(Color("#7cb342"), rng.randf() * 0.4)
			hc.append(col)
	var hills := MeshKit.multimesh(BlockKit.tile_mesh(2.0, 0.9, 0.14), hx, hc)
	hills.material_override = BlockKit.plastic_glow_vc()
	hills.name = "Hills"
	hills.set_meta("colors", PackedColorArray(hc))   # 시험용(화면 없는 시험은 인스턴스 색을 읽을 수 없다)
	add_child(hills)
	var fx: Array = []
	var fc: Array = []
	for i in 14:
		var a := TAU * float(i) / 14.0 + rng.randf_range(-0.15, 0.15)
		var r := rng.randf_range(58.0, 70.0)
		var w := rng.randf_range(8.0, 14.0)
		var hgt := rng.randf_range(3.0, 8.0)
		fx.append(Transform3D(Basis.from_scale(Vector3(w, hgt, w * 0.8)).rotated(Vector3.UP, a), Vector3(cos(a) * r, hgt, sin(a) * r)))
		fc.append(Color("#a9d39a").lerp(Color("#9cc7c9"), rng.randf()))
	var far := MeshKit.multimesh(BlockKit.tile_mesh(1.0, 1.0, 0.08), fx, fc)
	far.material_override = BlockKit.plastic_glow_vc()
	far.name = "FarHills"
	add_child(far)


func _build_plaza() -> void:
	var n := Node3D.new()
	# 지식의 등불: 층층 받침 + 네모 기둥 + 빛나는 블록
	n.add_child(BlockKit.box(Vector3(2.8, 0.35, 2.8), Color("#b0bec5"), Vector3(0, 0.17, 0)))
	n.add_child(BlockKit.box(Vector3(2.1, 0.35, 2.1), Color("#c5d0d6"), Vector3(0, 0.52, 0)))
	n.add_child(BlockKit.box(Vector3(0.5, 3.2, 0.5), Color("#78909c"), Vector3(0, 2.3, 0)))
	n.add_child(MeshKit.torus(0.8, 0.95, Color("#ffd54f"), Vector3(0, 4.3, 0), 0.5))
	add_child(BlockKit.bake_blocks(n))
	MeshKit.static_box(self, Vector3(2.2, 2, 2.2), Vector3(0, 1, 0))
	_lamp_core = MeshInstance3D.new()
	_lamp_core.mesh = BlockKit.edge_box_mesh(Vector3(1.1, 1.1, 1.1), 0.28)
	_lamp_core.position = Vector3(0, 4.3, 0)
	_lamp_core.rotation_degrees = Vector3(35, 45, 0)
	_lamp_core.material_override = MeshKit.mat(Color("#b0bec5"), 0.4)
	add_child(_lamp_core)
	_lamp_light = OmniLight3D.new()
	_lamp_light.position = Vector3(0, 4.3, 0)
	_lamp_light.light_color = Color("#ffe082")
	add_child(_lamp_light)
	var label := MeshKit.text3d("지식의 등불", 48, Color("#fff8e1"), Color("#5d4037"))
	label.position = Vector3(0, 5.6, 0)
	label.add_to_group(NEAR_LABEL)
	add_child(label)


## 길은 바닥 타일로 그린다(V3). 여기서는 길 선분만 기억한다.
func _build_road(to: Vector3) -> void:
	_roads.append(Vector3(to.x, 0, to.z) * ((Vector3(to.x, 0, to.z).length() - 3.0) / maxf(0.1, Vector3(to.x, 0, to.z).length())))


## '내 집'으로 가는 문(E5). 작은 오두막 모양이고, 문 앞에서 누르면 내 집 지역으로 간다.
func _build_home_gate() -> void:
	var n := Node3D.new()
	var d := Vector3(HOME_GATE_POS.distance_to(HOME_HOUSE_POS), 0, 0)   # 3.11.1: 집 안쪽 기준(문은 -x, 광장 쪽)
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
	home_gate.custom_model = BlockKit.bake_blocks(n)
	home_gate.position = HOME_GATE_POS
	var out := (HOME_HOUSE_POS - HOME_GATE_POS).normalized()
	home_gate.rotation.y = atan2(-out.z, out.x)   # 로컬 +x가 바깥(오두막 쪽)을 본다
	add_child(home_gate)
	MeshKit.static_box(home_gate, Vector3(3.6, 2.4, 3.4), d + Vector3(0, 1.2, 0))
	var label := MeshKit.text3d("내 집", 44, Color.WHITE, Color("#c62828"))
	label.position = d + Vector3(0, 4.6, 0)
	home_gate.add_child(label)


## 3.11.1: 나무·덤불을 두지 않을 자리(길·둘레길·공터·앞마당, 소품·게시판·텃밭·꾸미기 자리 둘레).
func _keep_clear(p: Vector3, pad: float) -> bool:
	for off in [Vector2.ZERO, Vector2(pad, 0), Vector2(-pad, 0), Vector2(0, pad), Vector2(0, -pad)]:
		if _ground_kind(Vector2(p.x, p.z) + off) != "grass":
			return true
	for tp in Content.town_props():
		var q: Array = tp.get("pos", [0, 0])
		if Vector2(float(q[0]), float(q[1])).distance_to(Vector2(p.x, p.z)) < 2.4 + pad:
			return true
	for q in [GARDEN_POS, GALLERY_POS, BOARD_POS, PROJECT_BOARD_POS]:
		if (q as Vector3).distance_to(p) < 3.0 + pad:
			return true
	for q in PLOT_SPOTS:
		if (q as Vector3).distance_to(p) < 2.0 + pad:
			return true
	return false


## 3.11.1: 둘레길 양쪽 풀밭에 작은 꽃(길을 따라 둥글게 이어져 둘레길이 잘 보이게). MultiMesh 하나.
func _build_ring_flowers() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261224
	var xs: Array = []
	var cs: Array = []
	var cols := [Color("#ffd54f"), Color("#f48fb1"), Color("#ffffff"), Color("#ce93d8"), Color("#ffab91")]
	for side_r in [TownLayout.RING_R - TownLayout.RING_HALF - 0.55, TownLayout.RING_R + TownLayout.RING_HALF + 0.55]:
		for k in 90:
			var a := TAU * (float(k) + rng.randf_range(-0.3, 0.3)) / 90.0
			var p: Vector3 = Vector3(cos(a), 0, sin(a)) * (float(side_r) + rng.randf_range(-0.2, 0.2))
			if _ground_kind(Vector2(p.x, p.z)) != "grass" or _keep_clear_props(p, 0.6):
				continue
			var sc := rng.randf_range(0.8, 1.2)
			xs.append(Transform3D(Basis.from_scale(Vector3.ONE * sc), p + Vector3(0, 0.12, 0)))
			cs.append(cols[rng.randi() % cols.size()])
	if xs.is_empty():
		return
	var sm := SphereMesh.new()
	sm.radius = 0.16
	sm.height = 0.22
	sm.radial_segments = 6
	sm.rings = 3
	var mm := MeshKit.multimesh(sm, xs, cs)
	mm.material_override = BlockKit.plastic_glow_vc()
	mm.name = "RingFlowers"
	add_child(mm)


## 소품·게시판·꾸미기 자리 둘레인지(꽃·나무를 두지 않는다).
func _keep_clear_props(p: Vector3, pad: float) -> bool:
	for tp in Content.town_props():
		var q: Array = tp.get("pos", [0, 0])
		if Vector2(float(q[0]), float(q[1])).distance_to(Vector2(p.x, p.z)) < 1.6 + pad:
			return true
	for q in PLOT_SPOTS:
		if (q as Vector3).distance_to(p) < 1.6 + pad:
			return true
	return false


## 3.11.1: 지금 마을에 지은 바깥 장소(TownLayout.PLACES 중 켜진 것). [id, 각도, 땅 색, 공터 거리, 길 끝 거리, 표지 글]
static func active_places() -> Array:
	var out: Array = []
	for id in TownLayout.PLACES.keys():
		var label := ""
		if id == "adventure" or id == "maker":
			if not Adventure.enabled():
				continue
			label = "모험 문" if id == "adventure" else "섬 공방"
		elif id == "home":
			label = "내 집"
		elif id == "harbor":
			if not harbor_enabled():
				continue
			label = "잠수함 항구"
		elif id == "timeport":
			if not timeport_enabled():
				continue
			label = "타임머신 정류장"
		elif id == "balloonport":
			if not balloonport_enabled():
				continue
			label = "열기구 정류장"
		elif id == "tunnelport":
			if not tunnelport_enabled():
				continue
			label = "지하철역"
		elif id == "station":
			if not TownTravel.enabled():
				continue
			label = "기차역"
		else:
			if Content.region(id).is_empty():
				continue
			label = "%s 길" % String(Content.region(id).get("name", id))
		var pl: Array = TownLayout.PLACES[id]
		out.append([id, float(pl[0]), String(pl[1]), float(pl[2]), float(pl[3]), label])
	return out


## 3.11.1: 둘레길에서 바깥 장소로 꺾는 자리마다 길 표지(장소 이름과 그 장소 땅 색 띠). 가까이 가면 글이 보인다.
func _build_signposts() -> void:
	var n := Node3D.new()
	var labels: Array = []
	for pl in _places:
		var th := float(pl[1])
		var p := TownLayout.at(th, TownLayout.RING_R + TownLayout.RING_HALF + 0.8, TownLayout.TRAIL_HALF + 0.7)
		var col := Color(String(pl[2]))
		var sign := Node3D.new()
		sign.position = p
		sign.rotation.y = deg_to_rad(-th)   # 앞면이 둘레길(광장 쪽)을 본다
		sign.add_child(MeshKit.box(Vector3(0.18, 2.2, 0.18), Color("#8d6e63"), Vector3(0, 1.1, 0)))
		sign.add_child(MeshKit.box(Vector3(1.9, 0.62, 0.12), Color("#fff8e1"), Vector3(0, 1.85, 0.12)))
		sign.add_child(MeshKit.box(Vector3(1.9, 0.16, 0.13), col.darkened(0.25), Vector3(0, 1.48, 0.12)))
		n.add_child(sign)
		labels.append([String(pl[5]), p, col])
	# 배움터 입구 깃발: 배움터 길이 둘레길과 만나는 자리 양옆에 배움터 색 깃발 두 개(멀리서도 어느 길인지 보이게)
	for fid in sites.keys():
		var th := TownLayout.angle_of((sites[fid] as Node3D).position)
		var fc := Color(String(Content.facility(fid).get("color", "#888888")))
		for lat in [-2.5, 2.5]:
			var fp := TownLayout.at(th, TownLayout.RING_R + TownLayout.RING_HALF + 0.5, lat)
			var flag := Node3D.new()
			flag.position = fp
			flag.rotation.y = deg_to_rad(-th)
			flag.add_child(MeshKit.box(Vector3(0.14, 3.0, 0.14), Color("#eceff1"), Vector3(0, 1.5, 0)))
			flag.add_child(MeshKit.sphere(0.13, Color("#ffd54f"), Vector3(0, 3.08, 0), 0.0, 8))
			var sx := 0.48 if lat > 0.0 else -0.48
			flag.add_child(MeshKit.box(Vector3(0.84, 1.1, 0.06), fc, Vector3(sx, 2.35, 0)))
			flag.add_child(MeshKit.box(Vector3(0.84, 0.14, 0.07), fc.lightened(0.45), Vector3(sx, 1.86, 0)))
			n.add_child(flag)
	var baked := BlockKit.bake_blocks(n)
	baked.name = "Signposts"
	add_child(baked)
	for lab in labels:
		var t := MeshKit.text3d(String(lab[0]), 38, Color("#3e2723"), Color("#fff8e1"))
		t.add_to_group(NEAR_LABEL)
		t.position = (lab[1] as Vector3) + Vector3(0, 2.6, 0)
		baked.add_child(t)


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
	if Adventure.enabled() and MAKER_GATE_POS.distance_to(p) < dist:   # M1 공방 문
		return true
	if near_station(p, dist - 2.0):   # S1 기차역(선로·승강장 네모 자리)
		return true
	if harbor_enabled() and HARBOR_POS.distance_to(p) < dist + 3.5:   # O1 잠수함 항구(물웅덩이·등대)
		return true
	if timeport_enabled() and TIMEPORT_POS.distance_to(p) < dist + 2.5:   # J1 타임머신 정류장(돌판·시계 아치)
		return true
	if balloonport_enabled() and BALLOONPORT_POS.distance_to(p) < dist + 3.0:   # 3.12.1 열기구 정류장(나무 데크·열기구)
		return true
	if tunnelport_enabled() and TUNNELPORT_POS.distance_to(p) < dist + 3.0:   # U1 지하철역(언덕 터널·승강장)
		return true
	return false


## O1: 잠수함 항구를 짓는지(마인드 타운에서 잠수함으로 가는 마을이 있을 때).
static func harbor_enabled() -> bool:
	if not TownTravel.enabled():
		return false
	for t in Content.towns():
		if String(t.get("port", "")) == "town" and String(t.get("travel", "")) == "submarine":
			return true
	return false


## O1: 잠수함 항구(SubmarineDock). +z(잔교 쪽)가 광장을 본다.
func _build_harbor() -> void:
	if not harbor_enabled():
		return
	harbor = SubmarineDock.new()
	harbor.setup("town", "meadow")
	harbor.near_group = NEAR_LABEL
	harbor.position = HARBOR_POS
	var to_center := -Vector3(HARBOR_POS.x, 0, HARBOR_POS.z).normalized()
	harbor.rotation.y = atan2(to_center.x, to_center.z)
	add_child(harbor)


## J1: 타임머신 정류장을 짓는지(마인드 타운에서 타임머신으로 가는 마을이 있을 때).
static func timeport_enabled() -> bool:
	if not TownTravel.enabled():
		return false
	for t in Content.towns():
		if String(t.get("travel", "")) == "timemachine" and String(t.get("port", "")) == "town":
			return true
	return false


## J1: 타임머신 정류장(TimeMachineDock). +z(계단 쪽)가 광장을 본다.
func _build_timeport() -> void:
	if not timeport_enabled():
		return
	timeport = TimeMachineDock.new()
	timeport.near_group = NEAR_LABEL
	timeport.setup("town", "meadow")
	timeport.position = TIMEPORT_POS
	var to_center := -Vector3(TIMEPORT_POS.x, 0, TIMEPORT_POS.z).normalized()
	timeport.rotation.y = atan2(to_center.x, to_center.z)
	add_child(timeport)


## 3.12.1: 열기구 정류장을 짓는지(마인드 타운에서 열기구로 가는 마을이 있을 때).
static func balloonport_enabled() -> bool:
	if not TownTravel.enabled():
		return false
	for t in Content.towns():
		if String(t.get("travel", "")) == "balloon" and String(t.get("port", "")) == "town":
			return true
	return false


## 3.12.1: 열기구 정류장(BalloonPad "meadow"). +z(데크 앞)가 광장을 본다.
func _build_balloonport() -> void:
	if not balloonport_enabled():
		return
	balloonport = BalloonPad.new()
	balloonport.near_group = NEAR_LABEL
	balloonport.setup("town", "meadow")
	balloonport.position = BALLOONPORT_POS
	var to_center := -Vector3(BALLOONPORT_POS.x, 0, BALLOONPORT_POS.z).normalized()
	balloonport.rotation.y = atan2(to_center.x, to_center.z)
	add_child(balloonport)


## U1(3.15.0): 지하철역을 짓는지(마인드 타운에서 지하터널 열차로 가는 마을이 있을 때).
static func tunnelport_enabled() -> bool:
	if not TownTravel.enabled():
		return false
	for t in Content.towns():
		if String(t.get("travel", "")) == "tunnel" and String(t.get("port", "")) == "town":
			return true
	return false


## U1: 지하철역(TunnelDock "meadow"). +z(승강장 앞)가 광장을 본다.
func _build_tunnelport() -> void:
	if not tunnelport_enabled():
		return
	tunnelport = TunnelDock.new()
	tunnelport.near_group = NEAR_LABEL
	tunnelport.setup("town", "meadow")
	tunnelport.position = TUNNELPORT_POS
	var to_center := -Vector3(TUNNELPORT_POS.x, 0, TUNNELPORT_POS.z).normalized()
	tunnelport.rotation.y = atan2(to_center.x, to_center.z)
	add_child(tunnelport)


## S1: 기차역 네모 자리(선로 30m·승강장) 안인지. 역이 없으면 늘 false.
func near_station(p: Vector3, pad: float) -> bool:
	if not TownTravel.enabled():
		return false
	var to_center := -Vector3(STATION_POS.x, 0, STATION_POS.z).normalized()
	var along := Vector3(to_center.z, 0, -to_center.x)
	var d := p - STATION_POS
	var lx := d.dot(along)
	var lz := d.dot(to_center)
	return absf(lx) < 16.5 + pad and lz > -3.0 - pad and lz < 6.0 + pad


## S1: 기차역(StationGate). 승강장(+z)이 광장을 본다. 마을 바깥 쪽 끝에 선로가 있다.
func _build_station() -> void:
	if not TownTravel.enabled():
		return
	station = StationGate.new()
	station.setup("town", "meadow")
	station.near_group = NEAR_LABEL
	station.position = STATION_POS
	var to_center := -Vector3(STATION_POS.x, 0, STATION_POS.z).normalized()
	station.rotation.y = atan2(to_center.x, to_center.z)
	add_child(station)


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
		gate.custom_model = BlockKit.bake_blocks(n)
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
		closed.add_child(BlockKit.bake_blocks(rope))
		var lock_sign := MeshKit.text3d("발전 %d단계에 열려요" % int(r.get("unlock", {}).get("n", 1)), 28, Color.WHITE, Color("#6d4c41"))
		lock_sign.add_to_group(NEAR_LABEL)
		lock_sign.position = Vector3(0, 1.35, 0.1)
		closed.add_child(lock_sign)
		gate.add_child(closed)
		region_gates[rid] = {"gate": gate, "closed": closed}
	if Adventure.enabled():
		_build_adventure_gate()
		_build_maker_gate()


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
	adv_gate.custom_model = BlockKit.bake_blocks(n)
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
	_adv_closed.add_child(BlockKit.bake_blocks(rope))
	var lock_sign := MeshKit.text3d("배움터 1단계에 열려요", 28, Color.WHITE, Color("#5e548e"))
	lock_sign.add_to_group(NEAR_LABEL)
	lock_sign.position = Vector3(0, 1.35, 0.1)
	_adv_closed.add_child(lock_sign)
	adv_gate.add_child(_adv_closed)


## 모험 섬 공방 문(M1): 블록으로 지은 작은 공방(청록 벽·주황 지붕·망치 간판). 닫혀 있으면 밧줄과 "첫 등불" 팻말.
## 다른 회사의 건물·로고를 본뜨지 않은 새 모양이다(07_ORIGINALITY_GUIDE).
func _build_maker_gate() -> void:
	var pos := MAKER_GATE_POS
	var n := Node3D.new()
	n.add_child(MeshKit.box(Vector3(3.6, 0.06, 3.0), Color("#e6d7b8"), Vector3(0, 0.03, -0.4)))
	for sx in [-1.7, 1.7]:
		n.add_child(MeshKit.box(Vector3(0.36, 3.0, 0.36), Color("#2f8f86"), Vector3(sx, 1.5, 0)))
		n.add_child(MeshKit.box(Vector3(0.5, 0.5, 0.5), Color("#ffb74d"), Vector3(sx, 3.2, 0)))
	n.add_child(MeshKit.box(Vector3(4.0, 0.34, 0.44), Color("#2f8f86"), Vector3(0, 2.85, 0)))
	n.add_child(MeshKit.box(Vector3(2.6, 0.7, 0.12), Color("#fff8e1"), Vector3(0, 2.3, 0.24)))
	# 지붕 위 블록 세 개(만들기 놀이 표시)
	for k in 3:
		n.add_child(MeshKit.box(Vector3(0.55, 0.55, 0.55), [Color("#ef5350"), Color("#ffca28"), Color("#42a5f5")][k], Vector3(-0.7 + 0.7 * k, 3.35, 0)))
	maker_gate = RegionGate.new()
	maker_gate.setup("to_maker", MakerRegion.ID, "from_town", "모험 섬 공방 들어가기")
	maker_gate.locked_label = "모험 섬 공방 (닫힘)"
	maker_gate.lock_check = Maker.lock_reason
	maker_gate.custom_model = BlockKit.bake_blocks(n)
	maker_gate.position = pos
	maker_gate.rotation.y = atan2(pos.x, pos.z)
	add_child(maker_gate)
	for sx in [-1.7, 1.7]:
		MeshKit.static_box(maker_gate, Vector3(0.4, 3.0, 0.4), Vector3(sx, 1.5, 0))
	var name_sign := MeshKit.text3d("섬 공방", 40, Color("#1f4f4a"), Color("#fff8e1"))
	name_sign.position = Vector3(0, 2.3, 0.4)
	maker_gate.add_child(name_sign)
	_maker_closed = Node3D.new()
	var rope := Node3D.new()
	rope.add_child(MeshKit.box(Vector3(3.0, 0.08, 0.08), Color("#a1887f"), Vector3(0, 0.9, 0)))
	rope.add_child(MeshKit.box(Vector3(3.0, 0.08, 0.08), Color("#a1887f"), Vector3(0, 0.5, 0)))
	_maker_closed.add_child(BlockKit.bake_blocks(rope))
	var lock_sign := MeshKit.text3d("섬에서 첫 등불을 켜면 열려요", 26, Color.WHITE, Color("#2f6f69"))
	lock_sign.add_to_group(NEAR_LABEL)
	lock_sign.position = Vector3(0, 1.35, 0.1)
	_maker_closed.add_child(lock_sign)
	_maker_closed.visible = not Maker.is_open()
	maker_gate.add_child(_maker_closed)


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
	_adv_friends = BlockKit.bake(n)   # V4(OD-V09 A): 모양 그대로, 플라스틱 재질
	_adv_friends.name = "AdvFriends"
	adv_gate.add_child(_adv_friends)


func adv_friend_count() -> int:
	return 0 if _adv_friend_key == "" or _adv_friend_key == "-" else _adv_friend_key.split(",").size()


func refresh_region_gates() -> void:
	for rid in region_gates.keys():
		(region_gates[rid]["closed"] as Node3D).visible = not Explore.is_open(rid)
	if _adv_closed:
		_adv_closed.visible = not Adventure.any_world_open()
	if _maker_closed:
		_maker_closed.visible = not Maker.is_open()
	if station:
		station.refresh()
	if harbor:
		harbor.refresh()
	if timeport:
		timeport.refresh()
	if balloonport:
		balloonport.refresh()
	if tunnelport:
		tunnelport.refresh()
	_refresh_adv_friends()
	# 입구 앞에 서 있는 동안 길이 열리면 아래 안내 글이 "(닫힘)"으로 남지 않게 다시 보낸다.
	if player:
		player.refresh_target()


func _build_nature() -> void:
	# 나무·덤불·울타리는 수가 많아 MultiMesh로 묶는다(NFR-02). V3: 둥근 블록 나무 두 모양(둥근 잎·층층 잎), 블록 덤불, 블록 울타리.
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261216
	var shadow_x: Array = []
	var shadow_c: Array = []
	var trunk_x: Array = []
	var trunk_c: Array = []
	var leaf_x := [[], []]
	var leaf_c := [[], []]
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
		if _keep_clear(p, 2.2):   # 3.11.1: 길·공터·앞마당·소품 자리는 비운다
			continue
		var turn := Basis(Vector3.UP, a * 2.0)
		var b := turn.scaled(Vector3.ONE * sc)
		shadow_x.append(Transform3D(Basis.from_scale(Vector3(sc, 1, sc)), p + Vector3(0, 0.035, 0)))
		shadow_c.append(Color(0.1, 0.12, 0.1, 0.28))
		trunk_x.append(Transform3D(b, p))
		trunk_c.append(Color("#8d6e4f"))
		var kind := placed % 3 == 2   # 셋 중 하나는 층층 잎
		leaf_x[1 if kind else 0].append(Transform3D(b, p))
		leaf_c[1 if kind else 0].append(leaf)
		placed += 1
	var blob := MeshKit.cylinder_mesh(1.0, 0.01, -1.0, 20)
	blob.rings = 1
	add_child(MeshKit.multimesh(blob, shadow_x, shadow_c, true, true))
	var gmat := BlockKit.plastic_glow_vc()
	var mm := MeshKit.multimesh(_tree_trunk_mesh(), trunk_x, trunk_c)
	mm.material_override = gmat
	add_child(mm)
	for k in 2:
		var lm := MeshKit.multimesh(_tree_leaf_mesh(k), leaf_x[k], leaf_c[k])
		lm.material_override = gmat
		add_child(lm)
	_build_ring_flowers()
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
		if _keep_clear(p, 1.2):   # 3.11.1
			ok = false
		if ok:
			var bc := Color("#7cc36f").lerp(Color("#5aa65a"), rng.randf())
			if _near_region_gate(p, 3.5):   # E7: 난수는 그대로 쓰고 자리만 비운다(다른 덤불 자리 유지)
				continue
			if _ground_kind(Vector2(p.x, p.z)) == "path":   # V3: 길 타일 위에는 두지 않는다
				continue
			bush_x.append(Transform3D(Basis(Vector3.UP, a), p))
			bush_c.append(bc)
	var bm := MeshKit.multimesh(_bush_mesh(), bush_x, bush_c)
	bm.material_override = gmat
	add_child(bm)
	# 울타리: 블록 기둥 72개 + 기둥 사이 가로대 72개
	var post_x: Array = []
	var post_c: Array = []
	var rail_x: Array = []
	var rail_c: Array = []
	for i in 72:
		var a := TAU * float(i) / 72.0
		post_x.append(Transform3D(Basis(Vector3.UP, -a), Vector3(cos(a) * 40.5, 0.5, sin(a) * 40.5)))
		post_c.append(Color("#a1887f"))
		var am := a + TAU / 144.0
		rail_x.append(Transform3D(Basis(Vector3.UP, -am), Vector3(cos(am) * 40.5, 0.72, sin(am) * 40.5)))
		rail_c.append(Color("#bcaaa4"))
	var pm := MeshKit.multimesh(BlockKit.rbox_mesh(Vector3(0.26, 1.0, 0.26), 0.06, 1.0, 1), post_x, post_c)
	pm.material_override = gmat
	add_child(pm)
	var rm := MeshKit.multimesh(BlockKit.rbox_mesh(Vector3(0.14, 0.16, 3.6), 0.05, 1.0, 1), rail_x, rail_c)
	rm.material_override = gmat
	add_child(rm)


static var _tree_meshes := {}


## 나무 줄기(색은 MultiMesh 인스턴스 색).
static func _tree_trunk_mesh() -> ArrayMesh:
	if not _tree_meshes.has("trunk"):
		var n := Node3D.new()
		n.add_child(BlockKit.box(Vector3(0.42, 1.5, 0.42), Color.WHITE, Vector3(0, 0.75, 0), 0.0, 0.08))
		_tree_meshes["trunk"] = _baked_mesh(n)
	return _tree_meshes["trunk"]


## 잎 덩어리 두 모양: 0 둥근 잎(큰 블록 + 옆 혹 + 꼭대기), 1 층층 잎(아래가 넓은 세 층).
## 위쪽 블록은 조금 밝게 칠해 둔다(인스턴스 색과 곱해진다).
static func _tree_leaf_mesh(kind: int) -> ArrayMesh:
	var key := "leaf%d" % kind
	if not _tree_meshes.has(key):
		var n := Node3D.new()
		if kind == 0:
			n.add_child(BlockKit.box(Vector3(1.9, 1.3, 1.9), Color(0.92, 0.92, 0.92), Vector3(0, 2.1, 0), 0.0, 0.3))
			n.add_child(BlockKit.box(Vector3(1.0, 0.9, 1.0), Color(0.86, 0.86, 0.86), Vector3(0.85, 1.75, 0.3), 0.0, 0.22))
			n.add_child(BlockKit.box(Vector3(0.9, 0.8, 0.9), Color(0.86, 0.86, 0.86), Vector3(-0.7, 1.8, -0.55), 0.0, 0.2))
			n.add_child(BlockKit.box(Vector3(1.2, 0.8, 1.2), Color.WHITE, Vector3(-0.1, 2.95, 0.05), 0.0, 0.25))
		else:
			n.add_child(BlockKit.box(Vector3(2.1, 0.75, 2.1), Color(0.88, 0.88, 0.88), Vector3(0, 1.65, 0), 0.0, 0.2))
			n.add_child(BlockKit.box(Vector3(1.5, 0.7, 1.5), Color(0.94, 0.94, 0.94), Vector3(0, 2.35, 0), 0.0, 0.18))
			n.add_child(BlockKit.box(Vector3(0.9, 0.65, 0.9), Color.WHITE, Vector3(0, 3.0, 0), 0.0, 0.16))
			n.add_child(BlockKit.box(Vector3(0.36, 0.36, 0.36), Color.WHITE, Vector3(0, 3.45, 0), 0.0, 0.08))
		_tree_meshes[key] = _baked_mesh(n)
	return _tree_meshes[key]


static func _bush_mesh() -> ArrayMesh:
	if not _tree_meshes.has("bush"):
		var n := Node3D.new()
		n.add_child(BlockKit.box(Vector3(0.9, 0.7, 0.9), Color(0.92, 0.92, 0.92), Vector3(0, 0.35, 0), 0.0, 0.2))
		n.add_child(BlockKit.box(Vector3(0.6, 0.55, 0.6), Color.WHITE, Vector3(0.45, 0.3, 0.25), 0.0, 0.16))
		n.add_child(BlockKit.box(Vector3(0.55, 0.5, 0.55), Color(0.86, 0.86, 0.86), Vector3(-0.4, 0.27, -0.2), 0.0, 0.15))
		_tree_meshes["bush"] = _baked_mesh(n)
	return _tree_meshes["bush"]


static func _baked_mesh(n: Node3D) -> ArrayMesh:
	var out := BlockKit.bake_blocks(n)
	var mi := out.get_node("Baked") as MeshInstance3D
	var m := mi.mesh as ArrayMesh
	out.free()
	return m


## Q4: 안내 화살표가 가리킬 주민(지금 주 미션 대상, 시설이면 그 선생님). 처음 몇 문제를 푼 뒤에는 "".
func guide_target() -> String:
	if not Game.has_profile() or Game.stat("answers") >= GUIDE_UNTIL_ANSWERS:
		return ""
	var target := String(Missions.current_main().get("target", ""))
	if sites.has(target):
		target = String(Content.facility(target).get("teacher", ""))
	if not Game.tutorial_done():
		target = "npc_mimi"
	return target if npcs.has(target) else ""


func _tick_guide(delta: float) -> void:
	if guide_arrow == null or player == null:
		return
	_guide_t -= delta
	if _guide_t <= 0.0:
		_guide_t = 0.5
		_guide_npc = guide_target()
	if _guide_npc == "" or not npcs.has(_guide_npc) or not player.input_enabled:
		guide_arrow.set_goal({})
	else:
		guide_arrow.set_goal({"pos": (npcs[_guide_npc] as Node3D).position, "kind": "npc"})
	guide_arrow.tick(delta, player.position)

