class_name MakerPlay
extends Node3D
## 공방 섬 놀이 판(M3, docs/maker/PLAN_MAKER.md §5.3·§7). 만드는 판(MakerRegion)의 땅·그림을 그대로 쓰고
## 캐릭터·흐림이·등불·상자·도착을 붙인다. 섬 탐험(IslandRegion)은 고치지 않고 부품(LandPlayer·IslandEnemy·EncounterCard)만 쓴다.
## - 흐림이 문제는 노는 아이의 학년군과 섬 과목의 주제로 나온다(옆 시점과 같은 만남 규칙·적응형 난이도).
##   판 id가 콘텐츠 스테이지가 아니라서 모험 기록·별·코인은 남지 않는다(문제 푼 기록은 학습 기록에 남음).
## - 등불은 다시 시작 자리(닿으면 켜짐), 안개 바다에 빠지면 마지막 등불(없으면 시작)로.
## - 큰 흐림이는 문제를 맞히면 비켜선다. 도착 깃발에 닿으면 끝(finished).
## mode: "test"(해 보기) · "clear"(완성하기: 시작에서 도착까지) · "play"(완성 섬 놀기)

signal finished(result: Dictionary)
signal quit_requested

const RUN_ID := "maker_play"
const TOUCH := 1.1
const LAMP_ON := Color("#ffd54f")

var region: MakerRegion
var map: MakerMap
var mode := "test"
var player: LandPlayer
var rig: CameraRig
var enemies := {}            # id -> IslandEnemy
var gates := {}              # id -> 거리(큰 흐림이)
var lamps: Array = []        # [{"at": Vector3, "lit": bool, "node": Node3D}]
var chests: Array = []       # [{"at": Vector3, "open": bool, "node": Node3D}]
var goal := Vector3.INF
var respawn := Vector3.ZERO
var encounter: EncounterCard
var done := false
var falls := 0
var _input_on := true
var _ui: CanvasLayer
var _msg: Label
var _info: Label
var _msg_left := 0.0


## 섬 과목의 주제(학년군별). 수학·디지털·과학은 그 섬 세 스테이지 주제, 섞기는 셋 모두.
static func topics_for(subject: int, band: int) -> Array:
	var worlds: Array = {0: ["w1"], 1: ["w2"], 2: ["w3"]}.get(subject, ["w1", "w2", "w3"])
	var out: Array = []
	for w in worlds:
		for s in ["s1", "s2", "s3"]:
			for t in Adventure.topics_for(Content.adv_stage("%s_%s" % [w, s]).get("topics", []), band):
				if not out.has(t):
					out.append(t)
	if out.is_empty():
		out = Adventure.BAND_TOPICS.get(band, Adventure.BAND_TOPICS[1]).duplicate()
	return out


func setup(r: MakerRegion, m: MakerMap, play_mode: String, start_at = null) -> MakerPlay:
	region = r
	map = m
	mode = play_mode
	name = "MakerPlay"
	var s = MakerRules.start_cell(m)
	if start_at != null:
		s = start_at
	if s == null:
		s = Vector3i(m.size / 2, m.to_land(r.types).top_y(m.size / 2, m.size / 2, MakerCatalog.HEIGHT) + 1, m.size / 2)
	respawn = Vector3(s.x + 0.5, s.y, s.z + 0.5)
	return self


