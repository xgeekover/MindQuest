class_name IslandRegion
extends RegionBase
## 3D 탐험 섬(W4, docs/world3d/03 §9, OD-W02 B). 모험 지도에서 섬이 있는 세계를 고르면 온다.
## - 지도: IslandMap이 콘텐츠 상자 목록으로 블록 땅을 메모리에 짓는다(저장 안 함, 블록 놓기·부수기 없음, OD-W07 A).
##   섬 밖은 '안개 바다'(처음 땅 위를 덮는 판). 섬 둘레와 켜지 않은 구역 사이는 보이지 않는 벽. 다리에서 떨어지면
##   마지막으로 서 있던 섬 땅으로(하트는 줄지 않음).
## - 구역 = 옆 시점 스테이지(같은 id): 들어가면 그 구역 판(AdventureRun)을 시작하고, 흐림이 문제·빛 조각·큰 흐림이·큰 등불은
##   옆 시점과 같은 규칙(Adventure·EncounterRules·StageScore). 큰 등불을 켜면 기록·별·보상이 옆 시점과 같은 칸에 쌓이고
##   다음 구역 다리가 놓이고 틈의 보이지 않는 벽이 걷힌다. 그래서 옆 시점에서 깬 기록은 그대로 섬의 켠 등불이 된다.
##   끝난 판은 섬을 나갈 때까지 남는다(구역을 오가도 되살아나지 않음). 등불은 그 판에서 큰 흐림이를 지나야 켜진다.
## - 반짝이마다 블록 조각 1개, 조각 3개로 그 섬 묶음(색·빛·자연) 블록 하나가 열리고 가방에 들어감(IslandRewards). 상자는 정해진 블록.
## - 도감 카드: 섬 1은 세 칸 돌기둥 위(구름 장화 세 칸 점프), 섬 2·3은 다섯 칸 기둥 위(W5: 등불 랜턴·덩굴 장갑이 있으면
##   숨은 발판 tool_cells가 생긴다, IslandMap.set_tool_cells).
## - W5: 섬 동쪽 끝 문에서 3D 보스 마당(IslandBossRegion)으로 간다. 보스를 친구로 만들면 모양 블록 묶음이 열린다(옆 시점에서
##   이긴 기록도 섬에 들어올 때 맞춘다).

const ORIGIN := Vector3(3000, 0, 3000)
const BOOTS_JUMP_V := 12.9     # 구름 장화: 세 칸(약 3.3칸) 점프
const SHARD_PICK := 0.85
const LANTERN_TOUCH := 1.3
const CHEST_TOUCH := 1.3
const CARD_TOUCH := 1.0
const DOOR_NEAR := 2.2
const FOG_COLOR := Color("#e9ecf8")
const LANTERN_ON := Color("#ffd75a")
const LANTERN_OFF := Color("#b8b4c8")
const CHEST_WOOD := Color("#b07a45")
const CHEST_BAND := Color("#e8c25a")
const SHARD := Color("#fff1a8")
const GATE_FIRST := "큰 흐림이와 문제를 풀고 와야 등불을 켤 수 있어요."
## 보스 마당에서 돌아올 때 문 이름: 보스 문 앞에 선다(W5 리뷰)
const FROM_BOSS := "from_boss"
const TOOL_HINTS := {
	"tool_cloud_boots": "높은 곳에 도감 카드가 있어요. 구름 장화가 있으면 뛰어오를 수 있어요.",
	"tool_lantern": "높은 곳에 도감 카드가 있어요. 등불 랜턴이 있으면 숨은 발판이 보여요.",
	"tool_vine_gloves": "높은 곳에 도감 카드가 있어요. 덩굴 장갑이 있으면 덩굴 벽에 잎 발판이 돋아나요.",
}

var def: Dictionary = {}
var land: LandData
var view: LandView
var player: LandPlayer
var rig: CameraRig
var enemies := {}            # id -> IslandEnemy
var zone_cur := -1
var runs: Array = []         # 구역별 AdventureRun 또는 null
var encounter: EncounterCard
var result_panel: StageResultPanel
var message := ""
var ui: CanvasLayer
var _title: Label
var _info: Label
var _msg: Label
var _door_btn: Button
var _msg_left := 0.0
var _input_on := true
var _shard_mm: MultiMeshInstance3D
var _shard_xf: Array = []    # [{zone, index, id, pos, xf}]
## X8 블록 친구 도움: 빛 조각 줍기 쉬는 시간, 달려가는 조각, 문제 힌트를 쓴 구역
var _friend_cool := 0.0
var _friend_shard := -1
var friend_hint_zones := {}
var _lamps: Array = []       # 구역별 MeshInstance3D(등불 머리)
var _chests := {}            # 상자 id -> Node3D
var _cards: Array = []       # 구역별 도감 카드 Node3D 또는 null
var _fog: MeshInstance3D
var _last_safe := Vector3.ZERO   # 떨어지면 돌아갈 자리: 마지막으로 섬 땅 위에 서 있던 곳(W4 리뷰)
var _safe_ok := false
var _hinted := {}            # 도감 카드 도구 알림을 이번에 한 번만(구역 번호 -> true)
var see: SeeThrough          # X6: 가린 벽 반투명·흐린 윤곽
var arrow: GuideArrow        # X6: 길 안내 화살표
var _goal_left := 0.0        # 다음 목표를 다시 정하기까지(매 걸음은 무거워서 0.25초마다)
const GOAL_EVERY := 0.25
const CARD_HINT := 3.2


func _init(island: Dictionary = {}) -> void:
	def = island
	region_id = String(island.get("id", "island"))
	name = "IslandRegion_" + region_id


static func _c(raw) -> Vector3:
	var v := IslandMap.v3(raw)
	return Vector3(v.x + 0.5, v.y, v.z + 0.5)


