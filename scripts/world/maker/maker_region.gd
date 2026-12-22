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
var tool := "place"            # place · dig · fill · clear
var block_id := "grass"
var fill_a = null              # 채우기 상자 첫 칸(Vector3i) 또는 null
var dirty := false
var message := ""
var _undo: Array = []          # [{Vector3i: 옛 블록 번호}]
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


func on_enter(gate: String = "") -> void:
	super.on_enter(gate)
	if ui:
		ui.visible = true


func on_exit() -> void:
	if screen == "edit":
		save_if_dirty()
	if ui:
		ui.visible = false
	super.on_exit()


# ================================================================ 화면 바꾸기

func show_list() -> void:
	if screen == "edit":
		save_if_dirty()
		_close_map()
	screen = "list"
	message = ""
	ui.show_list()


func show_new() -> void:
	screen = "new"
	ui.show_new()


## 새 섬을 만들어 바로 연다. 실패하면 까닭 글.
func create_and_open(size_i: int, ground: int, subject: int, title: Array) -> String:
	var r: Dictionary = Maker.create(size_i, ground, subject, title)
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
	_fog.position = Vector3(m.size * 0.5, MakerCatalog.FOG_Y, m.size * 0.5)
	center_view()
	rig.zoom = clampf(float(m.size) * 0.55, CameraRig.ZOOM_DEFAULT, CameraRig.ZOOM_MAX)   # 섬 크기에 맞춰 처음엔 넓게
	view.rebuild_now()
	tool = "place"
	fill_a = null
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
	land = null
	map = null
	map_id = ""
	_ghost.visible = false
	_corner.visible = false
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

func set_tool(t: String) -> void:
	if not t in ["place", "dig", "fill", "clear"]:
		return
	tool = t
	fill_a = null
	_corner.visible = false
	message = {"place": "누른 곳 옆에 블록을 놓아요.", "dig": "누른 블록을 빼요.",
		"fill": "상자의 한쪽 끝을 누르고, 반대쪽 끝을 눌러 채워요.", "clear": "상자의 한쪽 끝을 누르고, 반대쪽 끝을 눌러 비워요."}[t]
	ui.refresh()


func choose_block(id: String) -> void:
	if Maker.palette().has(id):
		block_id = id
		ui.refresh()


func _record(rec: Dictionary) -> void:
	if rec.is_empty():
		return
	_undo.append(rec)
	while _undo.size() > MakerCatalog.UNDO_MAX:
		_undo.pop_front()
	dirty = true


func _set_cell(p: Vector3i, num: int, rec: Dictionary) -> void:
	var old := map.get_block(p)
	if old == num:
		return
	if not rec.has(p):
		rec[p] = old
	map.set_block(p, num)
	land.set_block(p, num)


## 블록 하나 놓기. {"ok", "message"}
func place_at(p: Vector3i) -> Dictionary:
	if map == null or not map.in_board(p):
		return _say(false, "섬 판 밖에는 놓을 수 없어요.")
	if map.get_block(p) != 0:
		return _say(false, "이미 블록이 있어요.")
	var num := types.num_of(block_id)
	if num == 0 or not Maker.palette().has(block_id):
		return _say(false, "놓을 블록을 골라 주세요.")
	var rec := {}
	_set_cell(p, num, rec)
	_record(rec)
	return _say(true, "")


func dig_at(p: Vector3i) -> Dictionary:
	if map == null or not map.in_board(p):
		return _say(false, "섬 판 밖의 땅은 뺄 수 없어요.")
	if map.get_block(p) == 0:
		return _say(false, "뺄 블록이 없어요.")
	var rec := {}
	_set_cell(p, 0, rec)
	_record(rec)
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
	var rec := {}
	for y in range(maxi(mini(a.y, b.y), 0), mini(maxi(a.y, b.y), MakerCatalog.HEIGHT - 1) + 1):
		for z in range(maxi(mini(a.z, b.z), 0), mini(maxi(a.z, b.z), map.size - 1) + 1):
			for x in range(maxi(mini(a.x, b.x), 0), mini(maxi(a.x, b.x), map.size - 1) + 1):
				_set_cell(Vector3i(x, y, z), num, rec)
	_record(rec)
	return _say(true, "%d칸을 %s." % [rec.size(), "비웠어요" if clear else "채웠어요"])


func can_undo() -> bool:
	return not _undo.is_empty()


func undo() -> bool:
	if _undo.is_empty() or map == null:
		return false
	var rec: Dictionary = _undo.pop_back()
	for p in rec.keys():
		map.set_block(p, int(rec[p]))
		land.set_block(p, int(rec[p]))
	dirty = true
	_say(true, "되돌렸어요.")
	return true


func _say(ok: bool, text: String) -> Dictionary:
	if text != "":
		message = text
	if ui:
		ui.refresh()
	return {"ok": ok, "message": text}


## 지금 섬을 저장한다. 성공하면 "".
func save() -> String:
	if map == null:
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
	if t in ["place", "fill"]:
		return c + Vector3i(r["normal"])
	return c


func click(screen_pos: Vector2, right: bool) -> void:
	var r := ray_at(screen_pos)
	var t := "dig" if right else tool
	var p = target_for(r, t)
	if p == null:
		_say(false, "섬 판 위를 눌러 주세요.")
		return
	match t:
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
	_ghost_mat.albedo_color = Color(1.0, 0.4, 0.35, 0.4) if tool in ["dig", "clear"] else Color(0.4, 1.0, 0.55, 0.4)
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
