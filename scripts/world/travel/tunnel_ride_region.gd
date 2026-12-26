class_name TunnelRideRegion
extends RegionBase
## U1 지하터널 열차 타기 장면(PLAN_U §2). 땅속 마을(towns.json travel "tunnel")을 오갈 때 지난다.
## - 내려가기: 마인드 타운 지하철역 승강장을 걸어가 첫 객차에 타고(약 3.4초), 터널로 들어가 땅을 옆으로 자른 듯한 그림 속을 내려간다(약 11.5초).
##   겉흙(뿌리·감자·당근) → 찰흙(개미집) → 모래 → 자갈 → 바위(화석) → 수정 바위를 지나면, 빛나는 호수와 굴집이 있는 동굴이 활짝 열린다.
##   땅속 마을 승강장에 내려 걸어 나온다(약 2.6초).
## - 올라가기: 같은 길을 거꾸로(장면은 늘 화면 오른쪽 +x로 달리고, 땅 모양을 뒤집어 짓는다).
## - "건너뛰기" 버튼이 늘 있고, "움직임 줄이기"면 TravelPanel이 이 장면 없이 바로 보낸다.
## 플레이어 조작은 없고 마을 HUD·작은 지도는 숨는다(main.gd). 외부 파일 없이 코드로 만든다.
## 깊이 숫자와 층 순서는 이야기를 위한 상상이다. 실제 땅의 층은 곳마다 다르다.

const ID := "tunnel_ride"
const ORIGIN := Vector3(-2000, 0, -8000)
const DEPTH := 30.0
## 마을 쪽 끝(0)에서: 평평한 승강장 → 비탈 → 평평한 동굴
const X_SLOPE0 := 15.0
const X_SLOPE1 := 113.0
const X_END := 142.0
## 이 뒤로 동굴이 열린다
const X_CAVE := 118.0
const X_PORTAL := 7.5
const FACE_Z := 1.25
const T_BOARD := 3.4
const T_RIDE := 11.5
const T_STOP := T_BOARD + T_RIDE
const T_END := T_STOP + 2.6
## 화면에 보이는 깊이(이야기용) = 장면 깊이 × 4
const DEPTH_SHOWN := 4.0
const SKY := Color("#9fd1f2")
const DARK_BG := Color("#2a2036")
## [아래 끝 깊이, 색, 이름]
const LAYERS := [
	[4.0, Color("#7d5639"), "겉흙 · 뿌리와 감자"],
	[9.0, Color("#b56f4a"), "찰흙 · 개미집"],
	[13.5, Color("#dcb678"), "모래"],
	[18.0, Color("#9d8a78"), "자갈"],
	[25.0, Color("#746d82"), "단단한 바위 · 화석"],
	[60.0, Color("#5f5188"), "수정 바위"],
]

var route := {}
var to_region := "town"
var down := true
var camera: Camera3D
var env: Environment
var sun: DirectionalLight3D
var train: Node3D
var units: Array = []
var door: Node3D
var head_light: OmniLight3D
var avatar: Node3D
var pet: Node3D
var start_pos := Vector3.ZERO
var end_pos := Vector3.ZERO
var t := 0.0
var finished := false
var _finish_wanted := false
var _ui: CanvasLayer
var _caption: Label
var _depth: Label
var _skip: Button
var _walk_phase := 0.0
var _boarded := false
var _alighted := false
var _sfx := [false, false, false]


func _init() -> void:
	region_id = ID
	name = "Region_tunnel_ride"


func _ready() -> void:
	position = ORIGIN
	sun = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48, -28, 0)
	sun.light_energy = 0.85
	sun.light_color = Color("#fff4dc")
	sun.shadow_enabled = false
	add_child(sun)
	camera = Camera3D.new()
	camera.fov = 50.0
	camera.far = 260.0
	env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#ffffff")
	env.ambient_light_energy = 0.55
	camera.environment = env
	add_child(camera)
	_build_ui()


func on_enter(gate: String = "") -> void:
	super.on_enter(gate)
	route = TownTravel.parse_route(gate)
	if route.is_empty():
		route = {"from": "town", "to": "town"}
		to_region = "town"
		_finish_wanted = true
	else:
		to_region = TownTravel.region_of(route["to"])
	down = TownTravel.travel_of(String(route["to"])) == "tunnel"
	start_pos = path_at(0.0)
	end_pos = path_at(X_END)
	_build_world()
	_caption.text = "%s에서 %s 가는 지하터널 열차" % [Content.town(route["from"]).get("name", ""), Josa.ro(String(Content.town(route["to"]).get("name", "")))]
	camera.current = true
	_tick(0.0)


func on_exit() -> void:
	super.on_exit()
	if _ui:
		_ui.visible = false


func _build_ui() -> void:
	_ui = CanvasLayer.new()
	_ui.layer = 6
	add_child(_ui)
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = UiTheme.build()
	_ui.add_child(root)
	var cap_box := PanelContainer.new()
	cap_box.add_theme_stylebox_override("panel", UiTheme.box(UiTheme.c("bg"), UiTheme.c("primary"), 18, -1, 12))
	cap_box.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	cap_box.offset_top = 18
	cap_box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	root.add_child(cap_box)
	var v := UiTheme.vbox(2)
	cap_box.add_child(v)
	_caption = UiTheme.label("", 2, "ink", "bold")
	_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_caption)
	_depth = UiTheme.label("", 0, "ink_soft", "bold")
	_depth.name = "DepthLabel"
	_depth.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_depth)
	_skip = UiTheme.button("건너뛰기", finish, 0)
	_skip.name = "SkipButton"
	_skip.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	_skip.offset_left = -190
	_skip.offset_top = -86
	_skip.offset_right = -24
	_skip.offset_bottom = -24
	root.add_child(_skip)