func zones() -> Array:
	return def.get("zones", [])


func stage_id(zi: int) -> String:
	return String(zones()[zi].get("stage", "")) if zi >= 0 and zi < zones().size() else ""


func _cleared() -> Array:
	return Game.state.adventure.cleared_ids() if Game.has_profile() else []


func lit_zones() -> Array:
	return IslandMap.lit_zones(def, _cleared())


func _ready() -> void:
	position = ORIGIN
	var types := Content.block_types()
	land = IslandMap.build(def, types, lit_zones(), tools_owned())
	view = LandView.new()
	view.name = "IslandView"
	view.setup(land, 1)
	add_child(view)
	add_child(MeshKit.sea_plane(Vector3(46, -3.0, 16)))   # Q6
	var sun := DirectionalLight3D.new()
	sun.name = "IslandSun"
	sun.rotation_degrees = Vector3(-50, -35, 0)
	sun.light_energy = 0.8
	add_child(sun)
	_build_fog()
	_build_props()
	for zi in zones().size():
		for e in zones()[zi].get("enemies", []):
			var en := IslandEnemy.new().setup(e, zi, Content.adv_enemy(String(e.get("kind", ""))))
			enemies[en.enemy_id] = en
			add_child(en)
	runs.resize(zones().size())
	player = LandPlayer.new()
	player.land = land
	player.bounds_center = ORIGIN
	player.bounds_radius = 1.0e9
	player.position = start_point(entry_zone())
	add_child(player)
	rig = CameraRig.new()
	rig.target = player
	rig.allow_modes = true
	add_child(rig)
	rig.set_mode(Settings.camera_mode)
	player.rig = rig
	view.focus(player.position)
	view.rebuild_now()
	see = SeeThrough.new().setup(view, player, rig)
	add_child(see)
	arrow = GuideArrow.new()
	arrow.land = land
	add_child(arrow)
	_build_ui()
	EventBus.settings_changed.connect(func(): if rig: rig.set_mode(Settings.camera_mode))


func _build_fog() -> void:
	_fog = MeshInstance3D.new()
	_fog.name = "FogSea"
	var pm := PlaneMesh.new()
	pm.size = Vector2(700, 700)
	_fog.mesh = pm
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(String(def.get("fog_color", "#" + FOG_COLOR.to_html(false))))
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_fog.material_override = m
	_fog.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_fog.position = Vector3(46, float(def.get("fog_y", 1.3)), 16)
	add_child(_fog)


func _build_props() -> void:
	# 빛 조각: 섬 전체 MultiMesh 하나(주우면 크기 0)
	var xfs: Array = []
	var cols: Array = []
	for zi in zones().size():
		var sh: Array = zones()[zi].get("shards", [])
		for i in sh.size():
			var p := _c(sh[i]) + Vector3(0, 0.6, 0)
			var bs := Basis().rotated(Vector3(0, 0, 1), PI * 0.25).scaled(Vector3(0.26, 0.26, 0.26))
			var xf := Transform3D(bs, p)
			_shard_xf.append({"zone": zi, "index": _shard_xf.size(), "id": "%s_s%d" % [stage_id(zi), i], "pos": p, "xf": xf})
			xfs.append(xf)
			cols.append(SHARD)
	var mesh := BoxMesh.new()
	mesh.size = Vector3.ONE
	_shard_mm = MeshKit.multimesh(mesh, xfs, cols, false, true)
	_shard_mm.name = "Shards"
	add_child(_shard_mm)
	# 큰 등불·상자·도감 카드
	for zi in zones().size():
		var z: Dictionary = zones()[zi]
		var lp := _c(z.get("lantern"))
		var g := Node3D.new()
		g.name = "Lantern_%d" % zi
		g.position = lp
		var post := Node3D.new()
		post.add_child(MeshKit.cylinder(0.1, 1.8, Color("#6d5a4a"), Vector3(0, 0.9, 0), -1.0, 8))
		g.add_child(BlockKit.bake_blocks(post))
		var lamp := MeshInstance3D.new()
		lamp.mesh = BlockKit.edge_box_mesh(Vector3(0.56, 0.56, 0.56), 0.16)
		lamp.position = Vector3(0, 2.05, 0)
		lamp.name = "Lamp"
		g.add_child(lamp)
		add_child(g)
		_lamps.append(lamp)
		var ch = z.get("chest")
		if typeof(ch) == TYPE_DICTIONARY:
			var c := Node3D.new()
			c.name = "Chest_" + String(ch.get("id", ""))
			c.position = _c(ch.get("at"))
			var parts := Node3D.new()
			parts.add_child(MeshKit.box(Vector3(0.9, 0.55, 0.62), CHEST_WOOD, Vector3(0, 0.28, 0)))
			parts.add_child(MeshKit.box(Vector3(0.94, 0.12, 0.66), CHEST_BAND, Vector3(0, 0.5, 0)))
			var blk := Content.block_types().def(String(ch.get("block", "")))
			parts.add_child(MeshKit.box(Vector3(0.3, 0.3, 0.3), Color(String(blk.get("color", "#ffffff"))), Vector3(0, 0.7, 0)))
			c.add_child(BlockKit.bake_blocks(parts))
			add_child(c)
			_chests[String(ch.get("id", ""))] = c
		var card: Node3D = null
		if String(Content.adv_stage(stage_id(zi)).get("codex", "")) != "" and z.has("codex_at"):
			card = Node3D.new()
			card.name = "Card_%d" % zi
			card.position = _c(z.get("codex_at"))
			var cp := Node3D.new()
			cp.add_child(MeshKit.box(Vector3(0.5, 0.66, 0.06), Color("#ffffff"), Vector3(0, 0.75, 0)))
			cp.add_child(MeshKit.box(Vector3(0.42, 0.3, 0.07), Color("#7a6fd6"), Vector3(0, 0.82, 0)))
			card.add_child(BlockKit.bake_blocks(cp))
			add_child(card)
		_cards.append(card)
	# 보스 문(W5: 3D 보스 마당으로)
	var bd: Dictionary = def.get("boss_door", {})
	if not bd.is_empty():
		var door := Node3D.new()
		door.name = "BossDoor"
		door.position = _c(bd.get("at"))
		var dp := Node3D.new()
		for x in [-0.9, 0.9]:
			dp.add_child(MeshKit.box(Vector3(0.3, 2.4, 0.3), Color("#8d7ab8"), Vector3(x, 1.2, 0)))
		dp.add_child(MeshKit.box(Vector3(2.1, 0.3, 0.34), Color("#8d7ab8"), Vector3(0, 2.5, 0)))
		dp.add_child(MeshKit.box(Vector3(1.5, 2.2, 0.08), Color("#cfc6f0"), Vector3(0, 1.1, 0)))
		door.add_child(BlockKit.bake_blocks(dp))
		add_child(door)
	refresh_props()


