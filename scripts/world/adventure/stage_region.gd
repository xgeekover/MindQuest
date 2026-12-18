class_name StageRegion
extends RegionBase
## 모험 스테이지 지역 (T-A1-05, ADR-016). 옆에서 보는 화면, 칸 기반 모터, 화면 버튼.
## 숨은 시험 스테이지만 쓴다(디버그 빌드에서만 등록, 마을 입구 없음):
##  - `adv_test`(A1): 달리고 뛰어 큰 등불에 닿으면 "도착" 표시만 한다(움직임 녹화 재생 기준이라 그대로 둔다).
##  - `adv_a2`(A2, 데이터에 play=true): 흐림이와 문제(EncounterCard), 하트·등불 기둥·가시덤불·낭떠러지,
##    빛 조각·등불 열매·힌트 깃털·통통 꽃·책 발판, 큰 등불에서 별 3개(StageResultPanel). 판 상태는 Adventure 서비스가 든다.
## A4: 콘텐츠 스테이지(adventure 팩, data.content=true)는 모험 지도에서 들어오고 모험 지도로 나간다.
##   최고 기록·보상은 Adventure.finish_stage가 맡는다. 구름 장화가 있으면 공중에서 한 번 더 뛴다.
##   모험 도감 카드(C)는 닿으면 줍는다(한 번 주우면 다음 판에도 없다).
## A5: 장치 — 무너지는 구름 발판(1초 서 있으면 꺼졌다가 3초 뒤 돌아옴), 데이터 벨트·바람 구멍(모터), 저울 발판(선 쪽 접시가 내려감).
##   도구 — 등불 랜턴이 있으면 숨은 발판이 보이고 밟힌다, 덩굴 장갑이 있으면 덩굴 벽을 오른다. 세계마다 색(StageBuilder 테마).
## 마을과 떨어진 곳(z=2000)에 짓는다. 마을 카메라·플레이어(PlayerController)는 쓰지 않으므로
## get_player()·get_rig()는 null이고, 들어가기·나가기는 아래에서 따로 한다.

const ORIGIN := Vector3(0, 0, 2000)

var stage: Dictionary
var grid: StageGrid
var player: AdvPlayer
var cam: SideCamera
var touch: TouchControls
var ui: CanvasLayer
var spawn_feet := Vector2.ZERO
var goal_feet := Vector2.ZERO
var goal_reached := false
var assist := false
var _status: Label
var _status_left := 0.0      # 0보다 크면 이 초가 지난 뒤 제목으로 돌아간다

## ---- A2 놀이(play=true일 때만) ----
var play := false
var props: StageProps
var enemies := {}            # id → AdvEnemy
var encounter: EncounterCard
var result_panel: StageResultPanel
var base_grid: StageGrid     # 문지기 벽을 세우기 전 지도(봇·도달 검사용)
var hud: HBoxContainer
var _hearts_label: Label
var _info_label: Label
var _shard_defs: Array = []  # [{id, feet, index}]
var _item_defs: Array = []   # [{id, kind, feet}] 열매·깃털·꽃·등불 기둥
var _mover_defs: Array = []
var _mover_frame := 0
var _hud_text := ""
const PICK_R := 0.3          # 빛 조각·물건 반폭(칸)

## ---- A5 장치 ----
const CLOUD_STEPS := 60          # 구름 발판: 밟고 1초 뒤 꺼짐
const CLOUD_STEPS_ASSIST := 86   # 도움 모드 1.43초(70% 빠르기)
const CLOUD_RETURN_STEPS := 180  # 꺼진 뒤 3초면 돌아옴(그 자리에 몸이 있으면 비킬 때까지 기다림)
const SCALE_SPEED := 1.6         # 저울 접시가 내려가는 빠르기(칸/초)
const SCALE_RETURN := 1.0        # 내리면 이 빠르기로 제자리로
var _clouds: Array = []          # [{cell: Vector2i, t: -1(그대로)|밟은 뒤 걸음, gone: 남은 걸음}]
var _cloud_index := {}           # Vector2i → _clouds 번호
var _winds: Array = []           # [Vector2i]
var _scale_defs: Array = []      # [{id, ax, ay, bx, by, w, drop, off}]


