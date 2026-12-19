extends Node
## gif_capture.gd가 띄우는 녹화 시나리오. 임시 저장소(user://gifcap)를 쓰고 끝나면 지운다.
## 버튼은 실제 버튼의 pressed 신호로 누르고, 화면에는 그림 커서를 그려 어디를 눌렀는지 보여 준다.

var out_dir := "user://gifs"
var main
var _rec := ""
var _frame := 0
var _cursor: Polygon2D
var _layer: CanvasLayer
## 모험 녹화: 물리 걸음마다 주인공 입력을 정해 준다(봇이 미리 해 본 입력 또는 피하기 봇)
var _feed: Node
var _bits: PackedInt32Array = PackedInt32Array()
var _bit_i := 0
var _boss_reg = null

const Oracle := preload("res://tests/fixtures/answer_oracle.gd")
const StageBot := preload("res://tests/fixtures/stage_bot.gd")
const DodgeBot := preload("res://tests/fixtures/dodge_bot.gd")


func _wait(f: int = 1) -> void:
	for i in f:
		await get_tree().process_frame


func _on_post_draw() -> void:
	if _rec == "":
		return
	var img := get_tree().root.get_texture().get_image()
	img.save_png("%s/%s/%04d.png" % [out_dir, _rec, _frame])
	_frame += 1
	if _frame > 900:  # 안전장치: 시나리오가 멈추면 무한 녹화를 막는다.
		push_error("녹화가 너무 길어 중단: " + _rec)
		get_tree().quit(3)


func _start(name: String) -> void:
	DirAccess.make_dir_recursive_absolute("%s/%s" % [out_dir, name])
	_rec = name
	_frame = 0


func _stop() -> void:
	print("recorded ", _rec, " frames=", _frame)
	_rec = ""


func _make_cursor() -> void:
	_layer = CanvasLayer.new()
	_layer.layer = 128
	get_tree().root.add_child(_layer)
	_cursor = Polygon2D.new()
	var pts := PackedVector2Array([Vector2(0, 0), Vector2(0, 26), Vector2(7, 20), Vector2(12, 31), Vector2(17, 29), Vector2(12, 18), Vector2(21, 18)])
	_cursor.polygon = pts
	_cursor.color = Color.WHITE
	var outline := Line2D.new()
	outline.points = pts + PackedVector2Array([pts[0]])
	outline.width = 2.0
	outline.default_color = Color("#1b1b2a")
	_cursor.add_child(outline)
	_cursor.scale = Vector2(1.2, 1.2)
	_cursor.position = Vector2(900, 560)
	_layer.add_child(_cursor)


func _move_cursor(to: Vector2, frames: int = 8) -> void:
	var from := _cursor.position
	for i in frames:
		var t := float(i + 1) / float(frames)
		t = t * t * (3.0 - 2.0 * t)
		_cursor.position = from.lerp(to, t)
		await _wait()


func _click(b: Control) -> void:
	if b == null:
		push_warning("버튼 없음")
		return
	var r := b.get_global_rect()
	await _move_cursor(r.get_center() + Vector2(8, 6))
	_cursor.scale = Vector2(1.0, 1.0)
	await _wait(2)
	_cursor.scale = Vector2(1.2, 1.2)
	if b is BaseButton:
		(b as BaseButton).pressed.emit()
	await _wait(2)


func _find_button(node: Node, text: String) -> Button:
	if node is Button and node.is_visible_in_tree() and (node as Button).text.begins_with(text):
		return node
	for ch in node.get_children():
		var f := _find_button(ch, text)
		if f:
			return f
	return null