## 기록에 맞게 등불 불빛·상자·도감 카드를 맞춘다.
func refresh_props() -> void:
	var lit := lit_zones()
	for zi in _lamps.size():
		(_lamps[zi] as MeshInstance3D).material_override = MeshKit.mat(LANTERN_ON if lit.has(zi) else LANTERN_OFF, 0.9 if lit.has(zi) else 0.0)
	if Game.has_profile():
		for cid in _chests:
			(_chests[cid] as Node3D).visible = not Game.state.explore3d.chest_open(region_id, String(cid))
		for zi in _cards.size():
			if _cards[zi] != null:
				(_cards[zi] as Node3D).visible = not Adventure.codex_taken(stage_id(zi))


# ------------------------------------------------------------------ 자리

func entry_zone() -> int:
	return IslandMap.entry_zone(def, _cleared())


func start_point(zi: int) -> Vector3:
	return _c(zones()[zi].get("start"))


func spawn_point(gate: String = "") -> Vector3:
	return ORIGIN + _arrive_point(gate)


## 들어올 자리: 보스 마당에서 오면 보스 문 앞, 아니면 아직 켜지 않은 첫 구역 시작 자리
func _arrive_point(gate: String) -> Vector3:
	var bd: Dictionary = def.get("boss_door", {})
	if gate == FROM_BOSS and not bd.is_empty():
		return _c(bd.get("at")) + Vector3(0, 0, 1.5)
	return start_point(entry_zone())


func get_player() -> PlayerController:
	return player


func get_rig() -> CameraRig:
	return rig


func set_input_enabled(on: bool) -> void:
	_input_on = on
	super.set_input_enabled(on)
	if ui:
		ui.visible = on


func on_enter(gate: String = "") -> void:
	super.on_enter(gate)
	Audio.play_sfx("arrive")   # Q6: 섬 도착 소리
	_toast_inset(250.0)   # 오른쪽 위 버튼 판(너비 234 + 여백)을 피해 알림을 띄운다(W6)
	player.teleport_local(_arrive_point(gate))
	player.motor.jump_v = BOOTS_JUMP_V if Adventure.has_boots() else VoxelMotor.JUMP_V
	IslandMap.set_tool_cells(land, def, tools_owned())
	zone_cur = -1
	_hinted = {}
	_safe_ok = false
	if arrow:
		arrow.reset_visit()
		_goal_left = 0.0
	for i in runs.size():
		runs[i] = null
	refresh_props()
	_enter_zone(IslandMap.zone_at(def, player.position.x))
	ui.visible = true
	if gate == FROM_BOSS:
		say("섬으로 돌아왔어요.", 3.0)
	else:
		say(String(def.get("title", "")) + "에 왔어요. 흐림이와 문제를 풀고 큰 등불을 켜 보세요!", 5.0)
	sync_boss_blocks()


func on_exit() -> void:
	if arrow:
		arrow.hide_now()
	_toast_inset(0.0)
	if encounter:
		encounter.close()
	Adventure.end_stage()
	super.on_exit()
	ui.visible = false


# ------------------------------------------------------------------ 구역 판

## 구역에 들어왔다: 그 구역 판이 없으면 새로 시작(흐림이·빛 조각 처음 상태), 있으면 이어서.
func _enter_zone(zi: int) -> void:
	if zi == zone_cur:
		return
	zone_cur = zi
	var z: Dictionary = zones()[zi]
	if runs[zi] == null:
		var es: Array = []
		for e in z.get("enemies", []):
			es.append({"id": String(e["id"]), "role": (enemies[String(e["id"])] as IslandEnemy).role})
		var st := Content.adv_stage(stage_id(zi))
		var r := Adventure.start_stage({"id": stage_id(zi), "band": Game.band() if Game.has_profile() else 1,
			"topics": st.get("topics", []), "spawn": Vector2.ZERO, "enemies": es,
			"shards_placed": (z.get("shards", []) as Array).size()}, Adventure.assist_on())
		runs[zi] = r
		var lit := lit_zones().has(zi)
		for e in z.get("enemies", []):
			var en: IslandEnemy = enemies[String(e["id"])]
			en.look.apply_status(EncounterRules.ACTIVE, false)
			en.reset_walk()
			# 이미 켠 구역의 큰 흐림이는 틈 옆으로 비켜서 돌아가는 길을 막지 않는다(W5 리뷰)
			_set_gate(en, not lit)
			en.set_aside(lit)
		for s in _shard_xf:
			if int(s["zone"]) == zi:
				_shard_mm.multimesh.set_instance_transform(int(s["index"]), s["xf"])
	else:
		Adventure.use_run(runs[zi])
	_refresh_hud()
	if arrow and Settings.guide_arrow:   # X6: 구역에 처음 들어오면 갈 곳을 잠깐 알려 준다
		arrow.set_goal(guide_goal())
		_goal_left = GOAL_EVERY
		arrow.trigger_zone(zi)


