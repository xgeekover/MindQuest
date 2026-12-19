class_name HomeRegion
extends RegionBase
## 내 집 (확장 E5, T-E5-01·06, GDD §7).
## - 마을 밖의 따로 된 지역. 12×12칸(칸 1m) 방, 앞쪽 가운데에 마을로 나가는 문이 있다.
## - 가구·바닥·광장 장식을 격자에 놓고 돌리고 옮기고 치운다. 모두 화면 버튼과 클릭으로만 한다(단축키 없음).
## - 클릭 이동은 격자 A* 길찾기(GridPath)로 가구를 돌아간다(OD-05 B).
## - 가구는 한 메시로 구워 그린다(드로우콜 예산 ≤300, 노드 ≤1,500).
## - 배치는 Studio가 저장하고, 이 지역은 그리기·입력만 맡는다.
## W3(OD-W05 B, ADR-020): 집은 이제 블록 땅 위의 집 터다. 옛 12×12 방 = 땅 칸 −6~5, 바닥·벽은 블록(처음 집),
##   가구 기록(studio.home.cells)은 그대로 쓰고 지우지 않는다(2.2.0과 오가기). 가구 칸은 땅에서 단단한 칸(blockers).
##   집 밖은 거의 무한한 내 땅: 블록 짓기(놓기·파기·칠하기·끌어 채우기·되돌리기·위층 가리기), 블록 가게,
##   멀리 보고 눌러 가기, 순간이동 문, 날기. 캐릭터는 칸 격자 모터로 걷는다(LandPlayer).

signal build_state_changed

const ORIGIN := Vector3(1000, 0, 0)
const HALF := HomeRules.GRID * HomeRules.CELL * 0.5
const WALL_H := 1.0
const WALL_T := 0.3
const SPAWN_LOCAL := Vector2(6.0, 10.4)
const GATE_LOCAL := Vector2(6.0, 13.2)
const PIC_SIZE := Vector2i(144, 104)
## X2: 멀리 짓기를 끄면 블록을 놓고 파고 칠할 수 있는 거리(캐릭터 눈에서 칸 가운데까지, 칸 수)
const REACH := 5.0
const EYE_Y := 1.5
const TOO_FAR_TEXT := "너무 멀어요. 가까이 가거나 설정에서 '멀리 짓기'를 켜요."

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
var _flip: Array = []
# ---- W3 블록 땅
var session: LandSession
var view: LandView
var block_mode := false
var tool := "place"            # place · dig · paint
var block_id := "plank"
var teleport_pick := false
var cut_level := -1            # 위층 가리기 높이(−1 = 끔)
var _press_target = null       # 누른 자리(끌어 채우기 시작)
var _block_ghost: MeshInstance3D
var _block_ghost_mat: StandardMaterial3D
var _portal_root: Node3D
var _tmp_state: GameState      # 프로필 없이 만든 시험용
var _land_owner: WeakRef        # 땅을 연 때의 Game.state(프로필이 바뀌면 이 땅은 더 만지지 않는다)
var photo_busy := false         # W6: 사진 찍는 중(글자 숨긴 한 프레임)
var _front_ghost: MeshInstance3D   # X2: 키로 놓거나 팔 앞 칸 표시
var _front_ghost_mat: StandardMaterial3D
var _held: MeshInstance3D           # X2: 블록 짓기 중 손에 든 블록
var _held_id := ""
var _fly_announced := false   # [{quad: MeshInstance3D, textures: Array, fps: float, t: float, i: int}]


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
	_open_land()
	player = LandPlayer.new()
	player.land = session.land
	player.bounds_center = ORIGIN
	player.bounds_radius = 1.0e9
	player.position = _local3(SPAWN_LOCAL)
	add_child(player)
	rig = CameraRig.new()
	rig.target = player
	rig.allow_modes = true
	add_child(rig)
	rig.set_mode(Settings.camera_mode)
	player.rig = rig
	view.focus(player.position)
	view.rebuild_now()
	_portal_root = Node3D.new()
	_portal_root.name = "Portals"
	add_child(_portal_root)
	_block_ghost_mat = StandardMaterial3D.new()
	_block_ghost_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_block_ghost_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_block_ghost = MeshInstance3D.new()
	var gb := BoxMesh.new()
	gb.size = Vector3(1.04, 1.04, 1.04)
	_block_ghost.mesh = gb
	_block_ghost.material_override = _block_ghost_mat
	_block_ghost.visible = false
	_block_ghost.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_block_ghost)
	_front_ghost_mat = StandardMaterial3D.new()
	_front_ghost_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_front_ghost_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_front_ghost_mat.albedo_color = Color(1.0, 0.92, 0.45, 0.34)   # 연한 노랑: 마우스 표시(초록·주황·파랑)와 구별
	_front_ghost = MeshInstance3D.new()
	var fgb := BoxMesh.new()
	fgb.size = Vector3(1.02, 1.02, 1.02)
	_front_ghost.mesh = fgb
	_front_ghost.material_override = _front_ghost_mat
	_front_ghost.visible = false
	_front_ghost.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_front_ghost)
	session.changed.connect(_on_land_changed)
	EventBus.saving.connect(_flush_land)
	EventBus.settings_changed.connect(func(): if rig: rig.set_mode(Settings.camera_mode))
	_rebuild_portals()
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
	if block_mode:
		exit_block_mode()
	if teleport_pick:
		toggle_far_view()
	if Game.has_profile():
		Game.save_now()   # EventBus.saving → 땅 파일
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
	# W3: 바닥·벽은 이제 블록 땅의 처음 집(LandSession.build_starter_house)이다. 옛 타일·벽 메시는 만들지 않는다.
	# 문 밖 발판만 둔다(마을로 나가는 문 자리 표시).
	var shell := Node3D.new()
	shell.add_child(MeshKit.box(Vector3(2.2, 0.04, 2.0), Color("#bcaaa4"), _local3(Vector2(6, 13.0))))
	add_child(BlockKit.bake_blocks(shell))