func run() -> void:
	RenderingServer.frame_post_draw.connect(_on_post_draw)
	Game.repository = JsonFileRepository.new("user://gifcap")
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)
	Settings.config_path = "user://gifcap_settings.cfg"
	Settings.master_volume = 0.0
	Settings.reduce_motion = false
	get_tree().root.size = Vector2i(1280, 720)
	main = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	_make_cursor()
	await _wait(20)

	# 1) 시작: 타이틀 → 캐릭터 만들기 → 마을 도착
	_start("01_start")
	await _wait(10)
	await _click(_find_button(main, "시작하기"))
	await _wait(8)
	await _click(_find_button(main, "새로 시작"))
	await _wait(6)
	var cs = main.current_screen
	if cs and "_name_edit" in cs:
		for t in ["ㅎ", "하", "하느", "하늘"]:
			cs._name_edit.text = t
			cs._name_edit.text_changed.emit(t)
			await _wait(3)
		await _wait(6)
		await _click(_find_button(main, "다음"))
		await _wait(8)
		await _click(_find_button(main, "3~4학년"))
		await _wait(6)
		await _click(_find_button(main, "다음"))
		await _wait(10)
		cs = main.current_screen
		# V5(2.2.0): 꾸미기 화면에서 추천 모양 하나 → 머리 칸에서 땋은 머리 → 옷 칸에서 치마
		for nm in ["Preset_2", "Page_hair", "Hair_braids", "Page_clothes", "Bottom_skirt"]:
			var b := main.current_screen.find_child(nm, true, false) as Button
			if b:
				await _click(b)
				await _wait(12)
		await _wait(10)
		await _click(_find_button(main, "마을로 출발"))
	else:
		main._on_slot_chosen(1, false)
	await _wait(30)
	_stop()

	# 진행된 마을로 만든다(별·장식·모자)
	Game.complete_tutorial()
	main.close_all_modals()
	Progression.grant_coins(3000)
	for f in Content.town_facilities():
		var fid := String(f["id"])
		if fid == "math":
			continue
		for t in Content.topics_for(fid, 2):
			var p := Game.topic_progress(String(t["id"]))
			p["stars"] = 3
		Progression.refresh_facility(fid)
	var i := 0
	for d in ["decor_fountain", "decor_bench", "decor_lamp", "decor_flowerbed", "decor_balloon", "decor_snowman"]:
		if Content.item(d).is_empty():
			continue
		Game.add_item(d)
		Game.place_decor(i, d)
		i += 1
	Game.add_item("hat_wizard")
	Game.add_item("pet_puppy")
	Game.set_avatar_value("hat", "hat_wizard")
	Game.set_avatar_value("pet", "pet_puppy")
	main.world.refresh_all()
	main.world.player.rebuild_avatar()
	main.world.player.global_position = TownWorld.SPAWN
	await _wait(20)

	# 2) 마을 탐험: 키보드 이동, 카메라 회전
	_start("02_town")
	await _wait(6)
	for step in [["move_up", 18], ["move_right", 14], ["move_up", 12]]:
		Input.action_press(step[0])
		await _wait(step[1])
		Input.action_release(step[0])
	await _wait(4)
	await _click(_find_button(main.hud, "오른쪽 회전"))
	await _wait(1)
	await _wait(14)
	Input.action_press("move_left")
	await _wait(14)
	Input.action_release("move_left")
	await _click(_find_button(main.hud, "왼쪽 회전"))
	await _wait(1)
	await _wait(16)
	_stop()

	# 3) 공부하기: 시설 → 주제 → 문제 풀기(맞힘, 틀림)
	main.world.player.global_position = TownWorld.SPAWN
	await _wait(4)
	_start("03_study")
	EventBus.open_facility.emit("science")
	await _wait(18)
	var go := _find_button(main.top_modal(), "공부하기")
	await _move_cursor(go.get_global_rect().get_center() + Vector2(8, 6))
	await _wait(2)
	_cursor.scale = Vector2(1.2, 1.2)
	go.pressed.emit()
	# 녹화용: 객관식·OX 문항이 먼저 오도록 순서만 바꾼다(같은 프레임 안에서, 화면 튐 없음).
	var qp = main.top_modal()
	if qp is QuizPanel and Learning.has_session():
		var qs: Array = Learning.session["questions"]
		var easy := qs.filter(func(x): return String(x.get("type")) in ["choice", "ox"])
		var rest := qs.filter(func(x): return String(x.get("type")) not in ["choice", "ox"])
		Learning.session["questions"] = easy + rest
		qp.rebuild()
	await _wait(12)
	for round_i in 2:
		if not (qp is QuizPanel):
			break
		var q: Dictionary = qp._q
		var pick := -1
		if String(q.get("type")) not in ["choice", "ox"]:
			break
		for k in qp._choice_buttons.size():
			var good := AnswerChecker.check(q, k) if String(q.get("type")) == "choice" else AnswerChecker.check(q, ["O", "X"][k])
			if (round_i == 0 and good) or (round_i == 1 and not good):
				pick = k
				break
		if pick < 0 or String(q.get("type")) not in ["choice", "ox"]:
			break
		await _wait(10)
		await _click(qp._choice_buttons[pick])
		await _wait(6)
		await _click(qp._submit_btn)
		await _wait(34)
		if round_i == 0:
			await _click(_find_button(qp, "다음 문제"))
			await _wait(10)
	_stop()
	# 퀴즈를 닫으면 시설 화면이 다시 열릴 수 있어, 남은 창이 없을 때까지 닫는다.
	for _i in 4:
		main.close_all_modals()
		await _wait(8)
		if main.top_modal() == null:
			break

	# 4) 시설 복구: 수학 아카데미에 불이 켜지는 모습
	var site: Node3D = main.world.sites["math"]
	# 카메라(yaw 45°)가 바라보는 쪽 앞에 아바타를 세우고, 카메라는 건물에 맞춘다.
	main.world.player.global_position = site.global_position + Vector3(4.5, 0, 4.5)
	var focus := Node3D.new()
	main.world.add_child(focus)
	focus.global_position = site.global_position + Vector3(1.5, 3.6, 1.5)
	var old_target = main.world.rig.target
	main.world.rig.target = focus
	main.world.rig.zoom = 17.0
	await _wait(20)
	_start("04_restore")
	await _wait(10)
	var stage_need := [2, 6, 10]
	var topics := Content.topics_for("math", 2)
	var given := 0
	for st in 3:
		while given < stage_need[st] and given < topics.size() * 3:
			var p := Game.topic_progress(String(topics[given / 3]["id"]))
			p["stars"] = int(p.get("stars", 0)) + 1
			given += 1
		Progression.refresh_facility("math")
		await _wait(26)
	await _wait(12)
	_stop()
	main.world.rig.target = old_target
	focus.queue_free()

	# 5)·6)·7) 3.0.0: 3D 탐험 섬, 3D 보스 마당, 내 땅 블록 짓기(W6). 2.1.0의 옆 시점 모험 녹화(_adventure_stage·_adventure_boss)는
	# 3.0.0에서 옆 시점을 숨겨(OD-W02 B) 부르지 않는다. 예전 GIF(05_adventure·06_boss)는 docs/gifs/에 그대로 둔다.
	if main.regions.has_region("isl_w1"):
		await _island_gif()
		await _yard_gif()
	await _build_gif()
	# 8)·9)·10) 3.1.0(X2~X4): 들고 쌓기, 물건 그림, 카드 모양 창
	await _hold_build_gif()
	await _go("town", "home")
	await _items_gif()
	await _popups_gif()

	Game.unload()
	for s in [1, 2, 3]:
		Game.repository.delete_slot(s)
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://gifcap_settings.cfg"))
	Audio.shutdown()
	await get_tree().create_timer(0.3).timeout
	get_tree().quit(0)


