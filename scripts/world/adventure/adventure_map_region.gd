class_name AdventureMapRegion
extends RegionBase
## 모험 지도 (T-A4-04, docs/adventure/02 §4). 마을 모험 문에서 들어오는 지역.
## 작은 3D 들판 모형(길·등불 기둥·뭉게셈 언덕) 위에 화면 버튼을 둔다. 걷지 않고 버튼으로 고른다(단축키 없음).
##  - 스테이지 버튼: 이름과 지금까지 받은 별. 앞 스테이지를 깨야 다음이 열린다(보스 방은 마지막).
##  - 도움 모드 버튼(켜짐·꺼짐). 기본값은 1~2학년 켜짐.
##  - "마을로" 버튼.
## 판 기록은 Adventure(AdventureSlice)가 들고, 이 지역은 보여 주기만 한다.
## A5: 위쪽에 세계 버튼(셈셈 들판·반짝 회로 동굴·새싹 탐구 숲). 닫힌 세계는 "(닫힘)"이고 누르면 까닭을 말한다.
## 세계를 바꾸면 모형·목록을 그 세계로 새로 만든다. 처음 열 때는 마지막으로 본 세계(없으면 열린 세계 가운데 마지막).

const ID := "adv_map"
const ORIGIN := Vector3(0, 0, 3000)
## 지도 위 스테이지 자리(세계 안 순서대로). 스테이지가 더 늘면 길을 따라 이어 놓는다.
## 카메라 가로 자리. 스테이지 목록 창이 왼쪽에 있으므로 들판이 화면 오른쪽에 오게 왼쪽으로 옮긴다.
## (오른쪽 위는 알림 자리라서 목록 창을 두지 않는다.)
const CAM_X := -7.0
const SPOTS := [Vector3(-5.0, 0, 1.2), Vector3(4.6, 0, -1.4), Vector3(9.0, 0, 2.4), Vector3(12.0, 0, -2.0)]
## 세계별 지도 모형 색(하늘·바닥·꾸밈·길·보스 언덕)
const LOOKS := {
	"field": {"sky": Color("#bfe6ff"), "ground": Color("#8fd16a"), "bush": Color("#5cae5a"), "bush2": Color("#79c267"),
		"path": Color("#e6cf9b"), "hill": Color("#c9c3e6"), "hill2": Color("#d9d4f0")},
	"data": {"sky": Color("#3a4468"), "ground": Color("#56638a"), "bush": Color("#4cc3e8"), "bush2": Color("#8fe3ff"),
		"path": Color("#9aa6c8"), "hill": Color("#7f9bb0"), "hill2": Color("#a3bccd")},
	"forest": {"sky": Color("#d6efcf"), "ground": Color("#6fae5a"), "bush": Color("#3f8a4a"), "bush2": Color("#5fae4f"),
		"path": Color("#c9a77a"), "hill": Color("#a99c8a"), "hill2": Color("#c4b8a6")},
}

var cam: Camera3D
var ui: CanvasLayer
var world_id := ""
var _lamps := {}             # 스테이지 id -> MeshInstance3D(등불)
var _buttons := {}           # 스테이지 id -> Button
var _assist_btn: Button
var _status: Label
var _list: VBoxContainer
var _world_buttons := {}     # 세계 id -> Button
var _built := false


func _init() -> void:
	region_id = ID
	name = "AdventureMapRegion"


func _ready() -> void:
	position = ORIGIN
	world_id = Adventure.map_world if Adventure.is_world_open(Adventure.map_world) else Adventure.latest_open_world()
	_build_all()


func _build_all() -> void:
	_lamps.clear()
	_buttons.clear()
	_world_buttons.clear()
	_build_scene()
	_build_ui()
	_built = true
	refresh()


## 세계 버튼. 닫혀 있으면 까닭만 말한다. 바꾸면 true.
func show_world(wid: String) -> bool:
	var reason := Adventure.world_lock_reason(wid)
	if reason != "":
		say(reason)
		Audio.play_sfx("wrong")
		return false
	Adventure.map_world = wid
	if wid == world_id:
		return true
	world_id = wid
	var was_current := is_current()
	for ch in get_children():
		remove_child(ch)
		ch.queue_free()
	cam = null
	ui = null
	_build_all()
	if was_current:
		cam.current = true
		ui.visible = true
	Audio.play_sfx("pop")
	say(_welcome())
	return true


func _look() -> Dictionary:
	return LOOKS[StageBuilder.theme_of(world_id)]


