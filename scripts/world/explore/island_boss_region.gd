class_name IslandBossRegion
extends RegionBase
## 3D 보스 마당(W5, docs/world3d/03 §10). 섬 동쪽 끝 문이나 모험 지도의 보스 버튼으로 온다.
## 옆 시점 보스 방(BossRegion)과 같은 규칙: 피하기 구간(학년군별 6·7·8초) → 보스가 지쳐 내려앉음 → 특별 문제 카드(BossCard)
## → 다시 피하기 … 안개 게이지를 다 걷으면 보스가 친구가 된다(BossRules·Adventure.start_boss·boss_answer 그대로).
##  - 마당은 둥근 블록 땅(BossYardMap), 안개 공은 땅 위로 옮긴 BossYardArena(굴러오는 공은 뛰어넘거나 비키고, 그림자는 비킨다).
##  - 안개 공에 맞으면 하트 1개. 하트가 다 떨어지면 피하기 구간만 처음부터, 걷힌 칸은 그대로. 도움 모드는 피하기 없이 문제만.
##  - 기록·보상은 옆 시점 보스 스테이지와 같은 칸(w1_boss 등): 처음이면 도감 카드·모험 도구, 그리고 W5 모양 블록 묶음(IslandRewards.on_boss).
## 진행은 물리 걸음(1/60초) 단위라 같은 입력이면 같은 결과다(시험은 step_arena로 직접 진행).

const ORIGIN := Vector3(3000, 0, 3600)
const LAND_STEPS := 45
const BETWEEN_STEPS := 20
const YARD_ZOOM := 18.0
const BOSS_HOVER := 2.2

var def: Dictionary = {}      # 섬 정의(boss_yard·boss_blocks·world)
var land: LandData
var view: LandView
var player: LandPlayer
var rig: CameraRig
var arena: BossYardArena
var boss_node: AdvBoss
var boss_hud: BossHud
var card: BossCard
var win_panel: BossWinPanel
var dodge_left := 0
var land_left := 0
var message := ""
var last_blocks: Array = []   # 마지막으로 이겼을 때 연 모양 블록 이름
var ui: CanvasLayer
var _msg: Label
var _msg_left := 0.0
var _input_on := true
var _balls: Array = []
var _shadows: Array = []
var _focus: Node3D
var see: SeeThrough          # X6: 가린 벽 반투명·흐린 윤곽
## X8: 블록 친구 방패(피하기 구간마다 안개 공 한 번)
var shield_left := 0
const FOCUS_TOWARD_BOSS := 0.5


## 섬 id → 보스 마당 지역 id
static func region_for(island_id: String) -> String:
	return island_id + "_boss"


func _init(island: Dictionary = {}) -> void:
	def = island
	region_id = region_for(String(island.get("id", "island")))
	name = "IslandBossRegion_" + region_id


func stage_id() -> String:
	return String(Content.adv_world(String(def.get("world", ""))).get("boss_stage", ""))


func boss_kind() -> String:
	return String(Content.adv_stage(stage_id()).get("boss_enemy", "mungesem"))


func _band() -> int:
	return Game.band() if Game.has_profile() else 1