func _init(data: Dictionary, is_hidden: bool = true) -> void:
	stage = data
	region_id = String(data.get("id", "adv_test"))
	hidden = is_hidden
	name = "StageRegion"
	grid = StageGrid.parse(data.get("rows", []))
	spawn_feet = _feet(data.get("spawn", [1, 0]))
	goal_feet = _feet(data.get("goal", [1, 0]))
	# 도움 모드: 설정이 있으면 그대로, 없으면 1~2학년 켜짐(docs/adventure/01 §10, A4 설정은 모험 지도에 있다).
	assist = Adventure.assist_on()
	play = bool(data.get("play", false))
	# 등불 랜턴(A5): 콘텐츠 스테이지에서 가지고 있으면 숨은 발판이 처음부터 보인다(지도·봇 지도 모두).
	grid.reveal_hidden(is_content() and Adventure.has_lantern())
	for cy in grid.height:
		for cx in grid.width:
			match grid.tile_at(cx, cy):
				StageGrid.CLOUD:
					_cloud_index[Vector2i(cx, cy)] = _clouds.size()
					_clouds.append({"cell": Vector2i(cx, cy), "t": -1, "gone": 0})
				StageGrid.WIND:
					_winds.append(Vector2i(cx, cy))
	if play:
		_read_marks()


## 지도 글자 표시를 놀이 물건 목록으로 바꾼다. id는 "종류_열_줄"(같은 지도면 늘 같다).
func _read_marks() -> void:
	base_grid = grid.copy()
	for m in grid.marks:
		var kind := String(m["kind"])
		var id := "%s_%d_%d" % [kind, int(m["col"]), int(m["row"])]
		var feet := grid.cell_to_feet(int(m["col"]), int(m["row"]))
		match kind:
			"shard":
				_shard_defs.append({"id": id, "feet": feet, "index": _shard_defs.size()})
			"enemy", "gate":
				var letter := "G" if kind == "gate" else "E"
				var look := Adventure.enemy_look(String((stage.get("enemies", {}) as Dictionary).get(letter, "")))
				var e := AdvEnemy.new().setup(id, EncounterRules.GATE if kind == "gate" else EncounterRules.NORMAL, feet, look)
				e.set_meta("col", int(m["col"]))
				e.set_meta("row", int(m["row"]))
				enemies[id] = e
			_:
				_item_defs.append({"id": id, "kind": kind, "feet": feet})
	for d in stage.get("movers", []):
		var f := grid.cell_to_feet(int(d["cell"][0]), int(d["cell"][1]))
		_mover_defs.append({"id": String(d["id"]), "x": float(d["cell"][0]), "base_y": f.y,
			"w": float(d.get("w", 2)), "rise": float(d.get("rise", 3)), "period": float(d.get("period", 5.0))})
	for d in stage.get("scales", []):
		var a := grid.cell_to_feet(int(d["a"][0]), int(d["a"][1]))
		var b := grid.cell_to_feet(int(d["b"][0]), int(d["b"][1]))
		_scale_defs.append({"id": String(d["id"]), "ax": float(d["a"][0]), "ay": a.y, "bx": float(d["b"][0]), "by": b.y,
			"w": float(d.get("w", 2)), "drop": float(d.get("drop", 2)), "off": 0.0})


## 모험 지도에서 들어온 콘텐츠 스테이지인지(숨은 시험 방이 아니면)
func is_content() -> bool:
	return bool(stage.get("content", false))


## 나갈 때 갈 지역: 콘텐츠 스테이지는 모험 지도, 숨은 시험 방은 마을
func exit_region() -> String:
	return "adv_map" if is_content() else "town"


func _feet(cell) -> Vector2:
	return grid.cell_to_feet(int(cell[0]), int(cell[1]))


## 이 스테이지가 있는 세계(보스 방·콘텐츠 스테이지). 시험 방은 "".
func world_id() -> String:
	return String(stage.get("world", ""))


## 도구 능력을 모터에 맞춘다(콘텐츠 스테이지만): 구름 장화 2단 점프, 덩굴 장갑 오르기.
func _apply_tools() -> void:
	if player == null or not is_content():
		return
	player.motor.double_jump = Adventure.has_boots()
	player.motor.can_climb = Adventure.has_gloves()