func stages() -> Array:
	return Content.adv_stages_for(world_id)


# ------------------------------------------------------------ 3D 모형

func _build_scene() -> void:
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	var lk := _look()
	e.background_color = lk["sky"]
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("#ffffff")
	e.ambient_light_energy = 0.55
	env.environment = e
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, -30, 0)
	sun.light_energy = 0.9
	add_child(sun)
	var model := Node3D.new()
	# 들판 바닥: 카메라에 보이는 곳을 다 덮는다(가장자리·하늘 띠가 보이지 않게)
	model.add_child(MeshKit.box(Vector3(80, 0.6, 40), lk["ground"], Vector3(CAM_X, -0.3, -6)))
	# 길: 스테이지 자리를 잇는 흙길 조각
	var pts: Array = [Vector3(-11, 0, 3.0)]
	for i in stages().size():
		pts.append(_spot(i))
	for i in pts.size() - 1:
		var a: Vector3 = pts[i]
		var b: Vector3 = pts[i + 1]
		var mid := (a + b) * 0.5
		var seg := MeshKit.box(Vector3(a.distance_to(b), 0.06, 1.1), lk["path"], Vector3(mid.x, 0.03, mid.z))
		seg.rotation.y = -atan2(b.z - a.z, b.x - a.x)
		model.add_child(seg)
	# 들판 꾸밈: 풀 덤불, 바람개비 꽃
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261218
	for i in 14:
		var p := Vector3(rng.randf_range(-12, 18), 0, rng.randf_range(-6, 6))
		var near := false
		for q in pts:
			if Vector2(p.x, p.z).distance_to(Vector2(q.x, q.z)) < 2.2:
				near = true
		if not near:
			match StageBuilder.theme_of(world_id):
				"data":   # 반짝 회로 동굴: 빛나는 수정 기둥
					model.add_child(MeshKit.box(Vector3(0.5, rng.randf_range(0.8, 1.8), 0.5), (lk["bush"] as Color).lerp(lk["bush2"], rng.randf()), p + Vector3(0, 0.5, 0), 0.6))
				"forest":   # 새싹 탐구 숲: 작은 나무
					model.add_child(MeshKit.tree(p, rng.randf_range(0.7, 1.1), (lk["bush"] as Color).lerp(lk["bush2"], rng.randf())))
				_:
					model.add_child(MeshKit.sphere(rng.randf_range(0.5, 0.9), (lk["bush"] as Color).lerp(lk["bush2"], rng.randf()), p + Vector3(0, 0.3, 0), 0.0, 10))
	_decor(model, lk, pts)   # Y6: 바닥 무늬·꽃·돌(그래픽 품질에 따라 수)
	# 마을 쪽 문(돌아가는 길)
	for sx in [-0.9, 0.9]:
		model.add_child(MeshKit.box(Vector3(0.3, 2.0, 0.3), Color("#8d6e63"), Vector3(-11 + sx, 1.0, 3.0)))
	model.add_child(MeshKit.box(Vector3(2.4, 0.3, 0.4), Color("#7a6fd6"), Vector3(-11, 2.0, 3.0)))
	add_child(BlockKit.bake_blocks(model))   # V4: 둥근 블록으로 굽기
	# 스테이지 자리: 보통 스테이지는 등불 기둥, 보스 방은 구름 언덕
	for i in stages().size():
		var st: Dictionary = stages()[i]
		var p := _spot(i)
		if String(st.get("kind", "stage")) == "boss":
			var hill := Node3D.new()
			hill.add_child(MeshKit.sphere(1.6, lk["hill"], p + Vector3(0, 0.6, 0), 0.0, 14))
			hill.add_child(MeshKit.sphere(1.1, lk["hill2"], p + Vector3(-1.2, 0.5, 0.4), 0.0, 12))
			hill.add_child(MeshKit.sphere(1.0, lk["hill2"], p + Vector3(1.2, 0.4, -0.3), 0.0, 12))
			add_child(BlockKit.bake_blocks(hill))
			var lamp := _block_lamp(0.6, p + Vector3(0, 2.5, 0))
			add_child(lamp)
			_lamps[String(st["id"])] = lamp
		else:
			add_child(BlockKit.box(Vector3(0.22, 2.2, 0.22), StageProps.POST, p + Vector3(0, 1.1, 0)))
			var lamp := _block_lamp(0.62, p + Vector3(0, 2.4, 0))
			add_child(lamp)
			_lamps[String(st["id"])] = lamp
		# Q6: 마을 이름표와 같은 알약 모양(어두운 반투명 바탕 + 흰 글자)
		var sign := MeshKit.name_tag("%d. %s" % [i + 1, String(st.get("title", st["id"]))], 30)
		sign.name = "StageSign%d" % i
		sign.position = p + Vector3(0, 3.3, 0)
		add_child(sign)
	cam = Camera3D.new()
	cam.position = Vector3(CAM_X, 15.0, 15.0)
	cam.fov = 45.0
	add_child(cam)
	cam.look_at(to_global(Vector3(CAM_X, 0, 0.5)))