# ================================================================ W3 블록 땅

func _open_land() -> void:
	session = LandSession.new()
	var t: BlockTypes = Content.block_types()
	_land_owner = weakref(Game.state)
	if Game.has_profile():
		var store: LandStore = Game.repository.land_store() if Game.repository.has_method("land_store") else null
		session.open(Game.state.build, store, Game.slot, t, t.starter_bag(), Game.read_only)
		if session.claim_error != "":
			message = "내 땅 폴더를 정리하지 못해서 지금은 보기만 할 수 있어요. 게임을 다시 켜 보세요."
		elif session.fresh or session.moved_stale != "":
			# 처음 땅은 바로 세이브까지 쓴다(땅 파일만 있고 세이브에 땅 id가 없는 틈을 없앤다, W3 리뷰).
			# 여기서는 아직 EventBus.saving에 묶이기 전이라 땅 파일은 직접 쓴다.
			session.save()
			Game.save_now()
	else:
		_tmp_state = GameState.new({"profile": {}})
		session.open(_tmp_state.build, null, 0, t, t.starter_bag(), true)
		session.build_starter_house()
	view = LandView.new()
	view.name = "LandView"
	view.setup(session.land, 2)
	add_child(view)
	if not session.build.bag().has(block_id):
		var ids := bag_ids()
		block_id = String(ids[0]) if not ids.is_empty() else "plank"


## 가방에 있는 블록 id(블록 번호 순서)
func bag_ids() -> Array:
	var bag := session.build.bag()
	var out: Array = []
	for b in Content.build_blocks():
		if int(bag.get(String(b["id"]), 0)) > 0:
			out.append(String(b["id"]))
	return out


## 놓을 블록을 고른다(블록 줄).
func choose_block(id: String) -> void:
	block_id = id
	if tool == "dig":
		tool = "place"
	message = "%s: 놓을 곳을 누르세요. 누른 채 끌면 한 번에 채워요." % _block_name(id)
	build_state_changed.emit()


static func _block_name(id: String) -> String:
	return String(Content.block_types().def(id).get("name", id))


func set_tool(t: String) -> void:
	tool = t
	match t:
		"place": message = "%s: 놓을 곳을 누르세요." % _block_name(block_id)
		"dig": message = "파거나 부술 블록을 누르세요. 블록은 가방으로 돌아와요."
		"paint": message = "칠할 블록을 누르세요. %s으로 바뀌어요." % _block_name(block_id)
	_update_block_ghost(null)
	build_state_changed.emit()