# ------------------------------------------------------------ 모험 모드 (A6)

func _idle() -> void:
	for i in 300:
		if not main.regions.busy:
			return
		await _wait()


func _go(region: String, gate: String = "") -> void:
	await _idle()
	main.close_all_modals()
	await _wait()
	main.regions.switch_to(region, gate, true)
	await _wait(2)
	await _idle()
	await _wait(2)


## 물리 걸음보다 먼저 돌아 주인공의 이번 입력을 정한다(process_physics_priority가 낮을수록 먼저)
class Feed extends Node:
	var runner
	func _physics_process(_d: float) -> void:
		runner._feed_tick()


func _feed_tick() -> void:
	var reg = main.regions.current
	if not (reg is StageRegion) or reg.player == null:
		return
	if _boss_reg != null and reg == _boss_reg:
		reg.player.forced_bits = DodgeBot.bits(reg.arena, reg.player.motor)
	elif _bit_i < _bits.size():
		reg.player.forced_bits = _bits[_bit_i]
	else:
		reg.player.forced_bits = 0


func _on_feed_step(_ev: Array) -> void:
	_bit_i += 1


## 문제 카드에서 정답을 눌러 보여 준다(객관식·OX는 보기 버튼, 나머지는 답을 넣고 확인 버튼)
func _answer_card(card) -> void:
	var quiz: QuizCard = card.quiz
	if quiz == null:
		return
	var q: Dictionary = card._p["q"]
	await _wait(14)
	var t := String(q.get("type", ""))
	if t in ["choice", "ox"] and not quiz.choice_buttons.is_empty():
		for k in quiz.choice_buttons.size():
			var good := AnswerChecker.check(q, k) if t == "choice" else AnswerChecker.check(q, ["O", "X"][k])
			if good:
				await _click(quiz.choice_buttons[k])
				break
	else:
		quiz.set_answer(Oracle.right(q))
		await _wait(6)
	await _wait(4)
	if quiz.submit_btn and quiz.submit_btn.is_visible_in_tree():
		await _click(quiz.submit_btn)
	else:
		card.answer_with(Oracle.right(q))
	await _wait(26)