func _ready() -> void:
	position = ORIGIN
	add_child(StageBuilder.build(grid, StageBuilder.theme_of(world_id())))
	if stage.has("goal"):   # 보스 방(A3)에는 큰 등불이 없다
		add_child(StageBuilder.goal_lantern(goal_feet))
	var sun := DirectionalLight3D.new()
	sun.name = "StageSun"
	sun.rotation_degrees = Vector3(-40, -25, 0)
	sun.light_energy = 0.75
	sun.shadow_enabled = false
	add_child(sun)
	if play:
		props = StageProps.new()
		props.shards = _shard_defs
		for it in _item_defs:
			match String(it["kind"]):
				"lantern":
					props.lanterns.append(it)
				"fruit":
					props.fruits.append(it)
				"feather":
					props.feathers.append(it)
				"flower":
					props.flowers.append(it)
				"codex":
					props.cards.append(it)
		props.movers = _mover_defs
		for c in _clouds:
			props.clouds.append(c["cell"])
		props.winds = _winds
		for d in _scale_defs:
			props.scale_pans.append({"id": String(d["id"]) + "_a", "x": d["ax"], "base_y": d["ay"], "w": d["w"]})
			props.scale_pans.append({"id": String(d["id"]) + "_b", "x": d["bx"], "base_y": d["by"], "w": d["w"]})
		add_child(props)
		for id in enemies:
			add_child(enemies[id])
	player = AdvPlayer.new()
	player.setup(grid, spawn_feet, assist)
	add_child(player)
	_apply_tools()
	if play:
		player.pre_step = _advance_movers
	player.stepped.connect(_on_stepped)
	cam = SideCamera.new()
	cam.stage_size = Vector2(grid.width, grid.height)
	add_child(cam)
	_build_ui()
	player.touch = touch
	cam.follow(player.motor.pos, player.motor.facing, 0.0, true)


func _build_ui() -> void:
	ui = CanvasLayer.new()
	ui.layer = 6
	ui.visible = false
	add_child(ui)
	touch = TouchControls.new()
	ui.add_child(touch)
	touch.exit_pressed.connect(_on_exit_pressed)
	_status = Label.new()
	_status.name = "StageStatus"
	_status.add_theme_font_size_override("font_size", 30)
	_status.add_theme_color_override("font_color", Color("#2b2b3a"))
	_status.add_theme_color_override("font_outline_color", Color.WHITE)
	_status.add_theme_constant_override("outline_size", 8)
	_status.position = Vector2(24, 18)
	_status.text = _title_text()
	ui.add_child(_status)
	if play:
		hud = HBoxContainer.new()
		hud.name = "StageHud"
		hud.position = Vector2(24, 62)
		hud.add_theme_constant_override("separation", 18)
		ui.add_child(hud)
		_hearts_label = _hud_label(Color("#e0446a"), 34)
		_hearts_label.name = "Hearts"
		hud.add_child(_hearts_label)
		_info_label = _hud_label(Color("#2b2b3a"), 28)
		_info_label.name = "Info"
		hud.add_child(_info_label)


func _hud_label(col: Color, size: int) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", Color.WHITE)
	l.add_theme_constant_override("outline_size", 8)
	return l


func _title_text() -> String:
	return String(stage.get("title", "시험 스테이지")) + (" · 도움 모드" if assist else "")


func get_player() -> PlayerController:
	return null


func get_rig() -> CameraRig:
	return null


## 창(문제 카드·결과)이 열리면 main이 false로 부른다. 스테이지 화면 글자·HUD·화면 버튼은
## 창보다 위 층(CanvasLayer 6)에 있으므로, 놀이 스테이지에서는 창이 떠 있는 동안 통째로 숨긴다.
func set_input_enabled(on: bool) -> void:
	if player:
		player.set_input_enabled(on)
	if touch:
		touch.set_enabled(on)
	if play and ui and is_current():
		ui.visible = on


func on_enter(_gate: String = "") -> void:
	goal_reached = false
	if play:
		start_run()
	player.respawn(spawn_feet)
	player.motor.last_safe = spawn_feet   # 지난번 마지막 발판이 남지 않게
	cam.follow(player.motor.pos, player.motor.facing, 0.0, true)
	cam.camera.current = true
	ui.visible = true
	say(_title_text())