func _set_gate(en: IslandEnemy, on: bool) -> void:
	if en.role != EncounterRules.GATE:
		return
	var at := Vector3i(floori(en.a.x), int(en.a.y), floori(en.a.z - 1.0))
	for c in IslandMap.gate_cells(at):
		if on:
			land.blockers[c] = true
		else:
			land.blockers.erase(c)


func run() -> AdventureRun:
	return runs[zone_cur] if zone_cur >= 0 and zone_cur < runs.size() else null


# ------------------------------------------------------------------ 매 걸음

func _physics_process(delta: float) -> void:
	if player == null or not _input_on or encounter != null or result_panel != null:
		if arrow:
			arrow.hide_now()
		return
	var p := player.position
	var walk_y := float(def.get("walk_y", 2))
	if not player.motor.in_water and p.y < walk_y - 1.05:
		_fell()
		return
	if player.motor.on_floor and p.y >= walk_y - 0.01:
		_last_safe = p
		_safe_ok = true
	_enter_zone(IslandMap.zone_at(def, p.x))
	var r := run()
	for id in enemies:
		var en: IslandEnemy = enemies[id]
		var st: Dictionary = r.enemies.get(id, {}) if r and en.zone == zone_cur else {}
		en.step(delta, p, not st.is_empty() and EncounterRules.triggers(st))
		if not st.is_empty() and EncounterRules.triggers(st) and en.touches(p):
			start_encounter(String(id))
			return
	if r:
		for s in _shard_xf:
			if int(s["zone"]) == zone_cur and not r.shards.has(s["id"]):
				var sp: Vector3 = s["pos"]
				if Vector2(sp.x - p.x, sp.z - p.z).length() < SHARD_PICK and absf(sp.y - 0.6 - p.y) < 1.2:
					take_shard(int(s["index"]))
		_friend_fetch(delta, p)
		var lp := _c(zones()[zone_cur].get("lantern"))
		if not r.goal_lit and Vector2(lp.x - p.x, lp.z - p.z).length() < LANTERN_TOUCH and absf(lp.y - p.y) < 1.5:
			if gate_open(zone_cur):
				light_lantern()
				return
			elif message != GATE_FIRST:
				say(GATE_FIRST, 3.0)
	_check_chests(p)
	_check_card(p)
	_door_btn.visible = near_boss_door()
	if arrow:
		_goal_left -= delta
		if _goal_left <= 0.0:
			_goal_left = GOAL_EVERY
			arrow.set_goal(guide_goal() if Settings.guide_arrow else {})
		arrow.tick(delta, player.position)
	view.focus(p)


# ------------------------------------------------------------------ 길 안내(X6)

## 길 안내 화살표가 가리킬 다음 목표 {"kind", "pos"(섬 기준 발 자리)}. 없으면 {}.
## 켜지 않은 구역: 남은 흐림이(가까운 것) → 남은 빛 조각 → 큰 등불.
## 켠 구역: 켜지 않은 첫 구역 시작 자리 → 다 켰으면 보스 문(보스와 아직 친구가 아니면).
func guide_goal() -> Dictionary:
	if player == null or zone_cur < 0 or zone_cur >= zones().size():
		return {}
	var p := player.position
	var lit := lit_zones()
	var r := run()
	if not lit.has(zone_cur):
		if r == null or r.goal_lit:
			return {}
		var best := {}
		var best_d := INF
		for e in zones()[zone_cur].get("enemies", []):
			var id := String(e["id"])
			var st: Dictionary = r.enemies.get(id, {})
			if st.is_empty() or not EncounterRules.triggers(st) or not enemies.has(id):
				continue
			var ep := (enemies[id] as IslandEnemy).position
			var d := p.distance_to(ep)
			if d < best_d:
				best_d = d
				best = {"kind": "enemy", "pos": ep, "id": id}
		if not best.is_empty():
			return best
		for s in _shard_xf:
			if int(s["zone"]) != zone_cur or r.shards.has(s["id"]):
				continue
			var sp: Vector3 = (s["pos"] as Vector3) - Vector3(0, 0.6, 0)
			var d := p.distance_to(sp)
			if d < best_d:
				best_d = d
				best = {"kind": "shard", "pos": sp, "id": String(s["id"])}
		if not best.is_empty():
			return best
		return {"kind": "lantern", "pos": _c(zones()[zone_cur].get("lantern"))}
	for zi in zones().size():
		if zi != zone_cur and not lit.has(zi):
			return {"kind": "zone", "pos": start_point(zi), "zone": zi}
	var bd: Dictionary = def.get("boss_door", {})
	if not bd.is_empty() and not Adventure.boss_done(String(def.get("world", ""))):
		return {"kind": "boss_door", "pos": _c(bd.get("at"))}
	return {}


func _process(delta: float) -> void:

	if _msg_left > 0.0:
		_msg_left -= delta
		if _msg_left <= 0.0:
			_msg.text = ""


func _fell() -> void:
	if _safe_ok:
		player.teleport_local(_last_safe)
	else:
		player.teleport_local(start_point(maxi(0, zone_cur)))
	say("앗, 안개 바다에 빠졌어요. 서 있던 자리에서 다시!", 3.0)
	Audio.play_sfx("click")