func enter_block_mode() -> void:
	if build_mode:
		exit_build()
	teleport_pick = false
	rig.set_far_view(false)
	block_mode = true
	player.click_walk = false
	set_tool("place")
	_update_held()


func exit_block_mode() -> void:
	block_mode = false
	player.click_walk = true
	_block_ghost.visible = false
	_front_ghost.visible = false
	_update_held()
	_press_target = null
	message = ""
	build_state_changed.emit()


func undo_block() -> void:
	if session.undo(_player_cells()):
		Audio.play_sfx("click")
		message = "바로 전으로 되돌렸어요."
		_unstick_player()
	else:
		message = LandSession.reason_text(session.undo_reason)
	build_state_changed.emit()


## 블록·가구·자란 나무가 캐릭터 자리를 차지했으면 가까운 빈 자리로 옮긴다(W3 리뷰).
func _unstick_player() -> void:
	if player and player.motor and player.motor.collides(player.motor.pos):
		player.motor.unstuck()
		player.teleport_local(player.motor.pos)


## 위층 가리기: 지금 서 있는 높이부터 한 층씩 내리고 올린다. 끄면 모두 보임.
func cut_down() -> void:
	if cut_level < 0:
		cut_level = maxi(0, int(floorf(player.position.y)) + 2)
	else:
		cut_level = maxi(0, cut_level - 1)
	view.set_cut(cut_level)
	player.cut_y = cut_level
	build_state_changed.emit()


func cut_up() -> void:
	if cut_level < 0:
		return
	cut_level += 1
	if cut_level > int(floorf(player.position.y)) + 12:
		cut_off()
		return
	view.set_cut(cut_level)
	player.cut_y = cut_level
	build_state_changed.emit()


func cut_off() -> void:
	cut_level = -1
	view.set_cut(99999)
	player.cut_y = LandTerrain.MAX_Y
	build_state_changed.emit()


## 화면 위치 → 땅 칸 광선 결과(지역 기준)
func ray_at(screen_pos: Vector2) -> Dictionary:
	var cam := rig.camera
	var from := to_local(cam.project_ray_origin(screen_pos))
	var dir := global_transform.basis.inverse() * cam.project_ray_normal(screen_pos)
	return VoxelRay.cast(session.land, from, dir, 220.0, cut_level if cut_level >= 0 else LandTerrain.MAX_Y, true)


## 블록 짓기에서 누른 자리 → 바꿀 칸(놓기: 맞은 면 바깥 칸, 파기·칠하기: 맞은 칸). 없으면 null.
func block_target(r: Dictionary):
	if not r.get("hit", false):
		return null
	var c: Vector3i = r["cell"]
	if tool == "place":
		var b: int = r["block"]
		if session.land.types.liquid[b] == 1:
			return c   # 물 칸에는 바로 놓는다(물은 가방으로)
		return c + Vector3i(r["normal"])
	return c


func _player_cells() -> Array:
	var out: Array = []
	var p := player.position
	for y in range(floori(p.y), floori(p.y + VoxelMotor.HEIGHT - 0.001) + 1):
		for x in range(floori(p.x - VoxelMotor.HALF), floori(p.x + VoxelMotor.HALF - 0.001) + 1):
			for z in range(floori(p.z - VoxelMotor.HALF), floori(p.z + VoxelMotor.HALF - 0.001) + 1):
				out.append(Vector3i(x, y, z))
	return out


## 블록 하나 바꾸기(화면 누르기·시험). 결과 사전.
func act_block(target: Vector3i) -> Dictionary:
	var r: Dictionary
	match tool:
		"place":
			if session.land.types.solid[session.land.types.num_of(block_id)] == 1 and _player_cells().has(target):
				r = {"ok": false, "reason": "player"}
			else:
				r = session.place(target, block_id)
		"dig":
			r = session.dig(target)
		"paint":
			r = session.paint(target, block_id)
		_:
			r = {"ok": false, "reason": ""}
	_after_act(r)
	return r


func fill_blocks(a: Vector3i, b: Vector3i) -> Dictionary:
	var r := session.fill(a, b, block_id)
	if int(r.get("placed", 0)) > 0:
		Audio.play_sfx("pop")
		message = "%d칸을 채웠어요. 남은 %s %d개" % [int(r["placed"]), _block_name(block_id), session.build.count(block_id)]
	else:
		message = LandSession.reason_text(String(r.get("reason", "")))
		Audio.play_sfx("wrong")
	_unstick_player()
	build_state_changed.emit()
	return r