func is_current() -> bool:
	var host := get_parent() as RegionHost
	return host != null and host.current == self


func on_exit() -> void:
	set_input_enabled(false)
	if ui:
		ui.visible = false
	# 문제 카드가 떠 있는 채로 나가면(지역 바꾸기) 다음 지역 위에 남지 않게 닫는다
	if encounter != null and is_instance_valid(encounter):
		encounter.close()
	encounter = null
	if play:
		# 중간에 나가면 이번 판(빛 조각·하트)만 사라진다. 푼 문제는 이미 저장됐다.
		Adventure.end_stage()


# ------------------------------------------------------------ A2 놀이

## 판을 처음부터 시작한다(들어올 때, "한 번 더")
func start_run() -> void:
	var es: Array = []
	for id in enemies:
		es.append({"id": id, "role": (enemies[id] as AdvEnemy).role})
	Adventure.start_stage({"id": region_id, "band": Game.band() if Game.has_profile() else 1,
		"topics": stage.get("topics", []), "spawn": spawn_feet, "enemies": es,
		"shards_placed": _shard_defs.size()}, assist)
	goal_reached = false
	if props:
		props.reset_all()
		for it in _item_defs:
			if String(it["kind"]) == "codex" and Adventure.codex_taken(region_id):
				props.hide_item(String(it["id"]))
	_apply_tools()
	for id in enemies:
		var e: AdvEnemy = enemies[id]
		e.apply_status(EncounterRules.ACTIVE, false)
		_set_gate_wall(e, e.role == EncounterRules.GATE)
	_mover_frame = 0
	player.motor.movers.clear()
	for d in _mover_defs:
		var st := StageProps.mover_state(d, 0)
		st["dx"] = 0.0
		st["dy"] = 0.0
		player.motor.movers.append(st)
	for d in _scale_defs:
		d["off"] = 0.0
		player.motor.movers.append({"x": d["ax"], "y": d["ay"], "w": d["w"], "dx": 0.0, "dy": 0.0})
		player.motor.movers.append({"x": d["bx"], "y": d["by"], "w": d["w"], "dx": 0.0, "dy": 0.0})
	for i in _clouds.size():
		_clouds[i]["t"] = -1
		_clouds[i]["gone"] = 0
		var c: Vector2i = _clouds[i]["cell"]
		grid.set_tile(c.x, c.y, StageGrid.CLOUD)
	if props:
		props.update_movers_visual(player.motor.movers)
	player.respawn(spawn_feet)
	player.motor.last_safe = spawn_feet
	_refresh_hud()


## 문지기가 서 있는 열을 발 높이부터 지도 꼭대기까지 막는다(뛰어넘을 수 없게). 열리면 걷는다.
func _set_gate_wall(e: AdvEnemy, on: bool) -> void:
	if e.role != EncounterRules.GATE:
		return
	var col := int(e.get_meta("col"))
	var cy0 := grid.height - 1 - int(e.get_meta("row"))
	for cy in range(cy0, grid.height):
		grid.set_tile(col, cy, StageGrid.SOLID if on else base_grid.tile_at(col, cy))


## 걸음 직전: 책 발판을 옮긴다(걸음 수로 정하므로 같은 입력이면 같은 결과)
func _advance_movers() -> void:
	if _mover_defs.is_empty() and _scale_defs.is_empty():
		return
	_mover_frame += 1
	_advance_scales()
	for i in _mover_defs.size():
		var st := StageProps.mover_state(_mover_defs[i], _mover_frame)
		var mv: Dictionary = player.motor.movers[i]
		mv["dx"] = float(st["x"]) - float(mv["x"])
		mv["dy"] = float(st["y"]) - float(mv["y"])
		mv["x"] = st["x"]
		mv["y"] = st["y"]
		mv["w"] = st["w"]
	if props:
		props.update_movers_visual(player.motor.movers)