# ================================================================ 길 모양

## 마을 쪽에서 잰 거리 m(0 마을 ~ X_END 동굴)의 선로 높이
static func height_from_town(m: float) -> float:
	var s := clampf((m - X_SLOPE0) / (X_SLOPE1 - X_SLOPE0), 0.0, 1.0)
	return -DEPTH * s * s * (3.0 - 2.0 * s)


## 장면의 x ↔ 마을 쪽에서 잰 거리
func town_m(x: float) -> float:
	return x if down else X_END - x


## 장면 x 자리의 선로 위 점(열차는 늘 +x로 달린다)
func path_at(x: float) -> Vector3:
	return Vector3(x, height_from_town(town_m(x)), 0)


func slope_at(x: float) -> float:
	return atan2(path_at(x + 0.5).y - path_at(x - 0.5).y, 1.0)


## 땅 겉면 높이(역 뒤로 언덕이 솟는다). m은 마을 쪽에서 잰 거리.
static func surface_at(m: float) -> float:
	if m < X_PORTAL:
		return 0.0
	return 5.2 + 0.7 * sin(m * 0.21) + 0.4 * sin(m * 0.53)


## 깊이 y(음수)와 거리 m 자리의 층 번호. 층 경계는 부드럽게 물결친다.
static func layer_index(y: float, m: float) -> int:
	var d := -y + 0.9 * sin(m * 0.13) + 0.5 * sin(m * 0.31 + 1.0)
	for i in LAYERS.size():
		if d < float(LAYERS[i][0]):
			return i
	return LAYERS.size() - 1


## 화면 글: 땅 위·깊이와 층 이름·동굴
func depth_text(x: float) -> String:
	var m := town_m(x)
	if m < X_PORTAL + 2.0:
		return "땅 위"
	var y := path_at(x).y
	var shown := int(roundf(-y * DEPTH_SHOWN / 5.0) * 5.0)
	if m >= X_CAVE:
		return "깊이 %d m · 땅속 마을" % shown
	return "깊이 %d m · %s" % [shown, String(LAYERS[layer_index(y, m)][2])]


# ================================================================ 경치

func _build_world() -> void:
	_build_earth()
	_build_tunnel()
	_build_finds()
	_build_town_side()
	_build_cavern()
	var b := TunnelKit.build_train()
	train = b["root"]
	units = b["units"]
	door = b["door"]
	add_child(train)
	head_light = OmniLight3D.new()
	head_light.light_color = Color("#ffe6ae")
	head_light.omni_range = 11.0
	head_light.light_energy = 0.0
	head_light.light_specular = 0.0
	head_light.position = (b["lamp"] as Vector3) + Vector3(1.2, 0.4, 1.4)
	(units[0] as Node3D).add_child(head_light)
	_place_train(0.0)
	_build_riders()


## 땅의 층: 앞면(FACE_Z)이 잘린 2m 너비 기둥을 층마다 쌓는다(그리기 1번). 열차가 지나는 터널만큼 비운다.
func _build_earth() -> void:
	var xs: Array = []
	var cs: Array = []
	var rng := RandomNumberGenerator.new()
	rng.seed = 20270501
	var w := 2.0
	var i := 0
	while float(i) * w < X_END + 60.0:
		var m := X_PORTAL + (float(i) + 0.5) * w
		i += 1
		var x := m if down else X_END - m
		var rail := height_from_town(m)
		var top := surface_at(m)
		var in_cave := m > X_CAVE
		var hole_lo := rail - (0.35 if not in_cave else 1.6)
		var hole_hi := rail + (3.5 if not in_cave else 15.0 + 1.5 * sin(m * 0.4))
		var lo := -DEPTH - 15.0
		# 0.9m 높이로 층 번호를 물어 같은 층끼리 합친다
		var y := top
		var cur := -9
		var seg_top := top
		while y > lo - 0.9:
			var li := layer_index(y - 0.45, m) if y <= 0.4 else 0
			var hole: bool = y - 0.45 > hole_lo and y - 0.45 < hole_hi
			var key := -1 if hole else li
			if key != cur or y <= lo:
				if cur >= 0:
					var sb := maxf(y, lo)
					var hh := seg_top - sb
					var cc: Color = LAYERS[cur if not in_cave or sb > -6.0 else LAYERS.size() - 1][1]
					xs.append(Transform3D(Basis.from_scale(Vector3(w, hh, 9.0)), Vector3(x, sb + hh * 0.5, FACE_Z - 4.5 + rng.randf_range(-0.09, 0.09))))
					cs.append(cc.lightened(rng.randf_range(0.0, 0.05)) if rng.randf() < 0.5 else cc.darkened(rng.randf_range(0.0, 0.05)))
				seg_top = y
				cur = key
			y -= 0.9
		# 풀 덮개
		xs.append(Transform3D(Basis.from_scale(Vector3(w, 0.5, 9.3)), Vector3(x, top + 0.2, FACE_Z - 4.5)))
		cs.append(Color("#7cb75a").lerp(Color("#8dc766"), rng.randf()))
	var bm := BoxMesh.new()
	bm.size = Vector3.ONE
	var mm := MeshKit.multimesh(bm, xs, cs)
	mm.name = "EarthLayers"
	add_child(mm)


