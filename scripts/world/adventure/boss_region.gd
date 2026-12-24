class_name BossRegion
extends StageRegion
## 보스 방 지역 (T-A3-01~04, docs/adventure/01 §7.4). StageRegion의 옆 화면·모터·화면 버튼을 그대로 쓰고,
## 흐림이·빛 조각 대신 보스 뭉게셈(AdvBoss), 안개 공(BossArena), 안개 게이지(BossHud)를 둔다.
## 흐름: 피하기 구간(학년군별 6·7·8초) → 뭉게셈이 지쳐 내려앉음(잠깐) → 특별 문제 카드(BossCard) → 다시 피하기 …
##  - 안개 공에 맞으면 하트 1개(AdventureRun.hurt("boss_puff")). 하트가 다 떨어지면 피하기 구간만 처음부터, 걷힌 칸은 그대로.
##  - 도움 모드는 피하기 구간 없이 문제만 이어서 낸다.
##  - 게이지를 다 걷으면 뭉게셈이 친구가 되고 BossWinPanel. 보상(A4)은 Adventure가 주고 창에 보여 준다.
## 진행은 걸음(AdvPlayer.stepped) 단위라 같은 입력이면 같은 결과다(테스트는 step_once로 직접 진행).

const LAND_STEPS := 45       # 내려앉는 동안(0.75초) 문제 카드를 늦게 띄운다
const BETWEEN_STEPS := 20    # 도움 모드에서 문제와 문제 사이

var arena: BossArena
var boss_node: AdvBoss
var boss_hud: BossHud
var card: BossCard
var win_panel: BossWinPanel
var boss_feet := Vector2.ZERO
var dodge_left := 0
var land_left := 0
var _balls: Array = []       # MeshInstance3D 안개 공(미리 만들어 둠)
var _shadows: Array = []     # 떨어지는 공 그림자
var _ball_mat: StandardMaterial3D


func _init(data: Dictionary, is_hidden: bool = true) -> void:
	super._init(data, is_hidden)
	name = "BossRegion"
	boss_feet = grid.cell_to_feet(int(data["boss"][0]), int(data["boss"][1]))


func _ready() -> void:
	super._ready()
	var kind := String(stage.get("boss_enemy", "mungesem"))
	var look := String(Adventure.boss_info(kind).get("look", "mungesem"))
	arena = BossArena.new(_band(), spawn_feet.y, 1.0, float(grid.width - 1), boss_feet.x + 0.5, look)
	boss_node = AdvBoss.new().setup(boss_feet, look)
	add_child(boss_node)
	_ball_mat = StandardMaterial3D.new()
	_ball_mat.albedo_color = Color("#b8b2d6")
	_ball_mat.emission_enabled = true
	_ball_mat.emission = Color("#8d86ad")
	_ball_mat.emission_energy_multiplier = 0.25
	_ball_mat.roughness = 1.0
	var shadow_mat := StandardMaterial3D.new()
	shadow_mat.albedo_color = Color(0.25, 0.22, 0.35, 0.45)
	shadow_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	shadow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for i in BossArena.MAX_BALLS:
		var b := MeshKit.sphere(0.5, Color("#b8b2d6"), Vector3.ZERO, 0.0, 12)
		b.name = "FogBall%d" % i
		b.material_override = _ball_mat
		b.visible = false
		add_child(b)
		_balls.append(b)
		var sh := MeshKit.cylinder(0.5, 0.04, Color.BLACK, Vector3.ZERO, -1.0, 16)
		sh.name = "FogShadow%d" % i
		sh.material_override = shadow_mat
		sh.visible = false
		add_child(sh)
		_shadows.append(sh)


func _band() -> int:
	return Game.band() if Game.has_profile() else 1


func _build_ui() -> void:
	super._build_ui()
	boss_hud = BossHud.new()
	boss_hud.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	boss_hud.position = Vector2(-260, 14)
	boss_hud.custom_minimum_size = Vector2(520, 0)
	ui.add_child(boss_hud)
	_status.position = Vector2(24, 132)
	# 콘텐츠 보스 방(A4)은 놀이 데이터(play=true)라 스테이지 글자(빛 조각·흐림이)가 생긴다.
	# 보스 방에는 빛 조각·흐림이가 없고 하트는 보스 HUD가 보여 주므로 숨긴다(게이지와 겹치지 않게).
	if hud:
		hud.visible = false


func set_input_enabled(on: bool) -> void:
	super.set_input_enabled(on)
	if ui and is_current():
		ui.visible = on


func on_enter(gate: String = "") -> void:
	super.on_enter(gate)
	start_fight()


func on_exit() -> void:
	super.on_exit()
	Adventure.end_stage()


