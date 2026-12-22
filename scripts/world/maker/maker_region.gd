class_name MakerRegion
extends RegionBase
## 모험 섬 공방 지역(M1, docs/maker/PLAN_MAKER.md §3, ADR-023). 마을의 공방 문으로 들어온다.
## - 들어오면 "내 섬 목록" 화면. 섬을 고르거나 새로 만들면 만드는 판이 된다.
## - 만드는 판: 캐릭터 없이 위에서 내려다보는 카메라(방향 단추·화살표로 옮기기, 돌리기·확대, 전체 보기).
##   누르면 고른 도구(놓기·빼기·채우기 상자·비우기 상자), 오른쪽 누르면 빼기. 되돌리기 20번.
## - 공방 섬은 내 땅과 따로 있는 판이다: 내 땅 가방·블록·코인을 쓰거나 바꾸지 않는다(A5).
## - 나갈 때(목록으로·마을로) 바뀐 것이 있으면 저장한다(아이가 만든 것을 잃지 않게).

const ID := "maker"
const ORIGIN := Vector3(-3000, 0, 3000)
const FOG_COLOR := Color("#cfe3f2")
const PAN_STEP := 4.0

var types: BlockTypes
var map: MakerMap
var map_id := ""
var land: LandData
var view: LandView
var rig: CameraRig
var focus: Node3D
var ui: MakerUi
## "list" · "new" · "edit"
var screen := "list"
var tool := "place"            # place · dig · fill · clear · piece · unpiece · stamp
## M2 거리: 고른 종류·번호(흐림이 모습·큰 흐림이 방향·표지판 문장), 흐림이 길 첫 칸
var piece_kind := MakerCatalog.P_START
var piece_n := 0
var path_a = null
## M2 땅 모양 틀
var stamp := "hill"
## 오른쪽 판: blocks · pieces · stamps
var side_tab := "blocks"
var _pieces_node: Node3D
## M3 놀이 판(해 보기·완성하기·놀기)과 그 전 화면
var play: MakerPlay
var play_mode := ""
var play_result: Dictionary = {}
var friend: Dictionary = {}     # 놀고 있는 친구 섬(같은 컴퓨터·받은 섬, M5). 비어 있으면 내 섬.
var _play_from := "edit"
## Q5: 복습 숲을 놀고 있는지, 그 판 설정
var review_mode := false
var review_plan := {}
var _warn_node: Node3D
var block_id := "grass"
var fill_a = null              # 채우기 상자 첫 칸(Vector3i) 또는 null
var dirty := false
var message := ""
var _undo: Array = []          # [{"cells": {Vector3i: 옛 블록 번호}, "pieces": 옛 거리 목록 또는 null}]
var _input_on := true
var _sun: DirectionalLight3D
var _fog: MeshInstance3D
var _frame: Node3D
var _ghost: MeshInstance3D
var _ghost_mat: StandardMaterial3D
var _corner: MeshInstance3D
var _last_mouse = null


func _init() -> void:
	region_id = ID
	name = "MakerRegion"


func _ready() -> void:
	position = ORIGIN
	types = Content.block_types()
	_sun = DirectionalLight3D.new()
	_sun.name = "MakerSun"
	_sun.rotation_degrees = Vector3(-50, -35, 0)
	_sun.light_energy = 0.8
	add_child(_sun)
	_fog = MeshInstance3D.new()
	_fog.name = "FogSea"
	var pm := PlaneMesh.new()
	pm.size = Vector2(600, 600)
	_fog.mesh = pm
	var fm := StandardMaterial3D.new()
	fm.albedo_color = FOG_COLOR
	fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_fog.material_override = fm
	_fog.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_fog.position = Vector3(32, MakerCatalog.FOG_Y, 32)
	add_child(_fog)
	focus = Node3D.new()
	focus.name = "MakerFocus"
	add_child(focus)
	rig = CameraRig.new()
	rig.target = focus
	add_child(rig)
	_ghost_mat = StandardMaterial3D.new()
	_ghost_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ghost_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ghost_mat.albedo_color = Color(1, 1, 1, 0.35)
	_ghost = _cube(1.04, _ghost_mat)
	_ghost.name = "MakerGhost"
	_ghost.visible = false
	add_child(_ghost)
	var cm := StandardMaterial3D.new()
	cm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	cm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	cm.albedo_color = Color(1.0, 0.82, 0.2, 0.55)
	_corner = _cube(1.08, cm)
	_corner.name = "MakerCorner"
	_corner.visible = false
	add_child(_corner)
	ui = MakerUi.new()
	ui.region = self
	add_child(ui)
	show_list()