## Y6: 들판이 비어 보이지 않게(P3-5) 바닥 무늬 판·꽃 무더기·작은 돌을 더한다. 그래픽 품질 "낮음"이면 넣지 않는다.
## 길과 스테이지 자리에서 2칸 안에는 두지 않는다. 모두 한 메시로 굽는다(그리기 호출이 늘지 않음).
const DECOR_BY_QUALITY := [0, 22, 34]
const PATCH_BY_QUALITY := [0, 10, 16]
var decor_points: Array = []   # 시험용: 놓은 꾸밈 자리


func _decor(model: Node3D, lk: Dictionary, pts: Array) -> void:
	decor_points.clear()
	var q := clampi(Settings.graphics_quality, 0, 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261222 + world_id.hash() % 1000
	var theme := StageBuilder.theme_of(world_id)
	var ground: Color = lk["ground"]
	# 바닥 무늬: 조금 밝거나 어두운 얇은 판
	for i in int(PATCH_BY_QUALITY[q]):
		var p := Vector3(rng.randf_range(-12, 20), 0, rng.randf_range(-7, 7))
		var sz := rng.randf_range(1.6, 3.2)
		var c := ground.lightened(0.07) if rng.randf() < 0.5 else ground.darkened(0.06)
		model.add_child(MeshKit.box(Vector3(sz, 0.04, sz * rng.randf_range(0.6, 1.0)), c, p + Vector3(0, 0.02, 0)))
	var petals: Array = [Color("#ffd54f"), Color("#f48fb1"), Color("#fff59d"), Color("#ce93d8")]
	if theme == "data":
		petals = [Color("#8fe3ff"), Color("#b39ddb"), Color("#80deea")]
	elif theme == "forest":
		petals = [Color("#fff8e1"), Color("#ffcc80"), Color("#f8bbd0")]
	var tries := 0
	while decor_points.size() < int(DECOR_BY_QUALITY[q]) and tries < 400:
		tries += 1
		var p := Vector3(rng.randf_range(-12, 20), 0, rng.randf_range(-7, 7))
		if _near_path(p, pts, 2.0):
			continue
		decor_points.append(p)
		if rng.randf() < 0.7:
			# 꽃 무더기(줄기 + 꽃잎 블록 3~4개)
			var n := rng.randi_range(3, 4)
			for k in n:
				var o := Vector3(rng.randf_range(-0.45, 0.45), 0, rng.randf_range(-0.45, 0.45))
				model.add_child(MeshKit.box(Vector3(0.06, 0.3, 0.06), (lk["bush"] as Color).darkened(0.1), p + o + Vector3(0, 0.15, 0)))
				var glow := 0.5 if theme == "data" else 0.0
				model.add_child(MeshKit.box(Vector3(0.2, 0.16, 0.2), petals[rng.randi() % petals.size()], p + o + Vector3(0, 0.36, 0), glow))
		else:
			# 작은 돌
			var g := Color("#b8b2a6") if theme != "data" else Color("#7d89ad")
			model.add_child(MeshKit.box(Vector3(rng.randf_range(0.4, 0.7), rng.randf_range(0.2, 0.35), rng.randf_range(0.35, 0.6)), g.lerp(ground, 0.15), p + Vector3(0, 0.12, 0)))


## 길(점들을 잇는 선분)이나 스테이지 자리에서 d 안이면 true
static func _near_path(p: Vector3, pts: Array, d: float) -> bool:
	var q := Vector2(p.x, p.z)
	for i in pts.size():
		var a := Vector2((pts[i] as Vector3).x, (pts[i] as Vector3).z)
		if q.distance_to(a) < d:
			return true
		if i + 1 < pts.size():
			var b := Vector2((pts[i + 1] as Vector3).x, (pts[i + 1] as Vector3).z)
			if q.distance_to(Geometry2D.get_closest_point_to_segment(q, a, b)) < d * 0.75:
				return true
	return false


## V4: 스테이지 자리 등(둥근 블록). 켜고 끌 때 재질만 바꾼다.
func _block_lamp(size: float, pos: Vector3) -> MeshInstance3D:
	var lamp := MeshInstance3D.new()
	lamp.mesh = BlockKit.edge_box_mesh(Vector3(size, size, size), size * 0.3)
	lamp.material_override = MeshKit.mat(StageProps.LANTERN_OFF)
	lamp.position = pos
	return lamp


func _spot(i: int) -> Vector3:
	if i < SPOTS.size():
		return SPOTS[i]
	return SPOTS[SPOTS.size() - 1] + Vector3(3.5 * (i - SPOTS.size() + 1), 0, 0)


# ------------------------------------------------------------ 화면 버튼

func _build_ui() -> void:
	ui = CanvasLayer.new()
	ui.layer = 6
	ui.visible = false
	add_child(ui)
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = UiTheme.build()
	ui.add_child(root)
	var w := Content.adv_world(world_id)
	var head := UiTheme.panel(14)
	head.position = Vector2(20, 16)
	root.add_child(head)
	var hv := UiTheme.vbox(4)
	head.add_child(hv)
	var tabs := UiTheme.hbox(8)
	tabs.name = "WorldTabs"
	hv.add_child(tabs)
	var ws := Content.adv_worlds()
	if ws.size() > 1:
		for wd in ws:
			var wid := String(wd["id"])
			var open := Adventure.is_world_open(wid)
			var label := "%d. %s" % [int(wd.get("order", 0)), String(wd.get("title", wid))]
			if not open:
				label += " (닫힘)"
			var wb := UiTheme.button(label, func(): show_world(wid), -2) if wid == world_id else UiTheme.ghost_button(label, func(): show_world(wid), -2)
			wb.name = "World_" + wid
			wb.custom_minimum_size = Vector2(0, 52)
			if not open:
				wb.modulate = Color(1, 1, 1, 0.6)
			tabs.add_child(wb)
			_world_buttons[wid] = wb
	hv.add_child(UiTheme.label("모험 지도 · %s" % String(w.get("title", "")), 4, "ink", "title"))
	var d := UiTheme.label(String(w.get("desc", "")), -2, "ink_soft")
	d.custom_minimum_size = Vector2(640, 0)
	d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hv.add_child(d)
	var side := UiTheme.panel(16)
	side.name = "StageList"
	_place(side, 0.0, 0.5, 20, -200, 450, 170)
	side.custom_minimum_size = Vector2(430, 0)
	root.add_child(side)
	_list = UiTheme.vbox(10)
	side.add_child(_list)
	# W4(OD-W02 B): 섬이 있는 세계는 옆 시점 스테이지 버튼 대신 섬 버튼 하나. 보스 버튼은 W5부터 3D 보스 마당으로 간다.
	var isl := Content.adv_island_for_world(world_id)
	if not isl.is_empty():
		var iid := String(isl["id"])
		var ib := UiTheme.button("", func(): enter_island(iid), 0)
		ib.name = "Island_" + iid
		ib.custom_minimum_size = Vector2(400, 68)
		ib.alignment = HORIZONTAL_ALIGNMENT_LEFT
		_list.add_child(ib)
		_buttons[iid] = ib
	for st in stages():
		var sid := String(st["id"])
		if not isl.is_empty() and String(st.get("kind", "stage")) != "boss":
			continue
		var b := UiTheme.button("", func(): enter_stage(sid), 0)
		b.name = "Stage_" + sid
		b.custom_minimum_size = Vector2(400, 68)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		_list.add_child(b)
		_buttons[sid] = b
	# Q5: 오늘의 복습 숲(매일 바뀌는 작은 섬, 흐림이 = 오늘 복습할 문항 수)
	var fb := UiTheme.button(forest_button_text(), enter_review_forest, 0)
	fb.name = "ReviewForestButton"
	fb.custom_minimum_size = Vector2(400, 68)
	fb.alignment = HORIZONTAL_ALIGNMENT_LEFT
	UiTheme.set_icon(fb, "sparkle")
	_list.add_child(fb)
	_list.add_child(UiTheme.spacer(0, 6, false))
	_assist_btn = UiTheme.ghost_button("", _toggle_assist, -2)
	_assist_btn.name = "AssistButton"
	_assist_btn.custom_minimum_size = Vector2(400, 56)
	_list.add_child(_assist_btn)
	var back := UiTheme.ghost_button("마을로", go_town, 0)
	back.name = "TownButton"
	back.custom_minimum_size = Vector2(400, 60)
	_list.add_child(back)
	_status = UiTheme.label("", 0, "ink", "bold")
	_status.name = "MapStatus"
	_place(_status, 0.5, 1.0, -150, -96, 610, -24)
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.add_theme_color_override("font_outline_color", Color.WHITE)
	_status.add_theme_constant_override("outline_size", 8)
	root.add_child(_status)


## 화면 크기가 바뀌어도 자리를 지키게 앵커와 거리로 놓는다.
func _place(c: Control, ax: float, ay: float, l: float, t: float, r: float, b: float) -> void:
	c.anchor_left = ax
	c.anchor_right = ax
	c.anchor_top = ay
	c.anchor_bottom = ay
	c.offset_left = l
	c.offset_top = t
	c.offset_right = r
	c.offset_bottom = b


## 버튼 글·등불·도움 모드 글을 기록에 맞춘다.
func refresh() -> void:
	if _list != null:
		var fb := _list.find_child("ReviewForestButton", false, false) as Button
		if fb:
			fb.text = forest_button_text()
	var has_island := not Content.adv_island_for_world(world_id).is_empty()
	for i in stages().size():
		var st: Dictionary = stages()[i]
		var sid := String(st["id"])
		var open := Adventure.stage_open(sid)
		var rec := Adventure.stage_record(sid)
		var cleared := bool(rec.get("clear", false))
		# 섬이 있는 세계는 버튼이 "1. 섬"·"2. 보스" 둘뿐이다(W4)
		var num := 2 if has_island else i + 1
		var t := "%d. %s" % [num, String(st.get("title", sid))]
		if not open:
			t += "  (닫힘)"
		elif String(st.get("kind", "stage")) == "boss":
			t += "  · 친구가 됐어요" if Adventure.boss_done(world_id) else "  · 보스"
		else:
			var n := 0
			for b in Adventure.stars_of(sid):
				n += int(b)
			t += "  " + UiTheme.stars_text(n)
			if String(st.get("codex", "")) != "" and Adventure.codex_taken(sid):
				t += " · 카드"
		var btn: Button = _buttons.get(sid)
		if btn:
			btn.text = t
			btn.modulate = Color(1, 1, 1, 1) if open else Color(1, 1, 1, 0.6)
		var lamp: MeshInstance3D = _lamps.get(sid)
		if lamp:
			lamp.material_override = MeshKit.mat(StageProps.LANTERN_ON if cleared else StageProps.LANTERN_OFF, 1.4 if cleared else 0.0)
	var isl := Content.adv_island_for_world(world_id)
	if not isl.is_empty():
		var ib: Button = _buttons.get(String(isl["id"]))
		if ib:
			ib.text = island_button_text(isl)
			ib.modulate = Color(1, 1, 1, 1) if Adventure.is_world_open(world_id) else Color(1, 1, 1, 0.6)
	if _assist_btn:
		_assist_btn.text = "도움 모드: %s" % ("켜짐" if Adventure.assist_on() else "꺼짐")


func _toggle_assist() -> void:
	Adventure.set_assist(not Adventure.assist_on())
	refresh()
	say("도움 모드를 %s. 낭떠러지에서 하트가 줄지 않고, 보스 방에서는 피하기 없이 문제만 나와요." % ("켰어요" if Adventure.assist_on() else "껐어요"))


## 스테이지 버튼. 닫혀 있으면 까닭만 보여 준다. 들어가면 true.
func enter_stage(stage_id: String) -> bool:
	var reason := Adventure.stage_lock_reason(stage_id)
	if reason != "":
		say(reason)
		Audio.play_sfx("wrong")
		return false
	var host := get_parent() as RegionHost
	if host == null:
		return false
	Audio.play_sfx("pop")
	# W5: 섬이 있는 세계의 보스는 3D 보스 마당으로(옆 시점 보스 방 지역은 기록·시험을 위해 그대로 둔다)
	var st := Content.adv_stage(stage_id)
	var isl := Content.adv_island_for_world(String(st.get("world", "")))
	if not isl.is_empty() and String(st.get("kind", "stage")) == "boss":
		return host.switch_to(IslandBossRegion.region_for(String(isl["id"])), "from_map")
	return host.switch_to(stage_id, "from_map")


## 섬 버튼 글: "1. 셈셈 들판 섬 · 등불 2/3 · 별 7 · 카드 1"
static func island_button_text(isl: Dictionary) -> String:
	var lit := 0
	var stars := 0
	var cards := 0
	for z in isl.get("zones", []):
		var sid := String(z.get("stage", ""))
		if Adventure.stage_record(sid).get("clear", false):
			lit += 1
		for b in Adventure.stars_of(sid):
			stars += int(b)
		if Adventure.codex_taken(sid):
			cards += 1
	var t := "1. %s  · 등불 %d/%d" % [String(isl.get("title", "")), lit, (isl.get("zones", []) as Array).size()]
	if stars > 0:
		t += " · 별 %d" % stars
	if cards > 0:
		t += " · 카드 %d" % cards
	return t


## 섬으로 간다(W4). 세계가 닫혀 있으면 까닭만.
func enter_island(island_id: String) -> bool:
	var isl := Content.adv_island(island_id)
	if isl.is_empty() or not Adventure.is_world_open(String(isl.get("world", ""))):
		say(Adventure.world_lock_reason(String(isl.get("world", ""))))
		Audio.play_sfx("wrong")
		return false
	var host := get_parent() as RegionHost
	if host == null:
		return false
	Audio.play_sfx("pop")
	return host.switch_to(island_id, "from_map")


## Q5: 복습 숲 단추 글
func forest_button_text() -> String:
	if not Game.has_profile():
		return "오늘의 복습 숲"
	var plan := Learning.review_forest_plan()
	var due: int = Array(plan["review_keys"]).size()
	var t := "오늘의 복습 숲 · 흐림이 %d" % int(plan["enemies"])
	if Game.state.review.forest_day() == Learning.today():
		t += " (오늘 다 돌았어요)"
	elif due > 0:
		t += " (복습 %d개)" % due
	return t


func enter_review_forest() -> bool:
	var host := get_parent() as RegionHost
	if host == null or not host.has_region(MakerRegion.ID):
		return false
	Audio.play_sfx("pop")
	return host.switch_to(MakerRegion.ID, ReviewForest.RUN_ID)


func go_town() -> void:
	var host := get_parent() as RegionHost
	if host:
		host.switch_to("town", "from_adv")


func say(text: String) -> void:
	if _status:
		_status.text = text


func world_button_text(wid: String) -> String:
	var b: Button = _world_buttons.get(wid)
	return b.text if b else ""


func status_text() -> String:
	return _status.text if _status else ""


func button_text(stage_id: String) -> String:
	var b: Button = _buttons.get(stage_id)
	return b.text if b else ""


# ------------------------------------------------------------ RegionBase

func set_input_enabled(on: bool) -> void:
	if ui and is_current():
		ui.visible = on


func is_current() -> bool:
	var host := get_parent() as RegionHost
	return host != null and host.current == self


func on_enter(_gate: String = "") -> void:
	refresh()
	cam.current = true
	ui.visible = true
	var gift := sync_boss_blocks()
	say(gift if gift != "" else _welcome())


## 옆 시점(2.2.0 등)에서 이미 친구가 된 보스의 모양 블록 묶음을 맞춘다(W5 리뷰: 그 섬에 다시 가지 않아도). 알릴 한 줄 또는 "".
func sync_boss_blocks() -> String:
	if not Game.has_profile() or Game.read_only:
		return ""
	var got: Array = []
	for isl in Content.adv_islands():
		if Adventure.boss_done(String(isl.get("world", ""))):
			got.append_array(IslandRewards.on_boss(isl, Game.state.explore3d, Game.state.build))
	if got.is_empty():
		return ""
	Game.mark_dirty()
	Game.save_now()
	return IslandRegion.boss_gift_text(got)


## 지도 아래 안내 한 줄: 가진 모험 도구를 알려 준다.
func _welcome() -> String:
	var lines := []
	if Character.has_tool(Adventure.BOOTS):
		lines.append("구름 장화로 더 높이 뛰어요")
	if Character.has_tool(Adventure.LANTERN):
		lines.append("등불 랜턴으로 숨은 발판을 비춰요")
	if Character.has_tool(Adventure.GLOVES):
		lines.append("덩굴 장갑으로 덩굴 벽에 잎 발판을 돋게 해요")
	if lines.is_empty():
		return "가고 싶은 곳을 골라요."
	return ". ".join(lines) + ". 섬의 높은 곳에 있는 도감 카드를 찾아봐요!"


func on_exit() -> void:
	if ui:
		ui.visible = false
