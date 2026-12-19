class_name HomeRegion
extends RegionBase
## 내 집 (확장 E5, T-E5-01·06, GDD §7).
## - 마을 밖의 따로 된 지역. 12×12칸(칸 1m) 방, 앞쪽 가운데에 마을로 나가는 문이 있다.
## - 가구·바닥·광장 장식을 격자에 놓고 돌리고 옮기고 치운다. 모두 화면 버튼과 클릭으로만 한다(단축키 없음).
## - 클릭 이동은 격자 A* 길찾기(GridPath)로 가구를 돌아간다(OD-05 B).
## - 가구는 한 메시로 구워 그린다(드로우콜 예산 ≤300, 노드 ≤1,500).
## - 배치는 Studio가 저장하고, 이 지역은 그리기·입력만 맡는다.

signal build_state_changed

const ORIGIN := Vector3(1000, 0, 0)
const HALF := HomeRules.GRID * HomeRules.CELL * 0.5
const WALL_H := 1.0
const WALL_T := 0.3
const SPAWN_LOCAL := Vector2(6.0, 10.4)
const GATE_LOCAL := Vector2(6.0, 13.2)
const PIC_SIZE := Vector2i(144, 104)

var player: PlayerController
var rig: CameraRig
var gate: RegionGate
var ui: HomeUi
var grid: GridPath
var build_mode := false
## 놓을 물건(꾸미기에서 고른 것). 비어 있으면 고르기 모드.
var place_item := ""
var place_rot := 0
## 옮기는 중인 물건의 키(놓을 때 그 자리를 비운 것으로 본다)
var moving_key := ""
var selected_key := ""
var hover_cell := Vector2i(-1, -1)
var message := ""
var _furn: Node3D
var _body: StaticBody3D
var _displays: Node3D
var _ghost: MeshInstance3D
var _ghost_mat: StandardMaterial3D
var _sel: MeshInstance3D
var _song_player: AudioStreamPlayer
var _input_on := true
var _flip: Array = []   # [{quad: MeshInstance3D, textures: Array, fps: float, t: float, i: int}]


func _init() -> void:
	region_id = "home"
	name = "HomeRegion"


func _ready() -> void:
	position = ORIGIN
	_build_shell()
	_furn = Node3D.new()
	_furn.name = "Furniture"
	add_child(_furn)
	_body = StaticBody3D.new()
	_body.name = "FurnitureBody"
	add_child(_body)
	_displays = Node3D.new()
	_displays.name = "Displays"
	add_child(_displays)
	grid = GridPath.new(HomeRules.GRID * 2, HomeRules.GRID * 2, 0.5, Vector2(-HALF, -HALF))
	gate = RegionGate.new()
	gate.setup("to_town", "town", "home", "마을로 나가기")
	# 큰 기둥은 방을 가리므로, 문 밖에 낮은 발판과 작은 팻말만 둔다.
	var mark := Node3D.new()
	mark.add_child(MeshKit.box(Vector3(1.8, 0.06, 1.2), Color("#a1887f"), Vector3(0, 0.03, 0)))
	mark.add_child(MeshKit.box(Vector3(0.12, 0.9, 0.12), Color("#8d6e63"), Vector3(1.1, 0.45, 0.2)))
	mark.add_child(MeshKit.box(Vector3(0.9, 0.4, 0.08), Color("#fff3e0"), Vector3(1.1, 0.85, 0.2)))
	var sign := MeshKit.text3d("마을로", 30, Color("#5d4037"), Color("#fff3e0"))
	sign.position = Vector3(1.1, 0.85, 0.25)
	var baked := BlockKit.bake_blocks(mark)   # 굽기는 글자(Label3D)를 버리므로 뒤에 붙인다
	baked.add_child(sign)
	gate.custom_model = baked
	gate.position = _local3(GATE_LOCAL)
	add_child(gate)
	player = PlayerController.new()
	player.bounds_center = ORIGIN
	player.bounds_radius = HALF * 1.45
	player.path_provider = _find_path
	add_child(player)
	player.position = _local3(SPAWN_LOCAL)
	rig = CameraRig.new()
	rig.target = player
	add_child(rig)
	player.rig = rig
	_ghost_mat = StandardMaterial3D.new()
	_ghost_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ghost_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ghost = MeshInstance3D.new()
	_ghost.mesh = BoxMesh.new()
	_ghost.material_override = _ghost_mat
	_ghost.visible = false
	_ghost.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_ghost)
	var sel_mat := StandardMaterial3D.new()
	sel_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sel_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sel_mat.albedo_color = Color(1.0, 0.82, 0.25, 0.35)
	_sel = MeshInstance3D.new()
	_sel.mesh = BoxMesh.new()
	_sel.material_override = sel_mat
	_sel.visible = false
	_sel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_sel)
	_song_player = AudioStreamPlayer.new()
	_song_player.bus = "SFX" if AudioServer.get_bus_index("SFX") >= 0 else "Master"
	add_child(_song_player)
	ui = HomeUi.new()
	ui.region = self
	add_child(ui)
	EventBus.home_changed.connect(rebuild_furniture)
	EventBus.creations_changed.connect(_rebuild_displays)
	rebuild_furniture()