## X8: 같이 다니는 블록 친구가 3칸 안의 빛 조각을 달려가 주워 온다(설정에서 끌 수 있음).
func _friend_fetch(delta: float, p: Vector3) -> void:
	_friend_cool = maxf(0.0, _friend_cool - delta)
	if _friend_shard >= 0 and not player.friend_busy():
		_friend_shard = -1     # 친구를 바꾸거나 지워서 달리기가 취소됨
	if _friend_cool > 0.0 or _friend_shard >= 0 or not FriendHelp.on("shards") or player.friend_node() == null or player.friend_busy():
		return
	var r := run()
	var best := -1
	var best_d := FriendHelp.SHARD_REACH
	for s in _shard_xf:
		if int(s["zone"]) != zone_cur or r.shards.has(s["id"]):
			continue
		var sp: Vector3 = s["pos"]
		var d := Vector2(sp.x - p.x, sp.z - p.z).length()
		if d < best_d and absf(sp.y - 0.6 - p.y) < 1.5:
			best_d = d
			best = int(s["index"])
	if best < 0:
		return
	var foot: Vector3 = (_shard_xf[best]["pos"] as Vector3) - Vector3(0, 0.6, 0)
	var parent := player.get_parent() as Node3D
	var target := parent.to_global(foot) if parent else foot
	_friend_shard = best
	var zi := zone_cur
	player.friend_dash(target, func():
		var idx := _friend_shard
		_friend_shard = -1
		_friend_cool = FriendHelp.SHARD_COOL
		# 달려가는 사이 구역을 넘었으면 줍지 않는다(조각은 제 구역 기록에만 들어간다)
		if zi != zone_cur:
			return
		var rr := run()
		if rr != null and idx >= 0 and not rr.shards.has(_shard_xf[idx]["id"]):
			take_shard(idx)
			say("친구가 빛 조각을 주워 왔어요!", 2.0))


func take_shard(index: int) -> void:
	var s: Dictionary = _shard_xf[index]
	var r := run()
	if r == null or not r.take_shard(String(s["id"])):
		return
	_shard_mm.multimesh.set_instance_transform(index, Transform3D(Basis().scaled(Vector3.ZERO), s["pos"]))
	Audio.play_sfx("coin")
	_refresh_hud()


func _check_chests(p: Vector3) -> void:
	if not Game.has_profile():
		return
	for z in zones():
		var ch = z.get("chest")
		if typeof(ch) != TYPE_DICTIONARY:
			continue
		var node: Node3D = _chests.get(String(ch.get("id", "")))
		if node == null or not node.visible:
			continue
		var cp := _c(ch.get("at"))
		if Vector2(cp.x - p.x, cp.z - p.z).length() < CHEST_TOUCH and absf(cp.y - p.y) < 1.5:
			open_chest(ch)


func open_chest(ch: Dictionary) -> Dictionary:
	if not Game.has_profile() or Game.read_only:
		return {}
	var r := IslandRewards.open_chest(def, ch, Game.state.explore3d, Game.state.build)
	if r.is_empty():
		return r
	(_chests[String(ch.get("id", ""))] as Node3D).visible = false
	var bname := _block_name(String(r["opened"]))
	if int(r["give"]) > 0:
		say("상자에서 %s %d개를 찾았어요! 내 땅 가방에 들어갔어요." % [bname, int(r["give"])], 4.0)
	else:
		say("%s 열렸어요. 가방이 꽉 차서 블록은 더 넣지 못했어요." % Josa.i(bname), 4.0)
	Audio.play_sfx("achievement")
	Game.mark_dirty()
	Game.save_now()
	return r


func _check_card(p: Vector3) -> void:
	if zone_cur < 0 or _cards[zone_cur] == null or not (_cards[zone_cur] as Node3D).visible:
		return
	var cp := (_cards[zone_cur] as Node3D).position
	var tool := card_tool(zone_cur)
	if tool != "" and not Character.has_tool(tool) and not _hinted.has(zone_cur) \
			and Vector2(cp.x - p.x, cp.z - p.z).length() < CARD_HINT and p.y < cp.y - 1.5:
		_hinted[zone_cur] = true
		say(String(TOOL_HINTS.get(tool, "높은 곳에 도감 카드가 있어요.")), 4.0)
	if Vector2(cp.x - p.x, cp.z - p.z).length() < CARD_TOUCH and absf(cp.y - p.y) < 1.2:
		if Adventure.take_codex(stage_id(zone_cur)):
			(_cards[zone_cur] as Node3D).visible = false
			say("모험 도감 카드를 찾았어요!", 3.0)
			Audio.play_sfx("achievement")


## 이 구역 도감 카드에 필요한 도구(옆 시점 스테이지의 codex_needs_tool과 같음). 없으면 "".
func card_tool(zi: int) -> String:
	return String(Content.adv_stage(stage_id(zi)).get("codex_needs_tool", ""))


## 가진 모험 도구 id(숨은 발판 tool_cells를 놓을지 정한다)
func tools_owned() -> Array:
	var out: Array = []
	if not Game.has_profile():
		return out
	for t in [Adventure.BOOTS, Adventure.LANTERN, Adventure.GLOVES]:
		if Character.has_tool(t):
			out.append(t)
	return out


## 이 세계 보스와 이미 친구면(옆 시점에서 이겼어도) 모양 블록 묶음을 맞춘다(W5). 새로 연 블록 수.
func sync_boss_blocks() -> int:
	if not Game.has_profile() or Game.read_only or not Adventure.boss_done(String(def.get("world", ""))):
		return 0
	var got := IslandRewards.on_boss(def, Game.state.explore3d, Game.state.build)
	if got.is_empty():
		return 0
	say(boss_gift_text(got), 5.0)
	Game.mark_dirty()
	Game.save_now()
	return got.size()


## 보스 친구 선물 한 줄(가방이 꽉 차서 못 넣은 것이 있으면 그렇게 말한다)
static func boss_gift_text(got: Array) -> String:
	var names: Array = []
	var full := false
	for g in got:
		names.append(_block_name(String(g["opened"])))
		if int(g["give"]) <= 0:
			full = true
	var t := "보스 친구가 준 선물: %s 열렸어요!" % Josa.i(", ".join(names))
	return t + (" 가방이 꽉 차서 블록은 일부만 넣었어요." if full else " 내 땅 가방에 들어갔어요.")


