class_name MakerPlay
extends Node3D
## 공방 섬 놀이 판(M3, docs/maker/PLAN_MAKER.md §5.3·§7). 만드는 판(MakerRegion)의 땅·그림을 그대로 쓰고
## 캐릭터·흐림이·등불·상자·도착을 붙인다. 섬 탐험(IslandRegion)은 고치지 않고 부품(LandPlayer·IslandEnemy·EncounterCard)만 쓴다.
## - 흐림이 문제는 노는 아이의 학년군과 섬 과목의 주제로 나온다(옆 시점과 같은 만남 규칙·적응형 난이도).
##   판 id가 콘텐츠 스테이지가 아니라서 모험 기록·별·코인은 남지 않는다(문제 푼 기록은 학습 기록에 남음).
## - 등불은 다시 시작 자리(닿으면 켜짐), 안개 바다에 빠지면 마지막 등불(없으면 시작)로.
## - 큰 흐림이는 문제를 맞히면 비켜선다. 도착 깃발에 닿으면 끝(finished).
## - M4 함정: 가시 덤불·안개 공에 닿으면 하트 하나(AdventureRun.hurt, 도움 모드면 그대로), 조금 전 안전한 자리로 돌아간다.
##   하트가 다 떨어지면 마지막 등불에서 다시(하트는 다시 가득). 벌점·코인 없음(ADR-005).
##   사라지는 구름 발판은 밟고 2초 뒤 사라지고 5초 뒤 다시 나온다(땅의 blockers 칸). 안개 공은 길을 일정한 빠르기로 오간다.
##   모두 물리 걸음(1/60초) 시간으로만 움직여 같은 입력이면 같은 결과다.
## - 순간이동 문: 한쪽 문에 닿으면 다른 쪽 문으로. 문에서 벗어나야 다시 쓸 수 있다.
## - 보스 문: 도착 대신. 닿으면 친구가 된 보스가 특별 문제 세 개를 낸다(문지기 규칙). 다 맞히면 섬 끝.
##   진짜 보스 마당(IslandBossRegion)은 모험 보스 기록을 바꾸므로 쓰지 않는다(공방 섬은 모험 기록을 남기지 않음).
## mode: "test"(해 보기) · "clear"(완성하기: 시작에서 도착까지) · "play"(완성 섬 놀기)

signal finished(result: Dictionary)
signal quit_requested

const RUN_ID := "maker_play"
const TOUCH := 1.1
const LAMP_ON := Color("#ffd54f")
const BALL_SPEED := 2.4        # 안개 공 빠르기(칸/초)
const CLOUD_SHAKE := 2.0       # 밟고 이만큼 뒤 사라짐
const CLOUD_BACK := 5.0        # 사라지고 이만큼 뒤 다시
const HURT_COOL := 1.2         # 다친 뒤 이만큼은 다시 다치지 않음
const SAFE_GAP := 1.6          # 안전한 자리: 함정에서 이만큼 떨어진 땅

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
var thorns: Array = []       # [Vector3 칸 바닥 가운데]
var balls: Array = []        # [{"a": Vector3, "d": Vector3, "len": float, "t": float, "node": MeshInstance3D}]
var clouds: Array = []       # [{"cell": Vector3i, "node": Node3D, "state": "solid"|"shaking"|"gone", "t": float}]
var portals: Array = []      # [[Vector3, Vector3]]
var boss_at := Vector3.INF   # 보스 문(있으면 도착 대신)
var boss_n := 0
var boss_node: AdvBoss
var boss_cleared := 0
var hits := 0
var _hurt_cool := 0.0
var _safe := Vector3.ZERO
var _portal_lock := false
var _boss_lock := false
var _boss_next := false
var respawn := Vector3.ZERO
var encounter: EncounterCard
var done := false
var falls := 0
var _input_on := true
var _ui: CanvasLayer
var _msg: Label
var _info: Label
var _msg_left := 0.0
## Q5: 판 설정 덮어쓰기(복습 숲: id·복습 열쇠·채우기 주제)
var stage_override := {}