## 터널 안: 뒤벽·바닥·천장 테두리·나무 버팀목·벽 등불·선로
func _build_tunnel() -> void:
	var n := Node3D.new()
	var rn := Node3D.new()
	var pools: Array = []
	var seg := 3.0
	var k := 0
	var m := X_PORTAL
	while m < X_CAVE:
		var xm := m + seg * 0.5
		var x := xm if down else X_END - xm
		var p := path_at(x)
		var a := slope_at(x)
		var ln := seg / cos(a) + 0.12
		var li := layer_index(p.y, xm)
		var wall: Color = (LAYERS[li][1] as Color).darkened(0.52)
		for part in [[Vector3(ln, 4.4, 0.3), wall, Vector3(0, 1.75, -2.1)], [Vector3(ln, 0.42, 3.7), wall.lightened(0.1), Vector3(0, -0.28, -0.45)],
				[Vector3(ln, 0.3, 0.34), Color("#c4a27c"), Vector3(0, -0.2, FACE_Z + 0.12)], [Vector3(ln, 0.34, 0.34), Color("#c4a27c"), Vector3(0, 3.62, FACE_Z + 0.12)],
				[Vector3(ln, 0.1, 0.1), Color("#b7bcc6"), Vector3(0, 0.15, 0.72)], [Vector3(ln, 0.1, 0.1), Color("#b7bcc6"), Vector3(0, 0.15, -0.72)]]:
			var b := MeshKit.box(part[0], part[1], Vector3.ZERO)
			b.transform = Transform3D(Basis(Vector3.BACK, a), p + Basis(Vector3.BACK, a) * (part[2] as Vector3))
			n.add_child(b)
		for j in 3:
			var sx := -1.0 + float(j)
			var s := MeshKit.box(Vector3(0.28, 0.08, 1.9), Color("#5d4331"), Vector3.ZERO)
			s.transform = Transform3D(Basis(Vector3.BACK, a), p + Basis(Vector3.BACK, a) * Vector3(sx, 0.06, 0))
			n.add_child(s)
		if k % 2 == 0:   # 버팀목
			for part2 in [[Vector3(0.24, 3.6, 0.24), Vector3(0, 1.7, -1.85)], [Vector3(0.24, 0.24, 2.9), Vector3(0, 3.42, -0.5)]]:
				var t2 := MeshKit.box(part2[0], Color("#8a6242"), Vector3.ZERO)
				t2.transform = Transform3D(Basis(Vector3.BACK, a), p + Basis(Vector3.BACK, a) * (part2[1] as Vector3))
				n.add_child(t2)
		else:
			var lp := p + Vector3(0, 2.55, -1.7)
			CaveKit.lantern(rn, lp, 1.25)
			pools.append([lp + Vector3(0, 0, -0.2), 2.6, Color(1.0, 0.74, 0.4, 0.5)])
		m += seg
		k += 1
	var tb := BlockKit.bake_blocks(n)
	tb.name = "Tunnel"
	add_child(tb)
	add_child(CaveKit.bake(rn))
	# 벽에 번지는 등불 빛: 바닥 판을 세워 쓴다
	var wall_pools: Array = []
	for q in pools:
		var v: Vector3 = q[0]
		wall_pools.append([Vector3(v.x, 1.86, v.y), q[1], q[2]])
	var lpn := CaveKit.light_pools(wall_pools, 0.0)
	lpn.rotation.x = PI / 2.0
	lpn.scale.z = -1.0
	add_child(lpn)
	# 터널 입구 돌 아치(마을 쪽)
	var pn := Node3D.new()
	var px := X_PORTAL if down else X_END - X_PORTAL
	TunnelKit.portal(pn, Vector3(px - (0.35 if down else -0.35), 0, 0), -PI / 2.0 if down else PI / 2.0, Color("#c9b59b"), 1.9)
	add_child(BlockKit.bake_blocks(pn))


## 잘린 땅 앞면에 박힌 것들: 뿌리·감자·당근, 개미집, 조약돌, 화석, 수정. 터널 위아래에 놓는다.
func _build_finds() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 20270502
	var n := Node3D.new()
	var m := X_PORTAL + 3.0
	while m < X_CAVE - 2.0:
		var x := m if down else X_END - m
		var rail := height_from_town(m)
		for side in 5:
			var y := rail + 4.6 + rng.randf_range(0.0, 1.4) + 2.7 * float(side) if side < 3 else rail - 1.3 - rng.randf_range(0.0, 1.0) - 2.6 * float(side - 3)
			var px := x + rng.randf_range(-1.1, 1.1)
			if y > surface_at(m) - 0.9:
				continue
			_find_one(n, Vector3(px, y, FACE_Z), layer_index(y, m) if y < 0.4 else 0, rng, m)
		m += 3.4
	var b := CaveKit.bake(n)
	b.name = "Finds"
	add_child(b)


## 옆모습 개미 한 마리(세 마디와 다리·더듬이)
static func _ant_figure(n: Node3D, p: Vector3) -> void:
	var c := Color("#2a1a16")
	for e in [[-0.13, 0.085], [0.0, 0.055], [0.12, 0.07]]:
		n.add_child(MeshKit.sphere(e[1], c, p + Vector3(e[0], 0, 0), 0.0, 10))
	for k in 3:
		DinoKit.seg(n, p + Vector3(-0.03 + 0.03 * float(k), 0, 0.02), p + Vector3(-0.1 + 0.09 * float(k), -0.12, 0.03), 0.013, 0.01, c, 5)
	DinoKit.seg(n, p + Vector3(0.14, 0.05, 0), p + Vector3(0.23, 0.13, 0), 0.012, 0.008, c, 5)