# ================================================================ 좌표

## 방 좌표(0~12, 칸 단위 미터) → 이 지역 기준 위치
static func _local3(room: Vector2) -> Vector3:
	return Vector3(room.x - HALF, 0, room.y - HALF)


## 전역 위치 → 방 좌표
static func room_of(global_pos: Vector3) -> Vector2:
	return Vector2(global_pos.x - ORIGIN.x + HALF, global_pos.z - ORIGIN.z + HALF)


func spawn_point(_gate: String = "") -> Vector3:
	return ORIGIN + _local3(SPAWN_LOCAL)


func get_player() -> PlayerController:
	return player


func get_rig() -> CameraRig:
	return rig


func set_input_enabled(on: bool) -> void:
	_input_on = on
	super.set_input_enabled(on)
	if player:
		player.move_locked = build_mode
	if ui:
		ui.visible = on


func on_enter(gate_id: String = "") -> void:
	super.on_enter(gate_id)
	ui.visible = true
	ui.refresh()


func on_exit() -> void:
	if build_mode:
		exit_build()
	_song_player.stop()
	super.on_exit()
	ui.visible = false


# ================================================================ 집 짓기(벽·바닥)

func _build_floor_tiles() -> void:
	var gx: Array = []
	var gc: Array = []
	var fx: Array = []
	var fc: Array = []
	var k := 0
	for z in range(-17, 21, 2):
		for x in range(-17, 17, 2):
			var c := Vector3(x + 1.0, 0.0, z + 1.0)
			if absf(c.x) < HALF + 1.0 and absf(c.z) < HALF + 1.0:
				continue
			gx.append(Transform3D(Basis.IDENTITY, c))
			var j := float((x * 7 + z * 13) % 5) / 5.0
			gc.append(Color("#9ccc65").lerp(Color("#8bc34a"), j))
	for z in int(HALF * 2):
		for x in int(HALF * 2):
			var c := Vector3(-HALF + x + 0.5, 0.0, -HALF + z + 0.5)
			fx.append(Transform3D(Basis.IDENTITY, c))
			fc.append(Color("#e8d5b5") if (x + z) % 2 == 0 else Color("#e2cca8"))
			k += 1
	var mat := BlockKit.plastic_glow_vc()
	var g := MeshKit.multimesh(BlockKit.tile_mesh(2.0, 0.3, 0.08), gx, gc)
	g.material_override = mat
	g.name = "GrassTiles"
	add_child(g)
	var f := MeshKit.multimesh(BlockKit.tile_mesh(1.0, 0.06, 0.03), fx, fc)
	f.material_override = mat
	f.name = "FloorTiles"
	add_child(f)