func _ready() -> void:
	position = ORIGIN
	land = BossYardMap.build(def.get("boss_yard", {}), Content.block_types())
	view = LandView.new()
	view.name = "YardView"
	view.setup(land, 1)
	add_child(view)
	add_child(MeshKit.sea_plane(Vector3(BossYardMap.CENTER.x, -3.0, BossYardMap.CENTER.y)))   # Q6
	var sun := DirectionalLight3D.new()
	sun.name = "YardSun"
	sun.rotation_degrees = Vector3(-55, -30, 0)
	sun.light_energy = 0.8
	add_child(sun)
	var fog := MeshInstance3D.new()
	fog.name = "YardFog"
	var pm := PlaneMesh.new()
	pm.size = Vector2(400, 400)
	fog.mesh = pm
	var fm := StandardMaterial3D.new()
	fm.albedo_color = Color(String((def.get("boss_yard", {}) as Dictionary).get("sky", "#e9ecf8")))
	fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fog.material_override = fm
	fog.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	fog.position = Vector3(BossYardMap.CENTER.x, 0.6, BossYardMap.CENTER.y)
	add_child(fog)
	var look := String(Adventure.boss_info(boss_kind()).get("look", "mungesem"))
	var bxz := BossYardMap.boss_xz()
	arena = BossYardArena.new(_band(), float(BossYardMap.WALK_Y), BossYardMap.center_xz(), float(BossYardMap.R) + 0.4, bxz, look)
	var holder := Node3D.new()
	holder.name = "BossSpot"
	holder.position = Vector3(bxz.x, BossYardMap.WALK_Y, bxz.y)
	add_child(holder)
	boss_node = AdvBoss.new().setup(Vector2.ZERO, look)
	boss_node.hover = BOSS_HOVER   # 위에서 비스듬히 보므로 옆 시점(4.6)보다 낮게 떠야 화면 위 게이지에 가리지 않는다
	holder.add_child(boss_node)
	var ball_mat := StandardMaterial3D.new()
	ball_mat.albedo_color = Color("#b8b2d6")
	ball_mat.emission_enabled = true
	ball_mat.emission = Color("#8d86ad")
	ball_mat.emission_energy_multiplier = 0.25
	ball_mat.roughness = 1.0
	var shadow_mat := StandardMaterial3D.new()
	shadow_mat.albedo_color = Color(0.25, 0.22, 0.35, 0.45)
	shadow_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	shadow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for i in BossYardArena.MAX_BALLS:
		var b := MeshKit.sphere(0.5, Color("#b8b2d6"), Vector3.ZERO, 0.0, 12)
		b.name = "FogBall%d" % i
		b.material_override = ball_mat
		b.visible = false
		add_child(b)
		_balls.append(b)
		var sh := MeshKit.cylinder(0.5, 0.04, Color.BLACK, Vector3.ZERO, -1.0, 16)
		sh.name = "FogShadow%d" % i
		sh.material_override = shadow_mat
		sh.visible = false
		add_child(sh)
		_shadows.append(sh)
	player = LandPlayer.new()
	player.land = land
	player.bounds_center = ORIGIN
	player.bounds_radius = 1.0e9
	player.position = BossYardMap.spawn()
	add_child(player)
	_focus = Node3D.new()
	_focus.name = "YardFocus"
	add_child(_focus)
	_update_focus()
	rig = CameraRig.new()
	rig.allow_modes = true
	add_child(rig)
	_apply_camera()
	rig.zoom = YARD_ZOOM   # 보스와 주인공이 함께 보이게 조금 멀리
	player.rig = rig
	view.focus(player.position)
	view.rebuild_now()
	see = SeeThrough.new().setup(view, player, rig)
	add_child(see)
	_build_ui()
	EventBus.settings_changed.connect(func(): if rig: _apply_camera())


## 위에서 보기는 주인공과 보스 사이를 본다(보스가 화면 위 게이지에 가리지 않게). 뒤에서·내 눈으로는 주인공을 따라간다.
## 내 눈으로 보기는 바로 위에서 떨어지는 공·그림자가 보이지 않아 마당에서는 뒤에서 보기로 바꾼다(W5 리뷰).
func _apply_camera() -> void:
	var mode := Settings.camera_mode
	if mode == "first":
		mode = "third"
	rig.set_mode(mode)
	rig.target = _focus if rig.current_mode() == "iso" else player


func spawn_point(_gate: String = "") -> Vector3:
	return ORIGIN + BossYardMap.spawn()


func get_player() -> PlayerController:
	return player


func get_rig() -> CameraRig:
	return rig


func set_input_enabled(on: bool) -> void:
	_input_on = on
	super.set_input_enabled(on)
	if ui:
		ui.visible = on


func assist() -> bool:
	return Adventure.assist_on()


func on_enter(gate: String = "") -> void:
	super.on_enter(gate)
	_toast_inset(250.0)   # 오른쪽 위 버튼 판(너비 234 + 여백)을 피해 알림을 띄운다(W6)
	player.motor.jump_v = IslandRegion.BOOTS_JUMP_V if Adventure.has_boots() else VoxelMotor.JUMP_V
	ui.visible = true
	start_fight()