## 저울 발판: 올라선 접시는 내려가고 맞은편은 같은 만큼 올라간다. 내리면 천천히 제자리로.
func _advance_scales() -> void:
	var m := player.motor
	for k in _scale_defs.size():
		var d: Dictionary = _scale_defs[k]
		var ia := _mover_defs.size() + 2 * k
		var ib := ia + 1
		if ia + 1 >= m.movers.size():
			return
		var off := float(d["off"])
		var drop := float(d["drop"])
		if m.on_ground and m.riding == ia:
			off = minf(drop, off + SCALE_SPEED * PlatformerMotor.DT)
		elif m.on_ground and m.riding == ib:
			off = maxf(-drop, off - SCALE_SPEED * PlatformerMotor.DT)
		else:
			off = move_toward(off, 0.0, SCALE_RETURN * PlatformerMotor.DT)
		d["off"] = off
		# 움직임 좌표는 위로 갈수록 y가 크다(책 발판과 같음): A 접시는 off만큼 내려가고(y-), B 접시는 그만큼 올라간다(y+).
		for pair in [[ia, float(d["ay"]) - off], [ib, float(d["by"]) + off]]:
			var mv: Dictionary = m.movers[pair[0]]
			mv["dx"] = 0.0
			mv["dy"] = float(pair[1]) - float(mv["y"])
			mv["y"] = pair[1]


## 저울 접시가 내려간 양(+: A 쪽이 내려감). 시험용.
func scale_offset(index: int = 0) -> float:
	return float(_scale_defs[index]["off"]) if index < _scale_defs.size() else 0.0


## 무너지는 구름 발판: 밟으면 세기 시작, 1초(도움 1.43초) 뒤 꺼지고 3초 뒤 돌아온다.
func _update_clouds() -> void:
	if _clouds.is_empty():
		return
	var m := player.motor
	if m.on_ground and m.riding < 0:
		var r := int(roundf(m.pos.y)) - 1
		for c in range(floori(m.pos.x - PlatformerMotor.HALF_W + PlatformerMotor.EPS), floori(m.pos.x + PlatformerMotor.HALF_W - PlatformerMotor.EPS) + 1):
			var key := Vector2i(c, r)
			if _cloud_index.has(key):
				var cl: Dictionary = _clouds[_cloud_index[key]]
				if int(cl["t"]) < 0 and int(cl["gone"]) == 0:
					cl["t"] = 0
	var limit := CLOUD_STEPS_ASSIST if assist else CLOUD_STEPS
	for i in _clouds.size():
		var cl: Dictionary = _clouds[i]
		var cell: Vector2i = cl["cell"]
		if int(cl["gone"]) > 0:
			cl["gone"] = int(cl["gone"]) - 1
			if int(cl["gone"]) == 0:
				if _body_over_cell(cell):
					cl["gone"] = 1     # 몸이 그 칸에 있으면 비킬 때까지
				else:
					grid.set_tile(cell.x, cell.y, StageGrid.CLOUD)
					cl["t"] = -1
					if props:
						props.set_cloud(i, 1.0)
		elif int(cl["t"]) >= 0:
			cl["t"] = int(cl["t"]) + 1
			if int(cl["t"]) >= limit:
				grid.set_tile(cell.x, cell.y, StageGrid.EMPTY)
				cl["t"] = -1
				cl["gone"] = CLOUD_RETURN_STEPS
				if props:
					props.set_cloud(i, 0.0)
			elif props:
				props.set_cloud(i, 1.0 - float(cl["t"]) / float(limit) * 0.6)


func _body_over_cell(cell: Vector2i) -> bool:
	var m := player.motor
	var ox := minf(m.pos.x + PlatformerMotor.HALF_W, cell.x + 1.0) - maxf(m.pos.x - PlatformerMotor.HALF_W, float(cell.x))
	var oy := minf(m.pos.y + PlatformerMotor.BODY_H, cell.y + 1.0) - maxf(m.pos.y, float(cell.y))
	return ox > 0.0 and oy > 0.0


## 구름 발판 i가 지금 있는지(시험용)
func cloud_present(i: int) -> bool:
	var c: Vector2i = _clouds[i]["cell"]
	return grid.tile_at(c.x, c.y) == StageGrid.CLOUD


func cloud_count() -> int:
	return _clouds.size()