func _ready() -> void:
	var land := region.land
	land.blockers.clear()
	MakerReach.add_edge_walls(land, map.size)
	var stage_enemies: Array = []
	for i in map.pieces.size():
		var p: Dictionary = map.pieces[i]
		var k := int(p.get("k", 0))
		var a := MakerRules.v3(p.get("a"))
		var at := Vector3(a.x + 0.5, a.y, a.z + 0.5)
		match k:
			MakerCatalog.P_ENEMY, MakerCatalog.P_GATE:
				var id := "m%d" % i
				var gate := k == MakerCatalog.P_GATE
				var kind_id := String((MakerCatalog.GATE_KINDS if gate else MakerCatalog.ENEMY_KINDS)[MakerCatalog.enemy_look(int(p.get("n", 0)))])
				var def := {"id": id, "at": [a.x, a.y, a.z]} if gate else {"id": id, "a": p["a"], "b": p.get("b", p["a"])}
				var en := IslandEnemy.new().setup(def, 0, Content.adv_enemy(kind_id))
				if gate and MakerCatalog.gate_axis(int(p.get("n", 0))) == 1:
					en.a = Vector3(a.x + 1.0, a.y, a.z + 0.5)   # 동서로 두 칸 틈 가운데
					en.b = en.a
					en.position = en.a
				enemies[id] = en
				add_child(en)
				stage_enemies.append({"id": id, "role": en.role})
				if gate:
					gates[id] = p
					for c in MakerReach.gate_cells(p):
						land.blockers[c] = true
			MakerCatalog.P_LAMP:
				var node := Node3D.new()
				node.name = "PlayLamp_%d" % i
				node.position = at
				var post := Node3D.new()
				post.add_child(MeshKit.cylinder(0.1, 1.8, MakerProps.LAMP_POST, Vector3(0, 0.9, 0), -1.0, 8))
				node.add_child(BlockKit.bake_blocks(post))
				var head := MeshKit.box(Vector3(0.56, 0.56, 0.56), MakerProps.LAMP_OFF, Vector3(0, 2.05, 0))
				head.name = "LampHead"
				node.add_child(head)
				add_child(node)
				lamps.append({"at": at, "lit": false, "node": node, "head": head})
			MakerCatalog.P_CHEST:
				var node := MakerProps.build(p)
				add_child(node)
				chests.append({"at": at, "open": false, "node": node})
			MakerCatalog.P_GOAL, MakerCatalog.P_BOSS_DOOR:
				goal = at
				add_child(MakerProps.build(p))
			MakerCatalog.P_START, MakerCatalog.P_SIGN:
				add_child(MakerProps.build(p))
	var band := Game.band() if Game.has_profile() else 1
	Adventure.start_stage({"id": RUN_ID, "band": band, "topics": topics_for(map.subject, band), "enemies": stage_enemies},
		Adventure.assist_on())
	player = LandPlayer.new()
	player.land = land
	player.bounds_center = region.global_position
	player.bounds_radius = 1.0e9
	player.position = respawn
	add_child(player)
	rig = CameraRig.new()
	rig.target = player
	rig.allow_modes = true
	add_child(rig)
	rig.set_mode(Settings.camera_mode)
	player.rig = rig
	player.add_to_group("player")
	if rig.camera:
		rig.camera.current = true
	region.view.focus(player.position)
	_build_ui()
	say({"test": "해 보기: 섬을 걸어 보세요. 다 보면 '만들기로'를 눌러요.",
		"clear": "완성하기: 시작 자리에서 도착 깃발까지 가 보세요!",
		"play": "도착 깃발까지 가 보세요!"}.get(mode, ""), 5.0)


func _exit_tree() -> void:
	if encounter:
		encounter.close()
	Adventure.end_stage()
	if region and region.land:
		region.land.blockers.clear()


func set_input_enabled(on: bool) -> void:
	_input_on = on
	if player:
		player.set_input_enabled(on)
	if rig:
		rig.input_enabled = on
		if not on:
			rig.release()


func _main() -> Node:
	var n := get_parent()
	while n != null and not n.has_method("open_modal"):
		n = n.get_parent()
	return n


# ================================================================ 매 걸음

func _physics_process(delta: float) -> void:
	if player == null or done or not _input_on or encounter != null:
		return
	var p := player.position
	if not player.motor.in_water and p.y < float(MakerReach.MIN_Y) - 0.05:
		_fell()
		return
	var r := Adventure.run
	for id in enemies:
		var en: IslandEnemy = enemies[id]
		var st: Dictionary = r.enemies.get(id, {}) if r else {}
		var active := not st.is_empty() and EncounterRules.triggers(st)
		en.step(delta, p, active)
		if active and en.touches(p):
			start_encounter(String(id))
			return
	for l in lamps:
		if not l["lit"] and _near(l["at"], p):
			light(l)
	for c in chests:
		if not c["open"] and _near(c["at"], p):
			open_chest(c)
	if goal != Vector3.INF and _near(goal, p):
		finish()
		return
	region.view.focus(p)


func _near(at: Vector3, p: Vector3) -> bool:
	return Vector2(at.x - p.x, at.z - p.z).length() < TOUCH and absf(at.y - p.y) < 1.5


func _process(delta: float) -> void:
	if _msg_left > 0.0:
		_msg_left -= delta
		if _msg_left <= 0.0 and _msg:
			_msg.text = ""


func _fell() -> void:
	falls += 1
	player.teleport_local(respawn)
	say("앗, 안개 바다에 빠졌어요. 마지막 등불에서 다시!" if _any_lit() else "앗, 안개 바다에 빠졌어요. 처음 자리에서 다시!", 3.0)
	Audio.play_sfx("click")


func _any_lit() -> bool:
	for l in lamps:
		if l["lit"]:
			return true
	return false


func light(l: Dictionary) -> void:
	l["lit"] = true
	respawn = l["at"]
	(l["head"] as MeshInstance3D).material_override = MeshKit.mat(LAMP_ON, 0.9)
	say("등불을 켰어요! 빠지면 여기서 다시 시작해요.", 3.0)
	Audio.play_sfx("achievement")
	_refresh_info()