func _build_shell() -> void:
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55, 35, 0)
	sun.light_energy = 1.0
	sun.shadow_enabled = false
	add_child(sun)
	var shell := Node3D.new()
	# 바깥 잔디와 집 바닥(기본 나무색). 바닥 물건은 그 위에 얹힌다.
	# V4: 바깥 잔디는 2m 블록 타일, 집 바닥은 1m 나무 블록 타일(각각 MultiMesh 하나). 바닥 물건은 그 위에 얹힌다.
	_build_floor_tiles()
	shell.add_child(MeshKit.box(Vector3(2.2, 0.04, 2.0), Color("#bcaaa4"), _local3(Vector2(6, 13.0))))
	var wall_col := Color("#f3e5d0")
	var trim := Color("#c89a6a")
	var len := HALF * 2 + WALL_T * 2
	var walls := [
		[Vector3(len, WALL_H, WALL_T), Vector3(0, WALL_H * 0.5, -HALF - WALL_T * 0.5)],
		[Vector3(WALL_T, WALL_H, len), Vector3(-HALF - WALL_T * 0.5, WALL_H * 0.5, 0)],
		[Vector3(WALL_T, WALL_H, len), Vector3(HALF + WALL_T * 0.5, WALL_H * 0.5, 0)],
		# 앞벽: 문(가운데 2칸)을 비운다
		[Vector3(HALF - 1.0 + WALL_T, WALL_H, WALL_T), Vector3(-HALF * 0.5 - 0.5 - WALL_T * 0.5, WALL_H * 0.5, HALF + WALL_T * 0.5)],
		[Vector3(HALF - 1.0 + WALL_T, WALL_H, WALL_T), Vector3(HALF * 0.5 + 0.5 + WALL_T * 0.5, WALL_H * 0.5, HALF + WALL_T * 0.5)],
	]
	var body := StaticBody3D.new()
	body.name = "Walls"
	for w in walls:
		shell.add_child(MeshKit.box(w[0], wall_col, w[1]))
		shell.add_child(MeshKit.box(Vector3(w[0].x + 0.02, 0.08, w[0].z + 0.02), trim, w[1] + Vector3(0, WALL_H * 0.5, 0)))
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = w[0] + Vector3(0, 1.0, 0)
		cs.shape = bs
		cs.position = w[1] + Vector3(0, 0.5, 0)
		body.add_child(cs)
	# 문틀
	for x in [-1.0, 1.0]:
		shell.add_child(MeshKit.box(Vector3(0.2, 2.0, 0.4), trim, Vector3(x, 1.0, HALF + WALL_T * 0.5)))
	shell.add_child(MeshKit.box(Vector3(2.2, 0.2, 0.4), trim, Vector3(0, 2.0, HALF + WALL_T * 0.5)))
	add_child(BlockKit.bake_blocks(shell))
	var ground := CollisionShape3D.new()
	var gs := BoxShape3D.new()
	gs.size = Vector3(34, 0.2, 34)
	ground.shape = gs
	ground.position = Vector3(0, -0.1, 2)
	body.add_child(ground)
	add_child(body)


# ================================================================ 가구 그리기

func rebuild_furniture() -> void:
	for ch in _furn.get_children():
		ch.queue_free()
	for ch in _body.get_children():
		ch.queue_free()
	var items := Content.item_map()
	var cells := Studio.valid_cells()
	var root := Node3D.new()
	var count := 0
	for k in cells.keys():
		var pk := HomeRules.parse_key(String(k))
		var ent: Dictionary = cells[k]
		var it: Dictionary = items.get(String(ent.get("item", "")), {})
		var sp := HomeRules.spec(it)
		var rot := int(ent.get("rot", 0))
		var part := HomeKit.parts(it)
		part.position = _local3(HomeRules.center_of(sp, pk["x"], pk["z"], rot))
		part.rotation.y = -rot * PI * 0.5
		root.add_child(part)
		count += 1
		if sp["solid"]:
			var s := HomeRules.rotated_size(sp["size"], rot)
			var cs := CollisionShape3D.new()
			var bs := BoxShape3D.new()
			# 칸보다 0.15m씩 작게: 길찾기는 칸 가운데(벽에서 0.25m)를 지나고 몸 반지름은 0.35m라서
			bs.size = Vector3(s.x - 0.3, 1.4, s.y - 0.3)
			cs.shape = bs
			cs.position = part.position + Vector3(0, 0.7, 0)
			_body.add_child(cs)
	if count > 0:
		_furn.add_child(BlockKit.bake_blocks(root))
	else:
		root.free()
	grid.set_blocked_big(HomeRules.blocked_cells(cells, items), HomeRules.CELL)
	_rebuild_displays()
	_update_selection()
	build_state_changed.emit()