## 섬 과목의 주제(학년군별). 수학·디지털·과학은 그 섬 세 스테이지 주제, 섞기는 셋 모두.
## 학년 거르기(Q4 grade_min)는 Adventure.start_stage에서 한 번에 한다.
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
	var still := Node3D.new()   # 움직이지 않는 거리(시작·도착·표지판 기둥·가시·보스 문·순간이동 문)는 한 메시로 굽는다(M4 성능)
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
				_no_shadow(en)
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
			MakerCatalog.P_GOAL:
				goal = at
				_still(still, p)
			MakerCatalog.P_BOSS_DOOR:
				boss_at = at
				boss_n = clampi(int(p.get("n", 0)), 0, MakerCatalog.BOSS_LOOKS.size() - 1)
				_still(still, p)
				var holder := Node3D.new()
				holder.name = "BossSpot"
				holder.position = at + Vector3(0, 1.2, 0)
				holder.scale = Vector3.ONE * 0.45
				add_child(holder)
				boss_node = AdvBoss.new().setup(Vector2.ZERO, String(MakerCatalog.BOSS_LOOKS[boss_n]))
				boss_node.hover = 3.4
				holder.add_child(boss_node)
				for q in MakerCatalog.BOSS_QUESTIONS:
					stage_enemies.append({"id": "boss%d" % (q + 1), "role": EncounterRules.GATE})
			MakerCatalog.P_THORN:
				_still(still, p)
				thorns.append(at)
			MakerCatalog.P_FOG_BALL:
				var node := MakerProps.build(p)
				add_child(node)
				var b := MakerRules.v3(p.get("b", p["a"]))
				var d := Vector3(b - a)
				balls.append({"a": at, "d": d, "len": d.length(), "t": 0.0, "node": node.get_node("Ball")})
			MakerCatalog.P_CLOUD:
				var node := MakerProps.build(p)
				add_child(node)
				land.blockers[a] = true
				clouds.append({"cell": a, "node": node, "state": "solid", "t": 0.0})
			MakerCatalog.P_PORTAL:
				_still(still, p)
				var b := MakerRules.v3(p.get("b", p["a"]))
				portals.append([at, Vector3(b.x + 0.5, b.y, b.z + 0.5)])
			MakerCatalog.P_START:
				_still(still, p)
			MakerCatalog.P_SIGN:
				_still(still, p)
				var t := MakerProps.sign_label(int(p.get("n", 0)))
				t.position += at
				add_child(t)
	if still.get_child_count() > 0:
		var baked := BlockKit.bake_blocks(still)
		baked.name = "PlayStill"
		add_child(baked)
	else:
		still.free()
	var band := Game.band() if Game.has_profile() else 1
	var stage := {"id": RUN_ID, "band": band, "topics": topics_for(map.subject, band), "enemies": stage_enemies}
	stage.merge(stage_override, true)
	if Array(stage.get("topics", [])).is_empty():
		stage["topics"] = topics_for(map.subject, band)
	Adventure.start_stage(stage, Adventure.assist_on())
	player = LandPlayer.new()
	player.land = land
	player.bounds_center = region.global_position
	player.bounds_radius = 1.0e9
	player.position = respawn
	_safe = respawn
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


static func _still(still: Node3D, p: Dictionary) -> void:
	var sub := MakerProps.parts_of(p)
	sub.position = MakerProps.origin(p)
	still.add_child(sub)