func _find_one(n: Node3D, p: Vector3, li: int, rng: RandomNumberGenerator, m: float) -> void:
	var roll := rng.randf()
	match li:
		0:
			if roll < 0.45:   # 뿌리
				for k in 4:
					var a := rng.randf_range(-0.7, 0.7)
					var q := p + Vector3(a * 1.2, -rng.randf_range(0.7, 1.5), 0.1)
					DinoKit.seg(n, p + Vector3(a * 0.2, 0.4, 0.05), q, 0.09, 0.03, Color("#d9b48a"), 6)
			elif roll < 0.72:   # 감자
				for k in 3:
					var s := MeshKit.sphere(0.3, Color("#d8ab6a"), p + Vector3(-0.5 + 0.5 * float(k), rng.randf_range(-0.25, 0.25), 0.08), 0.0, 10)
					s.scale = Vector3(1.25, 0.9, 0.8)
					n.add_child(s)
			else:   # 당근
				var c := MeshKit.cylinder(0.04, 1.0, Color("#ff8a3d"), p + Vector3(0, -0.2, 0.12), 0.24, 10)
				n.add_child(c)
				for k in 3:
					DinoKit.seg(n, p + Vector3(0, 0.3, 0.12), p + Vector3(-0.22 + 0.22 * float(k), 0.8, 0.14), 0.05, 0.02, Color("#6fae4f"), 6)
		1:
			if roll < 0.7:   # 개미집: 굽은 길로 이어진 방 셋(알 더미·잎·개미)
				var prev := p + Vector3(-1.5, 0.75, 0)
				for k in 3:
					var q := p + Vector3(-0.95 + 0.95 * float(k), -0.35 if k == 1 else 0.3, 0.0)
					DinoKit.seg(n, prev, q, 0.13, 0.13, Color("#83472f"), 8)
					var rim := MeshKit.sphere(0.46, Color("#cd8a63"), q - Vector3(0, 0, 0.05), 0.0, 16)
					rim.scale = Vector3(1.12, 0.84, 0.26)
					n.add_child(rim)
					var room := MeshKit.sphere(0.4, Color("#83472f"), q, 0.0, 16)
					room.scale = Vector3(1.12, 0.82, 0.3)
					n.add_child(room)
					match k:
						0:
							for e in [Vector3(-0.13, -0.16, 0), Vector3(0, -0.16, 0), Vector3(0.13, -0.16, 0), Vector3(-0.06, -0.05, 0), Vector3(0.07, -0.05, 0), Vector3(0, 0.06, 0)]:
								n.add_child(MeshKit.sphere(0.075, Color("#fff4dc"), q + e + Vector3(0, 0, 0.13), 0.1, 8))
						1:
							_ant_figure(n, q + Vector3(0, -0.1, 0.17))
						_:
							for j in 2:
								var lf := MeshKit.sphere(0.17, Color("#86c06c"), q + Vector3(-0.09 + 0.18 * float(j), -0.13 + 0.07 * float(j), 0.13), 0.0, 10)
								lf.scale = Vector3(1.2, 0.5, 0.3)
								lf.rotation.z = 0.5 - float(j)
								n.add_child(lf)
					prev = q
			else:
				CaveKit.rock(n, p, 0.4, Color("#cf8f68"))
		2:
			for k in 3:   # 조가비와 모래알
				var sh := MeshKit.sphere(0.16, Color("#fff1d8") if k == 0 else Color("#c39a5c"), p + Vector3(rng.randf_range(-0.8, 0.8), rng.randf_range(-0.5, 0.5), 0.06), 0.0, 8)
				sh.scale = Vector3(1.2, 0.8, 0.6)
				n.add_child(sh)
		3:
			for k in 6:   # 둥근 자갈
				var g := MeshKit.sphere(rng.randf_range(0.18, 0.38), [Color("#c9c0b4"), Color("#7f8fa0"), Color("#b98d6f"), Color("#e2d8c8")][k % 4], p + Vector3(rng.randf_range(-1.1, 1.1), rng.randf_range(-0.6, 0.6), 0.04), 0.0, 10)
				g.scale = Vector3(1.25, 0.85, 0.7)
				n.add_child(g)
		4:
			if roll < 0.5:   # 암모나이트 화석
				var back := MeshKit.cylinder(0.62, 0.1, Color("#cbbd9c"), p, -1.0, 22)
				back.rotation.x = PI / 2.0
				n.add_child(back)
				for k in 30:   # 안으로 감기는 관 껍데기와 가는 주름
					var u0 := float(k) / 30.0
					var u1 := float(k + 1) / 30.0
					var r0 := 0.66 * pow(1.0 - u0, 1.25) + 0.04
					var r1 := 0.66 * pow(1.0 - u1, 1.25) + 0.04
					var c0 := p + Vector3(cos(u0 * 14.0) * r0, sin(u0 * 14.0) * r0, 0.07)
					var c1 := p + Vector3(cos(u1 * 14.0) * r1, sin(u1 * 14.0) * r1, 0.07)
					DinoKit.seg(n, c0, c1, 0.17 * (1.0 - u0 * 0.8), 0.17 * (1.0 - u1 * 0.8), Color("#efe4c8") if k % 2 == 0 else Color("#ddcfae"), 10)
			else:   # 물고기 뼈 화석
				DinoKit.seg(n, p + Vector3(-0.8, 0, 0.06), p + Vector3(0.7, 0, 0.06), 0.05, 0.05, Color("#efe6d0"), 6)
				for k in 6:
					var bx := -0.55 + 0.2 * float(k)
					DinoKit.seg(n, p + Vector3(bx, 0.32 - 0.03 * float(k), 0.06), p + Vector3(bx + 0.12, 0, 0.06), 0.03, 0.03, Color("#efe6d0"), 5)
					DinoKit.seg(n, p + Vector3(bx, -0.32 + 0.03 * float(k), 0.06), p + Vector3(bx + 0.12, 0, 0.06), 0.03, 0.03, Color("#efe6d0"), 5)
				var hd := MeshKit.sphere(0.26, Color("#efe6d0"), p + Vector3(0.85, 0, 0.05), 0.0, 10)
				hd.scale = Vector3(1.1, 0.85, 0.4)
				n.add_child(hd)
		_:
			var up := 1.0
			for k in 5:   # 벽에서 튀어나온 수정
				var d := Vector3(-0.8 + 0.4 * float(k), up * rng.randf_range(0.6, 1.0), 0.9)
				CaveKit.crystal(n, p + Vector3(-0.4 + 0.2 * float(k), 0, -0.1), d, rng.randf_range(0.7, 1.4), rng.randf_range(0.11, 0.2), CaveKit.GEMS[int(m) % 4], 0.6)