static func _block_name(id: String) -> String:
	return String(Content.block_types().def(id).get("name", id))


# ------------------------------------------------------------------ 흐림이 문제

func _toast_inset(px: float) -> void:
	var m := _main()
	if m != null and m.get("toasts") is ToastLayer:
		(m.get("toasts") as ToastLayer).set_right_inset(px)


func _main() -> Node:
	var n := get_parent()
	while n != null and not n.has_method("open_modal"):
		n = n.get_parent()
	return n


func start_encounter(id: String) -> EncounterCard:
	if encounter != null or not enemies.has(id) or run() == null:
		return encounter
	set_input_enabled(false)
	encounter = EncounterCard.new(id, (enemies[id] as IslandEnemy).role)
	# X8: 블록 친구 문제 힌트는 구역마다 한 번
	var hz := zone_cur
	encounter.friend_hint_ok = FriendHelp.on("hint") and player.friend_node() != null and not friend_hint_zones.has(hz)
	encounter.friend_hint_used.connect(func(): friend_hint_zones[hz] = true)
	encounter.resolved.connect(_on_encounter_resolved)
	encounter.closed.connect(func():
		encounter = null
		if _main() == null:
			set_input_enabled(true))
	var mn := _main()
	if mn:
		mn.open_modal(encounter)
	else:
		ui.add_child(encounter)
	return encounter


func _on_encounter_resolved(id: String, status: String) -> void:
	var en: IslandEnemy = enemies.get(id)
	if en == null:
		return
	en.look.apply_status(status)
	var r := run()
	if en.role == EncounterRules.GATE and r and not EncounterRules.blocks(r.enemies.get(id, {})):
		_set_gate(en, false)
		say("큰 흐림이가 길을 열어 줬어요!", 3.0)
	elif status == EncounterRules.PASSED:
		say("흐림이가 졸면서 길을 비켜 줬어요.", 3.0)
	# 블록 조각은 맞힌 흐림이만(큰 흐림이가 정답을 알려 주며 열어 준 때는 빼고, W4 리뷰)
	var helped := encounter != null and String(encounter.last.get("outcome", "")) == "helped_open"
	if status == EncounterRules.FRIEND and not helped:
		_give_piece()
	_refresh_hud()


## 반짝이가 된 흐림이마다 블록 조각 1개(W4). 조각이 모이면 그 섬 묶음 블록이 열린다.
func _give_piece() -> Dictionary:
	if not Game.has_profile() or Game.read_only:
		return {}
	var g := IslandRewards.on_friend(def, Game.state.explore3d, Game.state.build)
	if String(g["opened"]) != "":
		say("블록 조각 %d개가 모여 %s 열렸어요! 내 땅 가방에 %d개." % [int(def.get("pieces_per_block", 3)), Josa.i(_block_name(String(g["opened"]))), int(g["give"])], 5.0)
		Audio.play_sfx("achievement")
	elif int(g["coins"]) > 0:
		Progression.grant_coins(int(g["coins"]))
		say("반짝이가 블록 조각을 줬어요. 이 섬 블록을 다 열어서 코인 %d개로 바꿨어요." % int(g["coins"]), 4.0)
	else:
		say("반짝이가 블록 조각을 줬어요(%d/%d)." % [int(g["pieces"]), int(def.get("pieces_per_block", 3))], 3.0)
	Game.mark_dirty()
	Game.save_now()
	return g


# ------------------------------------------------------------------ 큰 등불

## 이번 판에서 이 구역 큰 흐림이가 길을 열어 줬는가(다리를 건너 거꾸로 와도 등불은 큰 흐림이를 지나야 켜진다, W4 리뷰)
func gate_open(zi: int) -> bool:
	var r: AdventureRun = runs[zi] if zi >= 0 and zi < runs.size() else null
	if r == null:
		return false
	for e in zones()[zi].get("enemies", []):
		var id := String(e["id"])
		if (enemies[id] as IslandEnemy).role == EncounterRules.GATE and EncounterRules.blocks(r.enemies.get(id, {})):
			return false
	return true


func light_lantern() -> Dictionary:
	var r := run()
	if r == null or r.goal_lit or not gate_open(zone_cur):
		return {}
	var zi := zone_cur
	var sc := Adventure.finish_stage()
	IslandMap.open_zone(land, def, zi)
	# 다 끝난 판은 그대로 둔다(구역을 오가도 되살아나지 않음). 새 판은 "한 번 더"나 섬에 다시 들어올 때(W4 리뷰).
	refresh_props()
	Audio.play_sfx("achievement")
	set_input_enabled(false)
	var back := "계속 탐험하기"
	result_panel = StageResultPanel.new(sc, String(Content.adv_stage(stage_id(zi)).get("title", "")), back)
	result_panel.chose.connect(_on_result_chose.bind(zi))
	result_panel.closed.connect(func():
		result_panel = null
		if _main() == null:
			set_input_enabled(true))
	var mn := _main()
	if mn:
		mn.open_modal(result_panel)
	else:
		ui.add_child(result_panel)
	if zi < zones().size() - 1:
		say("다리가 놓였어요! 다음 구역으로 건너가 보세요.", 5.0)
	else:
		say("섬의 등불을 모두 켰어요! 동쪽 끝 문에서 보스를 만날 수 있어요.", 5.0)
	return sc


## 결과 창: "한 번 더"는 이 구역을 처음 상태로 다시(시작 자리로), 다른 버튼은 그대로 계속 탐험.
func _on_result_chose(action: String, zi: int) -> void:
	if action == "again":
		zone_cur = -1
		runs[zi] = null
		_safe_ok = false
		player.teleport_local(start_point(zi))
		_enter_zone(zi)