func open_chest(c: Dictionary) -> void:
	c["open"] = true
	(c["node"] as Node3D).visible = false
	say("상자에서 반짝이 별을 찾았어요!", 3.0)
	Audio.play_sfx("coin")
	_refresh_info()


func stars_found() -> int:
	var n := 0
	for c in chests:
		if c["open"]:
			n += 1
	return n


# ================================================================ 흐림이

func start_encounter(id: String) -> EncounterCard:
	if encounter != null or not enemies.has(id) or Adventure.run == null:
		return encounter
	set_input_enabled(false)
	encounter = EncounterCard.new(id, (enemies[id] as IslandEnemy).role)
	encounter.resolved.connect(_on_encounter_resolved)
	encounter.closed.connect(func():
		encounter = null
		if not done:
			set_input_enabled(true))
	var mn := _main()
	if mn:
		mn.open_modal(encounter)
	else:
		_ui.add_child(encounter)
	return encounter


func _on_encounter_resolved(id: String, status: String) -> void:
	var en: IslandEnemy = enemies.get(id)
	if en == null:
		return
	en.look.apply_status(status)
	var r := Adventure.run
	if gates.has(id) and r and not EncounterRules.blocks(r.enemies.get(id, {})):
		open_gate(id)
		say("큰 흐림이가 길을 열어 줬어요!", 3.0)
	elif status == EncounterRules.PASSED:
		say("흐림이가 졸면서 길을 비켜 줬어요.", 3.0)
	_refresh_info()


func open_gate(id: String) -> void:
	if not gates.has(id):
		return
	for c in MakerReach.gate_cells(gates[id]):
		region.land.blockers.erase(c)
	(enemies[id] as IslandEnemy).set_aside(true)


func friends() -> int:
	var r := Adventure.run
	var n := 0
	if r:
		for id in enemies:
			if EncounterRules.is_friend(r.enemies.get(id, {})):
				n += 1
	return n


# ================================================================ 끝

func finish() -> Dictionary:
	if done:
		return {}
	done = true
	set_input_enabled(false)
	var res := {"mode": mode, "stars": stars_found(), "chests": chests.size(), "friends": friends(), "enemies": enemies.size(), "falls": falls}
	Audio.play_sfx("achievement")
	finished.emit(res)
	return res


# ================================================================ 화면

func _build_ui() -> void:
	_ui = CanvasLayer.new()
	_ui.layer = 6
	_ui.name = "MakerPlayUi"
	add_child(_ui)
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = UiTheme.build()
	_ui.add_child(root)
	var top := UiTheme.panel(10)
	top.name = "PlayTop"
	top.position = Vector2(16, 12)
	root.add_child(top)
	var h := UiTheme.hbox(10)
	top.add_child(h)
	var v := UiTheme.vbox(2)
	v.add_child(UiTheme.label(MakerCatalog.title_text(map.title), 2, "ink", "bold"))
	_info = UiTheme.label("", -2, "ink_soft")
	v.add_child(_info)
	h.add_child(v)
	var again := UiTheme.ghost_button("처음부터", func(): restart())
	again.name = "PlayAgain"
	h.add_child(again)
	var back := UiTheme.button("놀이 끝내기" if mode == "play" else "만들기로", func(): quit_requested.emit())
	back.name = "PlayBack"
	h.add_child(back)
	var jump := UiTheme.button("점프", func(): player.jump(), 2)
	jump.name = "PlayJump"
	jump.anchor_left = 1.0
	jump.anchor_right = 1.0
	jump.anchor_top = 1.0
	jump.anchor_bottom = 1.0
	jump.offset_left = -150
	jump.offset_right = -24
	jump.offset_top = -110
	jump.offset_bottom = -30
	root.add_child(jump)
	_msg = Label.new()
	_msg.name = "PlayMessage"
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
	_msg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_msg)
	_refresh_info()


func _refresh_info() -> void:
	if _info == null:
		return
	var lit := 0
	for l in lamps:
		if l["lit"]:
			lit += 1
	var parts: Array = []
	if not enemies.is_empty():
		parts.append("흐림이 친구 %d/%d" % [friends(), enemies.size()])
	if not lamps.is_empty():
		parts.append("등불 %d/%d" % [lit, lamps.size()])
	if not chests.is_empty():
		parts.append("별 %d/%d" % [stars_found(), chests.size()])
	_info.text = " · ".join(PackedStringArray(parts)) if not parts.is_empty() else "도착 깃발을 찾아 가요"


func say(text: String, secs: float = 3.0) -> void:
	if _msg:
		_msg.text = text
	_msg_left = secs


## 처음 자리에서 다시(흐림이·등불·상자도 처음으로)
func restart() -> void:
	region.restart_play()