## 앞 장면에서 쌓인 알림(레벨 업·업적 등)이 모험 장면에 섞이지 않게 비운다(녹화 전용, 게임 동작은 그대로).
func _clear_toasts() -> void:
	var t = main.toasts
	if t == null:
		return
	t._pending.clear()
	for ch in t._box.get_children():
		t._box.remove_child(ch)
		ch.queue_free()


## 5) 셈셈 들판 첫 스테이지: 달리고 뛰다 흐림이를 만나 문제를 풀고 반짝이로 바꾼다.
## 길은 스테이지 봇이 먼저 한 번 끝까지 가 보며 남긴 입력을 그대로 다시 넣는다(같은 입력이면 같은 길, ADR-016).
func _adventure_stage() -> void:
	for w in ["w1", "w2", "w3"]:
		Game.state.adventure.open_world(w)
	Game.add_item(Adventure.BOOTS)
	_feed = Feed.new()
	_feed.runner = self
	_feed.process_physics_priority = -100
	add_child(_feed)
	await _go(AdventureMapRegion.ID)
	await _go("w1_s1", "from_map")
	var st: StageRegion = main.regions.current
	st.player.set_input_enabled(false)
	st.player.recording = true
	st.player.recorded = PackedInt32Array()
	var bot = StageBot.new(st)
	bot.play()
	_bits = st.player.recorded.duplicate()
	st.player.recording = false
	print("adventure gif: bot steps ", _bits.size())
	await _wait(2)
	main.close_all_modals()
	# 다시 들어가 녹화(처음 상태의 스테이지)
	await _go(AdventureMapRegion.ID)
	await _wait(6)
	_clear_toasts()
	_start("05_adventure")
	await _wait(8)
	await _go("w1_s1", "from_map")
	st = main.regions.current
	_bit_i = 0
	st.player.stepped.connect(_on_feed_step)
	st.player.set_input_enabled(true)
	var met := 0
	var after := 0
	for f in 600:
		await _wait()
		if st.encounter != null:
			var card = st.encounter
			await _answer_card(card)
			await _wait(10)
			card.confirm()
			met += 1
			await _wait(4)
			continue
		if met > 0:
			after += 1
			if after > 42:
				break
	_stop()
	st.player.stepped.disconnect(_on_feed_step)
	st.player.forced_bits = -1