# ------------------------------------------------------------------ 화면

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
	# Q4: 큰 글자 설정을 섬 HUD에도(바뀌면 테마·글자 크기를 다시 맞춘다)
	_ui_root = root
	EventBus.settings_changed.connect(_on_ui_settings)
	# Q6: 섬 이름·모은 것을 마을 카드처럼 판 위에(땅 색에 묻히지 않게)
	var card := UiTheme.panel(12)
	card.name = "IslandHudCard"
	card.position = Vector2(16, 16)
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(card)
	var cv0 := UiTheme.vbox(2)
	card.add_child(cv0)
	_title = _outlined(30, false)
	_title.name = "IslandTitle"
	cv0.add_child(_title)
	_info = _outlined(26, false)
	_info.name = "IslandInfo"
	cv0.add_child(_info)
	_msg = _outlined(26)
	_msg.name = "IslandMessage"
	_msg.anchor_left = 0.5
	_msg.anchor_right = 0.5
	_msg.anchor_top = 1.0
	_msg.anchor_bottom = 1.0
	_msg.offset_left = -410   # N1: 오른쪽 아래 작은 지도와 겹치지 않게(예전 ±520)
	_msg.offset_right = 410
	_msg.offset_top = -150
	_msg.offset_bottom = -96
	_msg.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_msg.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	root.add_child(_msg)
	var side := UiTheme.panel(12)
	side.name = "IslandButtons"
	side.anchor_left = 1.0
	side.anchor_right = 1.0
	side.offset_left = -250
	side.offset_right = -16
	side.offset_top = 16
	root.add_child(side)
	var v := UiTheme.vbox(8)
	side.add_child(v)
	v.add_child(_btn("점프", func(): player.jump()))
	v.add_child(_btn("구역 처음으로", go_zone_start))
	_door_btn = UiTheme.button("보스 마당으로", go_boss, -2)
	_door_btn.name = "BossDoorButton"
	_door_btn.visible = false
	v.add_child(_door_btn)
	v.add_child(_btn("모험 지도로", go_map))
	var cam := UiTheme.panel(10)
	cam.name = "IslandCamera"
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


var _ui_root: Control


func _on_ui_settings() -> void:
	if _ui_root == null or not is_instance_valid(_ui_root):
		return
	_ui_root.theme = UiTheme.build()
	for l in [_title, _info, _msg]:
		if l != null:
			l.add_theme_font_size_override("font_size", int(round(float(l.get_meta("base_font", 26)) * MeshKit.label_scale())))
			if l.has_meta("on_card"):
				l.add_theme_color_override("font_color", UiTheme.c("ink"))


func _btn(text: String, cb: Callable) -> Button:
	var b := UiTheme.ghost_button(text, cb, -2)
	b.custom_minimum_size = Vector2(200, 52)
	b.focus_mode = Control.FOCUS_NONE   # X2: 점프 키(스페이스 바)가 눌렀던 버튼까지 누르지 않게
	return b


func _outlined(size: int, outline: bool = true) -> Label:
	var l := Label.new()
	l.set_meta("base_font", size)
	l.add_theme_font_size_override("font_size", int(round(size * MeshKit.label_scale())))
	if outline:
		l.add_theme_color_override("font_color", Color("#2b2b3a"))
		l.add_theme_color_override("font_outline_color", Color.WHITE)
		l.add_theme_constant_override("outline_size", 8)
	else:
		l.set_meta("on_card", true)
		l.add_theme_color_override("font_color", UiTheme.c("ink"))   # 카드 안: 고대비에서도 판 색에 맞춘다
	return l


func _refresh_hud() -> void:
	if _title == null:
		return
	var zi := maxi(0, zone_cur)
	var st := Content.adv_stage(stage_id(zi))
	_title.text = "%s · %s" % [String(def.get("title", "")), String(st.get("title", ""))] + (" · 도움 모드" if Adventure.assist_on() else "")
	var r := run()
	var pieces := Game.state.explore3d.pieces(region_id) if Game.has_profile() else 0
	var t := "등불 %d/%d" % [lit_zones().size(), zones().size()]
	if r:
		t += "   빛 조각 %d/%d   흐림이 %d/%d" % [r.shards_got(), r.shards_total(), r.friends(), r.enemies.size()]
	if Game.has_profile() and IslandRewards.next_piece_block(def, Game.state.explore3d) != "":
		t += "   블록 조각 %d/%d" % [pieces, int(def.get("pieces_per_block", 3))]
	_info.text = t


func info_text() -> String:
	return _info.text if _info else ""


func message_text() -> String:
	return _msg.text if _msg else ""


func say(text: String, secs: float = 3.0) -> void:
	message = text
	if _msg:
		_msg.text = text
	_msg_left = secs


func go_zone_start() -> void:
	player.teleport_local(start_point(maxi(0, zone_cur)))
	say("구역 처음 자리로 왔어요.", 2.0)


func near_boss_door() -> bool:
	var bd: Dictionary = def.get("boss_door", {})
	if bd.is_empty() or player == null:
		return false
	var dp := _c(bd.get("at"))
	return Vector2(dp.x - player.position.x, dp.z - player.position.z).length() < DOOR_NEAR


func go_boss() -> bool:
	var bd: Dictionary = def.get("boss_door", {})
	var sid := String(bd.get("stage", ""))
	if sid == "" or not near_boss_door():
		return false
	if not Adventure.stage_open(sid):
		say(Adventure.stage_lock_reason(sid), 4.0)
		return false
	var host := get_parent() as RegionHost
	return host != null and host.switch_to(IslandBossRegion.region_for(region_id), "from_island")


func go_map() -> void:
	var host := get_parent() as RegionHost
	if host:
		host.switch_to(AdventureMapRegion.ID, "from_island")