## 싸움을 처음부터(들어올 때, "한 번 더")
func start_fight() -> void:
	Adventure.start_boss({"id": region_id, "world": String(stage.get("world", region_id)), "band": _band(),
		"boss_enemy": String(stage.get("boss_enemy", "mungesem")),
		"topics": stage.get("topics", []), "spawn": spawn_feet}, assist)
	boss_node.set_clear_ratio(0.0)
	player.respawn(spawn_feet)
	player.motor.last_safe = spawn_feet
	if String(Adventure.boss["phase"]) == BossRules.DODGE:
		_start_dodge()
	else:
		_start_landing(BETWEEN_STEPS)
		say(_title_text(), 4.0)
	_refresh_boss_hud()


func _start_dodge() -> void:
	arena.reset()
	dodge_left = BossRules.dodge_steps(_band())
	land_left = 0
	boss_node.rise()
	say("안개 공이 와요! 굴러오면 뛰고, 그림자는 비켜요", 4.0)
	_sync_balls()


func _start_landing(steps: int = LAND_STEPS) -> void:
	arena.clear_balls()
	_sync_balls()
	land_left = steps
	boss_node.land()
	if not assist:
		say(Josa.i(Adventure.boss_name()) + " 지쳐서 내려앉았어요!", 3.0)


## 지역 전환(페이드) 중인가
func _arriving() -> bool:
	var host := get_parent() as RegionHost
	return host != null and host.busy


func phase() -> String:
	return String(Adventure.boss.get("phase", "")) if Adventure.has_boss() else ""


func _on_stepped(events: Array) -> void:
	if "jump" in events:
		Audio.play_sfx("pop")
	if not Adventure.has_boss() or card != null or win_panel != null:
		return
	# 들어오는 화면 전환(페이드)이 끝나기 전에는 안개 공도 피하기 시간도 멈춘다.
	# 화면이 어두운 동안 공에 맞거나 피하기 시간이 줄지 않게.
	if _arriving():
		return
	var run := Adventure.run
	match phase():
		BossRules.DODGE:
			var ev := arena.step(player.motor.pos, PlatformerMotor.HALF_W, PlatformerMotor.BODY_H)
			if "hit" in ev:
				var h := run.hurt("boss_puff")
				Audio.play_sfx("wrong")
				if bool(h["restart"]):
					Adventure.boss_hearts_out()
					player.respawn(spawn_feet)
					_start_dodge()
					say("하트가 다 떨어졌어요. 걷힌 안개는 그대로! 피하기만 다시 해요", 4.0)
				else:
					say("아야! 안개 공에 맞았어요", 2.0)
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
	_refresh_boss_hud()


## 특별 문제 카드: 세상이 멈추고 뜬다
func open_card() -> BossCard:
	if card != null or phase() != BossRules.QUESTION:
		return card
	set_input_enabled(false)
	card = BossCard.new()
	card.resolved.connect(_on_card_resolved)
	card.closed.connect(func(): card = null)
	var mn := _main()
	if mn:
		mn.open_modal(card)
	else:
		ui.add_child(card)
	return card


func _on_card_resolved(_outcome: String) -> void:
	var b: Dictionary = Adventure.boss
	boss_node.set_clear_ratio(float(b.get("cleared", 0)) / maxf(1.0, float(b.get("total", 1))))
	_refresh_boss_hud()
	if BossRules.is_won(b):
		_win.call_deferred()
		return
	if phase() == BossRules.DODGE:
		_start_dodge()
	else:
		_start_landing(BETWEEN_STEPS)
	if _main() == null:
		set_input_enabled(true)


func _win() -> void:
	boss_node.befriend()
	say(Josa.i(Adventure.boss_name()) + " 웃었어요!", 0.0)
	set_input_enabled(false)
	var b: Dictionary = Adventure.boss
	var sm := {"total": int(b["total"]), "right": int(b["right"]), "helped": int(b["helped"])}
	if is_content():
		sm["back"] = "모험 지도로"
		if not Adventure.last_boss_reward.is_empty():
			sm["reward"] = Adventure.last_boss_reward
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
		say(_title_text())
		if _main() == null:
			set_input_enabled(true)
	else:
		_on_exit_pressed()


func _refresh_boss_hud() -> void:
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


## 안개 공·그림자 모습을 계산 결과에 맞춘다
func _sync_balls() -> void:
	var balls: Array = arena.balls if arena else []
	var si := 0
	for i in _balls.size():
		var mi: MeshInstance3D = _balls[i]
		if i < balls.size():
			var b: Dictionary = balls[i]
			mi.visible = true
			mi.position = Vector3(float(b["x"]), float(b["y"]), 0.0)
			mi.scale = Vector3.ONE * (float(b["r"]) / 0.5)
			if String(b["kind"]) == "drop" and si < _shadows.size():
				var sh: MeshInstance3D = _shadows[si]
				sh.visible = true
				sh.position = Vector3(float(b["x"]), arena.floor_y + 0.03, 0.0)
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
	return String(stage.get("title", "보스 방")) + (" · 도움 모드" if assist else "")