## 공방 흐림이는 그림자를 그리지 않는다(거리가 많은 섬의 그리기 호출 줄이기, M4). 섬 탐험의 흐림이는 그대로.
static func _no_shadow(n: Node) -> void:
	for g in n.find_children("*", "GeometryInstance3D", true, false):
		(g as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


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
	if step_traps(delta, p):
		return
	if _use_portal(p):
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
	if boss_at != Vector3.INF:
		if _boss_lock and not _near(boss_at, p):
			_boss_lock = false
		if not _boss_lock and _near(boss_at, p):
			start_boss_question()
			return
	region.view.focus(p)


func _near(at: Vector3, p: Vector3) -> bool:
	return Vector2(at.x - p.x, at.z - p.z).length() < TOUCH and absf(at.y - p.y) < 1.5


# ================================================================ 함정·순간이동 문(M4)

## 한 걸음: 안개 공·구름을 움직이고, 함정에 닿았으면 다친다(true = 이번 걸음은 여기서 끝).
func step_traps(delta: float, p: Vector3) -> bool:
	_hurt_cool = maxf(0.0, _hurt_cool - delta)
	for b in balls:
		b["t"] = float(b["t"]) + delta
		(b["node"] as Node3D).position = Vector3(0, MakerProps.BALL_R, 0) + ball_offset(b)
	_step_clouds(delta, p)
	if _hurt_cool <= 0.0:
		for t in thorns:
			if touches_thorn(t, p):
				hurt("thorn")
				return true
		for b in balls:
			if touches_ball(b, p):
				hurt("boss_puff")
				return true
	if player.motor.on_floor and _far_from_traps(p):
		_safe = p
	return false


## 안개 공이 a에서 떨어진 자리(길을 오가는 왕복, 시간으로만 정해짐)
static func ball_offset(b: Dictionary) -> Vector3:
	var ln := float(b["len"])
	if ln <= 0.0:
		return Vector3.ZERO
	var s := fmod(float(b["t"]) * BALL_SPEED, ln * 2.0)
	var f := (s if s <= ln else ln * 2.0 - s) / ln
	return (b["d"] as Vector3) * f


static func touches_thorn(t: Vector3, p: Vector3) -> bool:
	return absf(t.x - p.x) < 0.75 and absf(t.z - p.z) < 0.75 and p.y > t.y - 0.3 and p.y < t.y + 0.7


static func touches_ball(b: Dictionary, p: Vector3) -> bool:
	var c: Vector3 = b["a"] + ball_offset(b)
	return Vector2(c.x - p.x, c.z - p.z).length() < MakerProps.BALL_R + 0.35 and p.y > c.y - 0.5 and p.y < c.y + 0.9


func _far_from_traps(p: Vector3) -> bool:
	for t in thorns:
		if Vector2(t.x - p.x, t.z - p.z).length() < SAFE_GAP and absf(t.y - p.y) < 2.0:
			return false
	for b in balls:
		var c: Vector3 = b["a"]
		var e: Vector3 = c + (b["d"] as Vector3)
		var seg := Geometry3D.get_closest_point_to_segment(Vector3(p.x, c.y, p.z), c, e)
		if Vector2(seg.x - p.x, seg.z - p.z).length() < SAFE_GAP and absf(c.y - p.y) < 2.0:
			return false
	for c in clouds:
		if Vector3i(floori(p.x), roundi(p.y) - 1, floori(p.z)) == c["cell"]:
			return false   # 구름 위는 사라질 수 있어 안전한 자리가 아니다
	return true


## 가시·안개 공에 다쳤다. 도움 모드면 하트는 그대로, 아니면 하나 잃고 다 떨어지면 마지막 등불에서 다시.
func hurt(reason: String) -> Dictionary:
	_hurt_cool = HURT_COOL
	hits += 1
	var r := Adventure.run
	var what := "가시 덤불에 찔렸어요" if reason == "thorn" else "안개 공에 맞았어요"
	Audio.play_sfx("click")
	if r == null or r.assist:
		player.teleport_local(_safe)
		say("앗, %s. 도움 모드라 하트는 그대로예요." % what, 3.0)
		_refresh_info()
		return {"lost": 0, "restart": false}
	var res := r.hurt(reason)
	if res.get("restart", false):
		player.teleport_local(respawn)
		_safe = respawn
		say("하트가 다 떨어졌어요. %s 다시 해요. 하트는 다시 가득!" % ("마지막 등불에서" if _any_lit() else "처음 자리에서"), 4.0)
	else:
		player.teleport_local(_safe)
		say("앗, %s! 하트가 %d개 남았어요." % [what, r.hearts], 3.0)
	_refresh_info()
	return res


func _player_in(cell: Vector3i) -> bool:
	var p := player.position
	return absf(p.x - (cell.x + 0.5)) < 0.85 and absf(p.z - (cell.z + 0.5)) < 0.85 and p.y < cell.y + 1.0 and p.y + 1.8 > cell.y


func standing_on(cell: Vector3i, p: Vector3) -> bool:
	return player.motor.on_floor and floori(p.x) == cell.x and floori(p.z) == cell.z and absf(p.y - (cell.y + 1)) < 0.15


func _step_clouds(delta: float, p: Vector3) -> void:
	for c in clouds:
		var cell: Vector3i = c["cell"]
		var node: Node3D = c["node"]
		match String(c["state"]):
			"solid":
				if standing_on(cell, p):
					c["state"] = "shaking"
					c["t"] = 0.0
			"shaking":
				c["t"] = float(c["t"]) + delta
				var t := float(c["t"])
				node.visible = t < CLOUD_SHAKE - 0.8 or int(t * 8.0) % 2 == 0
				if t >= CLOUD_SHAKE:
					c["state"] = "gone"
					c["t"] = 0.0
					node.visible = false
					region.land.blockers.erase(cell)
			"gone":
				c["t"] = float(c["t"]) + delta
				if float(c["t"]) >= CLOUD_BACK and not _player_in(cell):
					c["state"] = "solid"
					c["t"] = 0.0
					node.visible = true
					region.land.blockers[cell] = true


func cloud_state(i: int) -> String:
	return String(clouds[i]["state"]) if i >= 0 and i < clouds.size() else ""


func _use_portal(p: Vector3) -> bool:
	if portals.is_empty():
		return false
	if _portal_lock:
		var near := false
		for pr in portals:
			for e in pr:
				if Vector2(e.x - p.x, e.z - p.z).length() < 1.6 and absf(e.y - p.y) < 1.5:
					near = true
		if not near:
			_portal_lock = false
		return false
	for pr in portals:
		for i in 2:
			if _near(pr[i], p):
				player.teleport_local(pr[1 - i])
				_portal_lock = true
				say("순간이동 문으로 건너왔어요!", 2.0)
				Audio.play_sfx("achievement")
				return true
	return false


# ================================================================ 보스 문(M4)

## 보스가 내는 특별 문제(문지기 규칙: 틀리면 힌트·쉬운 문제·미미 도움). 다 맞히면 섬 끝.
func start_boss_question() -> EncounterCard:
	if encounter != null or done or Adventure.run == null or boss_cleared >= MakerCatalog.BOSS_QUESTIONS:
		return encounter
	_boss_lock = true
	var id := "boss%d" % (boss_cleared + 1)
	set_input_enabled(false)
	encounter = EncounterCard.new(id, EncounterRules.GATE)
	encounter.resolved.connect(_on_boss_resolved)
	encounter.closed.connect(func():
		encounter = null
		if done:
			return
		if boss_cleared >= MakerCatalog.BOSS_QUESTIONS:
			finish()
		elif _boss_next:
			_boss_next = false
			start_boss_question.call_deferred()
		else:
			set_input_enabled(true))
	var mn := _main()
	if mn:
		mn.open_modal(encounter)
	else:
		_ui.add_child(encounter)
	encounter.set_title("%s 문제를 냈어요 (%d/%d)" % [Josa.i(boss_name()), boss_cleared + 1, MakerCatalog.BOSS_QUESTIONS])
	return encounter


func boss_name() -> String:
	return String(MakerCatalog.BOSS_NAMES[boss_n])


func _on_boss_resolved(id: String, _status: String) -> void:
	var r := Adventure.run
	if r == null or EncounterRules.blocks(r.enemies.get(id, {})):
		return
	boss_cleared += 1
	if boss_node:
		boss_node.set_clear_ratio(float(boss_cleared) / float(MakerCatalog.BOSS_QUESTIONS))
	if boss_cleared >= MakerCatalog.BOSS_QUESTIONS:
		if boss_node:
			boss_node.befriend()
		say("%s 활짝 웃어요. 섬을 끝까지 왔어요!" % Josa.i(boss_name()), 4.0)
	else:
		_boss_next = true
	_refresh_info()


func _process(delta: float) -> void:
	# 문제 창이 떠 있는 동안 위 띠·점프 단추를 숨긴다(창 제목을 가리지 않게)
	if _ui:
		for nm in ["PlayTop", "PlayJump"]:
			var c := _ui.find_child(nm, true, false) as Control
			if c:
				c.visible = encounter == null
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
	var res := {"mode": mode, "stars": stars_found(), "chests": chests.size(), "friends": friends(), "enemies": enemies.size(), "falls": falls,
		"hits": hits, "boss": boss_at != Vector3.INF and boss_cleared >= MakerCatalog.BOSS_QUESTIONS}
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
	# Q6: 복습 숲은 섬 이름 대신 "오늘의 복습 숲"
	var head := "오늘의 복습 숲" if String(stage_override.get("id", "")) == ReviewForest.RUN_ID else MakerCatalog.title_text(map.title)
	var hl := UiTheme.label(head, 2, "ink", "bold")
	hl.name = "PlayTitle"
	v.add_child(hl)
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
	if (not thorns.is_empty() or not balls.is_empty()) and Adventure.run:
		parts.append("하트 %d/%d" % [Adventure.run.hearts, AdventureRun.MAX_HEARTS])
	if boss_at != Vector3.INF:
		parts.append("보스 문제 %d/%d" % [boss_cleared, MakerCatalog.BOSS_QUESTIONS])
	_info.text = " · ".join(PackedStringArray(parts)) if not parts.is_empty() else "도착 깃발을 찾아 가요"


func say(text: String, secs: float = 3.0) -> void:
	if _msg:
		_msg.text = text
	_msg_left = secs


## 처음 자리에서 다시(흐림이·등불·상자도 처음으로)
func restart() -> void:
	region.restart_play()