## 마인드 타운 쪽: 풀밭·하늘 아래 승강장, 집과 나무
func _build_town_side() -> void:
	var tp := start_pos if down else end_pos
	var s := 1.0 if down else -1.0
	var n := Node3D.new()
	var rn := Node3D.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 20270503
	n.add_child(MeshKit.box(Vector3(80, 1.0, 90), Color("#7cb75a"), Vector3(tp.x - s * (40.0 - X_PORTAL), -0.62, -20)))
	n.add_child(MeshKit.box(Vector3(80, 34, 88), Color("#7d5639"), Vector3(tp.x - s * (40.0 - X_PORTAL), -18.0, -20.6)))
	TunnelKit.track(n, 26.0, Vector3(tp.x - s * 5.5, -0.05, 0))
	_platform(n, rn, tp, Color("#d9c2a0"))
	for k in 14:
		var p := Vector3(tp.x - s * rng.randf_range(-6.0, 34.0), -0.1, rng.randf_range(-34.0, -6.0))
		n.add_child(MeshKit.tree(p, rng.randf_range(0.9, 1.5), Color("#4caf50").lerp(Color("#8bc34a"), rng.randf())))
	for k in 5:
		var p2 := Vector3(tp.x - s * (2.0 + 6.5 * float(k)), -0.1, -11.0 - 4.0 * float(k % 2))
		n.add_child(MeshKit.box(Vector3(3.4, 2.5, 3.0), [Color("#ffe0b2"), Color("#e1f0ff"), Color("#ffe3ea")][k % 3], p2 + Vector3(0, 1.25, 0)))
		n.add_child(MeshKit.prism(Vector3(3.9, 1.6, 3.5), [Color("#e57373"), Color("#5c6bc0"), Color("#26a69a")][k % 3], p2 + Vector3(0, 3.3, 0)))
		n.add_child(MeshKit.box(Vector3(0.7, 0.7, 0.08), Color("#fff3b0"), p2 + Vector3(0.8, 1.5, 1.52), 0.4))
	add_child(BlockKit.bake_blocks(n))
	add_child(CaveKit.bake(rn))
	_station_sign(tp, "마인드 타운", Color("#8d5a2b"))


## 승강장(선로 +z 쪽)과 등불·의자. 첫 객차 문 앞이 가운데 오게 놓는다.
func _platform(n: Node3D, rn: Node3D, at: Vector3, col: Color) -> void:
	var c := at + Vector3(door_dx(), 0, 0)
	n.add_child(MeshKit.box(Vector3(14.0, TunnelKit.PLATFORM_Y, 4.6), col, c + Vector3(0, TunnelKit.PLATFORM_Y * 0.5, TunnelKit.PLATFORM_EDGE + 2.3)))
	n.add_child(MeshKit.box(Vector3(14.0, 0.05, 0.24), Color("#f6c445"), c + Vector3(0, TunnelKit.PLATFORM_Y + 0.02, TunnelKit.PLATFORM_EDGE + 0.2)))
	for sx in [-5.6, 5.6]:
		CaveKit.lamp_post(rn, c + Vector3(sx, TunnelKit.PLATFORM_Y, TunnelKit.PLATFORM_EDGE + 1.1), 0.0 if sx < 0.0 else PI)
	n.add_child(MeshKit.box(Vector3(1.8, 0.14, 0.5), Color("#a1784f"), c + Vector3(-3.4, TunnelKit.PLATFORM_Y + 0.5, 3.4)))
	for lx in [-0.7, 0.7]:
		n.add_child(MeshKit.box(Vector3(0.12, 0.44, 0.4), Color("#6d4c41"), c + Vector3(-3.4 + lx, TunnelKit.PLATFORM_Y + 0.22, 3.4)))


func _station_sign(at: Vector3, town_name: String, col: Color) -> void:
	var s := MeshKit.name_tag("%s 지하철역" % town_name, 30, Color.WHITE, col)
	s.position = at + Vector3(door_dx() + 4.4, 4.5, 0.6)
	add_child(s)