func _after_act(r: Dictionary) -> void:
	if r.get("ok", false):
		Audio.play_sfx("pop" if tool != "dig" else "click")
		if tool == "dig":
			var got: Dictionary = r.get("got", {})
			var parts: Array = []
			for k in got.keys():
				parts.append("%s %d" % [_block_name(String(k)), int(got[k])])
			message = "가방에 넣었어요: " + ", ".join(PackedStringArray(parts))
		elif tool == "place":
			message = "놓았어요. 남은 %s %d개" % [_block_name(block_id), session.build.count(block_id)]
			if session.build.count(block_id) <= 0:
				var ids := bag_ids()
				if not ids.is_empty():
					block_id = String(ids[0])
		else:
			message = "칠했어요."
	else:
		message = LandSession.reason_text(String(r.get("reason", "")))
		Audio.play_sfx("wrong")
	build_state_changed.emit()


func _update_block_ghost(target) -> void:
	if not block_mode or target == null:
		_block_ghost.visible = false
		return
	var t: Vector3i = target
	_block_ghost.position = Vector3(t) + Vector3(0.5, 0.5, 0.5)
	var col := Color(0.3, 0.85, 0.4, 0.38)
	if not in_reach(t):
		col = Color(1.0, 0.15, 0.15, 0.55)   # X2: 너무 멀어 못 놓는 곳
	elif tool == "dig":
		col = Color(0.95, 0.55, 0.25, 0.4)
	elif tool == "paint":
		col = Color(0.4, 0.6, 1.0, 0.4)
	_block_ghost_mat.albedo_color = col
	_block_ghost.visible = true


# ---- X2: 가까이에서 짓기(마인크래프트처럼)·키 설정

## 캐릭터 눈 위치(지역 기준)
func eye_pos() -> Vector3:
	return player.position + Vector3(0, EYE_Y, 0)


## 그 칸을 지금 만질 수 있는가: 멀리 짓기가 켜져 있거나 눈에서 REACH칸 안
func in_reach(c: Vector3i) -> bool:
	if Settings.far_build:
		return true
	return eye_pos().distance_to(Vector3(c) + Vector3(0.5, 0.5, 0.5)) <= REACH


## 끌어 채우는 상자의 모든 모서리 칸이 닿는가
func box_in_reach(a: Vector3i, b: Vector3i) -> bool:
	for x in [a.x, b.x]:
		for y in [a.y, b.y]:
			for z in [a.z, b.z]:
				if not in_reach(Vector3i(x, y, z)):
					return false
	return true


func _too_far() -> void:
	message = TOO_FAR_TEXT
	Audio.play_sfx("wrong")
	build_state_changed.emit()


## 캐릭터가 보는 방향(동서남북 넷 중 하나). 내 눈으로 보기에서는 카메라가 보는 쪽.
func facing_dir() -> Vector3i:
	var f: Vector3
	if rig != null and rig.current_mode() == "first":
		f = -rig.global_transform.basis.z
	else:
		var ry := player.rotation.y
		f = Vector3(sin(ry), 0, cos(ry))
	if absf(f.x) >= absf(f.z):
		return Vector3i(1 if f.x >= 0.0 else -1, 0, 0)
	return Vector3i(0, 0, 1 if f.z >= 0.0 else -1)


## 위층 가리기로 숨긴 칸인가(키로도 만지지 않는다)
func _hidden_cell(c: Vector3i) -> bool:
	return cut_level >= 0 and c.y >= cut_level


func _empty_at(c: Vector3i) -> bool:
	var n := session.land.get_block(c)
	return n == BlockTypes.AIR or session.land.types.liquid[n] == 1


## 앞에 놓을 칸: 앞의 발 아래 구덩이 → 발 높이 → 머리 높이 → 그 위 순서로 처음 빈 칸(쌓아 올리기). 없으면 null.
func front_place_target():
	var base: Vector3i = player.cell() + facing_dir()
	var mine := _player_cells()
	for dy in [-1, 0, 1, 2]:
		var c: Vector3i = base + Vector3i(0, dy, 0)
		if _hidden_cell(c):
			continue
		if _empty_at(c) and not mine.has(c):
			return c
	return null