func on_exit() -> void:
	_toast_inset(0.0)
	if card:
		card.close()
	card = null
	if win_panel:
		win_panel.close()
	win_panel = null
	Adventure.end_stage()
	super.on_exit()
	ui.visible = false


## 싸움을 처음부터(들어올 때, "한 번 더")
func start_fight() -> void:
	Adventure.start_boss({"id": stage_id(), "world": String(def.get("world", "")), "band": _band(),
		"boss_enemy": boss_kind(), "topics": Content.adv_stage(stage_id()).get("topics", []), "spawn": Vector2.ZERO}, assist())
	boss_node.set_clear_ratio(0.0)
	player.teleport_local(BossYardMap.spawn())
	if phase() == BossRules.DODGE:
		_start_dodge()
	else:
		_start_landing(BETWEEN_STEPS)
		say(_title_text(), 4.0)
	_refresh_hud()


func _start_dodge() -> void:
	arena.reset()
	shield_left = FriendHelp.SHIELDS_PER_DODGE if FriendHelp.on("shield") and player.friend_node() != null else 0
	dodge_left = BossRules.dodge_steps(_band())
	land_left = 0
	boss_node.rise()
	say("안개 공이 와요! 굴러오면 뛰거나 비키고, 그림자는 비켜요", 4.0)
	_sync_balls()


func _start_landing(steps: int = LAND_STEPS) -> void:
	arena.clear_balls()
	_sync_balls()
	land_left = steps
	boss_node.land()
	if not assist():
		say(Josa.i(Adventure.boss_name()) + " 지쳐서 내려앉았어요!", 3.0)


func phase() -> String:
	return String(Adventure.boss.get("phase", "")) if Adventure.has_boss() else ""


func _physics_process(_delta: float) -> void:
	if player == null or not _input_on or card != null or win_panel != null or not is_current():
		return
	step_arena()


func is_current() -> bool:
	var host := get_parent() as RegionHost
	return host == null or host.current == self


## 한 걸음(1/60초). 피하기 구간이면 안개 공을 움직이고, 문제 차례면 내려앉은 뒤 카드를 띄운다.
func step_arena() -> void:
	if not Adventure.has_boss() or card != null or win_panel != null:
		return
	match phase():
		BossRules.DODGE:
			var ev := arena.step(player.position)
			if "hit" in ev:
				on_hit()
			elif "throw_roll" in ev or "throw_drop" in ev:
				Audio.play_sfx("pop")
			if phase() == BossRules.DODGE and arena.frame > 0:
				dodge_left -= 1
				if dodge_left <= 0:
					Adventure.boss_dodge_done()
					_start_landing()
			_sync_balls()
		BossRules.QUESTION:
			if land_left > 0:
				land_left -= 1
			if land_left <= 0:
				open_card()
	_refresh_hud()


## 안개 공에 맞았을 때. X8: 블록 친구 방패가 남아 있으면 한 번 막아 준다(하트가 줄지 않음).
## 돌려주는 값: "shield" 또는 "hurt"
func on_hit() -> String:
	if shield_left > 0 and FriendHelp.on("shield") and player.friend_node() != null:
		shield_left -= 1
		Audio.play_sfx("pop")
		say("친구가 막아 줬어요!", 2.0)
		var parent := player.get_parent() as Node3D
		var fwd := player.position + player.transform.basis.z * 0.7
		player.friend_dash(parent.to_global(fwd) if parent else fwd)
		return "shield"
	var h := Adventure.run.hurt("boss_puff")
	Audio.play_sfx("wrong")
	if bool(h["restart"]):
		Adventure.boss_hearts_out()
		player.teleport_local(BossYardMap.spawn())
		_start_dodge()
		say("하트가 다 떨어졌어요. 걷힌 안개는 그대로! 피하기만 다시 해요", 4.0)
	else:
		say("아야! 안개 공에 맞았어요", 2.0)
	return "hurt"


## 시험용: 걸음을 직접 진행한다(manual(true)로 물리 걸음을 끈 뒤). 한 번 = 1/60초.
func manual(on: bool) -> void:
	set_physics_process(not on)
	player.set_physics_process(not on)