## 작품을 거는 가구: 그림·영상 판과 상호작용 대상(가까이 가서 보기·듣기)
func _rebuild_displays() -> void:
	for ch in _displays.get_children():
		ch.queue_free()
	_flip.clear()
	var items := Content.item_map()
	var cells := Studio.valid_cells()
	for k in cells.keys():
		var ent: Dictionary = cells[k]
		var sp := HomeRules.spec(items.get(String(ent.get("item", "")), {}))
		if String(sp.get("display", "")) == "":
			continue
		var pk := HomeRules.parse_key(String(k))
		var rot := int(ent.get("rot", 0))
		var d := HomeDisplay.new()
		d.key = String(k)
		d.kind = String(sp["display"])
		d.creation_id = String(ent.get("show", ""))
		d.region = self
		d.position = _local3(HomeRules.center_of(sp, pk["x"], pk["z"], rot))
		d.rotation.y = -rot * PI * 0.5
		_displays.add_child(d)
		if d.creation_id != "":
			_attach_picture(d)


func _attach_picture(d: HomeDisplay) -> void:
	var res := Studio.load_creation(d.creation_id)
	if not res["ok"]:
		return
	var doc: Dictionary = res["data"]
	var quad := MeshInstance3D.new()
	var qm := QuadMesh.new()
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	match d.kind:
		"paint":
			qm.size = Vector2(0.72, 0.52)
			quad.position = Vector3(0, 1.05, 0.045)
			mat.albedo_texture = CreationRender.texture(doc, PIC_SIZE)
		"flipbook":
			qm.size = Vector2(1.0, 0.7)
			quad.position = Vector3(0, 1.75, 0.1)
			var texes: Array = []
			for i in CreationRender.frame_count(doc):
				if not Array(CreationRender.strokes_of(doc, i)).is_empty():
					texes.append(CreationRender.texture(doc, PIC_SIZE, i))
			if texes.is_empty():
				return
			mat.albedo_texture = texes[0]
			_flip.append({"mat": mat, "textures": texes, "fps": float(doc.get("fps", 4.0)), "t": 0.0, "i": 0})
		"music":
			qm.size = Vector2(0.5, 0.3)
			quad.position = Vector3(0, 0.98, 0.0)
			quad.rotation_degrees = Vector3(-60, 0, 0)
			mat.albedo_texture = ImageTexture.create_from_image(CreationRender.music_image(doc, Vector2i(96, 56)))
	quad.mesh = qm
	quad.material_override = mat
	d.add_child(quad)


func _process(delta: float) -> void:
	if Settings.reduce_motion:
		return
	for f in _flip:
		f["t"] += delta
		if f["t"] >= 1.0 / maxf(1.0, f["fps"]):
			f["t"] = 0.0
			f["i"] = (int(f["i"]) + 1) % Array(f["textures"]).size()
			(f["mat"] as StandardMaterial3D).albedo_texture = f["textures"][f["i"]]


## 음악 상자: 노래를 들려준다
func play_song(creation_id: String) -> void:
	var res := Studio.load_creation(creation_id)
	if not res["ok"]:
		EventBus.toast.emit("이 노래는 열 수 없어요.", "info")
		return
	var doc: Dictionary = res["data"]
	_song_player.stream = SongSynth.song(doc.get("rows", []), CreationCodec.music_grid(doc), int(doc.get("steps", 8)))
	_song_player.play()


# ================================================================ 길찾기