func _play_step(events: Array) -> void:
	var run := Adventure.run
	if run == null:
		return
	var m := player.motor
	_update_clouds()
	# 다치기: 가시덤불(바로 직전 발판으로), 낭떠러지(모터가 이미 직전 발판으로 옮김). 도움 모드 낭떠러지는 하트 그대로.
	var hurt_reason := ""
	if "thorn" in events:
		hurt_reason = "thorn"
		player.respawn(m.last_safe)
	elif "pit" in events:
		hurt_reason = "pit"
	if hurt_reason != "":
		var h := run.hurt(hurt_reason)
		if bool(h["restart"]):
			player.respawn(run.checkpoint)
			m.last_safe = run.checkpoint
			say("다시 해 볼까요? 등불 기둥에서 하트 3개로 다시 시작해요", 4.0)
		elif int(h["lost"]) > 0:
			say("아야! 가시덤불은 조심해요" if hurt_reason == "thorn" else "앗, 떨어졌어요. 직전 발판에서 다시!", 3.0)
		Audio.play_sfx("wrong")
	# 통통 꽃: 꽃 칸에 서면 높이 튀어 오른다
	if m.on_ground:
		for it in _item_defs:
			if String(it["kind"]) == "flower" and absf(m.pos.x - it["feet"].x) < 0.5 and absf(m.pos.y - it["feet"].y) < 0.01:
				m.launch()
				Audio.play_sfx("pop")
				break
	# 줍기
	for sd in _shard_defs:
		if not run.shards.has(sd["id"]) and _overlaps(sd["feet"]):
			run.take_shard(sd["id"])
			props.hide_shard(int(sd["index"]))
			Audio.play_sfx("coin")
	for it in _item_defs:
		var id := String(it["id"])
		match String(it["kind"]):
			"lantern":
				if not run.lit.has(id) and _overlaps(it["feet"], 0.4, 1.8):
					run.light(id, it["feet"])
					props.set_lantern(id, true)
					say("등불 기둥을 켰어요! 여기서 다시 시작할 수 있어요", 3.0)
					Audio.play_sfx("achievement")
			"fruit":
				if not run.taken.has(id) and _overlaps(it["feet"]):
					var before := run.hearts
					run.eat_fruit(id)
					props.hide_item(id)
					say("등불 열매! 하트가 하나 늘었어요" if run.hearts > before else "등불 열매! 하트는 이미 가득해요", 2.0)
					Audio.play_sfx("coin")
			"feather":
				if not run.taken.has(id) and _overlaps(it["feet"]):
					run.take_feather(id)
					props.hide_item(id)
					say("힌트 깃털! 다음 문제에서 보기 하나를 지워 줘요", 3.0)
					Audio.play_sfx("coin")
			"codex":
				if props.item_visible(id) and _overlaps(it["feet"], PICK_R, 1.0):
					props.hide_item(id)
					if Adventure.take_codex(region_id):
						say("모험 도감 카드를 주웠어요!", 3.0)
						Audio.play_sfx("achievement")
	# 흐림이
	if encounter == null and result_panel == null:
		for id in enemies:
			var e: AdvEnemy = enemies[id]
			if EncounterRules.triggers(run.enemies.get(id, {})) and e.touches(m.pos.x, m.pos.y, PlatformerMotor.HALF_W, PlatformerMotor.BODY_H, 0.12 if e.role == EncounterRules.GATE else 0.0):
				start_encounter(id)
				break
	_refresh_hud()


func _overlaps(feet: Vector2, hw: float = PICK_R, h: float = 0.8) -> bool:
	var m := player.motor
	var ox := minf(m.pos.x + PlatformerMotor.HALF_W, feet.x + hw) - maxf(m.pos.x - PlatformerMotor.HALF_W, feet.x - hw)
	var oy := minf(m.pos.y + PlatformerMotor.BODY_H, feet.y + 0.1 + h) - maxf(m.pos.y, feet.y + 0.1)
	return ox > 0.0 and oy > 0.0


func _main() -> Node:
	var n := get_parent()
	while n != null and not n.has_method("open_modal"):
		n = n.get_parent()
	return n