## 앞에서 팔 칸: 머리 높이 → 발 높이 → 발 아래 순서로 처음 블록이 있는 칸. 없으면 null.
func front_dig_target():
	var base: Vector3i = player.cell() + facing_dir()
	for dy in [1, 0, -1]:
		var c: Vector3i = base + Vector3i(0, dy, 0)
		if _hidden_cell(c):
			continue
		if not _empty_at(c):
			return c
	return null


## 키·화면 버튼: 앞 칸에 들고 있는 블록 놓기. 블록 짓기가 꺼져 있으면 켠다.
func place_front() -> Dictionary:
	if not block_mode:
		enter_block_mode()
	if bag_ids().is_empty():
		message = "가방에 블록이 없어요. 땅을 파거나 블록 가게에서 구해 보세요."
		Audio.play_sfx("wrong")
		build_state_changed.emit()
		return {"ok": false, "reason": "bag"}
	var t = front_place_target()
	if t == null:
		message = "앞이 꽉 막혔어요. 다른 쪽을 보거나 점프해서 쌓아요."
		Audio.play_sfx("wrong")
		build_state_changed.emit()
		return {"ok": false, "reason": "blocked"}
	var keep := tool
	tool = "place"
	var r := act_block(t)
	tool = keep
	_update_held()
	return r


## 키·화면 버튼: 앞 블록 파기. 블록 짓기가 꺼져 있으면 켠다.
func dig_front() -> Dictionary:
	if not block_mode:
		enter_block_mode()
	var t = front_dig_target()
	if t == null:
		message = "앞에 팔 블록이 없어요."
		Audio.play_sfx("wrong")
		build_state_changed.emit()
		return {"ok": false, "reason": "empty"}
	var keep := tool
	tool = "dig"
	var r := act_block(t)
	tool = keep
	_update_held()
	return r


## 가방 블록 줄에서 다음(step=1)·이전(step=−1) 블록을 든다.
func cycle_block(step: int) -> void:
	if not block_mode:
		enter_block_mode()
	var ids := bag_ids()
	if ids.is_empty():
		message = "가방에 블록이 없어요."
		build_state_changed.emit()
		return
	var i := ids.find(block_id)
	i = 0 if i < 0 else posmod(i + step, ids.size())
	choose_block(String(ids[i]))
	_update_held()


## 설정의 키(X2). 처리했으면 true. 같은 일을 하는 화면 버튼이 늘 함께 있다.
func handle_key(event: InputEvent) -> bool:
	if photo_busy:
		return false
	if event.is_action_pressed("key_block_mode"):
		if block_mode:
			exit_block_mode()
		else:
			enter_block_mode()
		return true
	if event.is_action_pressed("key_place"):
		place_front()
		return true
	if event.is_action_pressed("key_dig"):
		dig_front()
		return true
	if event.is_action_pressed("key_next_block"):
		cycle_block(1)
		return true
	if event.is_action_pressed("key_prev_block"):
		cycle_block(-1)
		return true
	if event.is_action_pressed("key_undo"):
		# 되돌리기 버튼이 보이는 때만(블록 짓기·집 꾸미기)
		if build_mode:
			undo_pressed()
		elif block_mode:
			undo_block()
		return true
	if build_mode:
		return false   # 집 꾸미기 중에는 멀리 보기·날기 버튼이 없으니 키도 쓰지 않는다(X2 리뷰)
	if event.is_action_pressed("key_far_view"):
		toggle_far_view()
		return true
	if event.is_action_pressed("key_fly"):
		if player.is_flying() or can_fly():
			toggle_fly()
		elif session.read_only:
			message = LandSession.reason_text("read_only")
			build_state_changed.emit()
		else:
			message = "날기 시간이 없어요. 블록 가게에서 날기 시간을 살 수 있어요."
			build_state_changed.emit()
		return true
	return false


## 블록 짓기 중 앞 칸 표시와 손에 든 블록(매 프레임, 가벼운 칸 읽기 몇 번)
func _update_front_ghost() -> void:
	if not block_mode or player == null or photo_busy:
		_front_ghost.visible = false
		return
	var t = front_place_target() if tool != "dig" else front_dig_target()
	if t == null:
		_front_ghost.visible = false
		return
	_front_ghost.position = Vector3(t as Vector3i) + Vector3(0.5, 0.5, 0.5)
	_front_ghost.visible = true