## 땅속 마을 쪽: 넓은 동굴. 호수·수정·버섯·굴집·먼 바위벽·종유석과 승강장
func _build_cavern() -> void:
	var cp := end_pos if down else start_pos
	var s := 1.0 if down else -1.0   # 동굴이 넓어지는 방향
	var y := cp.y
	var rng := RandomNumberGenerator.new()
	rng.seed = 20270504
	var n := Node3D.new()
	var rn := Node3D.new()
	var cx := (X_CAVE + 40.0) if down else (X_END - X_CAVE - 40.0)
	n.add_child(MeshKit.box(Vector3(90, 1.0, 90), Color("#7a6a80"), Vector3((X_CAVE + 44.6) if down else (X_END - X_CAVE - 44.6), y - 0.62, -38)))
	TunnelKit.track(n, 44.0, Vector3(cp.x - s * 3.4, y - 0.05, 0))
	_platform(n, rn, cp, Color("#a894b5"))
	# 먼 바위벽(계단처럼 겹친 바위 기둥)과 천장 종유석
	for k in 64:
		var wx := cx - 64.0 + 2.0 * float(k)
		var h := 13.0 + 5.0 * sin(float(k) * 0.7) + rng.randf_range(-2.0, 2.0)
		n.add_child(MeshKit.box(Vector3(2.3, h, 4.0), Color("#574a78").lerp(Color("#6b5a86"), rng.randf()), Vector3(wx, y + h * 0.5 - 0.5, -48.0 + rng.randf_range(-2.0, 2.0))))
		if k % 2 == 0:
			n.add_child(MeshKit.box(Vector3(3.2, h * 0.5, 3.4), Color("#6d5d80").lerp(Color("#7d6b8c"), rng.randf()), Vector3(wx, y + h * 0.25 - 0.5, -42.0 + rng.randf_range(-1.5, 1.5))))
	n.add_child(MeshKit.box(Vector3(130, 3.0, 60), Color("#4a3f68"), Vector3(cx, y + 22.0, -34)))
	n.add_child(MeshKit.box(Vector3(170, 34.0, 2.0), Color("#443a63"), Vector3(cx, y + 9.0, -53)))
	for k in 34:
		var h2 := rng.randf_range(2.5, 7.0)
		CaveKit.stalactite(rn, Vector3(cx + rng.randf_range(-44.0, 44.0), y + 21.0, rng.randf_range(-44.0, -8.0)), h2, Color("#6d5d88").lerp(Color("#8776a2"), rng.randf()))
	for k in 9:
		var qx := cx - 38.0 + 9.0 * float(k)
		CaveKit.crystals(rn, Vector3(qx, y, -14.0 - 9.0 * float(k % 3)), rng.randf_range(1.4, 2.8), CaveKit.GEMS[k % 5], 0.65, k)
	for k in 12:
		CaveKit.mushroom_patch(rn, Vector3(cx + rng.randf_range(-40.0, 38.0), y, rng.randf_range(-30.0, -5.5)), rng.randf_range(0.9, 1.9), CaveKit.CAPS[k % 4], 0.7)
	var pools: Array = []
	for k in 6:   # 굴집 마을
		var hx := cp.x + s * (-8.0 + 6.4 * float(k))
		var hp := Vector3(hx, y, -21.0 - 4.5 * float(k % 2))
		CaveKit.burrow(rn, hp, 0.0, [Color("#ef8354"), Color("#4db6ac"), Color("#9575cd"), Color("#ffb74d")][k % 4], 1.15)
		pools.append([hp + Vector3(0, 0, 3.4), 3.4, Color(1.0, 0.78, 0.42, 0.45)])
	for k in 5:
		CaveKit.stalagmite(rn, Vector3(cx + rng.randf_range(-40.0, 40.0), y, rng.randf_range(-36.0, -10.0)), rng.randf_range(2.0, 4.5), Color("#8776a2"))
	add_child(BlockKit.bake_blocks(n))
	add_child(CaveKit.bake(rn))
	var lake := CaveKit.water_disc(8.5, Vector3(cp.x + s * 3.0, y - 0.08, -13.0), Color("#53c8ea"), 0.55, 0.9)
	lake.name = "Lake"
	lake.scale = Vector3(1.7, 1.0, 0.62)
	add_child(lake)
	pools.append([Vector3(cp.x + s * 3.0, y, -13.0), 15.0, Color(0.3, 0.75, 0.95, 0.35)])
	for sx in [-5.6, 5.6]:
		pools.append([cp + Vector3(door_dx() + sx, TunnelKit.PLATFORM_Y, 2.4), 2.6, Color(1.0, 0.8, 0.45, 0.5)])
	var lp := CaveKit.light_pools(pools)
	add_child(lp)
	var shaft := CaveKit.light_shaft(6.5, 21.0, Color("#fff2c8"), 0.42)
	shaft.position += Vector3(cp.x + s * 12.0, y, -20.0)
	add_child(shaft)
	if not Settings.reduce_motion:
		var mo := CaveKit.motes(18.0, 9.0, 60, Color("#ffe9a0"))
		mo.position += Vector3(cp.x + s * 2.0, y, -12.0)
		add_child(mo)
	_station_sign(cp, String(Content.town(route["to"] if down else route["from"]).get("name", "")), Color("#7a4a86"))