func step_once(wish: Vector3 = Vector3.ZERO, jump: bool = false) -> void:
	player.motor.tick(wish, jump, VoxelMotor.DT)
	player.position = player.motor.pos
	player._last_set = player.position
	_update_focus()
	step_arena()


func _toast_inset(px: float) -> void:
	var m := _main()
	if m != null and m.get("toasts") is ToastLayer:
		(m.get("toasts") as ToastLayer).set_right_inset(px)


func _main() -> Node:
	var n := get_parent()
	while n != null and not n.has_method("open_modal"):
		n = n.get_parent()
	return n


## 특별 문제 카드: 세상이 멈추고 뜬다
func open_card() -> BossCard:
	if card != null or phase() != BossRules.QUESTION:
		return card
	set_input_enabled(false)
	card = BossCard.new()
	card.resolved.connect(_on_card_resolved)
	card.closed.connect(func():
		card = null
		if _main() == null and is_current():
			set_input_enabled(true))
	var mn := _main()
	if mn:
		mn.open_modal(card)
	else:
		ui.add_child(card)
	return card


func _on_card_resolved(_outcome: String) -> void:
	var b: Dictionary = Adventure.boss
	boss_node.set_clear_ratio(float(b.get("cleared", 0)) / maxf(1.0, float(b.get("total", 1))))
	_refresh_hud()
	if BossRules.is_won(b):
		_win.call_deferred()
		return
	if phase() == BossRules.DODGE:
		_start_dodge()
	else:
		_start_landing(BETWEEN_STEPS)


func _win() -> void:
	boss_node.befriend()
	say(Josa.i(Adventure.boss_name()) + " 웃었어요!", 0.0)
	set_input_enabled(false)
	var b: Dictionary = Adventure.boss
	var sm := {"total": int(b["total"]), "right": int(b["right"]), "helped": int(b["helped"]), "back": "섬으로"}
	var rw: Dictionary = Adventure.last_boss_reward.duplicate()
	last_blocks = []
	if Game.has_profile() and not Game.read_only:
		var got := IslandRewards.on_boss(def, Game.state.explore3d, Game.state.build)
		for g in got:
			if int(g["give"]) > 0:   # 가방이 꽉 차서 못 넣은 것은 "가방에" 줄에 쓰지 않는다(W5 리뷰)
				last_blocks.append(String(Content.block_types().def(String(g["opened"])).get("name", g["opened"])))
		if not got.is_empty():
			Game.mark_dirty()
			Game.save_now()
	if not rw.is_empty() or not last_blocks.is_empty():
		rw["blocks"] = last_blocks
		sm["reward"] = rw
	win_panel = BossWinPanel.new(sm)
	win_panel.chose.connect(_on_win_chose)
	win_panel.closed.connect(func(): win_panel = null)
	var mn := _main()
	if mn:
		mn.open_modal(win_panel)
	else:
		ui.add_child(win_panel)


func _on_win_chose(action: String) -> void:
	if action == "again":
		start_fight()
		if _main() == null:
			set_input_enabled(true)
	else:
		go_island()


func go_island() -> bool:
	var host := get_parent() as RegionHost
	return host != null and host.switch_to(String(def.get("id", "")), IslandRegion.FROM_BOSS)


func go_map() -> bool:
	var host := get_parent() as RegionHost
	return host != null and host.switch_to(AdventureMapRegion.ID, "from_island")


# ------------------------------------------------------------------ 화면

func _update_focus() -> void:
	if _focus == null or player == null:
		return
	var b := BossYardMap.boss_xz()
	_focus.position = player.position.lerp(Vector3(b.x, BossYardMap.WALK_Y, b.y), FOCUS_TOWARD_BOSS)