static func _cube(s: float, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3.ONE * s
	mi.mesh = bm
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


func get_rig() -> CameraRig:
	return rig


func set_input_enabled(on: bool) -> void:
	_input_on = on
	super.set_input_enabled(on)
	if play:
		play.set_input_enabled(on)


func on_enter(gate: String = "") -> void:
	super.on_enter(gate)
	if ui:
		ui.visible = true
	if gate == ReviewForest.RUN_ID:
		Audio.play_sfx("forest")   # Q6: 복습 숲 들어가는 소리
		play_review_forest.call_deferred()
	var w := get_window()
	if w and not w.files_dropped.is_connected(_on_files_dropped):
		w.files_dropped.connect(_on_files_dropped)


func on_exit() -> void:
	var w := get_window()
	if w and w.files_dropped.is_connected(_on_files_dropped):
		w.files_dropped.disconnect(_on_files_dropped)
	if play:
		stop_play()
	if screen == "edit":
		save_if_dirty()
	if ui:
		ui.visible = false
	super.on_exit()


# ================================================================ 화면 바꾸기

func show_list() -> void:
	if play:
		stop_play(false)
	if map != null:
		save_if_dirty()
		_close_map()
	screen = "list"
	message = ""
	ui.show_list()


func show_new() -> void:
	screen = "new"
	ui.show_new()


## 새 섬을 만들어 바로 연다. 실패하면 까닭 글.
func create_and_open(size_i: int, ground: int, subject: int, title: Array, topic: String = "") -> String:
	var r: Dictionary = Maker.create(size_i, ground, subject, title, topic)
	if not r["ok"]:
		return String(r["message"])
	_open(String(r["id"]), r["map"])
	return ""


## 목록의 섬을 연다. 실패하면 까닭 글.
func open_map(id: String) -> String:
	var r: Dictionary = Maker.load_map(id)
	if not r["ok"]:
		return "이 섬은 열 수 없어요."
	_open(id, r["map"])
	return ""


func _open(id: String, m: MakerMap) -> void:
	_close_map()
	map_id = id
	map = m
	land = m.to_land(types)
	view = LandView.new()
	view.name = "MakerView"
	view.setup(land, 1)
	add_child(view)
	_build_frame()
	_rebuild_pieces()
	_fog.position = Vector3(m.size * 0.5, MakerCatalog.FOG_Y, m.size * 0.5)
	center_view()
	rig.zoom = clampf(float(m.size) * 0.55, CameraRig.ZOOM_DEFAULT, CameraRig.ZOOM_MAX)   # 섬 크기에 맞춰 처음엔 넓게
	view.rebuild_now()
	tool = "place"
	fill_a = null
	path_a = null
	_corner.visible = false
	_undo.clear()
	dirty = false
	var pal: Array = Maker.palette()
	if not pal.has(block_id) and not pal.is_empty():
		block_id = String(pal[0])
	screen = "edit"
	message = "블록을 골라 섬을 꾸며 보세요."
	ui.show_edit()


func _close_map() -> void:
	if view:
		remove_child(view)
		view.queue_free()
		view = null
	if _frame:
		remove_child(_frame)
		_frame.queue_free()
		_frame = null
	if _pieces_node:
		remove_child(_pieces_node)
		_pieces_node.queue_free()
		_pieces_node = null
	land = null
	map = null
	map_id = ""
	friend = {}
	_ghost.visible = false
	_corner.visible = false
	_clear_warn()
	_undo.clear()
	dirty = false


## 섬 테두리(안개 바다 위 가는 테)
func _build_frame() -> void:
	_frame = Node3D.new()
	_frame.name = "MakerFrame"
	var s := float(map.size)
	var y := MakerCatalog.FOG_Y + 0.02
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("#7a6fd6")
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for e in [[Vector3(s * 0.5, y, -0.15), Vector3(s + 0.6, 0.06, 0.3)], [Vector3(s * 0.5, y, s + 0.15), Vector3(s + 0.6, 0.06, 0.3)],
			[Vector3(-0.15, y, s * 0.5), Vector3(0.3, 0.06, s + 0.6)], [Vector3(s + 0.15, y, s * 0.5), Vector3(0.3, 0.06, s + 0.6)]]:
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = e[1]
		mi.mesh = bm
		mi.material_override = mat
		mi.position = e[0]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_frame.add_child(mi)
	add_child(_frame)


# ================================================================ 카메라

func center_view() -> void:
	if map == null:
		focus.position = Vector3(16, MakerCatalog.WALK_Y, 16)
	else:
		focus.position = Vector3(map.size * 0.5, MakerCatalog.WALK_Y, map.size * 0.5)
	rig.set_far_view(false)
	if view:
		view.focus(focus.position)


## 화면 기준 방향으로 옮긴다(dx: 오른쪽 +, dz: 아래 +). 섬 둘레 8칸 밖으로는 못 감.
func pan(dx: float, dz: float) -> void:
	# 카메라 방향 기준: 오른쪽 = 카메라 x축, 아래 = 카메라 z축(화면 쪽)을 땅에 눕힌 것
	var bs := rig.camera.global_transform.basis if rig.camera else Basis.IDENTITY
	var right := Vector3(bs.x.x, 0, bs.x.z).normalized()
	var down := Vector3(bs.z.x, 0, bs.z.z).normalized()
	var p := focus.position + (right * dx + down * dz) * PAN_STEP
	var hi := float(map.size if map else 32) + 8.0
	p.x = clampf(p.x, -8.0, hi)
	p.z = clampf(p.z, -8.0, hi)
	focus.position = p
	if view:
		view.focus(p)


func toggle_whole() -> void:
	rig.set_far_view(not rig.far_view)


# ================================================================ 도구

const TOOL_TEXT := {"place": "누른 곳 옆에 블록을 놓아요.", "dig": "누른 블록을 빼요.",
	"fill": "상자의 한쪽 끝을 누르고, 반대쪽 끝을 눌러 채워요.", "clear": "상자의 한쪽 끝을 누르고, 반대쪽 끝을 눌러 비워요.",
	"piece": "누른 땅 위에 거리를 놓아요.", "unpiece": "뺄 거리가 서 있는 칸을 눌러요.", "stamp": "누른 곳에 땅 모양을 찍어요."}


func set_tool(t: String) -> void:
	if not TOOL_TEXT.has(t):
		return
	tool = t
	fill_a = null
	path_a = null
	_corner.visible = false
	message = TOOL_TEXT[t]
	if t in ["place", "fill"] and side_tab != "blocks":
		side_tab = "blocks"
		ui.show_edit()
		return
	ui.refresh()


func choose_block(id: String) -> void:
	if Maker.palette().has(id):
		block_id = id
		if not tool in ["place", "fill"]:
			tool = "place"
			message = TOOL_TEXT["place"]
		ui.refresh()


func set_side_tab(t: String) -> void:
	if t in ["blocks", "pieces", "stamps"]:
		side_tab = t
		ui.show_edit()


## 거리 고르기(닫힌 거리는 여는 방법을 알려 주고 고르지 않는다)
func choose_piece(k: int, n: int = -1) -> void:
	var nn := piece_n if n < 0 else n
	if k != piece_kind and n < 0:
		nn = 0
		if k == MakerCatalog.P_BOSS_DOOR:
			# 친구가 된 보스 가운데 첫째(없으면 0 → 여는 방법 안내)
			for i in MakerCatalog.BOSS_LOOKS.size():
				if Maker.piece_open(k, i):
					nn = i
					break
	if not Maker.piece_open(k, nn):
		_say(false, MakerCatalog.piece_hint(k, nn))
		return
	var rebuild := k != piece_kind or ((piece_n & 3) != (nn & 3) and k in [MakerCatalog.P_ENEMY, MakerCatalog.P_GATE, MakerCatalog.P_BOSS_DOOR])
	piece_kind = k
	piece_n = nn
	tool = "piece"
	path_a = null
	_corner.visible = false
	message = "%s: %s" % [MakerCatalog.PIECE_NAMES[k], piece_help(k)]
	if rebuild and side_tab == "pieces":
		ui.show_edit()
	else:
		ui.refresh()


## 거리 고를 때 알려 줄 말
static func piece_help(k: int) -> String:
	match k:
		MakerCatalog.P_ENEMY, MakerCatalog.P_FOG_BALL:
			return "길의 한쪽 끝을 누르고, 다른 끝을 눌러요."
		MakerCatalog.P_PORTAL:
			return "첫째 문 자리를 누르고, 둘째 문 자리를 눌러요."
		MakerCatalog.P_CLOUD:
			return "절벽 옆면이나 땅을 누르면 그 옆 빈 곳에 구름이 떠요."
	return TOOL_TEXT["piece"]


## 큰 흐림이 방향 바꾸기(남북 ↔ 동서)
func turn_gate() -> void:
	piece_n = piece_n ^ 4
	ui.refresh()


func choose_stamp(st: String) -> void:
	if MakerCatalog.STAMPS.has(st):
		stamp = st
		tool = "stamp"
		message = TOOL_TEXT["stamp"]
		ui.refresh()


func _begin() -> Dictionary:
	return {"cells": {}, "pieces": map.pieces.duplicate(true)}


func _record(rec: Dictionary) -> void:
	if rec.get("pieces") != null and rec["pieces"] == map.pieces:
		rec["pieces"] = null
	if (rec["cells"] as Dictionary).is_empty() and rec.get("pieces") == null:
		return
	_undo.append(rec)
	while _undo.size() > MakerCatalog.UNDO_MAX:
		_undo.pop_front()
	_changed()
	if rec.get("pieces") != null:
		_rebuild_pieces()


## 섬이 바뀌었다: 저장 안 함 표시, 완성 표시를 끈다(다시 깨야 나눌 수 있음, §5.3), 못 가는 곳 표시를 지운다.
func _changed() -> void:
	dirty = true
	if map and map.cleared:
		map.cleared = false
		message = "섬을 고쳐서 완성 표시가 꺼졌어요. 다시 '완성하기'로 깨 보세요."
	_clear_warn()


## 거리가 차지한 칸(흐림이 길 포함)과 그 받침 칸 {"occ": {칸: true}, "sup": {칸: true}}
func _guard() -> Dictionary:
	var occ := {}
	var sup := {}
	for p in map.pieces:
		var k := int(p.get("k", 0))
		if k == MakerCatalog.P_CLOUD:
			for c in MakerRules.cloud_cells(p):
				occ[c] = true   # 구름 칸과 밟고 설 자리, 받침은 없다
			continue
		var cells: Array = MakerRules.path_cells(p) if k in MakerCatalog.PATHS else MakerRules.cells_of(p)
		for c in cells:
			occ[c] = true
			sup[c + Vector3i.DOWN] = true
	return {"occ": occ, "sup": sup}


## 블록 하나 바꾸기. 거리 칸에 블록을 넣거나 거리 받침을 빼는 것은 건너뛴다(false).
func _set_cell(p: Vector3i, num: int, rec: Dictionary, guard: Dictionary = {}) -> bool:
	var old := map.get_block(p)
	if old == num:
		return true
	if not guard.is_empty():
		if num != 0 and guard["occ"].has(p):
			return false
		if num == 0 and guard["sup"].has(p):
			return false
	var cells: Dictionary = rec["cells"]
	if not cells.has(p):
		cells[p] = old
	map.set_block(p, num)
	land.set_block(p, num)
	return true


## 블록 하나 놓기. {"ok", "message"}
func place_at(p: Vector3i) -> Dictionary:
	if map == null or not map.in_board(p):
		return _say(false, "섬 판 밖에는 놓을 수 없어요.")
	if map.get_block(p) != 0:
		return _say(false, "이미 블록이 있어요.")
	var num := types.num_of(block_id)
	if num == 0 or not Maker.palette().has(block_id):
		return _say(false, "놓을 블록을 골라 주세요.")
	var rec := _begin()
	if not _set_cell(p, num, rec, _guard()):
		return _say(false, "여기에는 거리가 서 있어요.")
	_record(rec)
	Audio.play_sfx("place")   # Q6
	return _say(true, "")


func dig_at(p: Vector3i) -> Dictionary:
	if map == null or not map.in_board(p):
		return _say(false, "섬 판 밖의 땅은 뺄 수 없어요.")
	if map.get_block(p) == 0:
		return _say(false, "뺄 블록이 없어요.")
	var rec := _begin()
	if not _set_cell(p, 0, rec, _guard()):
		return _say(false, "위에 거리가 서 있어요. 거리를 먼저 빼요.")
	_record(rec)
	Audio.play_sfx("break")   # Q6
	return _say(true, "")


## 두 칸 사이 상자를 고른 블록으로 채우거나(clear = false) 비운다. 판 밖은 잘라 낸다.
func fill_box(a: Vector3i, b: Vector3i, clear: bool) -> Dictionary:
	if map == null:
		return _say(false, "")
	var n := map.box_count(a, b)
	if n == 0:
		return _say(false, "섬 판 안을 골라 주세요.")
	if n > MakerCatalog.MAX_FILL:
		return _say(false, "상자가 너무 커요. %d칸까지 한 번에 바꿀 수 있어요." % MakerCatalog.MAX_FILL)
	var num := 0 if clear else types.num_of(block_id)
	if not clear and (num == 0 or not Maker.palette().has(block_id)):
		return _say(false, "채울 블록을 골라 주세요.")
	var rec := _begin()
	var guard := _guard()
	var skipped := 0
	for y in range(maxi(mini(a.y, b.y), 0), mini(maxi(a.y, b.y), MakerCatalog.HEIGHT - 1) + 1):
		for z in range(maxi(mini(a.z, b.z), 0), mini(maxi(a.z, b.z), map.size - 1) + 1):
			for x in range(maxi(mini(a.x, b.x), 0), mini(maxi(a.x, b.x), map.size - 1) + 1):
				if not _set_cell(Vector3i(x, y, z), num, rec, guard):
					skipped += 1
	_record(rec)
	var text := "%d칸을 %s." % [(rec["cells"] as Dictionary).size(), "비웠어요" if clear else "채웠어요"]
	if skipped > 0:
		text += " 거리가 있는 칸은 그대로 두었어요."
	return _say(true, text)


func can_undo() -> bool:
	return not _undo.is_empty()


func undo() -> bool:
	if _undo.is_empty() or map == null:
		return false
	var rec: Dictionary = _undo.pop_back()
	var cells: Dictionary = rec["cells"]
	for p in cells.keys():
		map.set_block(p, int(cells[p]))
		land.set_block(p, int(cells[p]))
	if rec.get("pieces") != null:
		map.pieces = (rec["pieces"] as Array).duplicate(true)
		_rebuild_pieces()
	_changed()
	_say(true, "되돌렸어요.")
	return true


func _say(ok: bool, text: String) -> Dictionary:
	if text != "":
		message = text
	if ui:
		ui.refresh()
	return {"ok": ok, "message": text}


# ================================================================ 거리(M2)

## 거리 하나 놓기. 하나뿐인 거리(시작·도착·보스 문)는 옛 것을 옮긴다. {"ok", "message"}
func place_piece(p: Dictionary) -> Dictionary:
	if map == null:
		return _say(false, "")
	var k := int(p.get("k", 0))
	if not Maker.piece_open(k, int(p.get("n", 0))):
		return _say(false, MakerCatalog.piece_hint(k, int(p.get("n", 0))))
	var skip := -1
	if int(MakerCatalog.PIECE_MAX.get(k, 1)) == 1:
		for i in map.pieces.size():
			if int(map.pieces[i].get("k", 0)) == k:
				skip = i
	# 파일에서 읽은 거리와 같은 모양으로 맞춘다(k, a, b, n 모두 정수)
	var a := MakerRules.v3(p.get("a"))
	p = {"k": k, "a": MakerRules.arr(a), "b": MakerRules.arr(MakerRules.v3(p.get("b", p.get("a")))), "n": int(p.get("n", 0))}
	var why := MakerRules.check(map, types, p, skip)
	if why != "":
		return _say(false, why)
	var rec := _begin()
	if skip >= 0:
		map.pieces[skip] = p
	else:
		map.pieces.append(p)
	_record(rec)
	return _say(true, "%s 놓았어요." % Josa.eul(MakerCatalog.PIECE_NAMES[k]))


## 이 칸에 선 거리를 뺀다(흐림이는 길 어디를 눌러도).
func remove_piece_at(c: Vector3i) -> Dictionary:
	if map == null:
		return _say(false, "")
	var idx := -1
	for i in map.pieces.size():
		var q: Dictionary = map.pieces[i]
		var cells: Array = MakerRules.path_cells(q) if int(q.get("k", 0)) in MakerCatalog.PATHS else MakerRules.cells_of(q)
		if int(q.get("k", 0)) == MakerCatalog.P_CLOUD:
			cells = [MakerRules.v3(q.get("a")), MakerRules.v3(q.get("a")) + Vector3i.UP]
		if cells.has(c):
			idx = i
			break
	if idx < 0:
		return _say(false, "여기에는 거리가 없어요.")
	var rec := _begin()
	var k := int(map.pieces[idx].get("k", 0))
	map.pieces.remove_at(idx)
	_record(rec)
	return _say(true, "%s 뺐어요." % Josa.eul(MakerCatalog.PIECE_NAMES[k]))


func _rebuild_pieces() -> void:
	if _pieces_node:
		remove_child(_pieces_node)
		_pieces_node.queue_free()
	_pieces_node = MakerProps.build_all(map.pieces if map else [])
	add_child(_pieces_node)


func piece_count() -> int:
	return map.pieces.size() if map else 0


# ================================================================ 땅 모양 틀(M2)

## 화면에서 오른쪽에 가까운 땅 방향(계단·다리가 뻗는 쪽)
func screen_right_axis() -> Vector3i:
	var bs := rig.camera.global_transform.basis if rig.camera else Basis.IDENTITY
	var r := Vector3(bs.x.x, 0, bs.x.z)
	if absf(r.x) >= absf(r.z):
		return Vector3i(signi(int(signf(r.x))), 0, 0)
	return Vector3i(0, 0, signi(int(signf(r.z))))


## 누른 칸(at = 놓을 자리, 땅 위 첫 칸)에 땅 모양을 찍는다.
func apply_stamp(at: Vector3i, kind: String = "", dir: Vector3i = Vector3i(1, 0, 0)) -> Dictionary:
	if map == null or not map.in_board(at):
		return _say(false, "섬 판 안을 눌러 주세요.")
	var st := kind if kind != "" else stamp
	var cells := MakerMap.stamp_cells(st, at, dir, types)
	var rec := _begin()
	var guard := _guard()
	var skipped := 0
	for c in cells.keys():
		if map.in_board(c) and not _set_cell(c, int(cells[c]), rec, guard):
			skipped += 1
	_record(rec)
	if (rec["cells"] as Dictionary).is_empty():
		return _say(false, "바뀐 칸이 없어요.")
	return _say(true, "%s 찍었어요.%s" % [Josa.eul(MakerCatalog.STAMP_NAMES[MakerCatalog.STAMPS.find(st)]),
		" 거리가 있는 칸은 그대로 두었어요." if skipped > 0 else ""])


# ================================================================ 놀이 판(M3)

## 해 보기(test)·완성하기(clear)·놀기(play). 완성하기·놀기는 먼저 도달 검사를 한다. 시작했으면 "".
func start_play(mode: String, start_at = null) -> String:
	if map == null or play != null:
		return "지금은 시작할 수 없어요."
	if mode in ["clear", "play"]:
		var an := MakerReach.analyze(map, types)
		if not an["ok"]:
			_show_warn(an["unreach"])
			_say(false, String(an["problems"][0]))
			return String(an["problems"][0])
	_play_from = screen
	play_mode = mode
	play_result = {}
	_ghost.visible = false
	_corner.visible = false
	fill_a = null
	path_a = null
	ui.visible = false
	play = MakerPlay.new().setup(self, map, mode, start_at)
	if review_mode:
		play.stage_override = {"id": ReviewForest.RUN_ID, "review_keys": review_plan.get("review_keys", []),
			"topics": review_plan.get("filler_topics", [])}
	elif map_id != "" and friend.is_empty():
		var tp: String = Maker.topic_of(map_id)   # Q5: 고른 연습 주제만(섬 파일의 과목에도 맞아야 함)
		if tp != "" and Maker.topic_choices(map.subject).has(tp):
			play.stage_override = {"topics": [tp]}
	play.finished.connect(_on_play_finished)
	play.quit_requested.connect(func(): stop_play())
	add_child(play)
	screen = "play"
	return ""


## 해 보기를 화면 가운데 땅에서(시작 자리가 없을 때 쓰기 좋음)
func test_here() -> String:
	var c := Vector3i(int(focus.position.x), 0, int(focus.position.z))
	if map == null or not map.in_board(Vector3i(c.x, 0, c.z)):
		return start_play("test")
	return start_play("test", Vector3i(c.x, land.top_y(c.x, c.z, MakerCatalog.HEIGHT) + 1, c.z))


func stop_play(back: bool = true) -> void:
	if play == null:
		return
	remove_child(play)
	play.queue_free()
	play = null
	if review_mode:
		# Q5: 복습 숲은 저장하지 않는 섬이다. 끝내면 모험 지도로 돌아간다.
		review_mode = false
		_close_map()
		ui.visible = true
		screen = "list"
		if back:
			var host := get_parent() as RegionHost
			if host:
				host.switch_to.call_deferred(AdventureMapRegion.ID, "from_island")
		return
	if rig.camera:
		rig.camera.current = true
	ui.visible = true
	screen = _play_from if _play_from in ["edit", "list"] else "edit"
	if not back:
		return
	if screen == "list":
		show_list()
	else:
		ui.show_edit()


func restart_play() -> void:
	var mode := play_mode
	var from := _play_from
	stop_play(false)
	_play_from = from
	screen = from
	start_play(mode)


func _on_play_finished(res: Dictionary) -> void:
	play_result = res
	var stars := "별 %d/%d" % [int(res["stars"]), int(res["chests"])] if int(res["chests"]) > 0 else ""
	if review_mode:
		if Game.has_profile() and not Game.read_only:
			Game.state.review.set_forest_day(Learning.today())
			Game.save_now()
		play.say("오늘의 복습 숲을 다 돌았어요! 반짝이 %d마리. 내일은 새 숲이 열려요." % int(res.get("friends", 0)), 8.0)
		return
	match play_mode:
		"test":
			play.say("도착했어요! 섬을 다 만들었으면 '완성하기'로 처음부터 깨 보세요. %s" % stars, 8.0)
		"clear":
			map.cleared = true
			var err := save()
			play.say("완성! 이제 이 섬은 놀 수 있는 섬이에요. %s" % stars if err == "" else err, 8.0)
		_:
			if friend.is_empty():
				play.say("섬을 끝까지 갔어요! %s" % stars, 8.0)
			else:
				var coins: int = Maker.reward_friend(String(friend.get("hash", "")))
				play_result["coins"] = coins
				if coins > 0:
					play.say("친구 섬을 처음 끝까지 갔어요! 코인 %d개를 받았어요. %s" % [coins, stars], 8.0)
				elif coins < 0:
					play.say("친구 섬을 끝까지 갔어요! 오늘 받을 수 있는 친구 섬 코인은 다 받았어요. 다른 날 다시 깨면 받아요. %s" % stars, 8.0)
				else:
					play.say("친구 섬을 끝까지 갔어요! %s" % stars, 8.0)


## 완성하기: 도달 검사 → 처음부터 깨기
func complete() -> String:
	return start_play("clear")


## Q5: 오늘의 복습 숲. 섬은 그 자리에서 만들고 저장하지 않는다. 실패하면 까닭 글.
func play_review_forest() -> String:
	if play != null:
		stop_play(false)
	if map != null:
		save_if_dirty()
	review_plan = Learning.review_forest_plan()
	var m := ReviewForest.build_map(String(review_plan["day"]), int(review_plan["enemies"]), types)
	_open("", m)
	friend = {}
	review_mode = true
	_play_from = "list"
	screen = "list"
	var why := start_play("play")
	if why != "":
		review_mode = false
	return why


## 목록에서 완성 섬 놀기
func play_map(id: String) -> String:
	var e: Dictionary = Maker.entry(id)
	if not bool(e.get("cleared", false)):
		return "아직 완성하지 않은 섬이에요."
	var why := open_map(id)
	if why != "":
		return why
	_play_from = "list"
	screen = "list"
	return start_play("play")


# ================================================================ 나누기(M5)

## 친구 섬 놀기(같은 컴퓨터·받은 섬). 읽기만: 고치거나 저장하지 않는다.
func play_friend(key: String) -> String:
	var e := {}
	for f in Maker.friend_islands() + Maker.received_islands():
		if String(f["key"]) == key:
			e = f
	if e.is_empty():
		return "이 섬은 열 수 없어요."
	var fresh: Dictionary = Maker.recheck(String(e["path"]))   # 놀기 직전 그 파일만 다시 검사
	if not fresh["ok"] or String(fresh["hash"]) != String(e["hash"]):
		return "이 섬은 열 수 없어요."
	if map != null:
		save_if_dirty()
	_open("", fresh["map"])
	friend = {"key": key, "hash": String(e["hash"]), "slot": int(e.get("slot", 0))}
	_play_from = "list"
	screen = "list"
	return start_play("play")


## 섬 파일 여러 개 가져오기. 아이에게 보일 글(한 줄씩).
func import_paths(paths: Array) -> String:
	return "\n".join(PackedStringArray(Maker.import_files(paths)))


func _on_files_dropped(files: PackedStringArray) -> void:
	if not is_current() or screen != "list":
		return
	var msg := import_paths(Array(files))
	ui.list_tab = "friends"
	ui.show_list()
	ui.set_list_note(msg)


func is_current() -> bool:
	var host := get_parent()
	return host != null and host.get("current") == self


## 완성한 내 섬을 섬 파일로(아이가 고른 곳). 성공하면 "".
func export_map(id: String, path: String) -> String:
	return Maker.export_to(id, path)


func open_import_dialog() -> void:
	MakerShare.open_import(ui, func(paths: PackedStringArray):
		ui.list_tab = "friends"
		ui.show_list()
		ui.set_list_note(import_paths(Array(paths))))


func open_export_dialog(id: String) -> void:
	MakerShare.open_export(ui, "%s.mqisle" % Maker.title_of(Maker.entry(id)), func(path: String):
		var err := export_map(id, path)
		ui.set_list_note("섬 파일을 저장했어요. 친구에게 이 파일을 주면 '섬 파일 가져오기'로 놀 수 있어요." if err == "" else err))


func _show_warn(cells: Array) -> void:
	_clear_warn()
	_warn_node = Node3D.new()
	_warn_node.name = "MakerWarn"
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(1.0, 0.25, 0.2, 0.5)
	for c in cells:
		var mi := _cube(1.1, m)
		mi.position = Vector3(c) + Vector3(0.5, 0.55, 0.5)
		_warn_node.add_child(mi)
	add_child(_warn_node)


func _clear_warn() -> void:
	if _warn_node:
		remove_child(_warn_node)
		_warn_node.queue_free()
		_warn_node = null


func warn_count() -> int:
	return _warn_node.get_child_count() if _warn_node else 0


## 지금 섬을 저장한다. 성공하면 "".
func save() -> String:
	if map == null or not friend.is_empty() or review_mode:   # Q5: 복습 숲은 저장하지 않음
		return ""
	var err: String = Maker.save_map(map_id, map)
	if err == "":
		dirty = false
		_say(true, "저장했어요.")
	else:
		_say(false, err)
	return err


func save_if_dirty() -> void:
	if dirty and map != null:
		save()


func go_town() -> void:
	if screen == "edit":
		save_if_dirty()
	EventBus.region_travel_requested.emit("town", ID)


# ================================================================ 누르기

## 화면 자리 → {"hit", "cell", "normal"}(섬 땅 좌표)
func ray_at(screen_pos: Vector2) -> Dictionary:
	if land == null or rig == null or rig.camera == null:
		return {"hit": false}
	var from := rig.camera.project_ray_origin(screen_pos) - global_position
	var dir := rig.camera.project_ray_normal(screen_pos)
	return VoxelRay.cast(land, from, dir, 600.0, MakerCatalog.HEIGHT - 1)


## 이 도구로 누르면 바뀔 칸(없으면 null)
func target_for(r: Dictionary, t: String):
	if not r.get("hit", false):
		return null
	var c: Vector3i = r["cell"]
	if t in ["place", "fill", "piece", "unpiece", "stamp"]:
		return c + Vector3i(r["normal"])
	return c


## 화면에서 눌린 구름 발판(구름은 땅 블록이 아니라 광선이 지나간다). 땅보다 가까우면 그 거리 번호, 없으면 -1.
func cloud_at(screen_pos: Vector2) -> int:
	if map == null or rig == null or rig.camera == null:
		return -1
	var from := rig.camera.project_ray_origin(screen_pos) - global_position
	var dir := rig.camera.project_ray_normal(screen_pos)
	var r := ray_at(screen_pos)
	var land_d := INF
	if r.get("hit", false):
		land_d = (Vector3(r["cell"]) + Vector3(0.5, 0.5, 0.5) - from).length() - 0.5
	var best := -1
	var best_d := land_d
	for i in map.pieces.size():
		var q: Dictionary = map.pieces[i]
		if int(q.get("k", 0)) != MakerCatalog.P_CLOUD:
			continue
		var a := Vector3(MakerRules.v3(q.get("a")))
		var hit = AABB(a, Vector3.ONE).intersects_ray(from, dir)
		if hit != null and (hit - from).length() < best_d:
			best_d = (hit - from).length()
			best = i
	return best


func click(screen_pos: Vector2, right: bool) -> void:
	if not right and tool == "unpiece":
		var ci := cloud_at(screen_pos)
		if ci >= 0:
			remove_piece_at(MakerRules.v3(map.pieces[ci].get("a")))
			return
	var r := ray_at(screen_pos)
	var t := "dig" if right else tool
	var p = target_for(r, t)
	if p == null:
		_say(false, "섬 판 위를 눌러 주세요.")
		return
	match t:
		"piece":
			if piece_kind in MakerCatalog.TWO_POINT:
				if path_a == null:
					if not MakerRules.standable(map, types, p):
						_say(false, "설 수 있는 땅 위에 놓아요.")
						return
					path_a = p
					_corner.position = Vector3(p) + Vector3(0.5, 0.5, 0.5)
					_corner.visible = true
					_say(true, {MakerCatalog.P_ENEMY: "이제 흐림이가 걸어갈 길의 다른 끝을 눌러요. 같은 칸을 누르면 제자리에 서 있어요.",
						MakerCatalog.P_FOG_BALL: "이제 안개 공이 굴러갈 길의 다른 끝을 눌러요.",
						MakerCatalog.P_PORTAL: "이제 둘째 순간이동 문 자리를 눌러요."}.get(piece_kind, ""))
				else:
					var a: Vector3i = path_a
					path_a = null
					_corner.visible = false
					place_piece({"k": piece_kind, "a": MakerRules.arr(a), "b": MakerRules.arr(p), "n": piece_n})
			else:
				place_piece({"k": piece_kind, "a": MakerRules.arr(p), "b": MakerRules.arr(p), "n": piece_n})
		"unpiece":
			remove_piece_at(p)
		"stamp":
			apply_stamp(p, "", screen_right_axis())
		"place":
			place_at(p)
		"dig":
			dig_at(p)
		"fill", "clear":
			if fill_a == null:
				if not map.in_board(p):
					_say(false, "섬 판 안을 골라 주세요.")
					return
				fill_a = p
				_corner.position = Vector3(p) + Vector3(0.5, 0.5, 0.5)
				_corner.visible = true
				_say(true, "이제 반대쪽 끝을 눌러요.")
			else:
				var a: Vector3i = fill_a
				fill_a = null
				_corner.visible = false
				fill_box(a, p, t == "clear")
	_hover(screen_pos)


func _hover(screen_pos: Vector2) -> void:
	_last_mouse = screen_pos
	var p = target_for(ray_at(screen_pos), tool)
	if p == null or map == null or not map.in_board(p):
		_ghost.visible = false
		return
	_ghost.position = Vector3(p) + Vector3(0.5, 0.5, 0.5)
	_ghost_mat.albedo_color = Color(1.0, 0.4, 0.35, 0.4) if tool in ["dig", "clear", "unpiece"] else Color(0.4, 1.0, 0.55, 0.4)
	_ghost.visible = true


func _unhandled_input(event: InputEvent) -> void:
	if not _input_on or screen != "edit" or map == null:
		return
	if event is InputEventMouseMotion:
		_hover(event.position)
	elif event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
		click(event.position, event.button_index == MOUSE_BUTTON_RIGHT)
		get_viewport().set_input_as_handled()
	elif event is InputEventKey and event.pressed and not event.echo:
		var handled := true
		match event.keycode:
			KEY_LEFT:
				pan(-1, 0)
			KEY_RIGHT:
				pan(1, 0)
			KEY_UP:
				pan(0, -1)
			KEY_DOWN:
				pan(0, 1)
			KEY_Z:
				if event.ctrl_pressed:
					undo()
				else:
					handled = false
			_:
				handled = false
		if handled:
			get_viewport().set_input_as_handled()