func _update_held() -> void:
	var want := block_id if block_mode and tool != "dig" and session.build.count(block_id) > 0 else ""
	if want == _held_id and (want == "" or (_held != null and is_instance_valid(_held))):
		return
	if _held != null and is_instance_valid(_held):
		_held.queue_free()
	_held = null
	_held_id = want
	if want == "" or player == null:
		return
	var av := player.avatar_node()
	var arm: Node3D = av.get_node_or_null("Body/ArmR") as Node3D if av != null else null
	if arm == null:
		return
	var types := session.land.types
	var col: Color = types.color[types.num_of(want)]
	_held = BlockKit.box(Vector3(0.2, 0.2, 0.2), col, Vector3(0.03, -0.5, 0.1))
	_held.name = "HeldBlock"
	arm.add_child(_held)


func held_block_id() -> String:
	return _held_id


# ---- 멀리 보기·처음 자리로·점프·날기

func toggle_far_view() -> void:
	teleport_pick = not teleport_pick
	if teleport_pick and block_mode:
		exit_block_mode()
	rig.set_far_view(teleport_pick)
	player.click_walk = not teleport_pick and not block_mode
	message = "가고 싶은 곳을 누르면 바로 가요." if teleport_pick else ""
	build_state_changed.emit()


## 그 칸 위 설 자리로 바로 간다(멀리 보고 눌러 가기). 갔으면 true.
func teleport_to_cell(c: Vector3i) -> bool:
	var y := session.land.top_y(c.x, c.z)
	var to := Vector3(c.x + 0.5, y, c.z + 0.5)
	player.teleport_local(to)
	Audio.play_sfx("open")
	return true


## 마을로 나가기(X1: 문까지 걸어가지 않아도, 짓기·꾸미기 중에도 패널 버튼으로 바로)
func go_town() -> void:
	if block_mode:
		exit_block_mode()
	if build_mode:
		exit_build()
	EventBus.region_travel_requested.emit("town", "home")


func go_home_spot() -> void:
	player.teleport_local(_local3(SPAWN_LOCAL))
	message = "처음 자리로 왔어요."
	build_state_changed.emit()


func jump_pressed() -> void:
	player.jump()


# ---- W6 사진 찍기: 화면 글자(패널·HUD·알림)와 3D 이름표를 잠깐 숨기고 찍어 작품 보관함 '사진'에 둔다.
## 숨긴 것은 _photo_hidden에 두고, 찍기 도중 지역을 떠나 이 노드가 없어져도 _exit_tree에서 되돌린다(W6 리뷰).

var _photo_hidden: Array = []

func take_photo() -> void:
	if photo_busy:
		return
	var why := Studio.photo_block_reason()
	if why != "":
		message = why
		build_state_changed.emit()
		return
	photo_busy = true
	_photo_hidden = _hide_for_photo()
	var img: Image = null
	if DisplayServer.get_name() != "headless":   # 그림을 그리지 않는 시험 실행에서는 찍을 화면이 없다
		# 숨긴 뒤 한 장을 다 그릴 때까지 두 프레임 기다린다(창이 내려가 그리지 않아도 멈추지 않게 프레임 수로)
		for i in 2:
			await get_tree().process_frame
			if not is_inside_tree():
				return   # _exit_tree가 이미 되돌렸다
		img = get_viewport().get_texture().get_image()
	_show_after_photo()
	if not is_inside_tree():
		return
	var r := Studio.save_photo(img)
	message = String(r["text"])
	if r["ok"]:
		Audio.play_sfx("pop")
	build_state_changed.emit()


func _exit_tree() -> void:
	_show_after_photo()


## 보이는 화면 층(CanvasLayer), 이 지역의 3D 글자(문 이름표·별명), 고르기 표시를 숨기고 숨긴 것을 돌려준다.
func _hide_for_photo() -> Array:
	var out: Array = []
	for n in get_tree().root.find_children("*", "CanvasLayer", true, false):
		var cl := n as CanvasLayer
		if cl.visible:
			cl.visible = false
			out.append(cl)
	for n in find_children("*", "Label3D", true, false):
		var l := n as Label3D
		if l.visible:
			l.visible = false
			out.append(l)
	for m in [_ghost, _sel, _block_ghost, _front_ghost]:
		if m != null and m.visible:
			m.visible = false
			out.append(m)
	return out