func _find_path(from: Vector3, to: Vector3) -> Array:
	var a := Vector2(from.x - ORIGIN.x, from.z - ORIGIN.z)
	var b := Vector2(to.x - ORIGIN.x, to.z - ORIGIN.z)
	var out: Array = []
	# 방 밖(문 앞)으로 가는 길은 문 안쪽 칸까지 찾은 뒤 곧장 나간다.
	var inside_b := b.clamp(Vector2(-HALF + 0.25, -HALF + 0.25), Vector2(HALF - 0.25, HALF - 0.25))
	var inside_a := a.clamp(Vector2(-HALF + 0.25, -HALF + 0.25), Vector2(HALF - 0.25, HALF - 0.25))
	for p in grid.find(inside_a, inside_b):
		out.append(ORIGIN + Vector3(p.x, 0, p.y))
	if inside_b != b:
		out.append(to)
	return out


# ================================================================ 꾸미기

func enter_build() -> void:
	build_mode = true
	place_item = ""
	moving_key = ""
	selected_key = ""
	message = "놓을 물건을 고르거나, 놓인 물건을 클릭해 보세요."
	player.move_locked = true
	player.set_input_enabled(_input_on)   # 걷던 길을 멈춘다
	player.move_locked = true
	_update_ghost()
	_update_selection()
	build_state_changed.emit()


func exit_build() -> void:
	build_mode = false
	place_item = ""
	moving_key = ""
	selected_key = ""
	message = ""
	player.move_locked = false
	_ghost.visible = false
	_update_selection()
	build_state_changed.emit()


func choose_item(item_id: String) -> void:
	place_item = item_id
	moving_key = ""
	selected_key = ""
	place_rot = 0
	message = "%s: 놓을 칸을 클릭하세요." % String(Content.item(item_id).get("name", ""))
	_update_ghost()
	_update_selection()
	build_state_changed.emit()


func stop_placing() -> void:
	place_item = ""
	moving_key = ""
	message = "놓을 물건을 고르거나, 놓인 물건을 클릭해 보세요."
	_update_ghost()
	build_state_changed.emit()


## 돌리기 버튼: 놓는 중이면 미리 보기를, 고른 물건이 있으면 그 물건을 돌린다.
func rotate_pressed() -> void:
	if place_item != "" or moving_key != "":
		place_rot = (place_rot + 1) % 4
		_update_ghost()
	elif selected_key != "":
		var why := Studio.rotate(selected_key)
		message = "돌렸어요." if why == "" else HomeRules.reason_text(why)
	build_state_changed.emit()


func undo_pressed() -> void:
	if Studio.undo():
		message = "바로 전으로 되돌렸어요."
		selected_key = ""
		moving_key = ""
	else:
		message = "되돌릴 수 없어요."
	_update_ghost()
	_update_selection()
	build_state_changed.emit()


func remove_pressed() -> void:
	if selected_key == "":
		return
	if Studio.remove(selected_key):
		message = "치웠어요. 가방에 그대로 있어요."
		selected_key = ""
	_update_selection()
	build_state_changed.emit()


func move_pressed() -> void:
	if selected_key == "":
		return
	moving_key = selected_key
	place_item = String(Studio.entry_at(selected_key).get("item", ""))
	place_rot = int(Studio.entry_at(selected_key).get("rot", 0))
	selected_key = ""
	message = "옮길 칸을 클릭하세요."
	_update_ghost()
	_update_selection()
	build_state_changed.emit()


## 고른 전시 가구에 걸 수 있는지(가구가 받는 작품 종류, 아니면 "")
func selected_display_kind() -> String:
	if selected_key == "":
		return ""
	var sp := HomeRules.spec(Content.item(String(Studio.entry_at(selected_key).get("item", ""))))
	return String(sp.get("display", "")) if not sp.is_empty() else ""


## 놓을 자리(마우스가 가리키는 칸이 물건 가운데가 되게)
func anchor_for(cell: Vector2i, item_id: String, rot: int) -> Vector2i:
	var sp := HomeRules.spec(Content.item(item_id))
	if sp.is_empty():
		return cell
	var s := HomeRules.rotated_size(sp["size"], rot)
	return cell - Vector2i((s.x - 1) / 2, (s.y - 1) / 2)