func _process(delta: float) -> void:
	_update_focus()
	if _msg_left > 0.0:
		_msg_left -= delta
		if _msg_left <= 0.0:
			_msg.text = ""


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
	boss_hud = BossHud.new()
	boss_hud.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	boss_hud.position = Vector2(-260, 14)
	boss_hud.custom_minimum_size = Vector2(520, 0)
	root.add_child(boss_hud)
	_msg = Label.new()
	_msg.name = "YardMessage"
	_msg.add_theme_font_size_override("font_size", 26)
	_msg.add_theme_color_override("font_color", Color("#2b2b3a"))
	_msg.add_theme_color_override("font_outline_color", Color.WHITE)
	_msg.add_theme_constant_override("outline_size", 8)
	_msg.anchor_left = 0.5
	_msg.anchor_right = 0.5
	_msg.anchor_top = 1.0
	_msg.anchor_bottom = 1.0
	_msg.offset_left = -520
	_msg.offset_right = 520
	_msg.offset_top = -150
	_msg.offset_bottom = -96
	_msg.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_msg.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	root.add_child(_msg)
	var side := UiTheme.panel(12)
	side.name = "YardButtons"
	side.anchor_left = 1.0
	side.anchor_right = 1.0
	side.offset_left = -250
	side.offset_right = -16
	side.offset_top = 16
	root.add_child(side)
	var v := UiTheme.vbox(8)
	side.add_child(v)
	v.add_child(_btn("점프", func(): player.jump()))
	v.add_child(_btn("섬으로", go_island))
	v.add_child(_btn("모험 지도로", go_map))
	var cam := UiTheme.panel(10)
	cam.name = "YardCamera"
	cam.anchor_top = 0.5
	cam.anchor_bottom = 0.5
	cam.offset_left = 16
	cam.offset_top = -120
	root.add_child(cam)
	var cv := UiTheme.vbox(6)
	cam.add_child(cv)
	# Q6: 마을 HUD와 같은 카메라 그림을 단추에
	for c in [["rotate_left", "왼쪽 회전", func(): rig.rotate_by(-45.0)], ["rotate_right", "오른쪽 회전", func(): rig.rotate_by(45.0)],
			["zoom_in", "크게", func(): rig.zoom_by(-4.0)], ["zoom_out", "작게", func(): rig.zoom_by(4.0)]]:
		var cb := _btn(String(c[1]), c[2])
		cb.name = "Cam_" + String(c[0])
		UiTheme.set_icon(cb, String(c[0]))
		cv.add_child(cb)


func _btn(text: String, cb: Callable) -> Button:
	var b := UiTheme.ghost_button(text, cb, -2)
	b.custom_minimum_size = Vector2(200, 52)
	b.focus_mode = Control.FOCUS_NONE   # X2: 점프 키(스페이스 바)가 눌렀던 버튼까지 누르지 않게
	return b


func say(text: String, secs: float = 3.0) -> void:
	message = text
	if _msg:
		_msg.text = text
	_msg_left = secs


func message_text() -> String:
	return _msg.text if _msg else ""


func _refresh_hud() -> void:
	if boss_hud == null or not Adventure.has_boss():
		return
	var b: Dictionary = Adventure.boss
	boss_hud.set_gauge(int(b["cleared"]), int(b["total"]))
	boss_hud.set_hearts(Adventure.run.hearts, AdventureRun.MAX_HEARTS)
	match phase():
		BossRules.DODGE:
			boss_hud.set_phase("안개 공을 피해요")
		BossRules.QUESTION:
			boss_hud.set_phase("특별 문제 차례")
		BossRules.WON:
			boss_hud.set_phase("친구가 됐어요")


func _sync_balls() -> void:
	var balls: Array = arena.balls if arena else []
	var si := 0
	for i in _balls.size():
		var mi: MeshInstance3D = _balls[i]
		if i < balls.size():
			var b: Dictionary = balls[i]
			mi.visible = true
			mi.position = b["p"]
			mi.scale = Vector3.ONE * (float(b["r"]) / 0.5)
			if String(b["kind"]) == "drop" and si < _shadows.size():
				var sh: MeshInstance3D = _shadows[si]
				sh.visible = true
				var bp: Vector3 = b["p"]
				sh.position = Vector3(bp.x, arena.floor_y + 0.03, bp.z)
				si += 1
		else:
			mi.visible = false
	for j in range(si, _shadows.size()):
		(_shadows[j] as MeshInstance3D).visible = false


func ball_nodes_visible() -> int:
	var n := 0
	for b in _balls:
		if (b as Node3D).visible:
			n += 1
	return n


func _title_text() -> String:
	return String(Content.adv_stage(stage_id()).get("title", "보스 마당")) + (" · 도움 모드" if assist() else "")