func _show_after_photo() -> void:
	for n in _photo_hidden:
		if is_instance_valid(n):
			n.visible = true
	_photo_hidden = []
	photo_busy = false


func can_fly() -> bool:
	return session.build.fly_left() > 0.0 and not session.read_only


func toggle_fly() -> void:
	if player.is_flying():
		player.set_flying(false)
		message = "날기를 멈췄어요."
	elif can_fly():
		player.set_flying(true)
		message = "날고 있어요. 위로·아래로 버튼으로 높이를 바꿔요."
	build_state_changed.emit()


# ---- 순간이동 문

func _rebuild_portals() -> void:
	for ch in _portal_root.get_children():
		ch.queue_free()
	for p in session.portal_targets():
		var spot := LandPortalSpot.new()
		spot.cell = p
		spot.region = self
		spot.position = Vector3(p.x + 0.5, p.y + 1.0, p.z + 0.5)
		_portal_root.add_child(spot)


## 다른 순간이동 문으로 간다.
func teleport_to_portal(p: Vector3i) -> void:
	player.teleport_local(Vector3(p.x + 0.5, p.y + 1.0, p.z + 0.5))
	Audio.play_sfx("open")
	message = "순간이동 했어요."
	build_state_changed.emit()


func _on_land_changed() -> void:
	_rebuild_portals()
	Game.mark_dirty()


## 이 땅을 연 기록이 아직 지금 기록인가(제목 화면으로 가서 다른 프로필을 열었으면 false).
func land_live() -> bool:
	if session == null:
		return false
	if _tmp_state != null:
		return true
	return _land_owner != null and _land_owner.get_ref() == Game.state


func _flush_land() -> void:
	if land_live() and Game.has_profile():
		session.build.set_last_pos(player.cell() if player else Vector3i.ZERO)
		var r := session.save()
		if not (r.get("errors", []) as Array).is_empty():
			# 바뀐 기둥은 그대로 남아 다음 저장에서 다시 쓴다. 아이에게 알린다(W3 리뷰).
			message = "내 땅 일부를 저장하지 못했어요. 잠시 뒤 다시 저장해요."
			EventBus.toast.emit(message, "warn")
			build_state_changed.emit()


func _physics_process(delta: float) -> void:
	if not land_live():
		return
	if not _input_on:
		return
	if session.tick(delta) > 0:
		_unstick_player()
		message = "묘목이 나무로 자랐어요!"
		build_state_changed.emit()
	if player.is_flying():
		if not session.use_fly(delta):
			player.set_flying(false)
			message = "날기 시간이 다 됐어요."
			build_state_changed.emit()
	if session.save_due() and Game.has_profile():
		Game.save_now()   # EventBus.saving → 땅 파일도 함께
	view.focus(player.position)
	_update_front_ghost()
	_update_held()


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
	_update_blockers(cells, items)
	_unstick_player()
	_rebuild_displays()
	_update_selection()
	build_state_changed.emit()


## 가구가 차지한 땅 칸: 단단한 가구는 두 칸 높이로 막고, 모든 가구·바닥 물건 아래 바닥은 팔 수 없게.
func _update_blockers(cells: Dictionary, items: Dictionary) -> void:
	if session == null:
		return
	session.land.blockers.clear()
	session.land.no_dig.clear()
	session.land.no_place.clear()
	for k in cells.keys():
		var pk := HomeRules.parse_key(String(k))
		var ent: Dictionary = cells[k]
		var sp := HomeRules.spec(items.get(String(ent.get("item", "")), {}))
		if pk.is_empty() or sp.is_empty():
			continue
		for c in HomeRules.footprint(sp, pk["x"], pk["z"], int(ent.get("rot", 0))):
			var lc := LandSession.plot_cell(c.x, c.y)
			session.land.no_dig[Vector3i(lc.x, -1, lc.y)] = true
			if sp["layer"] == "o" and sp["solid"]:
				session.land.blockers[Vector3i(lc.x, 0, lc.y)] = true
				session.land.blockers[Vector3i(lc.x, 1, lc.y)] = true
			elif sp["layer"] == "o":
				session.land.no_place[Vector3i(lc.x, 0, lc.y)] = true   # 깔개 등: 밟을 수 있지만 블록은 못 놓음