func _build_riders() -> void:
	var av := Game.avatar() if Game.has_profile() else {}
	avatar = AvatarBuilder.build(av)
	avatar.name = "Rider"
	add_child(avatar)
	avatar.position = start_pos + Vector3(door_dx() - 3.2, TunnelKit.PLATFORM_Y, 4.6)
	var pet_id := String(av.get("pet", "none"))
	if pet_id != "none" and pet_id != "":
		pet = AvatarBuilder.pet_model(pet_id, Character.pet_stage(pet_id))
		if pet:
			pet.name = "RiderPet"
			add_child(pet)
			pet.position = avatar.position + Vector3(-1.0, 0, 0.5)


## 첫 객차 문의 x(앞칸 가운데 기준)
static func door_dx() -> float:
	return -TunnelKit.STEP + TunnelKit.DOOR_X


# ================================================================ 시간 흐름

func _process(delta: float) -> void:
	_tick(delta)


## 장면을 delta초 앞으로 보낸다(시험은 이 함수를 직접 부른다).
func _tick(delta: float) -> void:
	if route.is_empty():
		return
	t += delta
	if _finish_wanted:
		_try_finish()
		return
	_place_train(train_x_at(t))
	_update_riders(delta)
	_update_camera()
	_update_effects()
	if t >= T_END:
		finish()


## 시각 time의 앞칸 자리 x: 천천히 떠나 속도를 내고, 동굴에서 부드럽게 멈춘다.
func train_x_at(time: float) -> float:
	var s := clampf((time - T_BOARD) / T_RIDE, 0.0, 1.0)
	return X_END * s * s * s * (s * (s * 6.0 - 15.0) + 10.0) * 0.55 + X_END * s * s * (3.0 - 2.0 * s) * 0.45


## 칸마다 선로 위 제자리에 놓고 비탈만큼 기울인다.
func _place_train(x: float) -> void:
	train.position = Vector3.ZERO
	for i in units.size():
		var ux := x - TunnelKit.STEP * float(i)
		var u: Node3D = units[i]
		var bob := 0.0
		if not Settings.reduce_motion and t > T_BOARD and t < T_STOP:
			bob = sin(t * 9.0 + float(i) * 1.7) * 0.018
		u.position = path_at(ux) + Vector3(0, 0.12 + bob, 0)
		u.rotation = Vector3(0, 0, slope_at(ux))


func _walk(node: Node3D, to: Vector3, speed: float, delta: float) -> bool:
	var d := to - node.position
	d.y = 0
	if d.length() < 0.06:
		node.position = to
		return true
	node.position += d.normalized() * minf(d.length(), speed * delta)
	node.position.y = to.y
	node.rotation.y = atan2(d.x, d.z)
	return false


func _pose(node: Node3D, moving: bool, delta: float) -> void:
	if node == null:
		return
	var body := node.get_node_or_null("Body") as Node3D
	if moving and not Settings.reduce_motion:
		_walk_phase += delta * 10.0
		AvatarBuilder.pose_walk(body, _walk_phase, 1.0)
	else:
		AvatarBuilder.pose_walk(body, 0.0, 0.0)


func _update_riders(delta: float) -> void:
	if avatar == null:
		return
	if not _boarded:
		TunnelKit.set_door(door, clampf((t - 0.4) / 0.6, 0.0, 1.0) if t < T_BOARD - 0.7 else clampf((T_BOARD - 0.2 - t) / 0.5, 0.0, 1.0))
		var front := start_pos + Vector3(door_dx(), TunnelKit.PLATFORM_Y, 2.0)
		var inside := start_pos + Vector3(door_dx(), TunnelKit.FLOOR_Y + 0.1, 0.35)
		var at_door := avatar.position.distance_to(front) < 0.1 or avatar.position.z < 1.95
		var arrived := _walk(avatar, inside if at_door else front, 3.0, delta)
		_pose(avatar, not arrived, delta)
		if pet:
			var behind := avatar.position - avatar.global_transform.basis.z * 0.9
			pet.position = pet.position.lerp(Vector3(behind.x, avatar.position.y, behind.z), clampf(delta * 5.0, 0.0, 1.0))
			pet.rotation.y = avatar.rotation.y
		if t >= T_BOARD - 0.6 or (at_door and arrived):
			_board()
		return
	if not _alighted:
		if t < T_BOARD:
			TunnelKit.set_door(door, clampf((T_BOARD - 0.1 - t) / 0.4, 0.0, 1.0))
		elif t < T_STOP:
			TunnelKit.set_door(door, 0.0)
		else:
			TunnelKit.set_door(door, (t - T_STOP) / 0.4)
			if t >= T_STOP + 0.4:
				_alight()
		return
	var stand := end_pos + Vector3(door_dx() + 1.6, TunnelKit.PLATFORM_Y, 4.4)
	var moving2 := not _walk(avatar, stand, 2.6, delta)
	if not moving2:
		avatar.rotation.y = lerp_angle(avatar.rotation.y, 0.0, clampf(delta * 6.0, 0.0, 1.0))
	_pose(avatar, moving2, delta)
	if pet:
		var side := avatar.position + Vector3(-1.0, 0, -0.3)
		pet.position = pet.position.lerp(Vector3(side.x, avatar.position.y, side.z), clampf(delta * 4.0, 0.0, 1.0))