# ------------------------------------------------------------------ 미니맵(N1)

const MAP_PPU := 4
var _map_tex: ImageTexture
var _map_key := ""


func _map_bounds() -> Rect2:
	var zs := zones()
	if zs.is_empty():
		return Rect2(-10, -10, 20, 20)
	var x0 := float(zs[0]["x"][0]) - 3.0
	var x1 := float(zs[zs.size() - 1]["x"][1]) + 4.0
	var zr: Array = def.get("z", [0, 31])
	return Rect2(x0, float(zr[0]) - 3.0, x1 - x0, float(zr[1]) - float(zr[0]) + 7.0)


## 구역에 갈 수 있는가: 첫 구역, 지금 구역, 앞 구역 등불을 켠 구역.
func _zone_reachable(zi: int, lit: Array) -> bool:
	return zi == 0 or zi == zone_cur or lit.has(zi) or lit.has(zi - 1)


## 섬을 위에서 본 그림: 칸마다 맨 위 블록 색(높을수록 밝게). 아직 못 가는 구역은 안개처럼 흐리게.
## 다리·도구 칸이 바뀌면(등불·도구) 다시 그린다.
func _map_base() -> ImageTexture:
	var lit := lit_zones()
	var key := "%s|%s|%d" % [str(lit), str(tools_owned()), zone_cur]
	if _map_tex and key == _map_key:
		return _map_tex
	_map_key = key
	var b := _map_bounds()
	var img := MinimapMath.new_base(b, MAP_PPU, Color(0, 0, 0, 0))
	var walk_y := int(def.get("walk_y", 2))
	var top := walk_y + 1
	for o in def.get("ops", []):
		top = maxi(top, maxi(int(o["a"][1]), int(o["b"][1])) + 1)
	var types := land.types
	var fog := Color("#e9ecf8")
	for x in range(int(b.position.x), int(b.end.x)):
		var zi := IslandMap.zone_at(def, float(x))
		var near := _zone_reachable(zi, lit)
		for z in range(int(b.position.y), int(b.end.y)):
			var y := land.top_y(x, z, top + 1)
			if y <= LandTerrain.MIN_Y:
				continue
			var num := land.get_block(Vector3i(x, y - 1, z))
			var col: Color = types.top_color[num] if num < types.top_color.size() else Color("#8bc34a")
			if num < types.liquid.size() and types.liquid[num] == 1:
				col = Color("#4fb3e8")
			var h := float(y - walk_y)
			col = col.lightened(clampf(h * 0.07, 0.0, 0.4)) if h > 0.0 else col.darkened(clampf(-h * 0.12, 0.0, 0.5))
			if not near:
				col = col.lerp(fog, 0.6)
			img.fill_rect(Rect2i(Vector2i(Vector2((float(x) - b.position.x) * MAP_PPU, (float(z) - b.position.y) * MAP_PPU)),
				Vector2i(MAP_PPU, MAP_PPU)), col)
	_map_tex = ImageTexture.create_from_image(img)
	return _map_tex


func minimap_info() -> Dictionary:
	if land == null:
		return {}
	var lit := lit_zones()
	var pts: Array = []
	var r := run()
	for zi in zones().size():
		var z: Dictionary = zones()[zi]
		var lp := _c(z.get("lantern"))
		var on := lit.has(zi) or (zi == zone_cur and r != null and r.goal_lit)
		pts.append({"id": "lantern_%d" % zi, "pos": Vector2(lp.x, lp.z), "icon": "lantern",
			"color": LANTERN_ON if on else LANTERN_OFF, "label": "등불 %d%s" % [zi + 1, " (켰어요)" if on else ""]})
		var ch = z.get("chest")
		if typeof(ch) == TYPE_DICTIONARY and _chests.has(String(ch.get("id", ""))) and (_chests[String(ch.get("id", ""))] as Node3D).visible:
			var cp := _c(ch.get("at"))
			pts.append({"id": "chest_%d" % zi, "pos": Vector2(cp.x, cp.z), "icon": "chest", "color": CHEST_BAND, "label": "보물 상자"})
		if zi < _cards.size() and _cards[zi] != null and (_cards[zi] as Node3D).visible:
			var kp := (_cards[zi] as Node3D).position
			pts.append({"id": "card_%d" % zi, "pos": Vector2(kp.x, kp.z), "icon": "card", "color": Color("#7a6fd6"), "label": "도감 카드"})
	for id in enemies:
		var en: IslandEnemy = enemies[id]
		var show := false
		if en.zone == zone_cur:
			var st: Dictionary = r.enemies.get(id, {}) if r else {}
			show = not st.is_empty() and EncounterRules.triggers(st)
		else:
			show = not lit.has(en.zone)
		if show:
			pts.append({"id": String(id), "pos": Vector2(en.position.x, en.position.z), "icon": "enemy", "color": Color("#7e57c2")})
	var bd: Dictionary = def.get("boss_door", {})
	if not bd.is_empty():
		var dp := _c(bd.get("at"))
		pts.append({"id": "boss_door", "pos": Vector2(dp.x, dp.z), "icon": "door", "color": Color("#8d7ab8"), "label": "보스 마당 문"})
	var g := guide_goal()
	if not g.is_empty():
		var gp: Vector3 = g["pos"]
		pts.append({"id": "goal", "pos": Vector2(gp.x, gp.z), "icon": "start", "color": Color("#ffd23f"), "goal": true})
	return {"title": String(def.get("title", "섬")), "bounds": _map_bounds(), "tex": _map_base(), "bg": Color("#bfe3f5"),
		"span": 28.0, "points": pts,
		"legend": "◆ 큰 등불   ● 흐림이   ■ 보물 상자·도감 카드·보스 문   ★ 다음 목표   흐린 곳은 아직 못 가는 구역"}