## 6) 졸음 안개 부엉이 보스: 안개 공을 피하고(피하기 봇), 내려앉으면 특별 문제를 풀어 마지막 안개 칸을 걷어 친구가 된다.
## 녹화 길이를 줄이려고 게이지는 마지막 한 칸만 남겨 둔다.
func _adventure_boss() -> void:
	# 실제 놀이처럼 앞 세계 보스 둘과는 이미 친구인 상태로 둔다(보스 업적은 친구 수로 세므로, 안 하면 "들판 보스" 업적이 뜬다).
	for w in ["w1", "w2"]:
		if Game.state.adventure.mark_boss(w):
			Game.add_stat("adv_bosses")
	await _wait(2)
	await _go(AdventureMapRegion.ID)
	await _go("w3_boss", "from_map")
	var st: BossRegion = main.regions.current
	Adventure.boss["cleared"] = int(Adventure.boss["total"]) - 1
	st.boss_node.set_clear_ratio(float(Adventure.boss["cleared"]) / float(Adventure.boss["total"]))
	st._refresh_boss_hud()
	_boss_reg = st
	await _wait(4)
	_clear_toasts()
	_start("06_boss")
	await _wait(6)
	for f in 400:
		await _wait()
		if st.win_panel != null:
			break
		if st.card != null:
			var card = st.card
			if card.phase == "question":
				await _answer_card(card)
			elif card.phase == "result":
				await _wait(14)
				card.confirm()
	await _wait(36)
	_stop()
	_boss_reg = null
	main.close_all_modals()
	_feed.queue_free()


# ------------------------------------------------------------ 3.0.0 3D 탐험·보스 마당·내 땅 (W6)

## 3D 장면에서 지역 기준 칸 자리를 화면 점으로
func _screen_of(reg: Node3D, cam: Camera3D, local: Vector3) -> Vector2:
	return cam.unproject_position(reg.to_global(local))


## 땅을 누른 것처럼: 커서를 옮기고 누른 뒤 그 칸으로 걸어간다(실제 클릭 걷기와 같은 walk_to)
func _walk_click(r: IslandRegion, local: Vector3, max_frames: int = 60) -> void:
	await _move_cursor(_screen_of(r, r.rig.camera, local), 8)
	_cursor.scale = Vector2(1.2, 1.2)
	r.player.walk_to(r.to_global(local))
	await _wait(2)
	_cursor.scale = Vector2(1.0, 1.0)
	for f in max_frames:
		await _wait()
		if r.encounter != null:
			return
		if Vector2(r.player.position.x, r.player.position.z).distance_to(Vector2(local.x, local.z)) < 0.6:
			return


## 5) 셈셈 들판 3D 섬: 땅을 눌러 걷고, 빛 조각을 줍고, 흐림이를 만나 문제를 풀면 블록 조각을 받는다.
func _island_gif() -> void:
	for w in ["w1", "w2", "w3"]:
		Game.state.adventure.open_world(w)
	await _go(AdventureMapRegion.ID)
	await _go("isl_w1", "from_map")
	var r := main.regions.current as IslandRegion
	r.rig.zoom = 15.0
	await _wait(20)
	_clear_toasts()
	_start("05_island")
	await _wait(8)
	await _walk_click(r, Vector3(5.5, 2, 12.5))
	await _wait(6)
	# 흐림이가 오가는 길(8~14, z10)로 걸어가 만난다
	for t in [Vector3(9.5, 2, 10.5), Vector3(12.5, 2, 10.5), Vector3(13.5, 2, 9.5)]:
		await _walk_click(r, t)
		if r.encounter != null:
			break
	if r.encounter != null:
		var card = r.encounter
		await _answer_card(card)
		await _wait(10)
		card.confirm()
		await _wait(24)
	await _walk_click(r, Vector3(10.5, 2, 6.5))
	await _wait(16)
	_stop()
	main.close_all_modals()