## 창가에 앉힌다(첫 객차 노드 아래로 옮겨 열차와 같이 움직인다). 창밖(+z, 화면 쪽)을 내다본다.
func _board() -> void:
	_boarded = true
	var car: Node3D = units[1]
	avatar.reparent(car, false)
	avatar.position = TunnelKit.SEAT
	avatar.rotation = Vector3(0, 0.25, 0)
	avatar.scale = Vector3.ONE * 0.92
	_pose(avatar, false, 0.0)
	if pet:
		pet.reparent(car, false)
		pet.position = TunnelKit.PET_SEAT
		pet.rotation = Vector3.ZERO
		pet.scale = Vector3.ONE * 0.9


func _alight() -> void:
	_alighted = true
	avatar.reparent(self, false)
	avatar.scale = Vector3.ONE
	avatar.position = end_pos + Vector3(door_dx(), TunnelKit.PLATFORM_Y, 1.7)
	avatar.rotation = Vector3.ZERO
	if pet:
		pet.reparent(self, false)
		pet.scale = Vector3.ONE
		pet.rotation = Vector3.ZERO
		pet.position = avatar.position + Vector3(-0.7, 0, 0.1)


func is_boarded() -> bool:
	return _boarded


func is_alighted() -> bool:
	return _alighted


func _update_camera() -> void:
	var x := train_x_at(t)
	var mid := path_at(x - TunnelKit.STEP * 0.8)
	var board_p := start_pos + Vector3(door_dx() - 1.0, 3.4, 12.5)
	var board_l := start_pos + Vector3(door_dx() + 0.8, 1.7, 0.5)
	var ride_p := mid + Vector3(-1.5, 2.4, 14.0)
	var ride_l := mid + Vector3(1.6, 1.9, 0)
	var pull := smoothstep(0.0, 1.0, clampf((t - (T_STOP - 4.2)) / 3.2, 0.0, 1.0)) if down else 0.0
	var wide_p := end_pos + Vector3(door_dx() - 1.5, 6.2, 19.0)
	var wide_l := end_pos + Vector3(door_dx() + 0.5, 3.6, -5.0)
	var k0 := smoothstep(0.0, 1.0, clampf((t - T_BOARD) / 1.6, 0.0, 1.0))
	var p := board_p.lerp(ride_p, k0)
	var l := board_l.lerp(ride_l, k0)
	if down:
		p = p.lerp(wide_p, pull)
		l = l.lerp(wide_l, pull)
	elif t < T_BOARD + 2.6:   # 올라갈 때는 떠나기 전에 동굴을 넓게 보여 준다
		var w2 := 1.0 - smoothstep(0.0, 1.0, clampf((t - 0.6) / 2.4, 0.0, 1.0))
		p = p.lerp(start_pos + Vector3(door_dx() - 1.5, 6.2, 19.0), w2)
		l = l.lerp(start_pos + Vector3(door_dx() + 0.5, 3.6, -5.0), w2)
	if t > T_STOP - 0.6:
		var k2 := smoothstep(0.0, 1.0, clampf((t - T_STOP + 0.6) / 2.0, 0.0, 1.0)) * (0.55 if down else 1.0)
		p = p.lerp(end_pos + Vector3(door_dx() + 0.4, 3.6, 12.5), k2)
		l = l.lerp(end_pos + Vector3(door_dx() + 0.8, 1.8, 0.5), k2)
	camera.position = p
	camera.look_at(global_transform * l)
	_update_env(x)


## 땅 밑으로 들어가면 하늘빛이 사라지고 등불 빛이 살아난다.
func _update_env(x: float) -> void:
	var k := underground(x)
	# 하늘은 얕은 곳에서는 언덕 너머로 아직 보인다
	env.background_color = SKY.lerp(DARK_BG, clampf((-path_at(x).y - 1.5) / 5.0, 0.0, 1.0))
	env.ambient_light_color = Color("#ffffff").lerp(Color("#e3d3f2"), k)
	env.ambient_light_energy = lerpf(0.55, 0.62, k)
	sun.light_energy = lerpf(0.85, 0.42, k)
	if head_light:
		head_light.light_energy = 1.7 * k


## 땅속 정도(0 땅 위 ~ 1 땅속)
func underground(x: float) -> float:
	return clampf((town_m(x) - X_PORTAL - 1.0) / 9.0, 0.0, 1.0)


func shot_name() -> String:
	if t < T_BOARD:
		return "board"
	if t >= T_STOP - 0.6:
		return "arrive"
	var m := town_m(train_x_at(t))
	if m > X_CAVE - 4.0:
		return "cavern"
	return "tunnel" if m > X_PORTAL + 3.0 else "leave"


func _update_effects() -> void:
	if _depth:
		_depth.text = depth_text(train_x_at(t))
	if not _sfx[0] and _boarded:
		_sfx[0] = true
		Audio.play_sfx("click")
	if not _sfx[1] and t >= T_BOARD + 0.1:
		_sfx[1] = true
		Audio.play_sfx("whistle", 0.7)
	if not _sfx[2] and t >= T_STOP - 0.3:
		_sfx[2] = true
		Audio.play_sfx("arrive")


# ================================================================ 끝

## 장면을 끝내고 도착 마을의 역 앞으로 간다(건너뛰기도 같다). 전환 중이면 다음 프레임에 다시 한다.
func finish() -> void:
	if finished:
		return
	_finish_wanted = true
	_try_finish()


func _try_finish() -> void:
	if finished:
		return
	var host := get_parent() as RegionHost
	if host and host.busy:
		return
	finished = true
	if _skip:
		_skip.disabled = true
	EventBus.region_travel_requested.emit(to_region, TownTravel.arrive_gate(String(route["from"]), String(route["to"])))