## 가구를 놓을 칸이 블록 땅에서 비어 있는지(블록이 있거나 바닥을 팠으면 안 됨). 까닭 글 또는 "".
func land_check_furniture(item_id: String, x: int, z: int, rot: int) -> String:
	var sp := HomeRules.spec(Content.item(item_id))
	if sp.is_empty():
		return ""
	var t := session.land.types
	for c in HomeRules.footprint(sp, x, z, rot):
		var lc := LandSession.plot_cell(c.x, c.y)
		var floor := session.land.get_block(Vector3i(lc.x, -1, lc.y))
		if floor == 0 or t.solid[floor] == 0:
			return "바닥 블록이 없는 칸이에요."
		if sp["layer"] == "o" and (session.land.get_block(Vector3i(lc.x, 0, lc.y)) != 0 or session.land.get_block(Vector3i(lc.x, 1, lc.y)) != 0):
			return "블록이 있는 칸이에요. 블록을 먼저 치워 주세요."
	return ""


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
	if block_mode:
		exit_block_mode()
	if teleport_pick:
		toggle_far_view()
	build_mode = true
	place_item = ""
	moving_key = ""
	selected_key = ""
	message = "놓을 물건을 고르거나, 놓인 물건을 클릭해 보세요."
	player.move_locked = true
	player.set_input_enabled(_input_on)   # 걷던 길을 멈춘다
	player.move_locked = true
	player.click_walk = false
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
	player.click_walk = not block_mode and not teleport_pick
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
		# 돌린 모양이 블록 땅 칸과 겹치지 않는지 먼저 본다(W3 리뷰)
		var e := Studio.entry_at(selected_key)
		var pk := HomeRules.parse_key(selected_key)
		var land_why := ""
		if not e.is_empty() and not pk.is_empty():
			land_why = land_check_furniture(String(e.get("item", "")), int(pk["x"]), int(pk["z"]), posmod(int(e.get("rot", 0)) + 1, 4))
		if land_why != "":
			message = land_why
		else:
			var why := Studio.rotate(selected_key)
			message = "돌렸어요." if why == "" else HomeRules.reason_text(why)
	build_state_changed.emit()


func undo_pressed() -> void:
	# 되돌아갈 배치의 가구가 그 사이 놓인 블록과 겹치면 되돌리지 않는다(W3 리뷰)
	var prev := Studio.peek_undo()
	for k in prev.keys():
		var e = prev[k]
		var pk := HomeRules.parse_key(String(k))
		if typeof(e) != TYPE_DICTIONARY or pk.is_empty():
			continue
		var land_why := land_check_furniture(String(e.get("item", "")), int(pk["x"]), int(pk["z"]), int(e.get("rot", 0)))
		if land_why != "":
			message = "되돌릴 수 없어요. " + land_why
			build_state_changed.emit()
			return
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
		var land_why := land_check_furniture(place_item, a.x, a.y, place_rot)
		if land_why != "":
			message = land_why
			Audio.play_sfx("wrong")
			_update_ghost()
			build_state_changed.emit()
			return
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
	if not _input_on or rig == null or rig.camera == null:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if handle_key(event):
			get_viewport().set_input_as_handled()
		return
	if teleport_pick:
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			var r := ray_at(event.position)
			if r["hit"]:
				teleport_to_cell(r["cell"])
				toggle_far_view()
				message = "왔어요!"
				build_state_changed.emit()
			get_viewport().set_input_as_handled()
		return
	if block_mode:
		if event is InputEventMouseMotion:
			_update_block_ghost(block_target(ray_at(event.position)))
		elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
			var tg = block_target(ray_at(event.position))
			if event.pressed:
				_press_target = tg
			else:
				if tg != null and _press_target != null and tg != _press_target and tool == "place":
					if box_in_reach(_press_target, tg):
						fill_blocks(_press_target, tg)
					else:
						_too_far()
				elif tg != null and tg == _press_target:
					if in_reach(tg):
						act_block(tg)
					else:
						_too_far()
				_press_target = null
				_update_block_ghost(block_target(ray_at(event.position)))
			get_viewport().set_input_as_handled()
		return
	if not build_mode:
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