## 6) 3D 보스 마당(멍그셈): 안개 공을 피하고, 내려앉으면 특별 문제로 마지막 안개 칸을 걷어 친구가 된다.
## 피하기는 시험용 피하기 봇이 화면 버튼과 같은 입력(가고 싶은 쪽·점프)으로 움직인다. 녹화를 줄이려고 안개는 마지막 한 칸만 남긴다.
func _yard_gif() -> void:
	for w in ["w2", "w3"]:
		if Game.state.adventure.mark_boss(w):
			Game.add_stat("adv_bosses")
	await _go("isl_w1_boss", "from_map")
	var y := main.regions.current as IslandBossRegion
	y.manual(true)
	Adventure.boss["cleared"] = int(Adventure.boss["total"]) - 1
	y.boss_node.set_clear_ratio(float(Adventure.boss["cleared"]) / float(Adventure.boss["total"]))
	y._refresh_hud()
	await _wait(6)
	_clear_toasts()
	_start("06_boss_yard")
	await _wait(6)
	var Dodge3D = load("res://tests/fixtures/dodge_bot_3d.gd")
	for f in 420:
		if y.win_panel != null:
			break
		if y.card != null:
			var card = y.card
			if card.phase == "question":
				await _answer_card(card)
			elif card.phase == "result":
				await _wait(14)
				card.confirm()
			continue
		# 한 화면(1/12초) = 물리 다섯 걸음
		for k in 5:
			if y.card != null or y.win_panel != null:
				break
			var inp: Dictionary = Dodge3D.input(y.arena, y.player.motor)
			y.step_once(inp["wish"], inp["jump"])
		await _wait()
	await _wait(36)
	_stop()
	y.manual(false)
	main.close_all_modals()


## 7) 내 땅 블록 짓기: '블록 짓기' → 블록 고르기 → 땅을 눌러 하나씩 쌓아 작은 집을 짓는다(집 앞 내 땅).
func _build_gif() -> void:
	await _go("home", "from_town")
	var h := main.regions.current as HomeRegion
	if h == null or h.session == null:
		return
	var bag := h.session.build.bag_for_write()
	for id in ["c_red", "c_yellow", "glass", "roof"]:
		bag[id] = int(bag.get(id, 0)) + 12
	h.build_state_changed.emit()
	# 집 앞(남쪽) 땅: 캐릭터 앞쪽 줄에 짓는다
	var gx := 2
	var gz := 11
	var gy := h.session.land.top_y(gx, gz)
	var base := Vector3i(gx - 2, gy, gz)
	h.player.teleport_local(Vector3(gx + 0.5, gy, gz - 2.5))
	h.rig.zoom = 13.0
	await _wait(20)
	_clear_toasts()
	_start("07_build")
	await _wait(8)
	await _click(_find_button(h.ui, "블록 짓기"))
	await _wait(8)
	var plan := [["c_red", [Vector3i(0, 0, 0), Vector3i(1, 0, 0), Vector3i(2, 0, 0), Vector3i(3, 0, 0),
			Vector3i(0, 1, 0), Vector3i(3, 1, 0)]],
		["glass", [Vector3i(1, 1, 0), Vector3i(2, 1, 0)]],
		["c_yellow", [Vector3i(0, 2, 0), Vector3i(1, 2, 0), Vector3i(2, 2, 0), Vector3i(3, 2, 0)]],
		["roof", [Vector3i(1, 3, 0), Vector3i(2, 3, 0)]]]
	for step in plan:
		var id := String(step[0])
		var btn := _find_button(h.ui, HomeRegion._block_name(id))
		if btn:
			var sc := btn.get_parent()
			while sc != null and not (sc is ScrollContainer):
				sc = sc.get_parent()
			if sc:
				(sc as ScrollContainer).ensure_control_visible(btn)
				await _wait(2)
			await _click(btn)
		else:
			h.choose_block(id)
		await _wait(4)
		for off in step[1]:
			var c: Vector3i = base + (off as Vector3i)
			await _move_cursor(_screen_of(h, h.rig.camera, Vector3(c.x + 0.5, c.y + 0.5, c.z + 0.5)), 5)
			_cursor.scale = Vector2(1.2, 1.2)
			h.act_block(c)
			await _wait(3)
			_cursor.scale = Vector2(1.0, 1.0)
	await _wait(6)
	await _click(_find_button(h.ui, "다 했어요"))
	await _wait(24)
	_stop()


# ------------------------------------------------------------ 3.1.0 (X2~X4)