func click_cell(cell: Vector2i) -> void:
	if not HomeRules.in_bounds(cell):
		return
	if place_item != "":
		var a := anchor_for(cell, place_item, place_rot)
		var why: String
		if moving_key != "":
			var drot := place_rot - int(Studio.entry_at(moving_key).get("rot", 0))
			why = Studio.move(moving_key, a.x, a.y, drot)
			if why == "":
				moving_key = ""
				place_item = ""
				message = "옮겼어요."
		else:
			why = Studio.place(place_item, a.x, a.y, place_rot)
			if why == "":
				Audio.play_sfx("click")
				message = "놓았어요. 남은 것 %d개" % Studio.left_count(place_item)
				if Studio.left_count(place_item) <= 0:
					place_item = ""
		if why != "":
			message = HomeRules.reason_text(why)
			Audio.play_sfx("wrong")
	else:
		selected_key = Studio.key_at(cell)
		message = "" if selected_key != "" else "빈 칸이에요. 놓을 물건을 골라 보세요."
		if selected_key != "":
			message = "%s: 아래 버튼으로 돌리거나 옮기거나 치울 수 있어요." % String(Content.item(String(Studio.entry_at(selected_key).get("item", ""))).get("name", ""))
	_update_ghost()
	_update_selection()
	build_state_changed.emit()


func _unhandled_input(event: InputEvent) -> void:
	if not build_mode or not _input_on or rig == null or rig.camera == null:
		return
	if event is InputEventMouseMotion:
		var c := _cell_under(event.position)
		if c != hover_cell:
			hover_cell = c
			_update_ghost()
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var c := _cell_under(event.position)
		hover_cell = c
		click_cell(c)
		get_viewport().set_input_as_handled()


func _cell_under(screen_pos: Vector2) -> Vector2i:
	var cam := rig.camera
	var from := cam.project_ray_origin(screen_pos)
	var dir := cam.project_ray_normal(screen_pos)
	if absf(dir.y) < 0.0001:
		return Vector2i(-1, -1)
	var t := -from.y / dir.y
	if t < 0:
		return Vector2i(-1, -1)
	return HomeRules.cell_at(room_of(from + dir * t))


func _update_ghost() -> void:
	if not build_mode or place_item == "" or not HomeRules.in_bounds(hover_cell):
		_ghost.visible = false
		return
	var sp := HomeRules.spec(Content.item(place_item))
	if sp.is_empty():
		_ghost.visible = false
		return
	var a := anchor_for(hover_cell, place_item, place_rot)
	var why: String
	if moving_key != "":
		why = HomeRules.check_place(Studio.home_cells(), Content.item_map(), place_item, a.x, a.y, place_rot,
				Game.item_qty(place_item), 0, moving_key)
	else:
		why = Studio.check_place(place_item, a.x, a.y, place_rot)
	var s := HomeRules.rotated_size(sp["size"], place_rot)
	(_ghost.mesh as BoxMesh).size = Vector3(s.x - 0.04, 0.5 if sp["layer"] == "o" else 0.06, s.y - 0.04)
	_ghost.position = _local3(HomeRules.center_of(sp, a.x, a.y, place_rot)) + Vector3(0, 0.25 if sp["layer"] == "o" else 0.05, 0)
	_ghost_mat.albedo_color = Color(0.3, 0.85, 0.4, 0.45) if why == "" else Color(0.95, 0.3, 0.3, 0.45)
	_ghost.visible = true


func _update_selection() -> void:
	if not build_mode or selected_key == "":
		_sel.visible = false
		return
	var e := Studio.entry_at(selected_key)
	var pk := HomeRules.parse_key(selected_key)
	var sp := HomeRules.spec(Content.item(String(e.get("item", ""))))
	if e.is_empty() or pk.is_empty() or sp.is_empty():
		selected_key = ""
		_sel.visible = false
		return
	var rot := int(e.get("rot", 0))
	var s := HomeRules.rotated_size(sp["size"], rot)
	(_sel.mesh as BoxMesh).size = Vector3(s.x + 0.06, 1.6, s.y + 0.06)
	_sel.position = _local3(HomeRules.center_of(sp, pk["x"], pk["z"], rot)) + Vector3(0, 0.8, 0)
	_sel.visible = true