## 흐림이와 만남: 세상이 멈추고 문제 카드가 뜬다
func start_encounter(id: String) -> EncounterCard:
	if encounter != null or not enemies.has(id):
		return encounter
	set_input_enabled(false)
	encounter = EncounterCard.new(id, (enemies[id] as AdvEnemy).role)
	encounter.resolved.connect(_on_encounter_resolved)
	encounter.closed.connect(func(): encounter = null)
	var mn := _main()
	if mn:
		mn.open_modal(encounter)
	else:
		ui.add_child(encounter)
	return encounter


func _on_encounter_resolved(id: String, status: String) -> void:
	var e: AdvEnemy = enemies.get(id)
	if e == null:
		return
	e.apply_status(status)
	if e.role == EncounterRules.GATE and not EncounterRules.blocks(Adventure.run.enemies.get(id, {})):
		_set_gate_wall(e, false)
		say("큰 흐림이가 길을 열어 줬어요!", 3.0)
	elif status == EncounterRules.FRIEND:
		say("반짝이가 빛 조각 3개를 줬어요!", 3.0)
	elif status == EncounterRules.PASSED:
		say("흐림이가 졸면서 길을 비켜 줬어요", 3.0)
	_refresh_hud()
	if _main() == null:
		set_input_enabled(true)


func _finish_stage() -> void:
	var sc := Adventure.finish_stage()
	set_input_enabled(false)
	result_panel = StageResultPanel.new(sc, String(stage.get("title", "")), "모험 지도로" if is_content() else "마을로")
	result_panel.chose.connect(_on_result_chose)
	result_panel.closed.connect(func(): result_panel = null)
	var mn := _main()
	if mn:
		mn.open_modal(result_panel)
	else:
		ui.add_child(result_panel)


func _on_result_chose(action: String) -> void:
	if action == "again":
		start_run()
		say(_title_text())
		if _main() == null:
			set_input_enabled(true)
	else:
		_on_exit_pressed()


func hud_text() -> String:
	return _hud_text


func _refresh_hud() -> void:
	var run := Adventure.run
	if run == null or _hearts_label == null:
		return
	var hearts := ""
	for i in AdventureRun.MAX_HEARTS:
		hearts += "♥" if i < run.hearts else "♡"
	var info := "빛 조각 %d/%d   흐림이 %d/%d" % [run.shards_got(), run.shards_total(), run.friends(), run.enemies.size()]
	if run.feathers > 0:
		info += "   힌트 깃털 %d" % run.feathers
	var t := hearts + "  " + info
	if t == _hud_text:
		return
	_hud_text = t
	_hearts_label.text = hearts
	_info_label.text = info


func _on_exit_pressed() -> void:
	var host := get_parent() as RegionHost
	if host:
		host.switch_to(exit_region(), "from_stage" if is_content() else "")


func _on_stepped(events: Array) -> void:
	if "jump" in events:
		Audio.play_sfx("pop")
	if play:
		_play_step(events)
		if "bubble" in events:
			say("거품이 직전 발판으로 데려다줬어요", 3.0)
		if not goal_reached and InputReplay.is_at_goal(player.motor.pos, goal_feet):
			goal_reached = true
			_finish_stage()
		return
	if "bubble" in events:
		say("거품이 직전 발판으로 데려다줬어요", 3.0)
	elif "pit" in events:
		say("앗, 떨어졌어요. 직전 발판에서 다시!", 3.0)
	if not goal_reached and InputReplay.is_at_goal(player.motor.pos, goal_feet):
		goal_reached = true
		say("큰 등불에 닿았어요!")
		Audio.play_sfx("achievement")


## 윗줄 안내. secs가 0이면 계속 보이고, 아니면 그 시간 뒤 스테이지 이름으로 돌아간다.
func say(text: String, secs: float = 0.0) -> void:
	_status.text = text
	_status_left = secs


func status_text() -> String:
	return _status.text if _status else ""


func _process(delta: float) -> void:
	if _status_left > 0.0:
		_status_left -= delta
		if _status_left <= 0.0:
			_status.text = _title_text()
	if player == null or player.motor == null:
		return
	cam.follow(player.motor.pos, player.motor.facing, delta)


## 성능 측정·화면 확인용: 지형 MultiMesh 개수
func terrain_parts() -> int:
	var t := get_node_or_null("Terrain")
	return t.get_child_count() if t else 0