## 8) 들고 쌓기(X2): 블록 짓기를 켜면 손에 블록이 들리고, "앞에 놓기"를 누를 때마다 앞 칸에 쌓아 올린다.
func _hold_build_gif() -> void:
	var h := main.regions.current as HomeRegion
	if h == null or h.session == null:
		return
	if h.block_mode:
		h.exit_block_mode()
	var bag := h.session.build.bag_for_write()
	for id in ["c_blue", "c_green", "glass", "lamp_warm"]:
		bag[id] = int(bag.get(id, 0)) + 12
	h.build_state_changed.emit()
	var gx := -4
	var gz := 6
	var gy := h.session.land.top_y(gx, gz)
	h.player.teleport_local(Vector3(gx + 0.5, gy, gz + 0.5))
	h.player.rotation.y = 0.0   # +z 쪽을 본다
	h.rig.zoom = 11.0
	await _wait(20)
	_clear_toasts()
	_start("08_hold_build")
	await _wait(8)
	await _click(_find_button(h.ui, "블록 짓기"))
	await _wait(10)
	var cols := [["c_blue", 3], ["lamp_warm", 2], ["c_green", 3]]
	for i in cols.size():
		var id := String(cols[i][0])
		if not h.bag_ids().has(id):
			continue
		h.player.teleport_local(Vector3(gx + i + 0.5, gy, gz + 0.5))
		h.player.rotation.y = 0.0
		h.choose_block(id)
		await _wait(8)
		for k in int(cols[i][1]):
			await _click(_find_button(h.ui, "앞에 놓기"))
			await _wait(8)
	await _wait(4)
	h.player.teleport_local(Vector3(gx + 1.5, gy, gz + 0.5))
	h.player.rotation.y = 0.0
	await _wait(6)
	await _click(_find_button(h.ui, "앞 파기"))
	await _wait(14)
	await _click(_find_button(h.ui, "다 했어요"))
	await _wait(16)
	_stop()


## 9) 물건 그림(X3): 가방 입기 타일을 눌러 모자를 바꾸고, 펫·도구·장식 칸과 상점을 본다.
func _items_gif() -> void:
	for it in ["hat_cap", "hat_crown", "pet_kitty", "decor_lamp", "decor_bench"]:
		if not Content.item(it).is_empty():
			Game.add_item(it)
	main.close_all_modals()
	await _wait(10)
	_clear_toasts()
	_start("09_items")
	await _wait(6)
	main.open_menu("bag")
	await _wait(14)
	var bag = main.top_modal()
	await _click(_find_button(bag, "입기"))
	await _wait(14)
	bag = main.top_modal()
	for nm in ["Wear_hat_hat_crown", "Wear_hat_hat_cap"]:
		var t := bag.find_child(nm, true, false) as Control
		if t:
			await _move_cursor(t.get_global_rect().get_center() + Vector2(8, 6))
			_cursor.scale = Vector2(1.2, 1.2)
			if t.has_signal("clicked"):
				t.emit_signal("clicked")
			elif t is BaseButton:
				(t as BaseButton).pressed.emit()
			await _wait(16)
			_cursor.scale = Vector2(1.0, 1.0)
			bag = main.top_modal()
	for tab in ["펫", "도구", "장식·가구"]:
		var b := _find_button(main.top_modal(), tab)
		if b:
			await _click(b)
			await _wait(18)
	main.close_all_modals()
	await _wait(6)
	main.open_menu("shop")
	await _wait(30)
	_stop()
	main.close_all_modals()
	await _wait(6)


## 10) 카드 모양 창(X4): 미션·퀘스트·미미 안내 말풍선.
func _popups_gif() -> void:
	main.close_all_modals()
	await _wait(6)
	_clear_toasts()
	_start("10_popups")
	await _wait(4)
	main.open_menu("missions")
	await _wait(30)
	main.close_all_modals()
	await _wait(6)
	main.open_menu("quests")
	await _wait(26)
	main.close_all_modals()
	await _wait(6)
	var d := DialoguePanel.new()
	d.npc_id = "npc_mimi"
	main.open_modal(d)
	d._tutorial = true
	d._page = 0
	d.rebuild()
	await _wait(16)
	for i in 2:
		await _click(_find_button(main.top_modal(), "다음"))
		await _wait(16)
	main.close_all_modals()
	await _wait(6)
	main.open_menu("achievements")
	await _wait(28)
	_stop()
	main.close_all_modals()
